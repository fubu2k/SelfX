<#
.SYNOPSIS
    Tests the own actions of a user in the report (Sources\SelfXOwnRuns.ps1): which run files, service log lines and script log lines
    belong to a user, that nothing of a second user or of a background run appears, links, forged names, the limits, the
    privacy filter on the result, and the problem report (fields, Markdown).

.DESCRIPTION
    Works in a temporary folder with invented data (two users, a background check); nothing of the device is read and nothing is
    changed. The junction test needs a normal user on Windows (a junction needs no administrator right).

.NOTES
    Name    : Test-OwnRuns.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): two users in one folder, forged SID in the name, foreign run IDs, junction, Markdown injection
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -cne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXPrivacy.ps1')
. (Join-Path $sources 'SelfXOwnRuns.ps1')

$sidA = 'S-1-5-21-1111111111-2222222222-3333333333-1001'
$sidB = 'S-1-5-21-1111111111-2222222222-3333333333-1002'
$nameA = 'CONTOSO\mmuster'
$nameB = 'CONTOSO\jdoe'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXOwnRuns-' + [guid]::NewGuid().ToString('N'))
$logRoot = Join-Path $temp 'Logs'
$runs = Join-Path $logRoot 'Runs'
$null = New-Item -ItemType Directory -Path $runs -Force
$utf8 = New-Object System.Text.UTF8Encoding($true)

# A run file in the form that SelfXService.cs writes (WriteRunFile).
function New-RunFile {
	param([string]$Id, [string]$ScriptName = 'SelfX_Device_SyncTime.ps1', [string]$Sid, [string]$Result = 'DONE 0', [string[]]$Output = @(), [string]$Stamp = (Get-Date).ToUniversalTime().ToString("yyyyMMdd'T'HHmmss'Z'"), [string]$FileName, [string]$Header = '', [string]$Folder = $runs)
	$text = "SelfX run file (debug mode)`r`nRun ID: $Id`r`nScript: $ScriptName`r`nCaller SID: $Sid`r`nCaller elevated: False`r`nStarted (UTC): 2026-12-03 10:00:00.000`r`nEnded (UTC): 2026-12-03 10:00:05.000`r`nResult: $Result`r`nChecks: -`r`nProcess start: 10 ms`r`nRun time: 5000 ms`r`n$Header" + "Output (out = standard output, err = error output):`r`n"
	foreach ($line in $Output) { $text += "    out| $line`r`n" }
	if (-not $FileName) { $FileName = "$Stamp-$Id-$([IO.Path]::GetFileNameWithoutExtension($ScriptName)).log" }
	$path = Join-Path $Folder $FileName
	[IO.File]::WriteAllText($path, $text, $utf8)
	return $path
}

$idA1 = 'ABCDEFGH'; $idA2 = 'JKMNPQRS'; $idB1 = 'TVWXYZ23'; $idBg = '4567TVWX'; $idForged = '89ABCDEF'

# --- run files: only the content decides ---------------------------------------------------------------------------
$null = New-RunFile -Id $idA1 -Sid $sidA -Result 'DONE 3' -Output @('step one', 'failed for C:\Users\mmuster\x on 10.1.2.3 password=hunter2')
$null = New-RunFile -Id $idA2 -Sid $sidA -Result 'DONE 0' -ScriptName 'SelfX_Device_GpUpdate.ps1' -Stamp '20991231T000000Z'
$null = New-RunFile -Id $idB1 -Sid $sidB -Result 'DONE 1' -Output @('b private output')
$null = New-RunFile -Id $idBg -Sid '-' -Result 'DONE 0' -ScriptName 'HealthStatus.ps1'
# The name carries the SID of user A, the content says user B: the content counts.
$null = New-RunFile -Id $idForged -Sid $sidB -ScriptName 'Forged.ps1' -FileName "20261203T100000Z-$idForged-$sidA.log"
# Output that looks like a header, a line of the output with the SID of A.
$null = New-RunFile -Id 'CDEFGHJK' -Sid $sidB -Output @("Caller SID: $sidA", "Run ID: $idA1")
$unindented = New-RunFile -Id 'MNPQRSTV' -Sid $sidB
[IO.File]::AppendAllText($unindented, "Caller SID: $sidA`r`n", $utf8)
# A file of A with a name that does not carry its run ID, one with a bad header line, a header with a fake line before Output.
$null = New-RunFile -Id 'WXYZ2345' -Sid $sidA -FileName '20261203T100000Z-ABCDEFGH-Other.log'
$null = New-RunFile -Id 'GHJKMNPQ' -Sid $sidA -Header "Evil: line`r`n"
$null = New-RunFile -Id 'RSTVWXYZ' -Sid $sidA -FileName 'not-a-run-file.log'
[IO.File]::WriteAllText((Join-Path $runs '20261203T100000Z-23456789-Big.log'), ("SelfX run file (debug mode)`r`nRun ID: 23456789`r`nScript: Big.ps1`r`nCaller SID: $sidA`r`n" + ('x' * (1MB + 10))), $utf8)

$own = @(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidA)
Assert-Equal (($own | ForEach-Object { $_.RunId } | Sort-Object) -join ',') "$idA1,$idA2" 'run files: only the two runs of user A (content), not B, not the background run, not the forged name'
Assert-Equal $own[0].RunId $idA2 'run files: newest first (by the start time in the name)'
$first = @($own | Where-Object { $_.RunId -eq $idA1 })[0]
Assert-Equal $first.ExitCode 3 'run files: exit code'
Assert-Equal ($first.Output -join '|') 'step one|failed for C:\Users\mmuster\x on 10.1.2.3 password=hunter2' 'run files: output lines (not filtered yet)'
$ownB = @(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidB)
Assert-Equal (($ownB | ForEach-Object { $_.RunId } | Sort-Object) -join ',') "$idForged,CDEFGHJK,MNPQRSTV,$idB1" 'run files: user B has the own runs, the forged name and the fake output lines belong to B'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid '-').Count) 0 'run files: the background marker is no user'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid 'S-1-5-21-9-9-9-1005').Count) 0 'run files: an unknown SID gets nothing'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot (Join-Path $temp 'missing') -Sid $sidA).Count) 0 'run files: no folder, no error'

# More files than the limit.
$many = Join-Path $temp 'Many'
$null = New-Item -ItemType Directory -Path $many
foreach ($i in 1..30) { $null = New-RunFile -Id ('AB' + ('CDEFGH' * 1).Substring(0, 6)) -Sid $sidA -Stamp ('202612{0:D2}T000000Z' -f $i) -Folder $many -FileName ('202612{0:D2}T000000Z-ABCDEFGH-S{1}.log' -f $i, $i) }
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $many -Sid $sidA).Count) $Script:SelfXOwnMaxRuns "run files: at most $($Script:SelfXOwnMaxRuns) actions"
$longDir = Join-Path $temp 'Long'
$null = New-Item -ItemType Directory -Path $longDir
$null = New-RunFile -Id 'CDEFGHJK' -Sid $sidA -Output (1..500 | ForEach-Object { "line $_" }) -Folder $longDir -FileName '20261203T100000Z-CDEFGHJK-Long.log'
$long = @(Get-SelfXOwnRunFiles -RunsRoot $longDir -Sid $sidA)[0]
Assert-Equal $long.Output.Count $Script:SelfXOwnMaxLinesPerRun 'run files: at most 200 output lines per action'
Assert-Equal $long.Output[-1] 'line 500' 'run files: the newest lines are kept'

# A junction as the folder Runs is not followed.
$target = Join-Path $temp 'Target'
$null = New-Item -ItemType Directory -Path $target
$null = New-RunFile -Id $idA1 -Sid $sidA -Folder $target
$junction = Join-Path $temp 'JunctionRuns'
$null = New-Item -ItemType Junction -Path $junction -Target $target
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $junction -Sid $sidA).Count) 0 'run files: a junction as the folder Runs is not followed'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $target -Sid $sidA).Count) 1 'run files: the same files in a normal folder are read'
$junctionLog = Join-Path $temp 'JunctionLog'
$null = New-Item -ItemType Junction -Path $junctionLog -Target $logRoot
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $junctionLog -UserName $nameA).Count) 0 'service log: a junction as the log folder is not followed'
Assert-Equal (@(Get-SelfXOwnScriptLogLines -LogRoot $junctionLog -RunIds @($idA1)).Count) 0 'script logs: a junction as the log folder is not followed'
(Get-Item -LiteralPath $junction).Delete(); (Get-Item -LiteralPath $junctionLog).Delete()

# --- service log -----------------------------------------------------------------------------------------------------
$now = Get-Date
function Stamp([int]$MinutesAgo) { $now.AddMinutes(-$MinutesAgo).ToString('yyyy-MM-dd HH:mm:ss') }
$serviceLog = @(
	"$(Stamp 600)  Start 'SelfX_Device_SyncTime.ps1' requested by $nameA (timeout 900 s, run $idA2).",
	"$(Stamp 599)  End 'SelfX_Device_SyncTime.ps1' requested by $nameA`: DONE 0 after 3 s (run $idA2, process start 5 ms, run time 3000 ms).",
	"$(Stamp 500)  Start 'SelfX_Device_GpUpdate.ps1' requested by $nameB (timeout 900 s, run $idB1).",
	"$(Stamp 499)  End 'SelfX_Device_GpUpdate.ps1' requested by $nameB`: DONE 1 after 4 s (run $idB1, process start 5 ms, run time 4000 ms).",
	"    b private output of the other user",
	"$(Stamp 400)  Start 'SelfX_Device_CollectLogs.ps1' requested by $nameA (timeout 900 s, run $idA1).",
	"$(Stamp 399)  End 'SelfX_Device_CollectLogs.ps1' requested by $nameA`: DONE 3 after 9 s (run $idA1, process start 5 ms, run time 9000 ms).",
	"    step one",
	"    failed for 10.1.2.3 password=hunter2",
	"$(Stamp 300)  Background health check: DONE 0 after 3 s (run $idBg, process start 5 ms, run time 3000 ms).",
	"$(Stamp 250)  [R18] Rate limit: request from $nameA for 'SelfX_Device_Restart.ps1' refused.",
	"$(Stamp 249)  [R18] Rate limit: request from $nameB for 'SelfX_Device_Restart.ps1' refused.",
	# Text that a user could put into a request: it stays inside a refused line and never starts a line of its own.
	"$(Stamp 200)  [R11] Invalid script name in request from $nameB`: End 'X.ps1' requested by ${nameA}: DONE 0 after 1 s (run $idForged, process start 1 ms)",
	"$(Stamp 199)  [R11] Request from $nameB for 'a.ps1' refused: text 'Rate limit: request from $nameA for ''Y.ps1'' refused'",
	"$(Stamp 100)  End 'SelfX_Device_Restart.ps1' requested by $nameA`: TIMEOUT after 900 s (run $idA2, process start 5 ms)."
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $logRoot 'SelfXService.log'), $serviceLog + "`r`n", $utf8)
[IO.File]::WriteAllText((Join-Path $logRoot 'SelfXService.log.old'), "2020-01-01 00:00:00  End 'Old.ps1' requested by $nameA`: DONE 9 after 1 s (run $idForged, x)`r`n", $utf8)
$events = @(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName $nameA)
$summary = ($events | ForEach-Object { "$($_.Kind):$($_.Script):$($_.Result):$($_.RunId)" }) -join ';'
Assert-Equal $summary "Run:SelfX_Device_SyncTime.ps1:DONE 0:$idA2;Run:SelfX_Device_CollectLogs.ps1:DONE 3:$idA1;Refused:SelfX_Device_Restart.ps1:REFUSED:;Run:SelfX_Device_Restart.ps1:TIMEOUT:$idA2" 'service log: only the own end lines and the own refusal; not B, not the background check, not text inside a refused line, not an old line'
Assert-Equal $events[1].StartTime (Stamp 400) 'service log: the start time comes from the start line of the same run'
Assert-Equal ($events[1].Output -join '|') 'step one|failed for 10.1.2.3 password=hunter2' 'service log: the output below the end line (indent removed)'
Assert-Equal $events[2].ReasonCode 'R18' 'service log: the reason code of a refusal'
$eventsB = @(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName $nameB)
Assert-Equal (($eventsB | ForEach-Object { "$($_.Script)$($_.RunId)" }) -join ';') "SelfX_Device_GpUpdate.ps1$idB1;SelfX_Device_Restart.ps1;a.ps1" 'service log: user B has the own lines (also the refusals inside which the text of A stands)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName '').Count) 0 'service log: without an account name nothing (fail closed)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName 'CONTOSO\nobody').Count) 0 'service log: an unknown user gets nothing'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName 'background').Count) 0 'service log: the name background is never a user'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName $nameA -MaxEvents 2).Count) 2 'service log: at most MaxEvents (the newest)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -UserName $nameA -Days 1)[0].Script) 'SelfX_Device_SyncTime.ps1' 'service log: the days limit (a line 600 minutes ago is inside one day)'

# --- R2-R2: the SID that the service wrote decides, never the account name -------------------------------------------------
$sidLog = Join-Path $temp 'SidLog'
$null = New-Item -ItemType Directory -Path $sidLog
$same = 'CONTOSO\sameuser'
$sidLines = @(
	"$(Stamp 90)  Start 'SelfX_Device_SyncTime.ps1' for $sidA requested by $same (timeout 900 s, run $idA2).",
	"$(Stamp 89)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $same`: DONE 4 after 3 s (run $idA2, process start 5 ms, run time 3000 ms).",
	"    output of the first account",
	"$(Stamp 80)  [R18] Rate limit: request for 'SelfX_Device_SyncTime.ps1' from $sidA ($same) refused.",
	"$(Stamp 70)  End 'SelfX_Device_GpUpdate.ps1' for - requested by $same`: DONE 1 after 3 s (run $idB1, process start 5 ms, run time 3000 ms).",
	"$(Stamp 69)  End 'SelfX_Device_GpUpdate.ps1' requested by $same`: DONE 1 after 3 s (run $idBg, process start 5 ms, run time 3000 ms).",
	"$(Stamp 68)  End 'SelfX_Device_GpUpdate.ps1' for $($sidB.ToLowerInvariant()) requested by $same`: DONE 1 after 3 s (run CDEFGHJK, process start 5 ms).",
	"$(Stamp 67)  End 'SelfX_Device_GpUpdate.ps1' for - requested by $same for $sidB`: DONE 1 after 3 s (run MNPQRSTV, process start 5 ms).",
	"$(Stamp 66)  Start 'SelfX_Device_Restart.ps1' for $sidB requested by $same (timeout 900 s, run WXYZ2345",
	"$(Stamp 65)  End 'SelfX_Device_Restart.ps1' for $sidB requested by $same`: DONE 2 after 3 s (run WXYZ2345, process start 5 ms).",
	"$(Stamp 64)  [R11] Rejected invalid request from $same`: 'x'. for $sidB requested by $same`: DONE 0 after 1 s (run GHJKMNPQ, process start 1 ms)"
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $sidLog 'SelfXService.log'), $sidLines + "`r`n", $utf8)
$eventsSidA = @(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidA)
$eventsSidB = @(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidB)
Assert-Equal (($eventsSidA | ForEach-Object { "$($_.Kind):$($_.RunId)" }) -join ';') "Run:$idA2;Refused:" 'SID: the first account gets its end line and its refusal'
Assert-Equal ($eventsSidA[0].Output -join '|') 'output of the first account' 'SID: the output below the own end line'
Assert-Equal (($eventsSidB | ForEach-Object { "$($_.RunId)" }) -join ';') 'WXYZ2345' 'SID: the second account with the SAME name gets nothing of the first; not a line with -, without SID, with s-1 in small letters, with the SID behind the name or inside a refused request'
Assert-Equal $eventsSidB[0].StartTime '' 'SID: a broken start line gives no start time, the end line still counts'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid '-').Count) 0 'SID: the marker - is no user'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidB.ToLowerInvariant()).Count) 0 'SID: a SID in small letters is no user'

# --- script logs -------------------------------------------------------------------------------------------------------
$pad = ' ' * 49
$scriptLog = @(
	"2026-12-03 10:00:01.000 | Info    |   1234 | [Run $idA1] own line one",
	"2026-12-03 10:00:02.000 | Error   |   1234 | [Run $idA1] own line two",
	"$pad`continuation of line two",
	"2026-12-03 10:00:03.000 | Info    |   1234 | [Run $idB1] line of another user",
	"2026-12-03 10:00:04.000 | Info    |   1234 | [Run QWRTYUIO] a run number that was not given to this user",
	"2026-12-03 10:00:05.000 | Info    |   1234 | no run id at all",
	"$pad`continuation of a line that is not ours"
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $logRoot "SelfX_Device_CollectLogs_$($now.ToString('yyyy-MM-dd')).log"), $scriptLog + "`r`n", $utf8)
$scriptLines = @(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @($idA1))
Assert-Equal $scriptLines.Count 1 'script logs: one run'
Assert-Equal ($scriptLines[0].Lines -join '|') '2026-12-03 10:00:01.000 | Info | own line one|2026-12-03 10:00:02.000 | Error | own line two|    continuation of line two' 'script logs: the own run only, with the continuation line, nothing of B and no foreign run number'
Assert-Equal (@(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @('not-an-id', 'abcdefgh')).Count) 0 'script logs: a run ID that is not in the fixed form is never used'
New-Item -ItemType Directory -Path (Join-Path $logRoot 'Users') -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $logRoot "Users\SelfX_x_$($now.ToString('yyyy-MM-dd')).log"), "2026-12-03 10:00:01.000 | Info    |   1 | [Run $idA1] planted in a user folder`r`n", $utf8)
Assert-Equal ((@(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @($idA1))[0].Lines -join '|').Contains('planted')) $false 'script logs: the subfolder Users is never read'

# --- the whole section --------------------------------------------------------------------------------------------------
$context = New-SelfXPrivacyContext -OwnSid $sidA -AccountNames @($nameA, 'mmuster') -ComputerNames @('PC12345') -ProfileNames @('mmuster') -DomainNames @('CONTOSO')
$fields = @{ Version = '3.1.5'; WindowsBuild = '26200.4652'; Mode = 'Client'; TrustMode = 'Hash' }
$actions = @{ 'SelfX_Device_CollectLogs.ps1' = [string[]]@('Q_Device_SendLogs', 'D_Device_SendLogs') }
$report = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $logRoot -Context $context -UserName $nameA -Fields $fields -ScriptActions $actions -ExcludeRunId $idA2
$section = $report.Section
Assert-Equal ($section.Contains('hunter2') -or $section.Contains('10.1.2.3') -or $section.Contains('mmuster') -or $section.Contains('C:\Users')) $false 'section: no secret, address, account or profile path'
Assert-Equal ($section.Contains('password=<secret>') -and $section.Contains('%USERPROFILE%\x on <ip>')) $true 'section: the filter ran on the lines of the run file and the service log'
Assert-Equal ($section.Contains($idB1) -or $section.Contains('jdoe') -or $section.Contains('b private output') -or $section.Contains($idBg) -or $section.Contains('HealthStatus.ps1')) $false 'section: nothing of user B and no background run'
Assert-Equal ($section.Contains($idForged) -or $section.Contains('Forged.ps1') -or $section.Contains('QWRTYUIO') -or $section.Contains('planted')) $false 'section: no forged name, no foreign run number, no planted log'
Assert-Equal ($section.Contains($idA2)) $false 'section: the run that is running now (ExcludeRunId) is left out'
Assert-Equal ($section.Contains($idA1) -and $section.Contains('own line one')) $true 'section: the own run with the line of the script log'
Assert-Equal ($report.Source) 'run files' 'section: the source is the run files when the debug mode kept them'
$noDebug = Join-Path $temp 'NoDebug'
$null = New-Item -ItemType Directory -Path $noDebug
Copy-Item -LiteralPath (Join-Path $logRoot 'SelfXService.log') -Destination $noDebug
$noRuns = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebug -Context $context -UserName $nameA -Fields $fields -ScriptActions $actions
Assert-Equal $noRuns.Source 'service log' 'without the debug mode: the end lines of the service log are the source'
Assert-Equal ($noRuns.Section.Contains($idA1) -and $noRuns.Section.Contains('(none; the debug mode is off')) $true 'without the debug mode: the actions are listed, the run file part says none'
$noName = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebug -Context $context -UserName '' -Fields $fields
Assert-Equal ($noName.Section.Contains('could not be read')) $true 'without an account name: the section says so and lists nothing'

# --- the problem report -------------------------------------------------------------------------------------------------
$problem = $noRuns.ProblemReport
Assert-Equal ($problem.Contains("- Run ID: $idA2") -or $problem.Contains("- Run ID: $idA1")) $true 'problem report: the run ID of the chosen action'
Assert-Equal (Select-SelfXProblemRun -Events $events).Result 'TIMEOUT' 'problem report: the newest failed action is chosen (the time-out)'
$events2 = @($events | Where-Object { $_.Result -ne 'TIMEOUT' -and $_.Kind -ne 'Refused' })
Assert-Equal (Select-SelfXProblemRun -Events $events2).RunId $idA1 'problem report: the newest failed one before a later success'
Assert-Equal (Select-SelfXProblemRun -Events @(@($events2 | Where-Object { $_.ExitCode -eq 0 }))).RunId $idA2 'problem report: no failure, then the newest action'
Assert-Equal ($null -eq (Select-SelfXProblemRun -Events @())) $true 'problem report: none when there is no action'
$withFix = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebug -Context $context -UserName $nameA -Fields $fields -ScriptActions $actions
foreach ($label in 'SelfX version: 3.1.5', 'Windows build: 26200.4652', 'Mode: Client', 'Trust mode: Hash', 'Action ID: ', 'Script: ', 'Exit code: ', 'Run ID: ', 'Reason code: ', 'Started: ', 'Ended: ') {
	Assert-Equal ($withFix.ProblemReport.Contains("- $label")) $true "problem report: field '$label'"
}
$fixed = New-SelfXProblemReport -Fields @{ Version = '3.1.5'; WindowsBuild = '26200.1'; Mode = 'Client'; TrustMode = 'Hash'; ActionId = 'Q_Device_SendLogs, D_Device_SendLogs'; Script = 'SelfX_Device_CollectLogs.ps1'; ExitCode = '3'; RunId = $idA1; ReasonCode = ''; Started = '2026-12-03 10:00:00 (local)'; Ended = '2026-12-03 10:00:09 (local)' } -Lines @('one', 'two')
Assert-Equal ($fixed.Contains('- Action ID: Q\_Device\_SendLogs, D\_Device\_SendLogs') -and $fixed.Contains("- Run ID: $idA1") -and $fixed.Contains('- Exit code: 3')) $true 'problem report: the fields with their values (Markdown marks escaped)'
Assert-Equal ($fixed.Contains('- Reason code: unknown')) $true 'problem report: a field without a valid value says unknown'
$hundred = @(1..120 | ForEach-Object { "line $_" })
$many80 = New-SelfXProblemReport -Fields @{} -Lines $hundred
Assert-Equal (@($many80 -split "`r`n" | Where-Object { $_ -like '    line *' }).Count) 80 'problem report: the last 80 lines'
$kept = @($many80 -split "`r`n")
Assert-Equal (($kept -contains '    line 120') -and ($kept -contains '    line 41') -and ($kept -notcontains '    line 40')) $true 'problem report: the newest lines are the kept ones'

# Markdown: no line of a log and no value can become a heading, a link, an image, HTML or a list.
$evil = @('# Heading', '[click](http://evil.example)', '![x](http://evil.example/a.png)', '<script>alert(1)</script>', '<img src=x onerror=alert(1)>', '```', '---', '* item', '> quote', '    code', '| a | b |', 'ends with \')
$md = New-SelfXProblemReport -Fields @{ Version = '3.1.5'; WindowsBuild = '1'; Mode = 'Client'; TrustMode = 'Hash'; ActionId = 'A'; Script = 'X.ps1'; ExitCode = '1'; RunId = $idA1 } -Lines $evil
$mdLines = @($md -split "`r`n")
$heading = [array]::IndexOf($mdLines, '## Last log lines of this action')
$block = @($mdLines[($heading + 1)..($mdLines.Count - 1)] | Where-Object { $_ -ne '' })
Assert-Equal $block.Count $evil.Count 'markdown: every line of the log is one line of the block'
Assert-Equal (@($block | Where-Object { -not $_.StartsWith('    ') }).Count) 0 'markdown: every line of the log is indented by four spaces (an indented code block)'
Assert-Equal ($mdLines[$heading + 1]) '' 'markdown: a blank line starts the block'
Assert-Equal (@($mdLines[0..$heading] | Where-Object { $_ -match '^#' }).Count) 2 'markdown: only the two fixed headings of the report'
$escaped = ConvertTo-SelfXMarkdownField '<img src=x onerror=1> [a](b) # c `d` *e* _f_ | g ! h & i {j} ~k~'
Assert-Equal ($escaped -match '(?<!\\)[\[\]()`<>*_|#!{}~]') $false 'markdown: a field value has no unescaped mark and no raw < or >'
Assert-Equal ($escaped.Contains('&lt;img') -and $escaped.Contains('&amp;')) $true 'markdown: < and & become entities'
Assert-Equal (ConvertTo-SelfXMarkdownField ("a`r`nb" + [char]0x2028 + "c")) 'a b c' 'markdown: a value is one line'
Assert-Equal ((ConvertTo-SelfXMarkdownField ('x' * 500)).Length) 200 'markdown: a value is cut at 200 characters'
$bad = New-SelfXProblemReport -Fields @{ Version = '1 <b>x</b>'; WindowsBuild = '[a](b)'; Mode = 'x'; TrustMode = '`'; ActionId = "A`n# Heading"; Script = '../x.ps1'; ExitCode = 'x'; RunId = 'abc'; ReasonCode = 'R1'; Started = '<x>'; Ended = "`n" } -Lines @()
Assert-Equal (@($bad -split "`r`n" | Where-Object { $_ -match '^#' }).Count) 2 'markdown: a field value cannot add a heading'
Assert-Equal ($bad.Contains('<') -or $bad.Contains('[a]')) $false 'markdown: a field value that does not have the fixed form becomes unknown'

# --- limits and static checks ---------------------------------------------------------------------------------------------
$text = [IO.File]::ReadAllText((Join-Path $sources 'SelfXOwnRuns.ps1'))
Assert-Equal ($text -match 'Add-Type|Invoke-Expression|Start-Process|\bpickle\b') $false 'static: no Add-Type, no Invoke-Expression, no process start'
Assert-Equal ($text -match 'Write-SelfXLog') $false 'static: the functions write no log'
$collector = [IO.File]::ReadAllText((Join-Path $sources 'Scripts_to_run\SelfX_Device_CollectLogs.ps1'))
Assert-Equal ($collector -match '(?s)if \(\$userView\) \{ \$userActions = Get-SelfXUserActionsReport') $true 'collector: the own actions are built only for a normal user'

Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
