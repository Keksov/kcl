# livedrive.Tests.ps1 -- offline checks of livedrive.ps1 (plain asserts, the style of
# tools/termcheck/tests/autodrive.Tests.ps1).
#
#     pwsh -NoProfile -File kcl/docs/dev/fv/live/livedrive.Tests.ps1
#
# Nothing here opens a window or sends input: the driver is loaded with -LibraryOnly, the
# wrapper stays in dry mode (TcAuto.Inj.Live = false, checked first), the dry-run cases run
# livedrive.ps1 without -Live. The geometry cases run bin/fvserve and bin/fvdlg headless
# (--fv-headless) under C:\bin\Git\bin\bash.exe. Exit 0 = all PASS.

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$driver = Join-Path $here 'livedrive.ps1'
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("livedrive-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $scratch | Out-Null

$script:pass = 0; $script:fail = 0
function Ok([string]$title, [bool]$cond, [string]$detail = '') {
    if ($cond) { $script:pass++; Write-Output "PASS: $title" }
    else { $script:fail++; Write-Output ("FAIL: $title" + ($detail ? "  -- $detail" : '')) }
}
function Throws([scriptblock]$b) { try { & $b; $false } catch { $true } }

. $driver -LibraryOnly
Ok 'the wrapper is in dry mode after loading (Live = false)' (-not [TcAuto.Inj]::Live)
if ([TcAuto.Inj]::Live) { Write-Output 'refusing to go on with Live set'; exit 1 }
Ok 'the driver keeps its own parameters apart from autodrive''s' ($script:LD.Steps -eq '1-28' -and $script:LD.MaxMinutes -eq 20 -and -not $script:LD.Live)

# ---- step selection ---------------------------------------------------------------------------
$s = ConvertFrom-StepSpec '1-8,16-20'
Ok "steps '1-8,16-20' -> 13 steps in order ($($s -join ','))" (($s -join ',') -eq '1,2,3,4,5,6,7,8,16,17,18,19,20')
Ok "steps '20, 3,3 ,1-2' -> sorted, unique" (((ConvertFrom-StepSpec '20, 3,3 ,1-2') -join ',') -eq '1,2,3,20')
Ok 'steps: a backwards range is refused' (Throws { ConvertFrom-StepSpec '5-3' })
Ok 'steps: 0 and 29 are refused' ((Throws { ConvertFrom-StepSpec '0' }) -and (Throws { ConvertFrom-StepSpec '27-29' }))
Ok 'steps: a word is refused' (Throws { ConvertFrom-StepSpec 'all' })
Ok 'steps: an empty list is refused' (Throws { ConvertFrom-StepSpec ' , ' })

# ---- typing: the US layout keys, the allow-list, the Ctrl rule ---------------------------------
$bad = @()
for ($c = 0x20; $c -le 0x7E; $c++) { try { [void](ConvertTo-KeyBatches ([string][char]$c)) } catch { $bad += [char]$c } }
Ok 'every printable ASCII character can be typed with the US layout keys' ($bad.Count -eq 0) ($bad -join ' ')
$b = ConvertTo-KeyBatches 'aA'
Ok "'a' is the A key alone, 'A' is Left Shift around it" ((($b[0] | ForEach-Object { $_.ToString() }) -join ' ') -eq '+L_A(vk=0x41,sc=0x1E) -L_A(vk=0x41,sc=0x1E)' -and $b[1][0].Vk -eq 0xA0 -and $b[1][1].Vk -eq 0x41)
$b = ConvertTo-KeyBatches '\'
Ok "'\' is VK_OEM_5 scan 0x2B" ($b[0][0].Vk -eq 0xDC -and $b[0][0].Scan -eq 0x2B)
$b = ConvertTo-KeyBatches '"$?'
Ok "'`"' is Shift+quote, '`$' Shift+4, '?' Shift+slash" ($b[0][1].Vk -eq 0xDE -and $b[1][1].Vk -eq 0x34 -and $b[2][1].Vk -eq 0xBF -and $b[2][0].Vk -eq 0xA0)
Ok 'a non-ASCII character is refused without -Uni' (Throws { ConvertTo-KeyBatches ([string][char]0x2026) })
$b = ConvertTo-KeyBatches ("x" + [char]0x2026) $true
Ok 'with -Uni it goes as KEYEVENTF_UNICODE (wVk 0, the code in wScan)' ($b[1][0].Kind -eq 'uni' -and $b[1][0].Scan -eq 0x2026 -and $b[1][0].Vk -eq 0)
Ok 'a control character is refused even with -Uni' (Throws { ConvertTo-KeyBatches "a`tb" $true })
$vks = Get-LdAllowedVks
$forbiddenVks = @(0x12, 0x10, 0x11, 0xA4, 0xA5, 0xA1, 0xA3, 0x5B, 0x5C, 0x5D, 0x90) + (0x70..0x87)
Ok 'the allow-list has no Alt, no right modifier, no Win / Menu key, no NumLock, no function key' (@($vks | Where-Object { $forbiddenVks -contains $_ }).Count -eq 0) (($vks | Where-Object { $forbiddenVks -contains $_ } | ForEach-Object { '0x{0:X2}' -f $_ }) -join ' ')
Ok 'the allow-list has Left Shift, Left Ctrl, C, Enter, Esc, Tab, the arrows and CapsLock' (@(0xA0, 0xA2, 0x43, 0x0D, 0x1B, 0x09, 0x26, 0x28, 0x14 | Where-Object { $vks -notcontains $_ }).Count -eq 0)
[TcAuto.Inj]::Plan.Clear()
Ok 'Ctrl+A is refused by the driver (Ctrl only with C)' (Throws { Send-LdBatch (New-KeyBatch @('LCtrl') 'L_A') })
Ok 'Ctrl+C passes (dry: recorded in the plan)' (-not (Throws { Send-LdBatch (Get-NamedKeyBatch 'Ctrl+C') }) -and [TcAuto.Inj]::Plan.Count -eq 1)
Ok 'Alt is refused by the wrapper (not in the allow-list)' (Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'L_X') })
Ok 'F4 is refused by the wrapper' (Throws { Send-LdBatch (New-KeyBatch @() 'F4') })
Ok 'the Win key is refused by the wrapper' (Throws { Send-LdBatch (New-KeyBatch @() 'LWin') })
Ok 'nothing is left held after the refusals' ([TcAuto.Inj]::Held.Count -eq 0)
[TcAuto.Inj]::Plan.Clear()

# ---- geometry -----------------------------------------------------------------------------------
$g = Get-L1Cells 100 30
Ok 'L1 cells on 100x30: the field 32,14, OK 35,17' (($g.Field -join ',') -eq '32,14' -and ($g.Ok -join ',') -eq '35,17')
$g = Get-L1Cells 121 31
Ok 'L1 cells on 121x31 (odd sizes round down): the field 42,14, OK 45,17' (($g.Field -join ',') -eq '42,14' -and ($g.Ok -join ',') -eq '45,17')
$g = Get-MenuCells 100 30
Ok 'menu cells on 100x30: item 2 at 31,11, OK 43,19' (($g.Item2 -join ',') -eq '31,11' -and ($g.Ok -join ',') -eq '43,19')
$g = Get-MenuCells 121 31
Ok 'menu cells on 121x31: item 2 at 41,12, OK 53,20' (($g.Item2 -join ',') -eq '41,12' -and ($g.Ok -join ',') -eq '53,20')
$client = [TcAuto.RECT]@{ Left = 100; Top = 100; Right = 100 + 8 + 120 * 9 + 24; Bottom = 100 + 48 + 30 * 18 + 8 }
$p = Get-CellPoint $client 120 30 'wt' 1.0 0 0
Ok "cell 0,0 of a Windows Terminal client is the first cell's centre after the padding ($($p.X),$($p.Y))" ($p.X -eq 112 -and $p.Y -eq 157 -and [math]::Abs($p.Cw - 9) -lt 0.001 -and [math]::Abs($p.Ch - 18) -lt 0.001)
$p = Get-CellPoint $client 120 30 'wt' 1.0 45 17
Ok "cell 45,17 -> pixel 518,463 ($($p.X),$($p.Y))" ($p.X -eq 518 -and $p.Y -eq 463)
$client = [TcAuto.RECT]@{ Left = 0; Top = 0; Right = 2 + 80 * 9; Bottom = 2 + 24 * 17 }
$p = Get-CellPoint $client 80 24 'mintty' 1.0 79 23
Ok "mintty: the last cell is inside the client ($($p.X),$($p.Y))" ($p.X -lt 722 -and $p.Y -lt 410 -and $p.X -gt 712)
Ok 'resize by 3 columns and 2 rows of 9x18 cells = 27x36 px' ((Get-ResizePixels 9 18 3 2) -join ',' -eq '27,36')
Ok 'resize back: -27x-36 px' ((Get-ResizePixels 9 18 -3 -2) -join ',' -eq '-27,-36')
Ok 'the text area offset skips the tab row of Windows Terminal only' ((Get-TextAreaOffset 'wt' 1.0 100 200) -eq 48 * 100 * 4 -and (Get-TextAreaOffset 'conhost' 1.0 100 200) -eq 0)

# the cells against the real programs, headless: a click there must land on OK / item 2
$probe = Join-Path $scratch 'geo.sh'
$cmds = Join-Path $scratch 'geo.cmds'
$keys = Join-Path $scratch 'geo.keys'
$l1 = Get-L1Cells 97 29
Write-LfFile $cmds ("dialog`td`t\-`t\-`t46`t10`tL1 check`ninput`ti`td`t2`t3`t40`t64`nbutton`tok`td`t2`t6`t12`t~O~K`tcmOK`tdefault`nshow`td`n" +
    "type`thello`nclick`t$($l1.Field[0])`t$($l1.Field[1])`nclick`t$($l1.Ok[0])`t$($l1.Ok[1])`ngetall`td`nsync`tend`nquit`n")
$mc = Get-MenuCells 97 29
$esc = [char]27
$kb = "$esc[<0;$($mc.Item2[0] + 1);$($mc.Item2[1] + 1)M$esc[<0;$($mc.Item2[0] + 1);$($mc.Item2[1] + 1)m$esc[<0;$($mc.Ok[0] + 1);$($mc.Ok[1] + 1)M$esc[<0;$($mc.Ok[0] + 1);$($mc.Ok[1] + 1)m"
[System.IO.File]::WriteAllText($keys, $kb)
$repoPosix = ConvertTo-PosixPath $script:TcRepo '/'
Write-LfFile $probe @"
#!/bin/bash
cd '$repoPosix' || exit 1
timeout 120 bin/fvserve --fv-headless --fv-size 97x29 < "`$1" > "`$3/serve.out"
echo "serve rc=`$?"
timeout 120 bin/fvdlg --fv-headless --fv-size 97x29 --fv-keys "`$2" --menu 'Pick one:' 15 50 5 1 One 2 Two 3 Three 2> "`$3/menu.err"
echo "menu rc=`$?"
"@
$out = & $script:GitBash $probe (ConvertTo-PosixPath $cmds '/') (ConvertTo-PosixPath $keys '/') (ConvertTo-PosixPath $scratch '/') 2>&1
$serve = Get-Content -Raw (Join-Path $scratch 'serve.out') -ErrorAction SilentlyContinue
Ok 'headless fvserve 97x29: a click on the computed OK cell ends the dialog (command d cmOK ok)' ($serve -match "(?m)^command`td`tcmOK`tok" -and ($out -join ' ') -match 'serve rc=0') (($out -join ' ') + ' ' + $serve)
$menuErr = Get-Content -Raw (Join-Path $scratch 'menu.err') -ErrorAction SilentlyContinue
Ok 'headless fvdlg --menu 97x29: clicks on the computed item 2 and OK cells answer 2' ($menuErr -eq '2' -and ($out -join ' ') -match 'menu rc=0') (($out -join ' ') + " [$menuErr]")

# ---- units and their actions ------------------------------------------------------------------
$units = Get-Units
$sel = Select-Units $units (ConvertFrom-StepSpec '3') @('wt', 'conhost', 'mintty')
Ok 'step 3 runs the unit of steps 1-6 only' (($sel.Run -join ',') -eq '02' -and $sel.Skip.Count -eq 0)
$sel = Select-Units $units (ConvertFrom-StepSpec '27') @('conhost')
Ok 'step 27 with -Terminals conhost: only the conhost half' (($sel.Run -join ',') -eq '27c' -and $sel.Skip.Count -eq 0)
$sel = Select-Units $units (ConvertFrom-StepSpec '1-6,28') @('mintty')
Ok 'steps 1-6 with -Terminals mintty are skipped with the reason, 28 is always skipped' ($sel.Run.Count -eq 0 -and $sel.Skip.Count -eq 7 -and $sel.Skip[4] -match 'not in -Terminals' -and $sel.Skip[28] -match 'optional')
$sel = Select-Units $units (ConvertFrom-StepSpec '1-28') @('wt', 'conhost', 'mintty')
$want = @('02', '07', '08', '09', '10', '11', '12', '13', '14', '15', '16', '17', '18', '19', '20', '21', '22', '23', '24', '25', '26', '27m', '27c') | Where-Object { -not (Get-UnitPrecheck $_) }
Ok "all steps: every unit in checklist order ($($sel.Run -join ','))" (($sel.Run -join ',') -eq ($want -join ','))
Ok 'step 13 is skipped only when MSYS2 python3 is missing' (((Test-Path 'C:\bin\msys64\usr\bin\python3.exe') -and $sel.Run -contains '13') -or (-not (Test-Path 'C:\bin\msys64\usr\bin\python3.exe') -and $sel.Skip[13] -match 'python3'))

$script:RunDir = Join-Path $scratch 'run'
$knownOps = @('reset', 'type', 'keys', 'sleep', 'rm', 'baseline', 'wait-file', 'wait-l1', 'wait-up', 'size', 'shot', 'click', 'resize', 'wait-log', 'l1-snap', 'kill-l1', 'wait-gone', 'layout', 'copy', 'probe')
$problems = @()
foreach ($id in $units.Keys) {
    $acts = Get-UnitActions $id
    if ($acts[0].Op -ne 'reset') { $problems += "${id}: does not start with reset" }
    foreach ($a in $acts) {
        if ($knownOps -notcontains $a.Op) { $problems += "${id}: unknown op $($a.Op)" }
        if (-not $a.Tag) { $problems += "${id}: an action without a tag ($($a.Op))" }
        if ($a.Op -eq 'type') { try { [void](ConvertTo-KeyBatches $a.Text ([bool]$a.Uni)) } catch { $problems += "${id}: cannot type '$($a.Text)'" } }
        if ($a.Op -eq 'type' -and $a.Uni -and $id -ne '24') { $problems += "${id}: a Unicode batch outside step 24" }
        if ($a.Op -eq 'type' -and $a.Text -match 'taskkill|/IM ') { $problems += "${id}: types a taskkill" }
        if ($a.Op -eq 'keys') { foreach ($k in $a.Press) { if (-not $script:NamedKeys.ContainsKey($k)) { $problems += "${id}: unknown key $k" } } }
        if ($a.Op -in 'rm', 'copy' -and $a.Path -and -not ($a.Path.StartsWith($script:RunDir) -or $a.Path -eq $script:L1Log)) { $problems += "${id}: rm outside the run folder: $($a.Path)" }
    }
}
Ok 'every unit: starts with reset, known ops and keys, typeable text, Unicode only in 24, no taskkill, rm only in the run folder' ($problems.Count -eq 0) ($problems -join '; ')
$a02 = Get-UnitActions '02'
Ok 'unit 02 clicks the field, then OK, then waits for the exit line' ((@($a02 | Where-Object { $_.Op -eq 'click' } | ForEach-Object Target) -join ',') -eq 'l1.field,l1.ok')
Ok 'unit 02 types its python line with stdout to the run folder' (@($a02 | Where-Object { $_.Op -eq 'type' -and $_.Text -eq 'python l1_client.py > %R%\l1_02.out' }).Count -eq 1)
$a14 = Get-UnitActions '14'
Ok 'unit 14 kills by pid (kill-l1), then checks the children are gone' (@($a14 | Where-Object { $_.Op -eq 'kill-l1' }).Count -eq 1 -and @($a14 | Where-Object { $_.Op -eq 'wait-gone' }).Count -eq 1)
$a26 = Get-UnitActions '26'
Ok 'unit 26: Russian layout, the physical Y key, US layout back' ((@($a26 | Where-Object { $_.Op -in 'layout', 'keys' } | ForEach-Object { $_.Op -eq 'layout' ? $_.To : ($_.Press -join '+') }) -join ',') -match 'ru,PhysY,us')
$a23 = Get-UnitActions '23'
Ok 'unit 23: the loop file is removed before the line is typed' ([array]::IndexOf(@($a23 | ForEach-Object { $_.Op -eq 'rm' -and $_.Path -like '*loop_23.txt' }), $true) -lt [array]::IndexOf(@($a23 | ForEach-Object Op), 'type'))
Ok 'unit 23: five Enter presses, one per call' (@($a23 | Where-Object { $_.Op -eq 'keys' -and ($_.Press -join '') -eq 'Enter' }).Count -eq 6)   # + the one that runs the line
$t = ((Get-UnitActions '16') | Where-Object { $_.Op -eq 'type' -and $_.Text -like '*fvdlg*' } | Select-Object -First 1).Text
Ok "unit 16 types the checklist's command with size, stderr and rc into the run folder" ($t -eq "stty size > `$R/size_16.txt; bin/fvdlg --msgbox 'Hello from fvdlg' 8 40 2> `$R/dlg_16.err; echo `"rc=`$?`" > `$R/rc_16.txt") $t
Ok 'unit 25 clears the screen before its line (the infobox of 24 stays painted)' (((Get-UnitActions '25') | Where-Object { $_.Op -eq 'type' } | Select-Object -First 1).Text -eq 'clear')
$t = ((Get-UnitActions '21') | Where-Object { $_.Op -eq 'type' -and $_.Text -like '*fvdlg*' } | Select-Object -First 1).Text
Ok 'unit 21 takes rc from PROMPT_COMMAND (bash drops the rest of a line whose command died of SIGINT)' ($t -eq "PROMPT_COMMAND='echo `"rc=`$?`" > `$R/rc_21.txt; unset PROMPT_COMMAND'; stty size > `$R/size_21.txt; bin/fvdlg --msgbox 'Hello from fvdlg' 8 40 2> `$R/dlg_21.err") $t
Ok 'an action with an unknown field is refused' (Throws { A keys 'x' @{ Keys = @('Enter') } })
Ok 'setup lines of a cmd window: cd /d, set R, TERM recorded, the ready file' (((Get-SetupLines 'wt-cmd' 'C:\r') -join '|') -eq "cd /d $script:LiveDir|set R=C:\r|echo TERM=[%TERM%] > %R%\env_wt-cmd.txt|echo READY > %R%\ready_wt-cmd.txt")
$bl = (Get-SetupLines 'wt-bash' 'C:\r')[0]
Ok 'setup line of bash: a plain prompt, no PROMPT_COMMAND, cd, R, TERM recorded, ready; no TERM exported' ($bl -eq "PS1='`$ '; unset PROMPT_COMMAND; cd $(ConvertTo-PosixPath $script:TcRepo '/'); R=/c/r; echo `"TERM=[`$TERM] MSYSTEM=[`$MSYSTEM]`" > `$R/env_wt-bash.txt; echo READY > `$R/ready_wt-bash.txt") $bl
Ok 'setup line of bash with -Term: export TERM before the record' ((Get-SetupLines 'mintty-repo' 'C:\r' 'xterm-256color')[0] -match '; export TERM=xterm-256color; echo "TERM=')
Ok 'setup lines of cmd with -Term: set TERM before the record' (((Get-SetupLines 'conhost-cmd' 'C:\r' 'xterm-256color') -join '|') -match '\|set TERM=xterm-256color\|echo TERM=\[%TERM%\]')
Ok 'setup lines of bash in conhost: bash first' ((Get-SetupLines 'conhost-bash' 'C:\r')[0] -eq 'C:\bin\Git\bin\bash.exe')
$l = Get-SessionLaunch 'wt-bash' 'N1'
Ok 'Windows Terminal launch: a new window, the Git Bash profile, the nonce title kept, no ; in the arguments' ($l.Exe -eq 'wt.exe' -and $l.Args -match '^-w new new-tab -p "\{2ece5bfe-50ed-5f3a-ab87-5cd4baafed2b\}" --title LD-N1 --suppressApplicationTitle' -and $l.Args -notmatch ';') $l.Args
Ok 'Windows Terminal launch for cmd: the Command Prompt profile' ((Get-SessionLaunch 'wt-cmd' 'N1').Args -match '-p "\{0caa0dad-35be-5f56-a8ff-afceeeaa6101\}"')
$l = Get-SessionLaunch 'mintty-repo' 'N2'
Ok 'mintty launch: Git''s mintty, a login bash, the window closes with it' ($l.Exe -eq 'C:\bin\Git\usr\bin\mintty.exe' -and $l.Args -eq '-h never -t LD-N2 -e /usr/bin/bash --login -i' -and $l.Msystem -eq 'UCRT64')

# ---- flags ------------------------------------------------------------------------------------
$rec = New-Rec; [void]$rec.Flags.Add('dialog')
Ok 'If: a set flag runs, a negated one does not' ((Test-ActionIf $rec @('dialog')) -and -not (Test-ActionIf $rec @('!dialog')) -and (Test-ActionIf $rec @('!hung')) -and -not (Test-ActionIf $rec @('dialog', 'hung')))

# ---- judging from evidence files --------------------------------------------------------------
$rd = Join-Path $scratch 'judge'
New-Item -ItemType Directory -Force -Path $rd | Out-Null
$script:RunDir = $rd
$ctx = New-LdContext $false $rd 5
$r = New-Rec; foreach ($f in 'dialog', 'probe') { [void]$r.Flags.Add($f) }
$r.Shots['step02_dialog'] = @{ File = 'step02_dialog.png'; Ink = 0.9; Sat = 0.5 }
$r.Shots['step02_typed'] = @{ File = 'step02_typed.png'; Ink = 0.9; Sat = 0.5 }
$r.Shots['step02_after'] = @{ File = 'step02_after.png'; Ink = 0.04; Sat = 0.01 }
$r.Notes.Add('click l1.ok cell 45,17 of 120x30 -> pixel 518,463')
$ctx.Rec['02'] = $r
$good = "hello`tfvserve`t1`t120`t30`nchanged`td`ti`th`nchanged`td`ti`thello`ncommand`td`tcmOK`tok`nvalues`td`ti`thello`nsync`tend`nbye`tquit`n"
Write-LfFile (Join-Path $rd 'l1_02.out') "fvserve exit: 0 - events in X`n"
Write-LfFile (Join-Path $rd 'step02_events.log') $good
$res = Get-StepResults $ctx (ConvertFrom-StepSpec '1-6') ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: a clean L1 run gives OK for steps 1-6' (@(1..6 | Where-Object { $res[$_].Status -ne 'OK' }).Count -eq 0) ((1..6 | ForEach-Object { "$_ $($res[$_].Status) $($res[$_].Seen)" }) -join ' || ')
Write-LfFile (Join-Path $rd 'step02_events.log') ($good -replace "values`td`ti`thello`n", '')
$res = Get-StepResults $ctx @(6) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: a missing values line fails step 6 and names it' ($res[6].Status -eq 'FAIL' -and $res[6].Seen -match 'values d i hello') $res[6].Seen
$r.Shots['step02_after'].Ink = 0.7
$res = Get-StepResults $ctx @(5) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: a screen full of ink after the exit fails step 5 (the dialog left)' ($res[5].Status -eq 'FAIL')
[void]$r.Flags.Add('clickmissed')
$res = Get-StepResults $ctx @(4) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: a click that did not end the dialog fails step 4' ($res[4].Status -eq 'FAIL' -and $res[4].Seen -match 'did not end')
$ctx.Rec['12'] = New-Rec; [void]$ctx.Rec['12'].Flags.Add('probe')
Write-LfFile (Join-Path $rd 'l1_12.out') "fvserve exit: 255 - events in X`n"
Write-LfFile (Join-Path $rd 'l1_12.err') "fvserve: no terminal (/dev/tty)`n"
$res = Get-StepResults $ctx @(12) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: step 12 "no terminal" + 255 is OK as designed' ($res[12].Status -eq 'OK' -and $res[12].Seen -match 'as designed' -and $res[12].Seen -match 'no terminal') $res[12].Seen
Ok 'L1 row: "no terminal" with the stderr line' ((Get-L1Row $ctx '12') -match '^"no terminal" \(fvserve exit 255: fvserve: no terminal')
Ok 'L1 row: works' ((Get-L1Row $ctx '02') -match '^works')
$ctx.Rec['17a'] = New-Rec; [void]$ctx.Rec['17a'].Flags.Add('probe'); $ctx.Rec['17a'].Shots['step17a_after'] = @{ File = 'x.png'; Ink = 0.05; Sat = 0 }
$ctx.Rec['17b'] = New-Rec; [void]$ctx.Rec['17b'].Flags.Add('probe')
$ctx.Rec['17c'] = New-Rec; [void]$ctx.Rec['17c'].Flags.Add('probe')
Write-LfFile (Join-Path $rd 'rc_17a.txt') "rc=255`n"; Write-LfFile (Join-Path $rd 'rc_17b.txt') "rc=1`n"; Write-LfFile (Join-Path $rd 'rc_17c.txt') "rc=1`n"
$res = Get-StepResults $ctx @(17) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: 17 fails when Enter (Yes) gives rc=1, and says which' ($res[17].Status -eq 'FAIL' -and $res[17].Seen -match 'Enter: FAIL \(rc=1 \(want 0\)') $res[17].Seen
Write-LfFile (Join-Path $rd 'rc_17c.txt') "rc=0`n"
$res = Get-StepResults $ctx @(17) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: 17 with all three answers right is OK' ($res[17].Status -eq 'OK') $res[17].Seen
$ctx.Rec['21'] = New-Rec; $ctx.Rec['21'].Flags = $null
$res = Get-StepResults $ctx @(21, 17) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: a judge error fails its step only, named as a driver error' ($res[21].Status -eq 'FAIL' -and $res[21].Seen -match '^driver: judge error' -and $res[17].Status -eq 'OK') $res[21].Seen
$ctx.Rec['19'] = New-Rec; [void]$ctx.Rec['19'].Flags.Add('probe')
Write-LfFile (Join-Path $rd 'rc_19.txt') "rc=0`n"; [System.IO.File]::WriteAllText((Join-Path $rd 'dlg_19.err'), '"a" "b"')
$res = Get-StepResults $ctx @(19) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: 19 compares the chosen tags on stderr' ($res[19].Status -eq 'OK') $res[19].Seen
$ctx.Rec['23'] = New-Rec; [void]$ctx.Rec['23'].Flags.Add('probe')
Write-LfFile (Join-Path $rd 'loop_23.txt') ((1..5 | ForEach-Object { "s $_ $(100 + $_).000000`ne $_ 0 $(100 + $_).500000" }) -join "`n")
$res = Get-StepResults $ctx @(23) ([System.Collections.Generic.SortedDictionary[int, object]]::new())
Ok 'judge: 23 with five clean calls needs a look, with the call and gap times' ($res[23].Status -eq 'LOOK' -and $res[23].Seen -match 'calls ended: 5/5' -and $res[23].Seen -match 'ms: 500 500 500 500 500' -and $res[23].Seen -match 'between calls ms: 500 500 500 500') $res[23].Seen
$skip = [System.Collections.Generic.SortedDictionary[int, object]]::new(); $skip[28] = 'optional'
$res = Get-StepResults $ctx @(19, 28) $skip
Write-LdResults $ctx $res (Join-Path $rd 'results.md') @('# test')
$txt = Get-Content -Raw (Join-Path $rd 'results.md')
Ok 'results.md: a table row per step, the SKIP reason, the L1 rows' ($txt -match '(?m)^\| 19 \| OK \|' -and $txt -match '(?m)^\| 28 \| SKIP \| optional \|' -and $txt -match 'native Windows python 3.13 -> Git-bash \| mintty')

# ---- the dry run of the script itself ---------------------------------------------------------
$out = & pwsh -NoProfile -File $driver 2>&1
$txt = $out -join "`n"
Ok 'dry run: rc 0' ($LASTEXITCODE -eq 0) ($txt.Substring(0, [math]::Min(600, $txt.Length)))
Ok 'dry run: says no window and no input' ($txt -match 'DRY RUN: no window is opened and no input is sent')
Ok 'dry run: every batch passed the wrapper' ($txt -match 'dry run done: \d+ units, \d+ SendInput batches, all passed')
Ok 'dry run: the launch commands are printed (wt, conhost, mintty)' ($txt -match 'wt\.exe -w new new-tab -p "\{0caa0dad-35be-5f56-a8ff-afceeeaa6101\}" --title LD-NONCE' -and $txt -match 'conhost\.exe cmd\.exe /k title LD-NONCE' -and $txt -match 'mintty\.exe -h never -t LD-NONCE')
Ok 'dry run: no Alt, no Win key in the plan' ($txt -notmatch 'LAlt|LWin|RWin')
Ok 'dry run: step 28 skipped' ($txt -match 'step 28: SKIP')
$out = & pwsh -NoProfile -File $driver -Steps 16-20 -Terminals wt 2>&1
$txt = $out -join "`n"
Ok 'dry run -Steps 16-20 -Terminals wt: only units 16-20, one Git Bash tab' ($LASTEXITCODE -eq 0 -and $txt -match '=== unit 16 ' -and $txt -match '=== unit 20 ' -and $txt -notmatch '=== unit 02 ' -and $txt -notmatch '=== unit 21 ' -and ([regex]::Matches($txt, '== open ')).Count -eq 1)
$out = & pwsh -NoProfile -File $driver -Steps 16 -Term 'x;rm' 2>&1
Ok 'a -Term that is not a terminal name is refused' ($LASTEXITCODE -ne 0 -and ($out -join ' ') -match 'not a terminal name')
$out = & pwsh -NoProfile -File $driver -Steps 30 2>&1
Ok 'a bad -Steps fails before anything runs' ($LASTEXITCODE -ne 0 -and ($out -join ' ') -match 'outside 1-28')

Remove-Item -Recurse -Force $scratch
Write-Output "== $script:pass PASS, $script:fail FAIL =="
exit ([int]($script:fail -gt 0))
