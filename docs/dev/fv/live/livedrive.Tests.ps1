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
Ok 'the driver keeps its own parameters apart from autodrive''s' ($script:LD.Steps -eq '1-48' -and $script:LD.MaxMinutes -eq 20 -and -not $script:LD.Live)

# ---- step selection ---------------------------------------------------------------------------
$s = ConvertFrom-StepSpec '1-8,16-20'
Ok "steps '1-8,16-20' -> 13 steps in order ($($s -join ','))" (($s -join ',') -eq '1,2,3,4,5,6,7,8,16,17,18,19,20')
Ok "steps '20, 3,3 ,1-2' -> sorted, unique" (((ConvertFrom-StepSpec '20, 3,3 ,1-2') -join ',') -eq '1,2,3,20')
Ok 'steps: a backwards range is refused' (Throws { ConvertFrom-StepSpec '5-3' })
Ok 'steps: 0 and 49 are refused, 48 is the last' ((Throws { ConvertFrom-StepSpec '0' }) -and (Throws { ConvertFrom-StepSpec '47-49' }) -and ((ConvertFrom-StepSpec '46-48') -join ',') -eq '46,47,48')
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
Ok 'F10 and Alt+H are refused outside the client units (base allow-list)' ((Throws { Send-LdBatch (Get-NamedKeyBatch 'F10') }) -and (Throws { Send-LdBatch (Get-NamedKeyBatch 'Alt+H') }))
$l5 = Get-LdAllowedVks -L5
$extra = @($l5 | Where-Object { $vks -notcontains $_ } | Sort-Object)
Ok "the client units' allow-list adds exactly Left Alt, F2, F10 ($(($extra | ForEach-Object { '0x{0:X2}' -f $_ }) -join ' '))" (($extra -join ',') -eq (@(0x71, 0x79, 0xA4) -join ','))
Use-LdAllowList 'l5'
[TcAuto.Inj]::Plan.Clear()
Ok 'client units: F10, F2, Alt+H, Alt+X pass (dry)' (-not (Throws { foreach ($k in 'F10', 'F2', 'Alt+H', 'Alt+X') { Send-LdBatch (Get-NamedKeyBatch $k) } }) -and [TcAuto.Inj]::Plan.Count -eq 4)
Ok 'client units: Alt with another letter is refused by the driver' (Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'L_A') })
Ok 'client units: Alt+Tab, Alt+Esc, Alt+Space are refused by the wrapper' ((Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'Tab') }) -and (Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'Esc') }) -and (Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'Space') }))
Ok 'client units: F4 (so Alt+F4) and F1 stay refused' ((Throws { Send-LdBatch (New-KeyBatch @() 'F4') }) -and (Throws { Send-LdBatch (New-KeyBatch @('LAlt') 'F4') }) -and (Throws { Send-LdBatch (New-KeyBatch @() 'F1') }))
Use-LdAllowList 'base'
Ok 'back to the base allow-list: F10 refused again' (Throws { Send-LdBatch (Get-NamedKeyBatch 'F10') })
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

# Part 3: the form's and the client's cells
$g = Get-FormCells 120 30
Ok 'form cells on 120x30: Admin 52,14, the check box 52,17, OK 55,19' (($g.Admin -join ',') -eq '52,14' -and ($g.Check -join ',') -eq '52,17' -and ($g.Ok -join ',') -eq '55,19')
$g = Get-FormCells 123 32
Ok 'form cells on 123x32 (after the resize step; odd sizes round down): Admin 53,15, OK 56,20' (($g.Admin -join ',') -eq '53,15' -and ($g.Ok -join ',') -eq '56,20')
$g = Get-L5Cells 120 30
Ok 'client cells: File 2,0, New 4,2, F5 Mark 13 on the last row, the title 26,4 -> 38,8, in2 at its new place 32,13' (($g.File -join ',') -eq '2,0' -and ($g.New -join ',') -eq '4,2' -and ($g.Mark -join ',') -eq '13,29' -and ($g.Title -join ',') -eq '26,4' -and ($g.DragTo -join ',') -eq '38,8' -and ($g.In2Moved -join ',') -eq '32,13' -and ($g.WinMoved -join ',') -eq '18,8')
Ok 'client cells: the status row follows the height (80x24: row 23)' (((Get-L5Cells 80 24).Mark -join ',') -eq '13,23')
$p = Get-DragPath @(26, 4) @(38, 8) 3
Ok "drag path 26,4 -> 38,8 in 3 moves: $(($p | ForEach-Object { $_ -join ',' }) -join ' ')" ((($p | ForEach-Object { $_ -join ',' }) -join ' ') -eq '26,4 30,5 34,7 38,8')

# the form's cells against form.sh, headless (its test hook): a click on Admin and on OK
$fc = Get-FormCells 97 29
$fs = Join-Path $scratch 'form.script'
Write-LfFile $fs "press`tkbEnter`n`npress`tkbEnter`n`ntype`tbob`npress`tkbTab`ntype`ts3cret`nclick`t$($fc.Admin[0])`t$($fc.Admin[1])`npress`tkbTab`ntype`t `nclick`t$($fc.Ok[0])`t$($fc.Ok[1])`n"
$probe = Join-Path $scratch 'form.sh'
Write-LfFile $probe @"
#!/bin/bash
cd '$repoPosix' || exit 1
FVFORM_SCRIPT="`$1" timeout 120 bash kcl/fv.serve/examples/form.sh --fv-headless --fv-size 97x29
echo "form rc=`$?"
"@
$out = & $script:GitBash $probe $fs 2>&1
Ok 'headless form.sh 97x29: the clicks on the computed Admin and OK cells give the main path''s line' (($out -join '|') -eq "$($script:FormLine.main)|form rc=0") ($out -join '|')

# the client's cells against l5_client.sh, headless: its keys and mouse through the real decoder
# (an SGR report per click, a press / motion / release drag), delayed so the bar and the line exist
$c5 = Get-L5Cells 100 30
$sgr = { param($b, $cell, $end) "`$E[<$b;$($cell[0] + 1);$($cell[1] + 1)$end" }
$dp = Get-DragPath $c5.Title $c5.DragTo 3
$drag = (@((& $sgr 0 $dp[0] 'M')) + @(1..3 | ForEach-Object { & $sgr 32 $dp[$_] 'M' }) + @((& $sgr 0 $dp[3] 'm')) | ForEach-Object { "printf '%s' `"$_`"; sleep 0.2" }) -join '; '
$l5log = Join-Path $scratch 'l5.log'
$probe = Join-Path $scratch 'l5.sh'
Write-LfFile $probe @"
#!/bin/bash
cd '$repoPosix/kcl/docs/dev/fv/live' || exit 1
E=`$'\e'
keys() {
    sleep 3
    printf '%s' "`${E}[21~"; sleep 0.3; printf '%s' "`${E}[C"; sleep 0.3; printf '%s' "`${E}[D"; sleep 0.3
    printf '%s' "`${E}[B"; sleep 0.3; printf '%s' "`${E}[B"; sleep 0.3; printf '\r'; sleep 0.8
    printf '%s' "`${E}h"; sleep 0.3; printf '\r'; sleep 0.8
    printf '%s' "$(& $sgr 0 $c5.File 'M')$(& $sgr 0 $c5.File 'm')"; sleep 0.5; printf '%s' "$(& $sgr 0 $c5.New 'M')$(& $sgr 0 $c5.New 'm')"; sleep 0.8
    printf '%s' "`${E}OQ"; sleep 0.8
    printf '%s' "$(& $sgr 0 $c5.Mark 'M')$(& $sgr 0 $c5.Mark 'm')"; sleep 0.8
    $drag; sleep 0.8
    printf '%s' "$(& $sgr 0 $c5.In2Moved 'M')$(& $sgr 0 $c5.In2Moved 'm')"; sleep 0.5; printf moved; sleep 1.5
    printf '%s' "`${E}x"; sleep 3
}
L5_LOG="`$1" timeout 90 bash l5_client.sh --fv-headless --fv-size 100x30 --fv-keys <(keys)
echo "client rc=`$?"
"@
$out = & $script:GitBash $probe (ConvertTo-PosixPath $l5log '/') 2>&1
$ll = Get-L5Lines (Get-Content -Raw $l5log -ErrorAction SilentlyContinue)
$cmds = @($ll | Where-Object { $_ -like "command`t*" } | ForEach-Object { ($_ -split "`t")[2] }) -join ','
Ok "headless l5_client 100x30: F10 / Alt+H / the clicks / F2 / F5 Mark / Alt+X give their commands in order ($cmds)" ($cmds -eq 'cmOpen,cmAbout,cmNew,cmSave,cmMark,cmQuit' -and ($out -join ' ') -match 'client rc=0' -and $ll[-1] -eq "bye`tquit") ($out -join ' ')
$before = Get-L5WindowPos (Get-L5DumpAfter $ll "^hello`t")
$after = Get-L5WindowPos (Get-L5DumpAfter $ll "^changed`tw1`t")
Ok "headless l5_client: the drag moved w1 from $($before -join ',') to $($after -join ','), the click on in2 there took the typing" (($before -join ',') -eq ($c5.Win -join ',') -and ($after -join ',') -eq ($c5.WinMoved -join ',') -and @($ll | Where-Object { $_ -eq "changed`tw1`tin2`tmoved" }).Count -eq 1)

# the log parsing on a made-up log
$fake = @("hello`tfvserve`t1`t80`t24", "row`t0`t File", "row`t4`t      $([char]0x2554)$([char]0x2550)[x] Drag me", "dump`tend", "changed`tw1`tin2`tm", "row`t0`t File", "dump`tend", "changed`tw1`tin2`tmoved", "row`t8`t                  $([char]0x2554)== Drag me ==", "row`t9`t x", "dump`tend")
Ok 'log parsing: the window before (6,4) and after the last changed (18,8)' (((Get-L5WindowPos (Get-L5DumpAfter $fake "^hello`t")) -join ',') -eq '6,4' -and ((Get-L5WindowPos (Get-L5DumpAfter $fake "^changed`tw1`t")) -join ',') -eq '18,8')
Ok 'log parsing: no window in a dump without its title -> none; no matching line -> no dump' ($null -eq (Get-L5WindowPos (Get-L5DumpAfter $fake "^changed`tw1`tin2`tm$")) -and $null -eq (Get-L5DumpAfter $fake '^nothing'))
Ok 'log parsing: CR and empty lines are dropped' ((Get-L5Lines "a`r`n`nb`n").Count -eq 2)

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

$sel = Select-Units $units (ConvertFrom-StepSpec '29-48') @('wt', 'conhost', 'mintty', 'msys2')
$want = @('F29w', 'C41w', 'P34w', 'F29c', 'C41c', 'P34c', 'F29m', 'P39m', 'C41m', 'P40s') | Where-Object { -not (Get-UnitPrecheck $_) }
Ok "steps 29-48: the Part 3 units, grouped by window ($($sel.Run -join ',')); 48 skipped" (($sel.Run -join ',') -eq ($want -join ',') -and $sel.Skip[48] -match 'optional')
$sel = Select-Units $units (ConvertFrom-StepSpec '40') @('wt', 'conhost', 'mintty')
Ok 'step 40 needs the msys2 terminal (MSYS2''s own mintty)' ($sel.Run.Count -eq 0 -and $sel.Skip[40] -match 'not in -Terminals')
Ok 'the client units run with the l5 allow-list, the others with the base one' ($units['C41w'].Keys -eq 'l5' -and $units['C41m'].Keys -eq 'l5' -and $units['F29w'].Keys -eq 'base' -and $units['16'].Keys -eq 'base')
$sshOk = -not (Get-UnitPrecheck 'F29s')
$sel = Select-Units $units (ConvertFrom-StepSpec '29-33,41-47') @('ssh')
Ok "-Terminals ssh, steps 29-33,41-47: the units F29s and C41s in the ssh tab ($($sel.Run -join ','))" ((-not $sshOk) -or (($sel.Run -join ',') -eq 'F29s,C41s' -and $sel.Skip.Count -eq 0 -and $units['F29s'].Session -eq 'wt-ssh' -and $units['C41s'].Keys -eq 'l5' -and $units['F29s'].Keys -eq 'base'))
$sel = Select-Units $units (ConvertFrom-StepSpec '48') @('ssh')
Ok '-Steps 48 -Terminals ssh: both ssh units, 48 not skipped' ((-not $sshOk) -or (($sel.Run -join ',') -eq 'F29s,C41s' -and -not $sel.Skip.ContainsKey(48)))
$sel = Select-Units $units (ConvertFrom-StepSpec '29,48') @('wt')
Ok 'without -Terminals ssh: 48 skipped (optional, says how to run it), 29 runs in WT only' (($sel.Run -join ',') -eq 'F29w' -and $sel.Skip[48] -match 'optional' -and $sel.Skip[48] -match '-Terminals ssh')
$sel = Select-Units $units (ConvertFrom-StepSpec '29-48') @('wt', 'conhost', 'mintty', 'msys2', 'ssh')
Ok 'all terminals, steps 29-48: the ssh units last' ((-not $sshOk) -or ($sel.Run -join ',') -match ',P40s,F29s,C41s$') ($sel.Run -join ',')
Ok 'the default -Terminals leave ssh out (it needs the VM)' ($script:LD.Terminals -notcontains 'ssh' -and $script:AllLdTerminals -contains 'ssh')
$script:SelSteps = @(48)
Ok '-Steps 48: the ssh units build all their parts, the local ones none' ((Test-LdStep 31 'F29s') -and (Test-LdStep 44 'C41s') -and -not (Test-LdStep 31 'F29w'))
$script:SelSteps = @(1..48)

$script:RunDir = Join-Path $scratch 'run'
$knownOps = @('reset', 'type', 'keys', 'sleep', 'rm', 'baseline', 'wait-file', 'wait-l1', 'wait-up', 'size', 'shot', 'click', 'resize', 'wait-log', 'l1-snap', 'kill-l1', 'wait-gone', 'layout', 'copy', 'probe',
    'mark', 'drag', 'diff', 'snap', 'kill-client', 'wait-end')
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
        if ($a.Op -eq 'keys') {
            foreach ($k in $a.Press) {
                if ($script:L5Keys.ContainsKey($k)) { if ($units[$id].Keys -ne 'l5') { $problems += "${id}: the client key $k outside a client unit" } }
                elseif (-not $script:NamedKeys.ContainsKey($k)) { $problems += "${id}: unknown key $k" }
            }
        }
        if ($a.Op -eq 'kill-client' -and -not $a.Pattern) { $problems += "${id}: kill-client without a pattern" }
        if ($a.Op -in 'rm', 'copy' -and $a.Path -and -not ($a.Path.StartsWith($script:RunDir) -or $a.Path -eq $script:L1Log)) { $problems += "${id}: rm outside the run folder: $($a.Path)" }
    }
}
Ok 'every unit: starts with reset, known ops and keys (client keys only in client units), typeable text, Unicode only in 24, no taskkill, rm only in the run folder' ($problems.Count -eq 0) ($problems -join '; ')
$t = ((Get-UnitActions 'F29w') | Where-Object { $_.Op -eq 'type' -and $_.Text -like '*form.sh*' } | Select-Object -First 1).Text
Ok 'unit F29w types form.sh with size, stdout, stderr and rc into the run folder' ($t -eq "stty size > `$R/size_F29w-main.txt; bash kcl/fv.serve/examples/form.sh > `$R/form_F29w-main.out 2> `$R/form_F29w-main.err; echo `"rc=`$?`" > `$R/rc_F29w-main.txt") $t
$t = @((Get-UnitActions 'P34w') | Where-Object { $_.Op -eq 'type' -and $_.Text -like '*form.py*' })
Ok 'unit P34w: five runs of native python form.py from the live folder (cmd), stderr left on the console (finding C)' ($t.Count -eq 5 -and $t[0].Text -eq 'python -I ..\..\..\..\fv.serve\examples\form.py > %R%\form_P34w-main.out') $t[0].Text
$script:SelSteps = @(31)
$a = Get-UnitActions 'F29w'
Ok '-Steps 31: unit F29w builds only its resize run' (@($a | Where-Object { $_.Op -eq 'reset' }).Count -eq 1 -and $a[0].Tag -eq 'F29w-resize')
$a = Get-UnitActions 'C41w'
Ok '-Steps 31 still gives a client unit its start and Alt+X (no other part)' (@($a | Where-Object { $_.Op -eq 'keys' -and ($_.Press -join '') -eq 'Alt+X' }).Count -eq 1 -and @($a | Where-Object { $_.Op -eq 'mark' }).Count -eq 1)
$script:SelSteps = @(1..48)
$a = Get-UnitActions 'C41w'
Ok 'unit C41w: F10, Alt+H, clicks on File / New / F5 Mark, F2, a drag, a click on in2 at its new place, Alt+X' ((@($a | Where-Object { $_.Op -in 'keys', 'click', 'drag' } | ForEach-Object { $_.Op -eq 'keys' ? ($_.Press -join '+') : ($_.Op -eq 'drag' ? "drag:$($_.From)" : $_.Target) } | Where-Object { $_ -notin 'Enter', 'Esc+Esc', 'Ctrl+C' }) -join ' ') -eq 'F10 Right+Left+Down Down+Enter Alt+H l5.file l5.new F2 l5.mark drag:l5.title l5.in2moved Alt+X') (@($a | Where-Object { $_.Op -in 'keys', 'click', 'drag' } | ForEach-Object { $_.Op -eq 'keys' ? ($_.Press -join '+') : $_.Target }) -join ' ')
$script:RunDir = Join-Path $scratch 'run'
$script:SelSteps = @(48)
$a = Get-UnitActions 'F29s'
Ok '-Steps 48: unit F29s builds the five form runs with $R paths (the remote folder), the kill by kill-client (form.sh)' ((@($a | Where-Object { $_.Op -eq 'reset' } | ForEach-Object Tag) -join ',') -eq 'F29s-main,F29s-esc,F29s-resize,F29s-ctrlc,F29s-kill' -and @($a | Where-Object { $_.Op -eq 'type' -and $_.Text -eq "stty size > `$R/size_F29s-main.txt; bash kcl/fv.serve/examples/form.sh > `$R/form_F29s-main.out 2> `$R/form_F29s-main.err; echo `"rc=`$?`" > `$R/rc_F29s-main.txt" }).Count -eq 1 -and @($a | Where-Object { $_.Op -eq 'kill-client' -and $_.Tag -eq 'F29s-kill' -and $_.Pattern -eq 'form\.sh' }).Count -eq 1)
$a = Get-UnitActions 'C41s'
Ok '-Steps 48: unit C41s has all seven parts and the client line' (@($a | Where-Object { $_.Op -eq 'mark' }).Count -eq 7 -and @($a | Where-Object { $_.Op -eq 'type' -and $_.Text -like 'L5_LOG=$R/l5_C41s.log bash kcl/docs/dev/fv/live/l5_client.sh *' }).Count -eq 1)
$script:SelSteps = @(1..48)
$a = Get-UnitActions 'P34c'
Ok 'unit P34c: the kill run stops the client by kill-client (pattern form.py), never by image name' (@($a | Where-Object { $_.Op -eq 'kill-client' -and $_.Tag -eq 'P34c-kill' -and $_.Pattern -eq 'form\.py' }).Count -ge 1)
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

# ---- step 48: the ssh tab (the lab VM), its units, the remote run folder ----------------------
$c = $script:LdSshCfg
Ok "the ssh of vmlab.sh: Windows' OpenSSH, kb-ubuntu's port and user from vms.conf ($($c.Port), $($c.User)), the lab key and known hosts" ($c.Exe -like '*\System32\OpenSSH\ssh.exe' -and $c.Port -eq '2221' -and $c.User -eq 'kb' -and $c.Key -like '*\.ssh\kbool_vmlab' -and $c.Known -like '*\.ssh\kbool_vmlab_known_hosts')
$sa = Get-LdSshArgs -Tty
$wantOpts = "-i $($c.Key) -p 2221 -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$($c.Known) kb@127.0.0.1"
Ok 'ssh arguments: vmlab''s options (BatchMode: no password prompt; accept-new as vmlab), -t for the tab' (($sa -join ' ') -eq "-t $wantOpts") ($sa -join ' ')
$sa = Get-LdSshArgs -remoteCmd 'echo x'
Ok 'ssh arguments for a command: -n, the command last as one argument' ($sa[0] -eq '-n' -and $sa[-1] -eq 'echo x' -and (($sa[1..($sa.Count - 2)]) -join ' ') -eq $wantOpts)
$l = Get-SessionLaunch 'wt-ssh' 'N3'
Ok 'ssh launch: a new WT window, the Git Bash profile''s look, the nonce title, ssh -t to kb@127.0.0.1 as the command line, no ; in the arguments' ($l.Exe -eq 'wt.exe' -and $l.Args -match '^-w new new-tab -p "\{2ece5bfe-50ed-5f3a-ab87-5cd4baafed2b\}" --title LD-N3 --suppressApplicationTitle -d "[^"]+" \S+\\OpenSSH\\ssh\.exe -t -i ' -and $l.Args.EndsWith(' kb@127.0.0.1') -and $l.Args -notmatch ';' -and $l.Msystem -eq $null) $l.Args
Ok 'the ssh session: terminal ssh (WT''s grid), bash, remote; the local ones are not remote' ($script:SessionSpecs['wt-ssh'].Remote -and $script:SessionSpecs['wt-ssh'].Terminal -eq 'ssh' -and $script:GridTerm['ssh'] -eq 'wt' -and -not $script:SessionSpecs['wt-bash'].Remote -and -not $script:SessionSpecs['conhost-cmd'].Remote)
Ok 'the remote run folder: ~/ldrun/STAMP; a run folder name that is not a plain word is refused' ((Get-RemoteRunDir 'C:\x\runs\20261210-120000') -eq '~/ldrun/20261210-120000' -and (Throws { Get-RemoteRunDir 'C:\x\my run' }))
$bl = (Get-SetupLines 'wt-ssh' 'C:\x\runs\20261210-120000')
Ok 'setup line of the ssh tab: a plain prompt, cd ~/kbool, R = the remote folder (made), the shell''s pid, TERM / bash / locale recorded, ready' ($bl.Count -eq 1 -and $bl[0] -eq "PS1='`$ '; unset PROMPT_COMMAND; cd ~/kbool; R=~/ldrun/20261210-120000; mkdir -p `$R; echo `$`$ > `$R/shell.pid; echo `"TERM=[`$TERM] BASH=[`$BASH_VERSION] LANG=[`$LANG] LC_ALL=[`${LC_ALL-}]`" > `$R/env_wt-ssh.txt; echo READY > `$R/ready_wt-ssh.txt") $bl[0]
Ok 'setup line of the ssh tab with -Term: export TERM before the record' ((Get-SetupLines 'wt-ssh' 'C:\x\r1' 'xterm-256color')[0] -match '; export TERM=xterm-256color; echo "TERM=')
Ok 'the dump command: ld_remote.sh from the synced tree, the remote folder, the names to remove first' ((Get-RemoteDumpCmd '~/ldrun/S1') -eq 'bash ~/kbool/kcl/docs/dev/fv/live/ld_remote.sh dump ~/ldrun/S1' -and (Get-RemoteDumpCmd '~/ldrun/S1' @('rc_a.txt', 'size_a.txt')) -eq 'bash ~/kbool/kcl/docs/dev/fv/live/ld_remote.sh dump ~/ldrun/S1 rc_a.txt size_a.txt')
Ok 'the kill command: ld_remote.sh kill, the folder, the tag, the pattern quoted for the remote shell' ((Get-RemoteKillCmd '~/ldrun/S1' 'F29s-kill' 'form\.sh') -eq "bash ~/kbool/kcl/docs/dev/fv/live/ld_remote.sh kill ~/ldrun/S1 F29s-kill 'form\.sh'")
$d = ConvertFrom-RemoteDump "F a.txt`nYWJj`nF b.log`n`nEND`n"
Ok 'dump parsing: name -> bytes (an empty file too); END required; NODIR = no files' ($d.Count -eq 2 -and [System.Text.Encoding]::ASCII.GetString($d['a.txt']) -eq 'abc' -and $d['b.log'].Length -eq 0 -and $null -eq (ConvertFrom-RemoteDump "F a.txt`nYWJj`n") -and (ConvertFrom-RemoteDump "NODIR`n").Count -eq 0)
Ok 'dump parsing: a name with a path or odd characters is ignored' ((ConvertFrom-RemoteDump "F ../x`nYWJj`nF a b`nYWJj`nEND").Count -eq 0)
# ld_remote.sh dump against a real folder (Git-bash: the same bash / base64 code the VM runs)
$rdir = Join-Path $scratch 'remote'
New-Item -ItemType Directory -Force -Path $rdir | Out-Null
Write-LfFile (Join-Path $rdir 'rc_x.txt') "rc=0`n"; Write-LfFile (Join-Path $rdir 'old.txt') "gone`n"
[System.IO.File]::WriteAllBytes((Join-Path $rdir 'l5_x.log'), [System.Text.Encoding]::UTF8.GetBytes("row`t4`t$([char]0x2554) Drag me`n"))
$helper = Join-Path $here 'ld_remote.sh'
$dumpOut = (& $script:GitBash $helper dump (ConvertTo-PosixPath $rdir '/') old.txt '../escape' 2>&1) -join "`n"
$d = ConvertFrom-RemoteDump $dumpOut
Ok "ld_remote.sh dump: every file byte for byte (UTF-8 kept), the named old file removed first ($(@($d.Keys) -join ','))" ($d.Count -eq 2 -and [System.Text.Encoding]::UTF8.GetString($d['l5_x.log']) -eq "row`t4`t$([char]0x2554) Drag me`n" -and [System.Text.Encoding]::ASCII.GetString($d['rc_x.txt']) -eq "rc=0`n" -and -not (Test-Path (Join-Path $rdir 'old.txt'))) $dumpOut
Ok 'ld_remote.sh dump of a missing folder: NODIR, rc 0' (((& $script:GitBash $helper dump (ConvertTo-PosixPath (Join-Path $scratch 'nothere') '/') 2>&1) -join '') -eq 'NODIR' -and $LASTEXITCODE -eq 0)
$o = & $script:GitBash $helper kill (ConvertTo-PosixPath $rdir '/') '../x' 'p' 2>&1
Ok 'ld_remote.sh kill refuses a tag with a path (rc 2)' ($LASTEXITCODE -eq 2) ($o -join ' ')
# a step's rm while an ssh tab is open: queued for the remote folder; the mirror stays off without one
$script:RunDir = Join-Path $scratch 'run'
$script:LdRemote = New-LdRemote '~/ldrun/T'
$script:LdRemote.Have['rc_a.txt'] = 'x'
Remove-RunFile (Join-Path $script:RunDir 'rc_a.txt'); Remove-RunFile (Join-Path $scratch 'elsewhere.txt')
Ok 'rm with an ssh tab open: the run-folder name queued for the remote side (forgotten here), others not' ((@($script:LdRemote.Rm) -join ',') -eq 'rc_a.txt' -and -not $script:LdRemote.Have.ContainsKey('rc_a.txt'))
$script:LdRemote.Active = $false
Ok 'no remote dump while no ssh tab is open (Read-Shared / Test-RunFile stay local)' ($null -eq (Read-Shared (Join-Path $script:RunDir 'none.txt')) -and -not (Test-RunFile (Join-Path $script:RunDir 'none.txt')) -and $script:LdRemote.Calls -eq 0)
$script:LdRemote = $null
Ok 'Test-InRunDir: inside the run folder only (not a sibling with the same prefix)' ((Test-InRunDir (Join-Path $script:RunDir 'a.txt')) -and -not (Test-InRunDir ($script:RunDir + 'x\a.txt')) -and -not (Test-InRunDir 'C:\a.txt'))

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
# Part 3's judges
$none = [System.Collections.Generic.SortedDictionary[int, object]]::new()
$r = New-Rec; [void]$r.Flags.Add('probe'); $r.Shots['stepF29w-main_after'] = @{ File = 'a.png'; Ink = 0.03; Sat = 0 }; $r.Data['diff:stepF29w-main_msgbox'] = 0.08
$ctx.Rec['F29w-main'] = $r
Write-LfFile (Join-Path $rd 'form_F29w-main.out') "$($script:FormLine.main)`n"; Write-LfFile (Join-Path $rd 'rc_F29w-main.txt') "rc=0`n"
$r = New-Rec; [void]$r.Flags.Add('probe'); $r.Shots['stepF29c-main_after'] = @{ File = 'a.png'; Ink = 0.03; Sat = 0 }; $r.Data['diff:stepF29c-main_msgbox'] = 0.002
$ctx.Rec['F29c-main'] = $r
Write-LfFile (Join-Path $rd 'form_F29c-main.out') "$($script:FormLine.main)`n"; Write-LfFile (Join-Path $rd 'rc_F29c-main.txt') "rc=0`n"
$res = Get-StepResults $ctx @(29) $none
Ok 'judge 29: WT right needs a look (the masked password), conhost without a message box fails, per terminal' ($res[29].Status -eq 'FAIL' -and $res[29].Seen -match '^WT: LOOK' -and $res[29].Seen -match 'conhost: FAIL \(no message box seen') $res[29].Seen
$ctx.Rec.Remove('F29c-main')
$res = Get-StepResults $ctx @(29) $none
Ok 'judge 29: only the terminals that ran are listed' ($res[29].Status -eq 'LOOK' -and $res[29].Seen -notmatch 'conhost|mintty') $res[29].Seen
$r = New-Rec; [void]$r.Flags.Add('probe'); $ctx.Rec['P34w-ctrlc'] = $r
Write-LfFile (Join-Path $rd 'rc_P34w-ctrlc.txt') "rc=2`n"; Write-LfFile (Join-Path $rd 'form_P34w-ctrlc.err') "form.py: fvserve ended (exit 130)`n"
$res = Get-StepResults $ctx @(37) $none
Ok 'judge 37: Ctrl+C with rc 2 fails, says rc=2 (want 130) and shows stderr' ($res[37].Status -eq 'FAIL' -and $res[37].Seen -match 'rc=2 \(want 130\)' -and $res[37].Seen -match 'exit 130') $res[37].Seen
$r = New-Rec; foreach ($f in 'probe', 'killed') { [void]$r.Flags.Add($f) }; $r.Data.GoneMs = 700; $r.Data.Desc = @(@{ Pid = 1; Name = 'bash' }); $r.Shots['stepF29m-kill_after1s'] = @{ File = 'b.png'; Ink = 0.05; Sat = 0 }
$ctx.Rec['F29m-kill'] = $r; Write-LfFile (Join-Path $rd 'rc_F29m-kill.txt') "rc=1`n"
$res = Get-StepResults $ctx @(33) $none
Ok 'judge 33: a kill with the processes gone and the screen clean after 1 s is OK' ($res[33].Status -eq 'OK' -and $res[33].Seen -match '^mintty: OK' -and $res[33].Seen -match 'within 700 ms') $res[33].Seen
[void]$r.Flags.Add('shellgone')
$res = Get-StepResults $ctx @(33) $none
Ok 'judge 33: the window''s shell ending with the client fails the step' ($res[33].Status -eq 'FAIL' -and $res[33].Seen -match 'shell ended too') $res[33].Seen
[void]$r.Flags.Remove('shellgone')
$ctx.UnitErrors['F29m'] = 'LD-WINDOW-GONE: the terminal window closed'; $ctx.UnitErrTag['F29m'] = 'F29m-ctrlc'
$res = Get-StepResults $ctx @(33) $none
Ok 'judge: a driver error in an earlier run of the unit does not fail a later one''s evidence by itself' ($res[33].Status -eq 'OK') $res[33].Seen
$ctx.UnitErrTag['F29m'] = 'F29m-kill'
$res = Get-StepResults $ctx @(33) $none
Ok 'judge: a driver error in the run itself fails it and is named' ($res[33].Status -eq 'FAIL' -and $res[33].Seen -match 'LD-WINDOW-GONE') $res[33].Seen
$ctx.UnitErrors.Remove('F29m')
$ctx.Rec['C41w'] = New-Rec; [void]$ctx.Rec['C41w'].Flags.Add('probe'); $ctx.Rec['C41w'].Shots['stepC41w_after'] = @{ File = 'c.png'; Ink = 0.02; Sat = 0 }
$ok5 = @("hello`tfvserve`t1`t120`t30", "row`t4`t      $([char]0x2554)= Drag me", 'dump	end', "command`t\-`tcmOpen`t\-", "changed`tw1`tin2`tmoved", "row`t8`t                  $([char]0x2554)= Drag me", 'dump	end', "command`t\-`tcmQuit`t\-", "bye`tquit")
Write-LfFile (Join-Path $rd 'l5_C41w.log') (($ok5 -join "`n") + "`n"); Write-LfFile (Join-Path $rd 'rc_C41w.txt') "rc=0`n"
[void]$ctx.Rec['C41w'].Flags.Add('menumode-42')
$res = Get-StepResults $ctx @(41, 42, 43, 46, 47) $none
Ok 'judge 41-47 from the log: cmOpen OK, 42 failed by the window''s menu mode, 43 without cmNew fails, 46 moved OK, 47 OK' ($res[41].Status -eq 'OK' -and $res[42].Status -eq 'FAIL' -and $res[42].Seen -match 'menu mode' -and $res[43].Status -eq 'FAIL' -and $res[46].Status -eq 'OK' -and $res[47].Status -eq 'OK') (($res.Keys | ForEach-Object { "$_ $($res[$_].Status) $($res[$_].Seen)" }) -join ' || ')
# step 48: the ssh units' evidence (mirrored into the run folder) through the same judges
$r = New-Rec; foreach ($f in 'probe', 'killed') { [void]$r.Flags.Add($f) }; $r.Data.GoneMs = 40; $r.Data.Desc = @(@{ Pid = 7; Name = 'remote' }); $r.Shots['stepF29s-kill_after1s'] = @{ File = 'k.png'; Ink = 0.03; Sat = 0 }
$ctx.Rec['F29s-kill'] = $r; Write-LfFile (Join-Path $rd 'rc_F29s-kill.txt') "rc=143`n"
$ctx.Rec['C41s'] = $ctx.Rec['C41w']; Copy-Item (Join-Path $rd 'l5_C41w.log') (Join-Path $rd 'l5_C41s.log'); Copy-Item (Join-Path $rd 'rc_C41w.txt') (Join-Path $rd 'rc_C41s.txt')
$res = Get-StepResults $ctx @(33, 41, 48) $none
Ok 'judge 33 / 41: the ssh tab is listed as its own terminal' ($res[33].Seen -match 'ssh \(WT, Linux bash\): OK' -and $res[41].Seen -match 'ssh \(WT, Linux bash\): OK') "$($res[33].Seen) || $($res[41].Seen)"
Ok 'judge 48: one part per ssh step that ran (33, 41-47 here), FAIL when one failed (42: menu mode, 43: no cmNew)' ($res[48].Status -eq 'FAIL' -and $res[48].Seen -match '^ssh to kb-ubuntu' -and $res[48].Seen -match '33: OK \(' -and $res[48].Seen -match '42: FAIL' -and $res[48].Seen -notmatch '29: ') $res[48].Seen
$ctx.Rec.Remove('C41s'); $ctx.Rec.Remove('F29s-kill')
$res = Get-StepResults $ctx @(48) $none
Ok 'judge 48: no ssh unit ran -> FAIL not run' ($res[48].Status -eq 'FAIL' -and $res[48].Seen -match '^not run') $res[48].Seen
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
Ok 'dry run: no Win key in the plan; Left Alt only with H or X' ($txt -notmatch 'LWin|RWin' -and @([regex]::Matches($txt, '\+LAlt\(vk=0xA4,sc=0x38\) \+L_(\w)') | Where-Object { $_.Groups[1].Value -notin 'H', 'X' }).Count -eq 0 -and $txt -match '\+LAlt')
Ok 'dry run: steps 28 and 48 skipped' ($txt -match 'step 28: SKIP' -and $txt -match 'step 48: SKIP')
$out = & pwsh -NoProfile -File $driver -Steps 1-40 2>&1
$txt = $out -join "`n"
Ok 'dry run -Steps 1-40: no Alt, no function key in the plan (no client unit)' ($LASTEXITCODE -eq 0 -and $txt -notmatch 'LAlt|\+F\d+\(' -and $txt -match '=== unit P40s ') ($txt.Substring(0, [math]::Min(400, $txt.Length)))
$out = & pwsh -NoProfile -File $driver -Steps 16-20 -Terminals wt 2>&1
$txt = $out -join "`n"
Ok 'dry run -Steps 16-20 -Terminals wt: only units 16-20, one Git Bash tab' ($LASTEXITCODE -eq 0 -and $txt -match '=== unit 16 ' -and $txt -match '=== unit 20 ' -and $txt -notmatch '=== unit 02 ' -and $txt -notmatch '=== unit 21 ' -and ([regex]::Matches($txt, '== open ')).Count -eq 1)
$out = & pwsh -NoProfile -File $driver -Steps 29-33,41-47 -Terminals ssh 2>&1
$txt = $out -join "`n"
Ok 'dry run -Terminals ssh: units F29s and C41s in one ssh tab, the VM check, the dump command, the remote kill, no ssh call made' ((-not $sshOk) -or ($LASTEXITCODE -eq 0 -and $txt -match '=== unit F29s ' -and $txt -match '=== unit C41s ' -and ([regex]::Matches($txt, '== open ')).Count -eq 1 -and $txt -match 'OpenSSH\\ssh\.exe -t -i ' -and $txt -match 'first: ssh kb-ubuntu \(no window\)' -and $txt -match 'ld_remote\.sh dump ~/ldrun/\d{8}-\d{6}' -and $txt -match "ld_remote\.sh kill ~/ldrun/\d{8}-\d{6} F29s-kill 'form\\\.sh'" -and $txt -notmatch '=== unit F29w ')) ($txt.Substring(0, [math]::Min(600, $txt.Length)))
$out = & pwsh -NoProfile -File $driver -Steps 16 -Term 'x;rm' 2>&1
Ok 'a -Term that is not a terminal name is refused' ($LASTEXITCODE -ne 0 -and ($out -join ' ') -match 'not a terminal name')
$out = & pwsh -NoProfile -File $driver -Steps 49 2>&1
Ok 'a bad -Steps fails before anything runs' ($LASTEXITCODE -ne 0 -and ($out -join ' ') -match 'outside 1-48')

Remove-Item -Recurse -Force $scratch
Write-Output "== $script:pass PASS, $script:fail FAIL =="
exit ([int]($script:fail -gt 0))
