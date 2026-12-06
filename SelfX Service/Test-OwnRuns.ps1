<#
.SYNOPSIS
    Tests the own actions of a user in the report (Sources\SelfXOwnRuns.ps1): which run files, service log lines and script log lines
    belong to a user, that nothing of a second user, of a background run or of a status check appears, links, forged names, protected
    folders, the limits, the privacy filter on the result, and the problem report (choice, fields, Markdown).

.DESCRIPTION
    Works in a temporary folder with invented data (two users, a background check); nothing of the device is read and nothing is
    changed. The test folders get explicit rights (SYSTEM, administrators and the test account, owner the test account), so the
    result does not depend on who owns a new folder (an elevated CI runner). The junction needs no administrator right; a symbolic file
    link is tried and reported as skipped when the account may not create one.

.NOTES
    Name    : Test-OwnRuns.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.4

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): two users in one folder, forged SID in the name, foreign run IDs, junction, Markdown injection
    3.1.1    2026-12-03  fubu2k               R2-R: run files in the form of WriteRunFile ("    out | "); service log assigned by the SID (two accounts
                                              with the same name, lines without SID, "-", small letters, SID behind the name); size limit of a run
                                              file; links in Logs\Runs; service log over 2 MB cut inside a foreign output block; a foreign run ID
                                              of the alphabet; protected log folders; status checks left out; one rule for the problem report;
                                              empty run file output falls back to the logs; problem lines cut to 80 before they are filtered
    3.1.1    2026-12-03  fubu2k               R2-R review: CR-1 output at the start of the newer log never added to the last run of the older one;
                                              CR-2 an empty or invalid ExcludeRunId keeps the refusals
    3.1.2    2026-12-04  fubu2k               R6a-R: an end line with ", R33: <n> processes ended" after the times is assigned with its run ID and result
    3.1.3    2026-12-04  fubu2k               R33 in the report: number from the end line and from the run file head line "Processes ended" (such a run file
                                              is taken), shown at the action line and the run file; another form of the head line gives no number
    3.1.4    2026-12-06  fubu2k               F8: two service logs with three older files each; the whole output of the request log replaces the
                                              shortened one only with the same run ID, script and SID; R19 and R36 refusals assigned, R37 (no SID) not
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
$nameA = 'CONTOSO\jsample'
$nameB = 'CONTOSO\jdoe'
$me = [Security.Principal.WindowsIdentity]::GetCurrent().User
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXOwnRuns-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $temp
$utf8 = New-Object System.Text.UTF8Encoding($true)

# Explicit rights: SYSTEM, administrators and this account full control, nothing inherited, owner this account (Extra: SID -> rights).
function Set-TestLogRights([string]$Path, [hashtable]$Extra = @{}) {
	$info = New-Object System.IO.DirectoryInfo($Path)
	# .NET directly (owner and rules only): Set-Acl may also write the audit part, which needs SeSecurityPrivilege.
	if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($info) } else { $acl = [System.IO.Directory]::GetAccessControl($Path) }
	$acl.SetAccessRuleProtection($true, $false)
	foreach ($old in @($acl.GetAccessRules($true, $false, [System.Security.Principal.SecurityIdentifier]))) { [void]$acl.RemoveAccessRuleSpecific($old) }
	$acl.SetOwner($me)
	foreach ($sid in @('S-1-5-18', 'S-1-5-32-544', $me.Value)) {
		$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
	}
	foreach ($sid in $Extra.Keys) {
		$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), $Extra[$sid], 'Allow')))
	}
	if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($info, $acl) } else { [System.IO.Directory]::SetAccessControl($Path, $acl) }
}
# Adds one rule to the rules a folder has (inherited ones stay).
function Add-TestRule([string]$Path, [string]$Sid, [string]$Rights) {
	$info = New-Object System.IO.DirectoryInfo($Path)
	# .NET directly (owner and rules only): Set-Acl may also write the audit part, which needs SeSecurityPrivilege.
	if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($info) } else { $acl = [System.IO.Directory]::GetAccessControl($Path) }
	$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), $Rights, 'Allow')))
	if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($info, $acl) } else { [System.IO.Directory]::SetAccessControl($Path, $acl) }
}
function New-LogRoot([string]$Name) {
	$path = Join-Path $temp $Name
	$null = New-Item -ItemType Directory -Path $path
	Set-TestLogRights $path
	return $path
}
$logRoot = New-LogRoot 'Logs'
$runs = Join-Path $logRoot 'Runs'
$null = New-Item -ItemType Directory -Path $runs

# A run file in the form that SelfXService.cs writes (WriteRunFile: head lines, then "    out | <line>" or "    err | <line>").
function New-RunFile {
	param([string]$Id, [string]$ScriptName = 'SelfX_Device_SyncTime.ps1', [string]$Sid, [string]$Result = 'DONE 0', [string[]]$Output = @(), [string[]]$ErrorOutput = @(), [string]$Stamp = (Get-Date).ToUniversalTime().ToString("yyyyMMdd'T'HHmmss'Z'"), [string]$FileName, [string]$Header = '', [string]$Folder = $runs, [string]$Ended = '2026-12-03 10:00:05.000')
	$text = "SelfX run file (debug mode)`r`nRun ID: $Id`r`nScript: $ScriptName`r`nCaller SID: $Sid`r`nCaller elevated: False`r`nStarted (UTC): 2026-12-03 10:00:00.000`r`nEnded (UTC): $Ended`r`nResult: $Result`r`nChecks: -`r`nProcess start: 10 ms`r`nRun time: 5000 ms`r`n$Header" + "Output (out = standard output, err = error output):`r`n"
	foreach ($line in $Output) { $text += "    out | $line`r`n" }
	foreach ($line in $ErrorOutput) { $text += "    err | $line`r`n" }
	if (-not $FileName) { $FileName = "$Stamp-$Id-$([IO.Path]::GetFileNameWithoutExtension($ScriptName)).log" }
	$path = Join-Path $Folder $FileName
	[IO.File]::WriteAllText($path, $text, $utf8)
	return $path
}

$idA1 = 'ABCDEFGH'; $idA2 = 'JKMNPQRS'; $idB1 = 'TVWXYZ23'; $idBg = '4567TVWX'; $idForged = '89ABCDEF'

# --- run files: only the content decides, in the form of the service --------------------------------------------------
$null = New-RunFile -Id $idA1 -Sid $sidA -Result 'DONE 3' -Output @('step one', 'failed for C:\Users\jsample\x on 10.1.2.3 password=hunter2') -ErrorOutput @('an error line')
$null = New-RunFile -Id $idA2 -Sid $sidA -Result 'DONE 0' -ScriptName 'SelfX_Device_GpUpdate.ps1' -Stamp '20991231T000000Z'
$null = New-RunFile -Id $idB1 -Sid $sidB -Result 'DONE 1' -Output @('b private output')
$null = New-RunFile -Id $idBg -Sid '-' -Result 'DONE 0' -ScriptName 'HealthStatus.ps1'
$null = New-RunFile -Id 'HJKMNPQR' -Sid $sidA -Result 'DONE 1' -ScriptName 'HealthStatus.ps1' -Output @('status check of A')
# The name carries the SID of user A, the content says user B: the content counts.
$null = New-RunFile -Id $idForged -Sid $sidB -ScriptName 'Forged.ps1' -FileName "20261203T100000Z-$idForged-$sidA.log"
# Output that looks like a head, a line of the output with the SID of A.
$null = New-RunFile -Id 'CDEFGHJK' -Sid $sidB -Output @("Caller SID: $sidA", "Run ID: $idA1")
$unindented = New-RunFile -Id 'MNPQRSTV' -Sid $sidB
[IO.File]::AppendAllText($unindented, "Caller SID: $sidA`r`n", $utf8)
# A file of A with a name that does not carry its run ID, one with a bad head line, one with an unknown name form, one with two SIDs.
$null = New-RunFile -Id 'WXYZ2345' -Sid $sidA -FileName '20261203T100000Z-ABCDEFGH-Other.log'
$null = New-RunFile -Id 'GHJKMNPQ' -Sid $sidA -Header "Evil: line`r`n"
$null = New-RunFile -Id 'RSTVWXYZ' -Sid $sidA -FileName 'not-a-run-file.log'
$null = New-RunFile -Id 'QRSTVWXY' -Sid $sidA -Header "Caller SID: $sidB`r`n"

$own = @(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidA)
Assert-Equal (($own | ForEach-Object { $_.RunId } | Sort-Object) -join ',') "$idA1,$idA2" 'run files: only the two runs of user A (content), not B, not the background run, not a status check, not the forged name, not a doubled head line'
Assert-Equal $own[0].RunId $idA2 'run files: newest first (by the start time in the name)'
$first = @($own | Where-Object { $_.RunId -eq $idA1 })[0]
Assert-Equal $first.ExitCode 3 'run files: exit code'
Assert-Equal ($first.Output -join '|') 'step one|failed for C:\Users\jsample\x on 10.1.2.3 password=hunter2|an error line' 'run files: out and err lines in the form of the service (not filtered yet)'
$ownB = @(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidB)
Assert-Equal (($ownB | ForEach-Object { $_.RunId } | Sort-Object) -join ',') "$idForged,CDEFGHJK,MNPQRSTV,$idB1" 'run files: user B has the own runs, the forged name and the fake output lines belong to B'
Assert-Equal ((@($ownB | Where-Object { $_.RunId -eq 'CDEFGHJK' })[0].Output) -join '|') "Caller SID: $sidA|Run ID: $idA1" 'run files: a head line in the output is output'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid '-').Count) 0 'run files: the background marker is no user'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidA.ToLowerInvariant()).Count) 0 'run files: a SID in small letters is no user'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid 'S-1-5-21-9-9-9-1005').Count) 0 'run files: an unknown SID gets nothing'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot (Join-Path $temp 'missing') -Sid $sidA).Count) 0 'run files: no folder, no error'

# More files than the limit.
$many = Join-Path $temp 'Many'
$null = New-Item -ItemType Directory -Path $many
foreach ($i in 1..30) { $null = New-RunFile -Id 'ABCDEFGH' -Sid $sidA -Folder $many -FileName ('202612{0:D2}T000000Z-ABCDEFGH-S{1}.log' -f $i, $i) }
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $many -Sid $sidA).Count) $Script:SelfXOwnMaxRuns "run files: at most $($Script:SelfXOwnMaxRuns) actions"
$longDir = Join-Path $temp 'Long'
$null = New-Item -ItemType Directory -Path $longDir
$null = New-RunFile -Id 'CDEFGHJK' -Sid $sidA -Output (1..500 | ForEach-Object { "line $_" }) -Folder $longDir -FileName '20261203T100000Z-CDEFGHJK-Long.log'
$long = @(Get-SelfXOwnRunFiles -RunsRoot $longDir -Sid $sidA)[0]
Assert-Equal $long.Output.Count $Script:SelfXOwnMaxLinesPerRun 'run files: at most 200 output lines per action'
Assert-Equal $long.Output[-1] 'line 500' 'run files: the newest lines are kept'

# The size limit: a valid file one byte over the limit is not read, a valid file of exactly the limit is read (the test fails without the check).
$sizeDir = Join-Path $temp 'Size'
$null = New-Item -ItemType Directory -Path $sizeDir
function New-SizedRunFile([string]$Id, [long]$Bytes) {
	$path = New-RunFile -Id $Id -Sid $sidA -Folder $sizeDir -Output @('first')
	$have = (Get-Item -LiteralPath $path).Length
	$pad = '    out | ' + ('p' * [int]($Bytes - $have - 12)) + "`r`n"
	[IO.File]::AppendAllText($path, $pad, (New-Object System.Text.UTF8Encoding($false)))
	return (Get-Item -LiteralPath $path).Length
}
$exact = New-SizedRunFile 'STVWXYZ2' $Script:SelfXOwnMaxRunFileBytes
$over = New-SizedRunFile 'TVWXYZ23' ($Script:SelfXOwnMaxRunFileBytes + 1)
Assert-Equal "$exact/$over" "$($Script:SelfXOwnMaxRunFileBytes)/$($Script:SelfXOwnMaxRunFileBytes + 1)" 'run files: the two test files have the limit and one byte more'
Assert-Equal ((@(Get-SelfXOwnRunFiles -RunsRoot $sizeDir -Sid $sidA) | ForEach-Object { $_.RunId }) -join ',') 'STVWXYZ2' 'run files: a valid file one byte over 1 MB is not read, one of exactly 1 MB is'

# A junction as the folder Runs is not followed; links inside Runs are not read.
$target = Join-Path $temp 'Target'
$null = New-Item -ItemType Directory -Path $target
$null = New-RunFile -Id $idA1 -Sid $sidA -Folder $target
$junction = Join-Path $temp 'JunctionRuns'
$null = New-Item -ItemType Junction -Path $junction -Target $target
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $junction -Sid $sidA).Count) 0 'run files: a junction as the folder Runs is not followed'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $target -Sid $sidA).Count) 1 'run files: the same files in a normal folder are read'
$linkRuns = Join-Path $temp 'LinkRuns'
$null = New-Item -ItemType Directory -Path $linkRuns
$dirLink = Join-Path $linkRuns "20261203T100000Z-$idA1-Dir.log"
$null = New-Item -ItemType Junction -Path $dirLink -Target $target
$fileLink = Join-Path $linkRuns "20261203T100001Z-$idA1-File.log"
$symlinkMade = $false
try { $null = New-Item -ItemType SymbolicLink -Path $fileLink -Target (@(Get-ChildItem -LiteralPath $target -File)[0].FullName) -ErrorAction Stop; $symlinkMade = $true } catch { }
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $linkRuns -Sid $sidA).Count) 0 'run files: a junction or a symbolic link with the name of a run file inside Runs is not read'
if (-not $symlinkMade) { Write-Output 'SKIPPED: symbolic file link in Logs\Runs (this account may not create symbolic links); the junction case ran.' }
$junctionLog = Join-Path $temp 'JunctionLog'
$null = New-Item -ItemType Junction -Path $junctionLog -Target $logRoot
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $junctionLog -Sid $sidA).Count) 0 'service log: a junction as the log folder is not followed'
Assert-Equal (@(Get-SelfXOwnScriptLogLines -LogRoot $junctionLog -RunIds @($idA1)).Count) 0 'script logs: a junction as the log folder is not followed'
Assert-Equal (Test-SelfXProtectedLogFolder -Path $junctionLog) $false 'protected folder: a junction is not protected'

# --- service log (the form of the service since R2-R: the SID before the account name) ----------------------------------
$now = Get-Date
function Stamp([int]$MinutesAgo) { $now.AddMinutes(-$MinutesAgo).ToString('yyyy-MM-dd HH:mm:ss') }
$serviceLog = @(
	"$(Stamp 600)  Start 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA (timeout 900 s, run $idA2).",
	"$(Stamp 599)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA`: DONE 0 after 3 s (run $idA2, process start 5 ms, run time 3000 ms).",
	"$(Stamp 500)  Start 'SelfX_Device_GpUpdate.ps1' for $sidB requested by $nameB (timeout 900 s, run $idB1).",
	"$(Stamp 499)  End 'SelfX_Device_GpUpdate.ps1' for $sidB requested by $nameB`: DONE 1 after 4 s (run $idB1, process start 5 ms, run time 4000 ms).",
	"    b private output of the other user",
	"$(Stamp 450)  End 'HealthStatus.ps1' for $sidA requested by $nameA`: DONE 1 after 4 s (run HJKMNPQR, process start 5 ms). Status data: 10 characters.",
	"$(Stamp 400)  Start 'SelfX_Device_CollectLogs.ps1' for $sidA requested by $nameA (timeout 900 s, run $idA1).",
	"$(Stamp 399)  End 'SelfX_Device_CollectLogs.ps1' for $sidA requested by $nameA`: DONE 3 after 9 s (run $idA1, process start 5 ms, run time 9000 ms).",
	"    step one",
	"    failed for 10.1.2.3 password=hunter2",
	"$(Stamp 300)  Background health check: DONE 0 after 3 s (run $idBg, process start 5 ms, run time 3000 ms).",
	"$(Stamp 250)  [R18] Rate limit: request for 'SelfX_Device_Restart.ps1' from $sidA ($nameA) refused.",
	"$(Stamp 249)  [R18] Rate limit: request for 'SelfX_Device_Restart.ps1' from $sidB ($nameB) refused.",
	# Text that a user could put into a request: it stays inside a refused line and never starts a line of its own.
	"$(Stamp 200)  [R11] Rejected invalid request from $nameB`: 'End 'X.ps1' for $sidA requested by ${nameA}: DONE 0 after 1 s (run $idForged, process start 1 ms)'.",
	"$(Stamp 199)  [R11] Request for 'a.ps1' from $sidB ($nameB) refused: text 'Rate limit: request for ''Y.ps1'' from $sidA (x) refused'",
	"$(Stamp 100)  End 'SelfX_Device_Restart.ps1' for $sidA requested by $nameA`: TIMEOUT after 900 s (run $idA2, process start 5 ms).",
	# An older service wrote no SID: never assigned.
	"$(Stamp 90)  End 'SelfX_Device_Old.ps1' requested by $nameA`: DONE 5 after 1 s (run GHJKMNPQ, process start 5 ms)."
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $logRoot 'SelfXService.log'), $serviceLog + "`r`n", $utf8)
[IO.File]::WriteAllText((Join-Path $logRoot 'SelfXService.log.old'), "2020-01-01 00:00:00  End 'Old.ps1' for $sidA requested by $nameA`: DONE 9 after 1 s (run $idForged, x)`r`n", $utf8)
$noDebugForExclude = New-LogRoot 'NoDebugExclude'
Copy-Item -LiteralPath (Join-Path $logRoot 'SelfXService.log') -Destination $noDebugForExclude
$stats = @{}
$events = @(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid $sidA -Stats $stats)
$summary = ($events | ForEach-Object { "$($_.Kind):$($_.Script):$($_.Result):$($_.RunId)" }) -join ';'
Assert-Equal $summary "Run:SelfX_Device_SyncTime.ps1:DONE 0:$idA2;Run:SelfX_Device_CollectLogs.ps1:DONE 3:$idA1;Refused:SelfX_Device_Restart.ps1:REFUSED:;Run:SelfX_Device_Restart.ps1:TIMEOUT:$idA2" 'service log: only the own end lines and the own refusal; not B, not the background check, not the status check, not text inside a refused line, not an old line, not a line without SID'
Assert-Equal $stats.OldForm 1 'service log: the line without SID is counted as written by an older service'
Assert-Equal $events[1].StartTime (Stamp 400) 'service log: the start time comes from the start line of the same run'
Assert-Equal ($events[1].Output -join '|') 'step one|failed for 10.1.2.3 password=hunter2' 'service log: the output below the end line (indent removed)'
Assert-Equal $events[2].ReasonCode 'R18' 'service log: the reason code of a refusal'
$eventsB = @(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid $sidB)
Assert-Equal (($eventsB | ForEach-Object { "$($_.Script)$($_.RunId)" }) -join ';') "SelfX_Device_GpUpdate.ps1$idB1;SelfX_Device_Restart.ps1;a.ps1" 'service log: user B has the own lines (also the refusal inside which the text of A stands)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid '').Count) 0 'service log: without a SID nothing (fail closed)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid 'S-1-5-21-9-9-9-1005').Count) 0 'service log: an unknown SID gets nothing'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid $sidA -MaxEvents 2).Count) 2 'service log: at most MaxEvents (the newest)'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $logRoot -Sid $sidA -Days 1)[0].Script) 'SelfX_Device_SyncTime.ps1' 'service log: the days limit (a line 600 minutes ago is inside one day)'

# --- R2-R2: the SID that the service wrote decides, never the account name -------------------------------------------------
$sidLog = New-LogRoot 'SidLog'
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
	"$(Stamp 64)  [R11] Rejected invalid request from $same`: 'x'. for $sidB requested by $same`: DONE 0 after 1 s (run GHJKMNPQ, process start 1 ms)",
	"$(Stamp 63)  End 'SelfX_Device_Restart.ps1' for $sidB requested by x (timeout 1 s, run $idA1): DONE 2 after 3 s (run QRSTVWXY, process start 5 ms)."
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $sidLog 'SelfXService.log'), $sidLines + "`r`n", $utf8)
$eventsSidA = @(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidA)
$eventsSidB = @(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidB)
Assert-Equal (($eventsSidA | ForEach-Object { "$($_.Kind):$($_.RunId)" }) -join ';') "Run:$idA2;Refused:" 'SID: the first account gets its end line and its refusal'
Assert-Equal ($eventsSidA[0].Output -join '|') 'output of the first account' 'SID: the output below the own end line'
Assert-Equal (($eventsSidB | ForEach-Object { "$($_.RunId)" }) -join ';') 'WXYZ2345;QRSTVWXY' 'SID: the second account with the SAME name gets nothing of the first; not a line with -, without SID, with s-1 in small letters, with the SID behind the name or inside a refused request'
Assert-Equal $eventsSidB[0].StartTime '' 'SID: a broken start line gives no start time, the end line still counts'
Assert-Equal $eventsSidB[1].RunId 'QRSTVWXY' 'SID: a name with "(timeout .., run <id>)" does not give its run ID; the last one of the service counts'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid '-').Count) 0 'SID: the marker - is no user'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $sidLog -Sid $sidB.ToLowerInvariant()).Count) 0 'SID: a SID in small letters is no user'
# R6a-R: the end line of the service names R33 with the number of ended processes inside its brackets, after the times. The line is still
# assigned with its result and run ID.
$r33Log = New-LogRoot 'R33EndLine'
$r33Lines = @(
	"$(Stamp 30)  Start 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA (timeout 120 s, run $idA1).",
	"$(Stamp 29)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA`: DONE 0 after 3 s (run $idA1, file check 4 ms, process start 5 ms, run time 3000 ms, R33: 2 processes ended)."
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $r33Log 'SelfXService.log'), $r33Lines + "`r`n", $utf8)
$r33Events = @(Get-SelfXOwnServiceEvents -LogRoot $r33Log -Sid $sidA)
Assert-Equal (($r33Events | ForEach-Object { "$($_.Kind):$($_.RunId):$($_.Result):$($_.ExitCode)" }) -join ';') "Run:$($idA1):DONE 0:0" 'R33: an end line with ", R33: <n> processes ended" is assigned with its run ID and result'
Assert-Equal $r33Events[0].ProcessesEnded 2 'R33: the number of ended processes is read from the end line'
$r33Report = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $r33Log -Context (New-SelfXPrivacyContext -OwnSid $sidA)
Assert-Equal ($r33Report.Section.Contains("SelfX_Device_SyncTime.ps1  DONE 0  run $idA1  R33: 2 processes ended")) $true 'R33: the section shows the number of ended processes at the action line'
# A run file with the head line "Processes ended" (debug mode) is taken (it was skipped as an unknown head line before) and shows the number.
$r33Runs = Join-Path $r33Log 'Runs'
$null = New-Item -ItemType Directory -Path $r33Runs
$null = New-RunFile -Id $idA2 -Sid $sidA -Folder $r33Runs -Header "Processes ended: 3 (R33, process(es) of the run still running after PowerShell ended)`r`n" -Output @('r33 output')
$r33Files = @(Get-SelfXOwnRunFiles -RunsRoot $r33Runs -Sid $sidA)
Assert-Equal (($r33Files | ForEach-Object { "$($_.RunId):$($_.ProcessesEnded):$($_.Output -join '|')" }) -join ';') "$($idA2):3:r33 output" 'R33: a run file with the head line "Processes ended" is taken with its number and output'
$r33Report = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $r33Log -Context (New-SelfXPrivacyContext -OwnSid $sidA)
Assert-Equal ($r33Report.Section -match ("--- run " + $idA2 + "  SelfX_Device_SyncTime\.ps1  DONE 0  started [^\r\n]* UTC  R33: 3 processes ended")) $true 'R33: the section shows the number of ended processes at the run file'
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $runs -Sid $sidA | Where-Object { $_.ProcessesEnded -ne 0 }).Count) 0 'R33: a run file without the head line has no ended processes'
$null = New-RunFile -Id 'KMNPQRST' -Sid $sidA -Folder $r33Runs -Header "Processes ended: many`r`n"
Assert-Equal (@(Get-SelfXOwnRunFiles -RunsRoot $r33Runs -Sid $sidA | Where-Object { $_.RunId -eq 'KMNPQRST' })[0].ProcessesEnded) 0 'R33: a head line "Processes ended" in another form gives no number'

# A service log over 2 MB: the cut falls inside the output block of a foreign run; no line of it is assigned.
$cutLog = New-LogRoot 'CutLog'
$cutText = New-Object System.Text.StringBuilder
[void]$cutText.Append("$(Stamp 30)  End 'SelfX_Device_GpUpdate.ps1' for $sidB requested by $nameB`: DONE 1 after 3 s (run $idB1, process start 5 ms).`r`n")
while ($cutText.Length -lt 2.2MB) { [void]$cutText.Append("    private output of the other user $sidA`r`n") }
[void]$cutText.Append("$(Stamp 20)  Background health check: DONE 0 after 3 s (run $idBg).`r`n")
[IO.File]::WriteAllText((Join-Path $cutLog 'SelfXService.log'), $cutText.ToString(), $utf8)
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $cutLog -Sid $sidA).Count) 0 'service log over 2 MB: the output of a foreign run after the cut is assigned to nobody'
Assert-Equal (@(Get-SelfXOwnServiceEvents -LogRoot $cutLog -Sid $sidB).Count) 0 'service log over 2 MB: also not to the user of the cut end line'

# Code review CR-1: .old ends with an end line of A; the tail of the newer log starts inside the output of a run of B whose end line was cut.
$crossLog = New-LogRoot 'CrossLog'
[IO.File]::WriteAllText((Join-Path $crossLog 'SelfXService.log.old'), "$(Stamp 60)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA`: DONE 1 after 3 s (run $idA1, process start 5 ms).`r`n    last own line`r`n", $utf8)
$crossText = New-Object System.Text.StringBuilder
[void]$crossText.Append("$(Stamp 30)  End 'SelfX_Device_GpUpdate.ps1' for $sidB requested by $nameB`: DONE 1 after 3 s (run $idB1, process start 5 ms).`r`n")
while ($crossText.Length -lt 2.2MB) { [void]$crossText.Append("    secret output of the other user`r`n") }
[IO.File]::WriteAllText((Join-Path $crossLog 'SelfXService.log'), $crossText.ToString(), $utf8)
$cross = @(Get-SelfXOwnServiceEvents -LogRoot $crossLog -Sid $sidA)
Assert-Equal (($cross | ForEach-Object { "$($_.RunId):$($_.Output -join '|')" }) -join ';') "${idA1}:last own line" 'CR-1: the output at the start of the newer log is never added to the last run of the older log'
$crossShort = New-LogRoot 'CrossShort'
[IO.File]::WriteAllText((Join-Path $crossShort 'SelfXService.log.old'), "$(Stamp 60)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA`: DONE 1 after 3 s (run $idA1, process start 5 ms).`r`n", $utf8)
[IO.File]::WriteAllText((Join-Path $crossShort 'SelfXService.log'), "    output without its end line`r`n$(Stamp 10)  Service started.`r`n", $utf8)
Assert-Equal ((@(Get-SelfXOwnServiceEvents -LogRoot $crossShort -Sid $sidA)[0].Output) -join '|') '' 'CR-1: indented lines at the start of a file are never added (also without a cut)'
# Code review CR-2: an empty run ID to leave out leaves out nothing; refusals stay.
$noExclude = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebugForExclude -Context (New-SelfXPrivacyContext -OwnSid $sidA) -ExcludeRunId ''
Assert-Equal ($noExclude.Section.Contains('SelfX_Device_Restart.ps1  refused, reason R18')) $true 'CR-2: an empty ExcludeRunId keeps the refusals'
$badExclude = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebugForExclude -Context (New-SelfXPrivacyContext -OwnSid $sidA) -ExcludeRunId 'not-an-id'
Assert-Equal ($badExclude.Section.Contains('refused, reason R18')) $true 'CR-2: an invalid ExcludeRunId keeps the refusals'

# --- F8: two logs of the service (audit log and request log), each with three older files -------------------------------------
$twoLogs = New-LogRoot 'TwoLogs'
$fullLines = @(1..10 | ForEach-Object { "full line $_" })
# The audit log: the end line with at most 8 lines of the output and the marker (LogRunEnd of the service), in the oldest older file.
[IO.File]::WriteAllText((Join-Path $twoLogs 'SelfXService.log.3.old'), ((@(
				"$(Stamp 301)  Start 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA (timeout 900 s, run $idA1).",
				"$(Stamp 300)  End 'SelfX_Device_SyncTime.ps1' for $sidA requested by $nameA`: DONE 1 after 3 s (run $idA1, process start 5 ms, run time 3000 ms).") +
			@($fullLines[0..7] | ForEach-Object { "    $_" }) + @("    [output shortened; the whole output of run $idA1 is in SelfXService.Requests.log]")) -join "`r`n") + "`r`n", $utf8)
[IO.File]::WriteAllText((Join-Path $twoLogs 'SelfXService.log'), (@(
			"$(Stamp 100)  End 'SelfX_Device_GpUpdate.ps1' for $sidA requested by $nameA`: DONE 0 after 3 s (run $idA2, process start 5 ms, run time 3000 ms).",
			"    audit line of A",
			"$(Stamp 90)  End 'SelfX_Device_GpUpdate.ps1' for $sidB requested by $nameB`: DONE 1 after 3 s (run $idB1, process start 5 ms, run time 3000 ms).",
			"    b audit line",
			"    [output shortened; the whole output of run $idB1 is in SelfXService.Requests.log]") -join "`r`n") + "`r`n", $utf8)
# The request log: the whole output of A in an older file, the refusals and the whole output of B in the current file.
[IO.File]::WriteAllText((Join-Path $twoLogs 'SelfXService.Requests.log.2.old'), ((@("$(Stamp 300)  Output of run $idA1 of 'SelfX_Device_SyncTime.ps1' for $sidA`: 120 characters.") +
			@($fullLines | ForEach-Object { "    $_" })) -join "`r`n") + "`r`n", $utf8)
[IO.File]::WriteAllText((Join-Path $twoLogs 'SelfXService.Requests.log'), (@(
			"$(Stamp 200)  [R19] Busy: request for 'SelfX_Device_Restart.ps1' from $sidA ($nameA) refused.",
			"$(Stamp 95)  Output of run $idA2 of 'SelfX_Device_GpUpdate.ps1' for $sidB`: 30 characters.",
			"    b forged output for the run ID of A",
			"$(Stamp 94)  Output of run $idA2 of 'SelfX_Device_Other.ps1' for $sidA`: 30 characters.",
			"    output of another script with the run ID of A",
			"$(Stamp 90)  Output of run $idB1 of 'SelfX_Device_GpUpdate.ps1' for $sidB`: 40 characters.",
			"    b secret 1",
			"    b secret 2",
			"$(Stamp 50)  [R36] Rate limit: request for 'SelfX_Device_Restart.ps1' from $sidA ($nameA) refused: at most 20 System actions per hour.",
			"$(Stamp 49)  [R37] Request for 'SelfX_Device_Restart.ps1' from $nameA refused: the SID of the caller could not be read.",
			"$(Stamp 48)  Output of run $idA1 of 'SelfX_Device_SyncTime.ps1' for -: 10 characters.",
			"    background output") -join "`r`n") + "`r`n", $utf8)
$twoStats = @{}
$twoA = @(Get-SelfXOwnServiceEvents -LogRoot $twoLogs -Sid $sidA -Stats $twoStats)
Assert-Equal (($twoA | ForEach-Object { "$($_.Kind):$($_.RunId):$($_.ReasonCode)" }) -join ';') "Run:$($idA1):;Refused::R19;Run:$($idA2):;Refused::R36" 'F8: both logs and the older files are read, in time order; the busy (R19) and the hourly limit (R36) refusals of A are assigned, the refusal without a SID (R37) is not'
Assert-Equal ($twoA[0].Output -join '|') ($fullLines -join '|') 'F8: the whole output of the request log (older file) replaces the shortened output and the marker of the audit log'
Assert-Equal ($twoA[2].Output -join '|') 'audit line of A' 'F8: an output entry with the run ID of A but the SID of B or another script is never used'
Assert-Equal $twoA[0].StartTime (Stamp 301) 'F8: the start time from the oldest older file of the audit log'
Assert-Equal $twoStats.OldForm 0 'F8: the R37 line is not counted as a line of an older service'
$twoB = @(Get-SelfXOwnServiceEvents -LogRoot $twoLogs -Sid $sidB)
Assert-Equal (($twoB | ForEach-Object { "$($_.RunId):$($_.Output -join '|')" }) -join ';') "$($idB1):b secret 1|b secret 2" 'F8: user B gets the own whole output, nothing of A'
$twoReport = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $twoLogs -Context (New-SelfXPrivacyContext -OwnSid $sidA)
Assert-Equal ($twoReport.Section.Contains('full line 10') -and -not $twoReport.Section.Contains('b secret') -and -not $twoReport.Section.Contains('b forged') -and -not $twoReport.Section.Contains('another script') -and -not $twoReport.Section.Contains('background output')) $true 'F8: the section of A has the whole own output and nothing of B, of another script or of a background run'
Assert-Equal ($twoReport.Section.Contains('refused, reason R36')) $true 'F8: the section of A names the refusal by the hourly limit'

# --- script logs -------------------------------------------------------------------------------------------------------
$pad = ' ' * 49
$scriptLog = @(
	"2026-12-03 10:00:01.000 | Info    |   1234 | [Run $idA1] own line one",
	"2026-12-03 10:00:02.000 | Error   |   1234 | [Run $idA1] own line two",
	"$pad`continuation of line two",
	"2026-12-03 10:00:03.000 | Info    |   1234 | [Run $idB1] line of another user",
	"2026-12-03 10:00:04.000 | Info    |   1234 | [Run XYZ23456] a run number of the alphabet that was not given to this user",
	"2026-12-03 10:00:05.000 | Info    |   1234 | no run id at all",
	"$pad`continuation of a line that is not ours"
) -join "`r`n"
$scriptLogName = "SelfX_Device_CollectLogs_$($now.ToString('yyyy-MM-dd')).log"
[IO.File]::WriteAllText((Join-Path $logRoot $scriptLogName), $scriptLog + "`r`n", $utf8)
$scriptLines = @(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @($idA1))
Assert-Equal $scriptLines.Count 1 'script logs: one run'
Assert-Equal ($scriptLines[0].Lines -join '|') '2026-12-03 10:00:01.000 | Info | own line one|2026-12-03 10:00:02.000 | Error | own line two|    continuation of line two' 'script logs: the own run only, with the continuation line, nothing of B and no foreign run number of the alphabet'
Assert-Equal (@(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @('not-an-id', 'abcdefgh')).Count) 0 'script logs: a run ID that is not in the fixed form is never used'
New-Item -ItemType Directory -Path (Join-Path $logRoot 'Users') -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $logRoot "Users\SelfX_x_$($now.ToString('yyyy-MM-dd')).log"), "2026-12-03 10:00:01.000 | Info    |   1 | [Run $idA1] planted in a user folder`r`n", $utf8)
Assert-Equal ((@(Get-SelfXOwnScriptLogLines -LogRoot $logRoot -RunIds @($idA1))[0].Lines -join '|').Contains('planted')) $false 'script logs: the subfolder Users is never read'

# --- protected log folders ------------------------------------------------------------------------------------------------
Assert-Equal (Test-SelfXProtectedLogFolder -Path $logRoot) $true 'protected folder: SYSTEM, administrators and this account only'
$unsafeLog = New-LogRoot 'UnsafeLog'
Copy-Item -LiteralPath (Join-Path $logRoot 'SelfXService.log') -Destination $unsafeLog
Set-TestLogRights $unsafeLog @{ 'S-1-5-32-545' = 'Write' }
Assert-Equal (Test-SelfXProtectedLogFolder -Path $unsafeLog) $false 'protected folder: a write right for Users (S-1-5-32-545) is not protected'
Set-TestLogRights $unsafeLog @{ 'S-1-5-32-545' = 'ReadAndExecute' }
Assert-Equal (Test-SelfXProtectedLogFolder -Path $unsafeLog) $true 'protected folder: a read right for Users changes nothing'
Set-TestLogRights $unsafeLog @{ 'S-1-1-0' = 'Delete' }
$unsafe = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $unsafeLog -Context (New-SelfXPrivacyContext -OwnSid $sidA)
Assert-Equal ($unsafe.Section.Contains($Script:SelfXOwnUnsafeLine) -and -not $unsafe.Section.Contains($idA1)) $true 'protected folder: a log folder in which Everyone may delete is not read, a fixed line says so'
Set-TestLogRights $unsafeLog
$unsafeRuns = Join-Path $unsafeLog 'Runs'
$null = New-Item -ItemType Directory -Path $unsafeRuns
$null = New-RunFile -Id $idA1 -Sid $sidA -Folder $unsafeRuns -Output @('run output in an unsafe folder')
Add-TestRule $unsafeRuns 'S-1-5-32-545' 'Modify'
$unsafe = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $unsafeLog -Context (New-SelfXPrivacyContext -OwnSid $sidA)
Assert-Equal ($unsafe.Section.Contains('run output in an unsafe folder')) $false 'protected folder: Logs\Runs that Users may change is not read'
Assert-Equal ($unsafe.Section.Contains($idA1)) $true 'protected folder: the service log of the protected log folder is still read'

# --- the whole section --------------------------------------------------------------------------------------------------
$fields = @{ Version = '3.1.5'; WindowsBuild = '26200.4652'; Mode = 'Client'; TrustMode = 'Hash' }
$actions = @{ 'SelfX_Device_CollectLogs.ps1' = [string[]]@('Q_Device_SendLogs', 'D_Device_SendLogs') }
$context = New-SelfXPrivacyContext -OwnSid $sidA -AccountNames @($nameA, 'jsample') -ComputerNames @('PC12345') -ProfileNames @('jsample') -DomainNames @('CONTOSO')
$report = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $logRoot -Context $context -Fields $fields -ScriptActions $actions -ExcludeRunId $idA2
$section = $report.Section
Assert-Equal ($section.Contains('hunter2') -or $section.Contains('10.1.2.3') -or $section.Contains('jsample') -or $section.Contains('C:\Users')) $false 'section: no secret, address, account or profile path'
Assert-Equal ($section.Contains('password=<secret>') -and $section.Contains('%USERPROFILE%\x on <ip>') -and $section.Contains('an error line')) $true 'section: the filter ran on the out and err lines of the run file and the service log'
Assert-Equal ($section.Contains($idB1) -or $section.Contains('jdoe') -or $section.Contains('b private output') -or $section.Contains($idBg) -or $section.Contains('HealthStatus.ps1') -or $section.Contains('status check of A')) $false 'section: nothing of user B, no background run, no status check'
Assert-Equal ($section.Contains($idForged) -or $section.Contains('Forged.ps1') -or $section.Contains('XYZ23456') -or $section.Contains('planted')) $false 'section: no forged name, no foreign run number, no planted log'
Assert-Equal ($section.Contains($idA2)) $false 'section: the run that is running now (ExcludeRunId) is left out'
Assert-Equal ($section.Contains($idA1) -and $section.Contains('own line one')) $true 'section: the own run with the line of the script log'
Assert-Equal ($section.Contains($Script:SelfXOwnOldLinesLine)) $true 'section: a fixed line says that lines without SID are not assigned'
Assert-Equal ($report.Source) 'run files' 'section: the source is the run files when the debug mode kept them'
$noDebug = New-LogRoot 'NoDebug'
Copy-Item -LiteralPath (Join-Path $logRoot 'SelfXService.log') -Destination $noDebug
$noRuns = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $noDebug -Context (New-SelfXPrivacyContext -OwnSid $sidA) -Fields $fields -ScriptActions $actions
Assert-Equal $noRuns.Source 'service log' 'without the debug mode: the end lines of the service log are the source'
Assert-Equal ($noRuns.Section.Contains($idA1) -and $noRuns.Section.Contains('(none; the debug mode is off')) $true 'without the debug mode: the actions are listed, the run file part says none'

# --- the problem report -------------------------------------------------------------------------------------------------
Assert-Equal (Select-SelfXProblemRun -Events $events).Result 'TIMEOUT' 'problem report: the newest failed action is chosen (the time-out)'
$events2 = @($events | Where-Object { $_.Result -ne 'TIMEOUT' -and $_.Kind -ne 'Refused' })
Assert-Equal (Select-SelfXProblemRun -Events $events2).RunId $idA1 'problem report: the newest failed one before a later success'
Assert-Equal (Select-SelfXProblemRun -Events @(@($events2 | Where-Object { $_.ExitCode -eq 0 }))).RunId $idA2 'problem report: no failure, then the newest action'
Assert-Equal ($null -eq (Select-SelfXProblemRun -Events @())) $true 'problem report: none when there is no action'
Assert-Equal ($noRuns.ProblemReport.Contains('- Exit code: timeout') -and $noRuns.ProblemReport.Contains("- Run ID: $idA2")) $true 'problem report: the chosen action of the service log'
Assert-Equal ($noRuns.ProblemReport.Contains($Script:SelfXOwnRuleLine)) $true 'problem report: the rule is said in a fixed line'
foreach ($label in 'SelfX version: 3.1.5', 'Windows build: 26200.4652', 'Mode: Client', 'Trust mode: Hash', 'Action IDs (all catalogue entries that start this script): ', 'Script: ', 'Exit code: ', 'Run ID: ', 'Reason code: ', 'Started: ', 'Ended: ') {
	Assert-Equal ($noRuns.ProblemReport.Contains("- $label")) $true "problem report: field '$label'"
}
# Only run files (no service log): the same rule, the newest failure and not the newest run.
$onlyRuns = New-LogRoot 'OnlyRuns'
$onlyRunsFolder = Join-Path $onlyRuns 'Runs'
$null = New-Item -ItemType Directory -Path $onlyRunsFolder
$null = New-RunFile -Id 'ABCDEFGH' -Sid $sidA -Result 'DONE 7' -Folder $onlyRunsFolder -Stamp '20261203T090000Z' -Ended '2026-12-03 09:00:05.000' -Output @('the failure')
$null = New-RunFile -Id 'JKMNPQRS' -Sid $sidA -Result 'DONE 0' -Folder $onlyRunsFolder -Stamp '20261203T100000Z' -Ended '2026-12-03 10:00:05.000' -Output @('the success')
$null = New-RunFile -Id 'HJKMNPQR' -Sid $sidA -Result 'DONE 9' -ScriptName 'HealthStatus.ps1' -Folder $onlyRunsFolder -Stamp '20261203T110000Z' -Ended '2026-12-03 11:00:05.000'
$only = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $onlyRuns -Context (New-SelfXPrivacyContext -OwnSid $sidA) -Fields $fields
Assert-Equal ($only.ProblemReport.Contains('- Run ID: ABCDEFGH') -and $only.ProblemReport.Contains('- Exit code: 7') -and $only.ProblemReport.Contains('    the failure') -and $only.ProblemReport.Contains('\(UTC\)')) $true 'problem report: with run files only, the newest failure (not the newest run, not a status check)'
# A run file without output: the problem report takes the output below the end line and the script log lines.
$emptyRun = New-LogRoot 'EmptyRun'
$emptyLog = @(
	"$(Stamp 400)  Start 'SelfX_Device_CollectLogs.ps1' for $sidA requested by $nameA (timeout 900 s, run $idA1).",
	"$(Stamp 399)  End 'SelfX_Device_CollectLogs.ps1' for $sidA requested by $nameA`: DONE 3 after 9 s (run $idA1, process start 5 ms, run time 9000 ms).",
	"    step one"
) -join "`r`n"
[IO.File]::WriteAllText((Join-Path $emptyRun 'SelfXService.log'), $emptyLog + "`r`n", $utf8)
Copy-Item -LiteralPath (Join-Path $logRoot $scriptLogName) -Destination $emptyRun
$emptyRunFolder = Join-Path $emptyRun 'Runs'
$null = New-Item -ItemType Directory -Path $emptyRunFolder
$null = New-RunFile -Id $idA1 -Sid $sidA -Result 'DONE 3' -ScriptName 'SelfX_Device_CollectLogs.ps1' -Folder $emptyRunFolder
$fallback = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $emptyRun -Context (New-SelfXPrivacyContext -OwnSid $sidA) -Fields $fields
Assert-Equal ($fallback.ProblemReport.Contains("- Run ID: $idA1") -and $fallback.ProblemReport.Contains('own line one') -and $fallback.ProblemReport.Contains('    step one')) $true 'problem report: a run file without output falls back to the script log and the output in the service log'
# The lines are cut to 80 before they are filtered: SIDs in the dropped lines take no number.
$cutRun = New-LogRoot 'CutRun'
$cutRunFolder = Join-Path $cutRun 'Runs'
$null = New-Item -ItemType Directory -Path $cutRunFolder
$sidOutput = @(1..120 | ForEach-Object { 'user S-1-5-21-1111111111-2222222222-3333333333-{0}' -f (5000 + $_) }) + @('last S-1-5-21-1111111111-2222222222-3333333333-9999')
$null = New-RunFile -Id 'ABCDEFGH' -Sid $sidA -Result 'DONE 1' -Folder $cutRunFolder -Output $sidOutput
$cut = Get-SelfXOwnRunsReport -Sid $sidA -LogRoot $cutRun -Context (New-SelfXPrivacyContext -OwnSid $sidA) -Fields $fields
Assert-Equal ($cut.ProblemReport.Contains('    last User-81')) $true 'problem report: the 80 lines are cut before the filter (the last SID is User-81, not a higher number)'

$fixed = New-SelfXProblemReport -Fields @{ Version = '3.1.5'; WindowsBuild = '26200.1'; Mode = 'Client'; TrustMode = 'Hash'; ActionId = 'Q_Device_SendLogs, D_Device_SendLogs'; Script = 'SelfX_Device_CollectLogs.ps1'; ExitCode = '3'; RunId = $idA1; ReasonCode = ''; Started = '2026-12-03 10:00:00 (local)'; Ended = '2026-12-03 10:00:09 (local)' } -Lines @('one', 'two')
Assert-Equal ($fixed.Contains('- Action IDs (all catalogue entries that start this script): Q\_Device\_SendLogs, D\_Device\_SendLogs') -and $fixed.Contains("- Run ID: $idA1") -and $fixed.Contains('- Exit code: 3')) $true 'problem report: the fields with their values (Markdown marks escaped)'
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
$blockLines = @($mdLines[($heading + 1)..($mdLines.Count - 1)] | Where-Object { $_ -ne '' })
Assert-Equal $blockLines.Count $evil.Count 'markdown: every line of the log is one line of the block'
Assert-Equal (@($blockLines | Where-Object { -not $_.StartsWith('    ') }).Count) 0 'markdown: every line of the log is indented by four spaces (an indented code block)'
Assert-Equal ($mdLines[$heading + 1]) '' 'markdown: a blank line starts the block'
Assert-Equal (@($mdLines[0..$heading] | Where-Object { $_ -match '^#' }).Count) 2 'markdown: only the two fixed headings of the report'
$escaped = ConvertTo-SelfXMarkdownField '<img src=x onerror=1> [a](b) # c `d` *e* _f_ | g ! h & i {j} ~k~'
Assert-Equal ($escaped -match '(?<!\\)[\[\]()`<>*_|#!{}~]') $false 'markdown: a field value has no unescaped mark and no raw < or >'
Assert-Equal ($escaped.Contains('&lt;img') -and $escaped.Contains('&amp;')) $true 'markdown: < and & become entities'
Assert-Equal (ConvertTo-SelfXMarkdownField ("a`r`nb" + [char]0x2028 + "c")) 'a b c' 'markdown: a value is one line'
Assert-Equal ((ConvertTo-SelfXMarkdownField ('x' * 500)).Length) 200 'markdown: a value is cut at 200 characters'
$badReport = New-SelfXProblemReport -Fields @{ Version = '1 <b>x</b>'; WindowsBuild = '[a](b)'; Mode = 'x'; TrustMode = '`'; ActionId = "A`n# Heading"; Script = '../x.ps1'; ExitCode = 'x'; RunId = 'abc'; ReasonCode = 'R1'; Started = '<x>'; Ended = "`n" } -Lines @()
Assert-Equal (@($badReport -split "`r`n" | Where-Object { $_ -match '^#' }).Count) 2 'markdown: a field value cannot add a heading'
Assert-Equal ($badReport.Contains('<') -or $badReport.Contains('[a]')) $false 'markdown: a field value that does not have the fixed form becomes unknown'

# --- static checks ---------------------------------------------------------------------------------------------------------
$text = [IO.File]::ReadAllText((Join-Path $sources 'SelfXOwnRuns.ps1'))
Assert-Equal ($text -match 'Add-Type|Invoke-Expression|Start-Process|\bpickle\b') $false 'static: no Add-Type, no Invoke-Expression, no process start'
Assert-Equal ($text -match 'Write-SelfXLog') $false 'static: the functions write no log'
Assert-Equal ($text -match 'UserName') $false 'static: no account name decides which action belongs to the user'
Assert-Equal ($text.Contains("'S-1-5-18', 'S-1-5-32-544'")) $true 'static: the writers of the log folders by SID'
$collector = [IO.File]::ReadAllText((Join-Path $sources 'Scripts_to_run\SelfX_Device_CollectLogs.ps1'))
Assert-Equal ($collector.Contains('if ($userActions -and $userView) { $ownSection = $userActions.Section }')) $true 'collector: Own-Actions.txt only for a normal user'

foreach ($link in @($junction, $junctionLog, $dirLink)) { if (Test-Path -LiteralPath $link) { (Get-Item -LiteralPath $link -Force).Delete() } }
if ($symlinkMade) { (Get-Item -LiteralPath $fileLink -Force).Delete() }
Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
