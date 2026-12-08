<#
.SYNOPSIS
    Tests the session report of a terminal server (Sources\SessionReport.ps1, Sources\Scripts_to_run\SelfX_Device_CollectSessionLogs.ps1):
    the package holds only data of the own account and the own session, the list of read sources fits a whitelist, nothing of another
    user, of the machine or of the service is read, the privacy filter runs over the whole package, the limits hold, and the file is
    written safely.

.DESCRIPTION
    Works in a temporary folder with invented data (two accounts, machine logs, run logs, service log); nothing of the device is changed
    and the service is not called. The system information is replaced by a stub that records how it was asked for. The test folders and
    files get the test account as owner, so the result does not depend on who owns a new file (an elevated CI runner). A junction needs
    no administrator right; a symbolic file link is tried and reported as skipped when the account may not create one.

.NOTES
    Name    : Test-SessionLogs.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.7

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-04  fubu2k               New (R8b): whitelist of read sources, other SID / machine logs / Runs / service log / Reports not in the
                                              package, no pipe request, filter over the package, limits, CreateNew, cleanup, links, Base64 name
    3.1.1    2026-12-04  fubu2k               R8b-R: tooltip, file limit with the found number, filter budget (newest first), exit code of the missing folder,
                                              file changed after the selection (owner at the handle), no empty catch, Base64 name of all 24 languages,
                                              Device line of the overview; the .. path out of the own folder is built as one child path
    3.1.2    2026-12-04  fubu2k               R5b: the places of the user log by mode (mock of the product type): terminal server = profile folder first, client = Logs\Users first; a link as the profile folder
    3.1.3    2026-12-04  fubu2k               R5b-R: SelfX above the profile folder is a junction: no entry of the profile folder
    3.1.4    2026-12-06  fubu2k               The session report reads through the check of the device logs report (Open-SelfXOwnLogFile): attributes always
                                              at the handle, the same fixed reasons (static)
    3.1.5    2026-12-06  fubu2k               Ticket path of the session report: Send-SelfXSessionReport passes Cc to Outlook and to the mailto fallback, an
                                              invalid Cc is left out; the window uses the ticket subject, the head of a ticket and the Cc of the target
                                              only with the ticket on (static); without the ticket the subject starts with [SelfX] (static)
    3.1.6    2026-12-06  fubu2k               Ticket path test: the owner of the test file comes from a stub (elevated runner); a report of another owner is not taken
    3.1.7    2026-12-08  fubu2k               The folder of the user logs is ProgramData\SelfXService\Logs\Users
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:skipped = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -cne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
function Assert-Throws([scriptblock]$Action, $Message) {
	$script:checks++
	$threw = $false
	try { & $Action | Out-Null } catch { $threw = $true }
	if (-not $threw) { $script:errors.Add("$Message : expected an error, nothing was thrown.") }
}

$sources = Join-Path $PSScriptRoot 'Sources'
$collectPath = Join-Path $sources 'Scripts_to_run\SelfX_Device_CollectSessionLogs.ps1'
. (Join-Path $sources 'SelfXPrivacy.ps1')
. (Join-Path $sources 'SelfXEnvironment.ps1')
# R5b: the mode comes from Windows; the test sets the product type (WinNT = client, ServerNT = terminal server) and never reads the real one.
$script:productType = 'WinNT'
function Get-SelfXWindowsProductType { $script:productType }
. (Join-Path $sources 'SupportReport.ps1')
. (Join-Path $sources 'SessionReport.ps1')
. $collectPath   # dot-sourcing only defines the functions

# Stubs: logging, the system information (records the call), the text of the items, the pipe (must never be called).
function Write-SelfXLog { param($Message, $Level) }
$script:infoCalls = New-Object System.Collections.Generic.List[string]
$script:pipeCalled = $false
function Get-SelfXSystemInfo {
	param([switch]$TerminalServer, $ServerRows, [switch]$Verbose2)
	$script:infoCalls.Add(("TerminalServer={0};ServerRows={1}" -f [bool]$TerminalServer, $ServerRows))
	$rows = @([pscustomobject]@{ Name = 'Network'; Value = 'address 10.1.2.3 token Bearer abcdefgh12345678' }, [pscustomobject]@{ Name = 'Disk'; Value = 'C: 120 GB free' })
	if ($ServerRows -ne $false) { $rows += [pscustomobject]@{ Name = 'Server hardware'; Value = 'ServerRowMark' } }
	return $rows
}
function ConvertTo-SelfXSystemInfoText { param($Items) return (($Items | ForEach-Object { "$($_.Name): $($_.Value)" }) -join "`r`n") }
function Send-SelfXServiceRequest { $script:pipeCalled = $true; throw 'The service must not be called.' }

$me = [Security.Principal.WindowsIdentity]::GetCurrent().User
$sid = $me.Value
$account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$otherSid = 'S-1-5-21-1111111111-2222222222-3333333333-1002'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXSessionLogs-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $temp
$utf8 = New-Object System.Text.UTF8Encoding($false)

# The test account owns what the test creates (an elevated account would otherwise own new files as the administrators group).
function Set-TestOwner([string]$Path) {
	$item = Get-Item -LiteralPath $Path -Force
	if ($PSVersionTable.PSEdition -eq 'Core') {
		$acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($item, [System.Security.AccessControl.AccessControlSections]::Owner)
		$acl.SetOwner($me)
		[System.IO.FileSystemAclExtensions]::SetAccessControl($item, $acl)
	} else {
		$acl = $item.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Owner)
		$acl.SetOwner($me)
		$item.SetAccessControl($acl)
	}
}
function New-TestFolder([string]$Path) { $null = New-Item -ItemType Directory -Path $Path -Force; Set-TestOwner $Path; return $Path }
function New-TestFile([string]$Path, [string]$Text, [int]$AgeDays = 0) {
	[IO.File]::WriteAllText($Path, $Text, $utf8)
	Set-TestOwner $Path
	if ($AgeDays) { (Get-Item -LiteralPath $Path).LastWriteTime = (Get-Date).AddDays(-$AgeDays) }
}
function Read-ZipTexts([string]$Path) {
	Add-Type -AssemblyName System.IO.Compression.FileSystem
	$result = [ordered]@{}
	$zip = [IO.Compression.ZipFile]::OpenRead($Path)
	try {
		foreach ($entry in $zip.Entries) {
			$reader = New-Object IO.StreamReader($entry.Open(), $utf8)
			try { $result[$entry.FullName] = $reader.ReadToEnd() } finally { $reader.Dispose() }
		}
	} finally { $zip.Dispose() }
	return $result
}
function Get-AllText($Texts) { return (($Texts.Values | ForEach-Object { $_ }) -join "`n") }

try {
	# --- static: the script and the library never reach for the service, events, other logs or a shell ------------------------------
	$forbiddenCommands = @('Send-SelfXServiceRequest', 'Get-WinEvent', 'Get-EventLog', 'Invoke-Expression', 'iex', 'Invoke-Command', 'Start-Process', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Import-Clixml')
	foreach ($file in @($collectPath, (Join-Path $sources 'SessionReport.ps1'))) {
		$tokens = $null; $parseErrors = $null
		$ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$parseErrors)
		$leaf = Split-Path -Leaf $file
		Assert-Equal @($parseErrors).Count 0 "static: $leaf parses"
		$commands = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ })
		foreach ($bad in $forbiddenCommands) { Assert-Equal (@($commands | Where-Object { $_ -eq $bad }).Count) 0 "static: $leaf does not call $bad" }
		$strings = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true) | ForEach-Object { $_.Value })
		# The folder of the user logs is the one allowed text with SelfXService; every other one (service log, other folders) fails.
		Assert-Equal (@($strings | Where-Object { ($_ -cne 'SelfXService\Logs\Users') -and ($_ -match 'Pipe|SelfXService|\\Runs|Reports') }).Count) 0 "static: $leaf names no pipe, service log, Runs or Reports folder"
		$types = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.TypeExpressionAst] -or $n -is [System.Management.Automation.Language.TypeConstraintAst] }, $true) | ForEach-Object { $_.TypeName.FullName })
		Assert-Equal (@($types | Where-Object { $_ -match 'Pipes|Eventing|EventLog|Diagnostics\.Process\b' -and $_ -notmatch '^System\.Diagnostics\.Process$|^Diagnostics\.Process$' }).Count) 0 "static: $leaf uses no pipe or event log type"
	}

	# --- limits as agreed --------------------------------------------------------------------------------------------------------
	Assert-Equal $Script:SelfXSessionMaxLogBytes 1MB 'limit: 1 MB per log'
	Assert-Equal $Script:SelfXSessionMaxTotalBytes 10MB 'limit: 10 MB in total'
	Assert-Equal $Script:SelfXSessionMaxFiles 40 'limit: 40 files'

	# --- the folders of the test: machine logs, other account, own account ----------------------------------------------------------
	$logsRoot = New-TestFolder (Join-Path $temp 'Logs')
	$usersRoot = New-TestFolder (Join-Path $logsRoot 'Users')
	$ownFolder = New-TestFolder (Join-Path $usersRoot $sid)
	$otherFolder = New-TestFolder (Join-Path $usersRoot $otherSid)
	$runsFolder = New-TestFolder (Join-Path $logsRoot 'Runs')
	$reportsOther = New-TestFolder (Join-Path (New-TestFolder (Join-Path $logsRoot 'Reports')) $otherSid)
	$localRoot = Join-Path $temp 'LocalLogs'   # does not exist: the fallback has nothing
	$codeRoot = New-TestFolder (Join-Path $temp 'Code')
	$out = New-TestFolder (Join-Path $temp 'Out')
	New-TestFile (Join-Path $codeRoot 'SelfX.Code.json') '{"ToolVersion":"9.9.9"}'
	$configPath = Join-Path $codeRoot 'Tool_Config.xml'
	New-TestFile $configPath '<GUI_Config><DeviceLogs_Days>7</DeviceLogs_Days></GUI_Config>'

	New-TestFile (Join-Path $ownFolder 'Self_X-2026-12-04.log') ("own line one`r`nlogin password=hunter2 ok`r`nIP 192.168.1.77 mac 00:1A:2B:3C:4D:5E`r`naccount $account sid $sid`r`nmail sam.sample@corp.contoso.com`r`nown line last")
	New-TestFile (Join-Path $ownFolder 'Tray-2026-12-04.log') 'tray line'
	New-TestFile (Join-Path $ownFolder 'notes.txt') 'OTHERMARK-not-a-log'
	New-TestFile (Join-Path $ownFolder 'evil;name.log') 'OTHERMARK-bad-name'
	New-TestFile (Join-Path $ownFolder 'old.log') 'OTHERMARK-too-old' 30
	New-TestFile (Join-Path $otherFolder 'Self_X-2026-12-04.log') 'OTHERMARK-other-user'
	New-TestFile (Join-Path $logsRoot 'SelfXService.log') 'OTHERMARK-service-log'
	New-TestFile (Join-Path $logsRoot 'Machine.log') 'OTHERMARK-machine-log'
	New-TestFile (Join-Path $runsFolder 'run-1.log') 'OTHERMARK-run-log'
	New-TestFile (Join-Path $reportsOther 'report.log') 'OTHERMARK-report-of-other'

	# --- end to end: the script function (zip) ----------------------------------------------------------------------------------
	$script:infoCalls.Clear()
	$result = @(Invoke-SelfXSessionLogs -CodeRoot $codeRoot -ReportFolder $out -UsersRoot $usersRoot -LocalRoot $localRoot -ConfigPath $configPath)
	Assert-Equal ([int]($result | Select-Object -Last 1)) 0 'run: exit code 0'
	$zips = @(Get-ChildItem -LiteralPath $out -Filter 'SessionLogs-*.zip')
	Assert-Equal $zips.Count 1 'run: one zip file'
	Assert-Equal ($zips[0].Name -cmatch '^SessionLogs-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.zip\z') $true 'run: the file name has the agreed form'
	$texts = Read-ZipTexts $zips[0].FullName
	$names = @($texts.Keys | Sort-Object)
	Assert-Equal ($names -join '|') ((@('SelfX-Logs\User\Self_X-2026-12-04.log', 'SelfX-Logs\User\Tray-2026-12-04.log', 'SelfX-Session\Overview.txt') | Sort-Object) -join '|') 'run: only the overview and the two own logs are in the package'
	$all = Get-AllText $texts
	Assert-Equal ($all -match 'OTHERMARK') $false 'leak: nothing of another account, the machine, Runs, the service log or Reports is in the package'
	Assert-Equal ($all.Contains('own line one') -and $all.Contains('own line last')) $true 'run: the own log text is in the package'
	Assert-Equal ($texts['SelfX-Session\Overview.txt'] -match '9\.9\.9') $true 'run: the SelfX version is in the overview'
	Assert-Equal ($texts['SelfX-Session\Overview.txt'] -match 'System information of the session') $true 'run: the system information is in the overview'
	Assert-Equal $script:pipeCalled $false 'run: the service was not called'
	Assert-Equal ($script:infoCalls -join ';') 'TerminalServer=True;ServerRows=False' 'run: the system information is asked for the session without server rows'

	# The list of read sources against a whitelist.
	$read = @(Get-SelfXSessionReadLog)
	$ownLogPattern = '^Log:' + [regex]::Escape((Join-Path $usersRoot $sid)) + '\\[A-Za-z0-9_. -]{1,120}\.log$'
	$allowed = @(
		$ownLogPattern,
		'^Version:' + [regex]::Escape((Join-Path $codeRoot 'SelfX.Code.json')) + '$',
		'^Config:' + [regex]::Escape($configPath) + '$',
		'^Registry:HKLM:\\SYSTEM\\CurrentControlSet\\Control\\ProductOptions\\ProductType$',
		'^Registry:HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion$',
		'^SystemInfo:Get-SelfXSystemInfo -TerminalServer -ServerRows \$false$'
	)
	$notAllowed = @($read | Where-Object { $line = $_; -not (@($allowed | Where-Object { $line -imatch $_ }).Count) })
	Assert-Equal ($notAllowed -join ' || ') '' 'whitelist: every read source is on the list'
	Assert-Equal (@($read | Where-Object { $_ -like 'Log:*' }).Count) 2 'whitelist: exactly the two own logs were read'
	Assert-Equal (@($read | Where-Object { $_ -imatch 'OTHERMARK|Runs|SelfXService|Machine|Reports|Events' }).Count) 0 'whitelist: no machine, run, service or report source'

	# The privacy filter over the whole package.
	Assert-Equal ($all -match 'hunter2') $false 'filter: the password of the log is gone'
	Assert-Equal ($all.Contains('192.168.1.77')) $false 'filter: the IP address of the log is gone'
	Assert-Equal ($all.Contains('00:1A:2B:3C:4D:5E')) $false 'filter: the MAC address of the log is gone'
	Assert-Equal ($all.Contains($sid)) $false 'filter: the SID of the account is gone'
	Assert-Equal ($all.Contains($account)) $false 'filter: the account name is gone'
	Assert-Equal ($all.Contains('sam.sample@corp.contoso.com')) $false 'filter: the e-mail address is gone'
	Assert-Equal ($all.Contains('<secret>')) $true 'filter: the secret is replaced by a marker'
	Assert-Equal ($texts['SelfX-Session\Overview.txt'].Contains('10.1.2.3')) $false 'filter: the IP address of the system information is gone'
	Assert-Equal ($texts['SelfX-Session\Overview.txt'].Contains('abcdefgh12345678')) $false 'filter: the token of the system information is gone'

	# --- end to end: .txt with DeviceLogs_Compress = False, and a second run keeps the first file --------------------------------------
	$outTxt = New-TestFolder (Join-Path $temp 'OutTxt')
	$configTxt = Join-Path $codeRoot 'Tool_Config_txt.xml'
	New-TestFile $configTxt '<GUI_Config><DeviceLogs_Compress>False</DeviceLogs_Compress></GUI_Config>'
	$resultTxt = @(Invoke-SelfXSessionLogs -CodeRoot $codeRoot -ReportFolder $outTxt -UsersRoot $usersRoot -LocalRoot $localRoot -ConfigPath $configTxt)
	Assert-Equal ([int]($resultTxt | Select-Object -Last 1)) 0 'txt: exit code 0'
	$txtFiles = @(Get-ChildItem -LiteralPath $outTxt -Filter 'SessionLogs-*.txt')
	Assert-Equal $txtFiles.Count 1 'txt: one text file'
	$txt = [IO.File]::ReadAllText($txtFiles[0].FullName)
	Assert-Equal ($txt -match 'OTHERMARK|hunter2') $false 'txt: nothing of another account, no secret'
	Assert-Equal ($txt.Contains('own line one')) $true 'txt: the own log text is in the file'

	# An unusable configuration (DTD) gives the defaults and no error.
	$configDtd = Join-Path $codeRoot 'Tool_Config_dtd.xml'
	New-TestFile $configDtd '<!DOCTYPE x [<!ENTITY e "boom">]><GUI_Config><DeviceLogs_Days>&e;</DeviceLogs_Days></GUI_Config>'
	Assert-Equal (Get-SelfXSessionConfigValue -ConfigPath $configDtd -Name 'DeviceLogs_Days' -Default '7') '7' 'config: a DTD is not processed, the default is used'
	Assert-Equal (Get-SelfXSessionConfigValue -ConfigPath (Join-Path $codeRoot 'missing.xml') -Name 'DeviceLogs_Days' -Default '7') '7' 'config: a missing file gives the default'

	# --- the selection: own folder, names, age, owner, links ---------------------------------------------------------------------------
	$selection = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localRoot -Sid $sid).Files)
	Assert-Equal (($selection | ForEach-Object { Split-Path -Leaf $_.Path }) -join '|') 'Self_X-2026-12-04.log|Tray-2026-12-04.log' 'selection: only own, plain, recent .log files'
	$foreignOwner = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localRoot -Sid $otherSid).Files)
	Assert-Equal $foreignOwner.Count 0 'selection: files that the own SID does not own are not added (owner check)'
	$missingSid = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localRoot -Sid 'S-1-5-21-9-9-9-9').Files)
	Assert-Equal $missingSid.Count 0 'selection: no folder of the SID gives nothing'

	# Fallback: the local folder only when the own folder in ProgramData has no log.
	$usersEmpty = New-TestFolder (Join-Path $temp 'UsersEmpty')
	$null = New-TestFolder (Join-Path $usersEmpty $sid)
	$localOk = New-TestFolder (Join-Path $temp 'LocalOk')
	New-TestFile (Join-Path $localOk 'Local.log') 'local line'
	$fallback = @((Get-SelfXSessionLogSelection -UsersRoot $usersEmpty -LocalRoot $localOk -Sid $sid).Files)
	Assert-Equal (($fallback | ForEach-Object { $_.Entry }) -join '|') 'SelfX-Logs\Local\Local.log' 'selection: the local folder is used when the own folder has none'
	$noFallback = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localOk -Sid $sid).Files)
	Assert-Equal (@($noFallback | Where-Object { $_.Entry -like '*Local*' }).Count) 0 'selection: the local folder is not added when the own folder has logs'

	# R5b (T6): the places in the order of the mode. Terminal server: the folder in the profile first, Logs\Users only when it has none.
	$noLocal = Join-Path $temp 'NoLocalAtAll'
	foreach ($type in 'ServerNT', 'LanmanNT', '') {
		$script:productType = $type
		$tsBoth = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localOk -Sid $sid).Files)
		Assert-Equal (($tsBoth | ForEach-Object { $_.Entry }) -join '|') 'SelfX-Logs\Local\Local.log' "selection (product type '$type'): the profile folder first, Logs\Users is not added when it has logs"
		$tsUsers = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $noLocal -Sid $sid).Files)
		Assert-Equal (@($tsUsers | Where-Object { $_.Entry -like 'SelfX-Logs\User\*' }).Count -gt 0 -and @($tsUsers | Where-Object { $_.Entry -like '*Local*' }).Count -eq 0) $true "selection (product type '$type'): Logs\Users is used when the profile folder has none"
	}
	$script:productType = 'ServerNT'
	$tsJunction = Join-Path $temp 'LocalJunctionTs'
	New-Item -ItemType Junction -Path $tsJunction -Target $localOk | Out-Null
	$tsViaLink = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $tsJunction -Sid $sid).Files)
	Assert-Equal (@($tsViaLink | Where-Object { $_.Entry -like '*Local*' }).Count) 0 'selection (terminal server): a junction as the profile folder is not read; Logs\Users is used'
	[IO.Directory]::Delete($tsJunction)
	$tsClientMode = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localOk -Sid $sid -Mode Client).Files)
	Assert-Equal (@($tsClientMode | Where-Object { $_.Entry -like '*Local*' }).Count) 0 'selection: an explicit Mode Client wins over the product type'
	$script:productType = 'WinNT'
	$clientBoth = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localOk -Sid $sid).Files)
	Assert-Equal (@($clientBoth | Where-Object { $_.Entry -like '*Local*' }).Count) 0 'selection (client): Logs\Users first, as before'

	# A junction as the own folder gives nothing (the target is not read).
	$junctionUsers = New-TestFolder (Join-Path $temp 'UsersJunction')
	$junction = Join-Path $junctionUsers $sid
	New-Item -ItemType Junction -Path $junction -Target $otherFolder | Out-Null
	$viaJunction = @((Get-SelfXSessionLogSelection -UsersRoot $junctionUsers -LocalRoot (Join-Path $temp 'Nothing') -Sid $sid).Files)
	Assert-Equal $viaJunction.Count 0 'links: a junction as the folder of the SID gives nothing'
	[IO.Directory]::Delete($junction)
	# A junction as the local folder gives nothing.
	$junctionLocal = Join-Path $temp 'LocalJunction'
	New-Item -ItemType Junction -Path $junctionLocal -Target $localOk | Out-Null
	Assert-Equal @(Get-SelfXSessionLocalLogFiles -Folder $junctionLocal -Sid $sid).Count 0 'links: a junction as the local folder gives nothing'
	[IO.Directory]::Delete($junctionLocal)
	# R5b-R (R8): the folder SelfX above Logs is a junction: the reader refuses the profile folder, like the writer (SelfXLog.ps1).
	$parentLinkBase = New-TestFolder (Join-Path $temp 'ParentLinkProfile')
	$parentLinkTarget = New-TestFolder (Join-Path $temp 'ParentLinkTarget')
	$parentLinkLogs = New-TestFolder (Join-Path $parentLinkTarget 'Logs')
	New-TestFile (Join-Path $parentLinkLogs 'Local.log') 'local log through a link'
	$parentLinkSelfX = Join-Path $parentLinkBase 'SelfX'
	New-Item -ItemType Junction -Path $parentLinkSelfX -Target $parentLinkTarget | Out-Null
	try {
		Assert-Equal @(Get-SelfXSessionLocalLogFiles -Folder (Join-Path $parentLinkSelfX 'Logs') -Sid $sid).Count 0 'links: SelfX above the local folder is a junction: nothing is read'
		$parentLinkSelection = @((Get-SelfXSessionLogSelection -UsersRoot (Join-Path $temp 'Nothing') -LocalRoot (Join-Path $parentLinkSelfX 'Logs') -Sid $sid -Mode TerminalServer).Files)
		Assert-Equal (@($parentLinkSelection | Where-Object { $_.Entry -like '*Local*' }).Count) 0 'selection (terminal server): SelfX as a junction gives no entry of the profile folder'
	} finally { [IO.Directory]::Delete($parentLinkSelfX) }

	# A symbolic file link in the own folder is skipped, when the account may create one.
	$linkTarget = Join-Path $otherFolder 'Self_X-2026-12-04.log'
	$linkPath = Join-Path $ownFolder 'Link.log'
	$linkCreated = $false
	try { New-Item -ItemType SymbolicLink -Path $linkPath -Target $linkTarget -ErrorAction Stop | Out-Null; $linkCreated = $true } catch { $script:skipped++ }
	if ($linkCreated) {
		$withLink = @((Get-SelfXSessionLogSelection -UsersRoot $usersRoot -LocalRoot $localRoot -Sid $sid).Files)
		Assert-Equal (@($withLink | Where-Object { (Split-Path -Leaf $_.Path) -eq 'Link.log' }).Count) 0 'links: a symbolic file link is not added'
		Assert-Throws { Read-SelfXSessionLog -Path $linkPath -AllowedRoots @($ownFolder) } 'links: a symbolic file link is not read'
		Remove-Item -LiteralPath $linkPath -Force
	}

	# --- Read-SelfXSessionLog: only below the allowed roots ---------------------------------------------------------------------------
	$ownLog = Join-Path $ownFolder 'Self_X-2026-12-04.log'
	Clear-SelfXSessionReadLog
	Assert-Equal ((Read-SelfXSessionLog -Path $ownLog -AllowedRoots @($ownFolder)).Contains('own line one')) $true 'read: a log below the allowed folder is read'
	Assert-Equal (@(Get-SelfXSessionReadLog).Count) 1 'read: the read is registered'
	Clear-SelfXSessionReadLog
	Assert-Throws { Read-SelfXSessionLog -Path (Join-Path $otherFolder 'Self_X-2026-12-04.log') -AllowedRoots @($ownFolder) } 'read: the log of another SID is refused'
	Assert-Throws { Read-SelfXSessionLog -Path (Join-Path $ownFolder ('..\' + $otherSid + '\Self_X-2026-12-04.log')) -AllowedRoots @($ownFolder) } 'read: a path with .. out of the own folder is refused'
	Assert-Throws { Read-SelfXSessionLog -Path (Join-Path $logsRoot 'SelfXService.log') -AllowedRoots @($ownFolder) } 'read: the service log is refused'
	Assert-Throws { Read-SelfXSessionLog -Path (Join-Path $runsFolder 'run-1.log') -AllowedRoots @($ownFolder) } 'read: a run log is refused'
	Assert-Throws { Read-SelfXSessionLog -Path '\\server\share\Self_X.log' -AllowedRoots @($ownFolder) } 'read: a UNC path is refused'
	Assert-Throws { Read-SelfXSessionLog -Path 'Self_X-2026-12-04.log' -AllowedRoots @($ownFolder) } 'read: a relative path is refused'
	Assert-Throws { Read-SelfXSessionLog -Path $ownFolder -AllowedRoots @($usersRoot) } 'read: a folder is refused'
	Assert-Throws { Read-SelfXSessionLog -Path ($ownLog.Replace($sid, $sid + 'x')) -AllowedRoots @($ownFolder) } 'read: a folder that only starts like the own one is refused'
	Assert-Equal (@(Get-SelfXSessionReadLog).Count) 0 'read: a refused read is not registered'
	Assert-Equal (Test-SelfXSessionPathInside -Path $ownLog -Root $ownFolder) $true 'inside: a file below the root'
	Assert-Equal (Test-SelfXSessionPathInside -Path ($ownFolder + 'x\a.log') -Root $ownFolder) $false 'inside: a folder with the same start is not inside'
	Assert-Equal (Test-SelfXSessionPathInside -Path ($ownFolder.ToUpperInvariant() + '\a.log') -Root $ownFolder) $true 'inside: the case is ignored'
	Assert-Equal (Test-SelfXSessionPathInside -Path "$ownFolder\..\x.log" -Root $ownFolder) $false 'inside: .. is normalized first'

	# --- limits with small values -----------------------------------------------------------------------------------------------------
	$oldLog = $Script:SelfXSessionMaxLogBytes; $oldTotal = $Script:SelfXSessionMaxTotalBytes; $oldFiles = $Script:SelfXSessionMaxFiles
	try {
		$Script:SelfXSessionMaxLogBytes = 2KB; $Script:SelfXSessionMaxTotalBytes = 7KB; $Script:SelfXSessionMaxFiles = 5
		$limitUsers = New-TestFolder (Join-Path $temp 'UsersLimit')
		$limitOwn = New-TestFolder (Join-Path $limitUsers $sid)
		$line = 'line of text without anything to filter '
		$big = (1..200 | ForEach-Object { "$line$_" }) -join "`r`n"   # about 8 KB
		for ($i = 1; $i -le 8; $i++) { New-TestFile (Join-Path $limitOwn ("Log{0:00}.log" -f $i)) $big $i }
		$limitSel = @((Get-SelfXSessionLogSelection -UsersRoot $limitUsers -LocalRoot $localRoot -Sid $sid).Files)
		Assert-Equal $limitSel.Count 5 'limit: at most the agreed number of files is selected'
		Assert-Equal (($limitSel | ForEach-Object { Split-Path -Leaf $_.Path }) -join '|') 'Log01.log|Log02.log|Log03.log|Log04.log|Log05.log' 'limit: the newest files are chosen, sorted by name'
		$tail = Read-SelfXSessionLog -Path $limitSel[0].Path -AllowedRoots @($limitOwn)
		Assert-Equal ($tail.Length -lt 2400) $true 'limit: a log is cut to the end of the file'
		Assert-Equal ($tail.Contains('line of text without anything to filter 200')) $true 'limit: the end of the file is kept'
		Assert-Equal ($tail.Contains('filter 1' + "`r`n")) $false 'limit: the start of a long file is dropped'
		$facts = Get-SelfXSessionFacts -CodeRoot $codeRoot
		$ctx = New-SelfXSessionPrivacyContext -Sid $sid
		$many = @(1..8 | ForEach-Object { [pscustomobject]@{ Path = (Join-Path $limitOwn ("Log{0:00}.log" -f $_)); Entry = ("SelfX-Logs\Users\Log{0:00}.log" -f $_) } })
		$limitOut = New-TestFolder (Join-Path $temp 'OutLimit')
		$report = New-SelfXSessionReport -Folder $limitOut -Facts $facts -LogFiles $many -Context $ctx -AllowedRoots @($limitOwn)
		Assert-Equal ($report.Bytes -le 7KB) $true 'limit: the filtered log text stays within the total limit'
		Assert-Equal ($report.Logs -lt 8) $true 'limit: not every log was added when the total limit is reached'
		Assert-Equal (@($report.Notes | Where-Object { $_ -like '*limit*' }).Count -ge 1) $true 'limit: the package says that the limit was reached'
		$limitTexts = Read-ZipTexts $report.Path
		Assert-Equal ($limitTexts.Contains('SelfX-Session\Notes.txt')) $true 'limit: Notes.txt is in the package'
		Assert-Equal (@($limitTexts.Keys | Where-Object { $_ -like 'SelfX-Logs*' }).Count) $report.Logs 'limit: the number of log entries is the reported number'
	} finally {
		$Script:SelfXSessionMaxLogBytes = $oldLog; $Script:SelfXSessionMaxTotalBytes = $oldTotal; $Script:SelfXSessionMaxFiles = $oldFiles
	}

	# --- the file: CreateNew, no overwrite, no partial file ----------------------------------------------------------------------------
	$fixed = [datetime]'2026-12-04 10:11:12'
	$createOut = New-TestFolder (Join-Path $temp 'OutCreate')
	$facts2 = [pscustomobject]@{ Device = 'PC;12 34$'; Version = '1'; Mode = 'TerminalServer'; WindowsBuild = '1.1'; SessionId = '2'; Created = 'x' }
	$ctx2 = New-SelfXSessionPrivacyContext -Sid $sid
	$first = New-SelfXSessionReport -Folder $createOut -Facts $facts2 -Context $ctx2 -AllowedRoots @($ownFolder) -Now $fixed
	Assert-Equal (Split-Path -Leaf $first.Path) 'SessionLogs-PC1234-20261204-101112.zip' 'file: the device name is reduced to letters, digits and hyphens'
	$firstBytes = [IO.File]::ReadAllBytes($first.Path)
	Assert-Throws { New-SelfXSessionReport -Folder $createOut -Facts $facts2 -Context $ctx2 -AllowedRoots @($ownFolder) -Now $fixed } 'file: an existing file is never overwritten'
	Assert-Equal (([IO.File]::ReadAllBytes($first.Path) | ForEach-Object { $_ }) -join ',') (($firstBytes | ForEach-Object { $_ }) -join ',') 'file: the existing file is unchanged after the refused write'
	Assert-Throws { New-SelfXSessionReport -Folder (Join-Path $temp 'NoSuchFolder') -Facts $facts2 -Context $ctx2 -AllowedRoots @($ownFolder) -Now $fixed } 'file: a missing folder gives an error'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $temp 'NoSuchFolder')) $false 'file: a missing folder is not created'
	$longFacts = [pscustomobject]@{ Device = ('A' * 100); Version = '1'; Mode = 'x'; WindowsBuild = '1'; SessionId = '1'; Created = 'x' }
	$longReport = New-SelfXSessionReport -Folder $createOut -Facts $longFacts -Context $ctx2 -AllowedRoots @($ownFolder) -Now $fixed
	Assert-Equal ((Split-Path -Leaf $longReport.Path) -cmatch '^SessionLogs-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.zip\z') $true 'file: a long device name is cut to 63 characters and still fits the cleanup pattern'
	# A symbolic link with the name of the new file is not followed.
	$linkOut = New-TestFolder (Join-Path $temp 'OutLink')
	$victim = Join-Path $temp 'victim.txt'
	New-TestFile $victim 'keep me'
	$linkName = Join-Path $linkOut 'SessionLogs-PC1234-20261204-101112.zip'
	$linkMade = $false
	try { New-Item -ItemType SymbolicLink -Path $linkName -Target $victim -ErrorAction Stop | Out-Null; $linkMade = $true } catch { $script:skipped++ }
	if ($linkMade) {
		Assert-Throws { New-SelfXSessionReport -Folder $linkOut -Facts $facts2 -Context $ctx2 -AllowedRoots @($ownFolder) -Now $fixed } 'file: a link with the name of the package is not followed'
		Assert-Equal ([IO.File]::ReadAllText($victim)) 'keep me' 'file: the target of the link is unchanged'
	}

	# --- cleanup: only the own SelfX files older than 14 days -----------------------------------------------------------------------------
	$cleanFolder = New-TestFolder (Join-Path $temp 'Clean')
	$cases = [ordered]@{
		'SessionLogs-PC1-20260101-000000.zip'     = @{ Age = 20; Gone = $true }
		'SessionLogs-PC1-20260101-000000.txt'     = @{ Age = 20; Gone = $true }
		'DeviceLogs-PC1-20260101-000000.zip'      = @{ Age = 20; Gone = $true }
		'TicketInfo-PC1-20260101-000000.txt'      = @{ Age = 20; Gone = $true }
		'SessionLogs-PC1-20261204-101112.zip'     = @{ Age = 1; Gone = $false }
		'SessionLogs-PC1-20260101-000000.zip.bak' = @{ Age = 20; Gone = $false }
		'SessionLogs-PC1-2026.zip'                = @{ Age = 20; Gone = $false }
		'SessionLogs--20260101-000000.zip'        = @{ Age = 20; Gone = $false }
		'MySessionLogs-PC1-20260101-000000.zip'   = @{ Age = 20; Gone = $false }
		'Notes.zip'                               = @{ Age = 20; Gone = $false }
	}
	foreach ($name in $cases.Keys) { New-TestFile (Join-Path $cleanFolder $name) 'x' $cases[$name].Age }
	$null = New-TestFolder (Join-Path $cleanFolder 'SessionLogs-PC1-20260101-000001.zip')   # a folder with the name of a package
	(Get-Item -LiteralPath (Join-Path $cleanFolder 'SessionLogs-PC1-20260101-000001.zip')).LastWriteTime = (Get-Date).AddDays(-20)
	$deleted = Remove-SelfXOldReportFiles -Folder $cleanFolder -Sid $sid
	Assert-Equal $deleted 4 'cleanup: four old own files are removed'
	foreach ($name in $cases.Keys) {
		Assert-Equal (-not (Test-Path -LiteralPath (Join-Path $cleanFolder $name))) $cases[$name].Gone "cleanup: $name"
	}
	Assert-Equal (Test-Path -LiteralPath (Join-Path $cleanFolder 'SessionLogs-PC1-20260101-000001.zip') -PathType Container) $true 'cleanup: a folder with the name of a package is kept'
	$cleanOther = New-TestFolder (Join-Path $temp 'CleanOther')
	New-TestFile (Join-Path $cleanOther 'SessionLogs-PC1-20260101-000000.zip') 'x' 20
	Assert-Equal (Remove-SelfXOldReportFiles -Folder $cleanOther -Sid $otherSid) 0 'cleanup: a file that another account owns is not removed'

	# --- the folder name of the window (Base64) -------------------------------------------------------------------------------------------
	$sample = 'Berichte ' + [char]0x00DC + 'ber'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 ([Convert]::ToBase64String($utf8.GetBytes($sample)))) $sample 'name: a valid text round-trips'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 '') '' 'name: empty stays empty'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 '!!!x') '' 'name: characters outside the alphabet give an empty text'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 ([Convert]::ToBase64String([byte[]](0xFF, 0xFE, 0xFD)))) '' 'name: bytes that are no UTF-8 give an empty text'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 ('QUJD' * 101)) '' 'name: more than 400 characters give an empty text'
	Assert-Equal (ConvertFrom-SelfXFolderNameBase64 "QUJD`r`n") '' 'name: a line break gives an empty text'
	$paramAttr = (Get-Command $collectPath).Parameters['ReportFolderB64'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidatePatternAttribute] }
	Assert-Equal ($null -ne $paramAttr) $true 'name: the parameter of the script has a validation pattern'
	Assert-Throws { & $collectPath -ReportFolderB64 'a b; calc' } 'name: a parameter with a space or a semicolon is refused before anything runs'

	# --- R8b-R: review fixes ----------------------------------------------------------------------------------------------------------------
	function Invoke-Guarded([scriptblock]$Action) { try { return (& $Action) } catch { return ('<error: ' + $_.Exception.GetType().Name + '>') } }
	$guiText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))

	# 2c: tooltip of the tile and of the button. TerminalServer with the session action -> both the session text; Client -> both the device text.
	$sessionAction = [pscustomobject]@{ Post_Action = 'MailSessionReport'; Context = 'User'; Environment = 'TerminalServer' }
	$deviceAction = [pscustomobject]@{ Post_Action = 'MailReport'; Context = 'System'; Environment = '' }
	Assert-Equal (Invoke-Guarded { Get-SelfXSendLogsTooltipKey -Mode 'TerminalServer' -Action $sessionAction }) 'Tooltip_SendSessionLogs' 'tooltip: terminal server with the session action'
	Assert-Equal (Invoke-Guarded { Get-SelfXSendLogsTooltipKey -Mode 'Client' -Action $deviceAction }) 'Tooltip_SendLogs' 'tooltip: client with the device action'
	Assert-Equal (Invoke-Guarded { Get-SelfXSendLogsTooltipKey -Mode 'Client' -Action $sessionAction }) 'Tooltip_SendLogs' 'tooltip: a session action on a client never gets the session text'
	Assert-Equal (Invoke-Guarded { Get-SelfXSendLogsTooltipKey -Mode 'TerminalServer' -Action $null }) 'Tooltip_SendLogs' 'tooltip: no action gives the device text'
	Assert-Equal ($guiText -match '\$SysInfo_SendLogs\.ToolTip\s*=\s*Get-SelfXString\s+\$SendLogs_Tooltip_Key') $true 'tooltip: the tile of the system information uses the chosen text'
	Assert-Equal ($guiText -match '\$Btn_SendLogs\.ToolTip\s*=\s*Get-SelfXString\s+\$SendLogs_Tooltip_Key') $true 'tooltip: the button of the navigation uses the chosen text'
	Assert-Equal ($guiText -match '\$SendLogs_Tooltip_Key\s*=\s*Get-SelfXSendLogsTooltipKey\s+-Mode\s+\$Global:SelfX_Environment\.Mode\s+-Action\s+\$Global:SysInfo_SendLogs_Action') $true 'tooltip: the text is chosen from the mode and the action'

	# 3c: the note on the file limit, selection and report together (MaxFiles 5, 8 logs).
	$oldFiles2 = $Script:SelfXSessionMaxFiles
	try {
		$Script:SelfXSessionMaxFiles = 5
		$capUsers = New-TestFolder (Join-Path $temp 'UsersCap')
		$capOwn = New-TestFolder (Join-Path $capUsers $sid)
		for ($i = 1; $i -le 8; $i++) { New-TestFile (Join-Path $capOwn ("Cap{0:00}.log" -f $i)) "cap line $i" $i }
		$capOut = New-TestFolder (Join-Path $temp 'OutCap')
		$capNotes = Invoke-Guarded {
			$sel = Get-SelfXSessionLogSelection -UsersRoot $capUsers -LocalRoot $localRoot -Sid $sid -Days 30
			$rep = New-SelfXSessionReport -Folder $capOut -Facts (Get-SelfXSessionFacts -CodeRoot $codeRoot) -LogFiles $sel.Files -FoundLogs $sel.Found -Context (New-SelfXSessionPrivacyContext -Sid $sid) -AllowedRoots @($capOwn) -Sid $sid
			(Read-ZipTexts $rep.Path)['SelfX-Session\Notes.txt']
		}
		Assert-Equal ("$capNotes".Contains('[limit of 5 log files reached: 8 found, the 5 newest added]')) $true 'file limit: Notes.txt names the found and the added number'
		Assert-Equal (Invoke-Guarded { (Get-SelfXSessionLogSelection -UsersRoot $capUsers -LocalRoot $localRoot -Sid $sid -Days 30).Found }) 8 'file limit: the selection returns the number of found logs'
	} finally { $Script:SelfXSessionMaxFiles = $oldFiles2 }

	# 4c: time budget of the filter: the newest log first, a note, no original secret.
	$budUsers = New-TestFolder (Join-Path $temp 'UsersBudget')
	$budOwn = New-TestFolder (Join-Path $budUsers $sid)
	New-TestFile (Join-Path $budOwn 'A-old.log') 'old password=oldsecret1 end' 3
	New-TestFile (Join-Path $budOwn 'Z-new.log') 'new password=newsecret2 end'
	$budOut = New-TestFolder (Join-Path $temp 'OutBudget')
	Clear-SelfXSessionReadLog
	$budResult = Invoke-Guarded {
		$ctx = New-SelfXSessionPrivacyContext -Sid $sid
		$ctx.BudgetSeconds = 0.000001
		$sel = Get-SelfXSessionLogSelection -UsersRoot $budUsers -LocalRoot $localRoot -Sid $sid
		$rep = New-SelfXSessionReport -Folder $budOut -Facts (Get-SelfXSessionFacts -CodeRoot $codeRoot) -LogFiles $sel.Files -FoundLogs $sel.Found -Context $ctx -AllowedRoots @($budOwn) -Sid $sid
		Read-ZipTexts $rep.Path
	}
	$budLogs = @(Get-SelfXSessionReadLog | Where-Object { $_ -like 'Log:*' })
	Assert-Equal ($(if ($budLogs.Count) { Split-Path -Leaf $budLogs[0] } else { '' })) 'Z-new.log' 'budget: the newest log is filtered first'
	$budAll = $(if ($budResult -is [System.Collections.IDictionary]) { Get-AllText $budResult } else { "$budResult" })
	Assert-Equal ($budAll.Contains('[time limit of the privacy filter reached: 2 logs are cut or missing]')) $true 'budget: Notes.txt says how many logs are cut'
	Assert-Equal ($budAll -match 'oldsecret1|newsecret2') $false 'budget: no original secret is in the package'
	if ($budResult -is [System.Collections.IDictionary]) {
		Assert-Equal ((@($budResult.Keys | Where-Object { $_ -like 'SelfX-Logs*' }) -join '|')) 'SelfX-Logs\User\A-old.log|SelfX-Logs\User\Z-new.log' 'budget: the entries stay sorted by name'
	} else { Assert-Equal $budResult 'a zip' 'budget: the package was written' }

	# 5c: exit code 4 of the session action shows the text of the missing folder; other codes and actions stay as they are.
	Assert-Equal (Invoke-Guarded { Get-SelfXSessionNoFolderExitCode }) 4 'exit 4: the code is one named constant'
	Assert-Equal (Invoke-Guarded { Get-SelfXSessionReportExitTextKey -PostAction 'MailSessionReport' -ExitCode 4 }) 'Report_Folder_Failed_Text' 'exit 4: the session action shows Report_Folder_Failed_Text'
	Assert-Equal (Invoke-Guarded { Get-SelfXSessionReportExitTextKey -PostAction 'MailSessionReport' -ExitCode 1 }) '' 'exit 1: the failure text of the group stays'
	Assert-Equal (Invoke-Guarded { Get-SelfXSessionReportExitTextKey -PostAction '' -ExitCode 4 }) '' 'exit 4 of another user action: unchanged'
	Assert-Equal (Invoke-Guarded { Get-SelfXSessionReportExitTextKey -PostAction 'MailReport' -ExitCode 4 }) '' 'exit 4 of the device report: unchanged'
	$collectText = [IO.File]::ReadAllText($collectPath)
	Assert-Equal ($collectText -match 'return \(Get-SelfXSessionNoFolderExitCode\)') $true 'exit 4: the script returns the constant'
	Assert-Equal ($collectText -match 'return 4\b') $false 'exit 4: the script has no literal 4'
	Assert-Equal ($guiText -match 'Get-SelfXSessionReportExitTextKey -PostAction \$Run\.PostAction -ExitCode \$Code') $true 'exit 4: the window asks for the text of the code'

	# 6c: a file that changes between the selection and the reading.
	$tocUsers = New-TestFolder (Join-Path $temp 'UsersToctou')
	$tocOwn = New-TestFolder (Join-Path $tocUsers $sid)
	New-TestFile (Join-Path $tocOwn 'Keep.log') 'keep line'
	New-TestFile (Join-Path $tocOwn 'Gone.log') 'gone line'
	New-TestFile (Join-Path $tocOwn 'Foreign.log') 'TOCTOUMARK-foreign'
	$tocSel = Invoke-Guarded { Get-SelfXSessionLogSelection -UsersRoot $tocUsers -LocalRoot $localRoot -Sid $sid }
	Remove-Item -LiteralPath (Join-Path $tocOwn 'Gone.log') -Force
	# The owner cannot be changed in the test: the owner read at the open handle is mocked for one file.
	$script:foreignPath = (Join-Path $tocOwn 'Foreign.log')
	$ownerMockSet = $false
	if (Get-Command Get-SelfXStreamOwnerSid -ErrorAction SilentlyContinue) {
		$script:realStreamOwner = ${function:Get-SelfXStreamOwnerSid}
		function Get-SelfXStreamOwnerSid { param($Stream) if ($Stream.Name -eq $script:foreignPath) { return $otherSid } return (& $script:realStreamOwner -Stream $Stream) }
		$ownerMockSet = $true
	}
	$tocOut = New-TestFolder (Join-Path $temp 'OutToctou')
	$tocTexts = Invoke-Guarded {
		$rep = New-SelfXSessionReport -Folder $tocOut -Facts (Get-SelfXSessionFacts -CodeRoot $codeRoot) -LogFiles $tocSel.Files -FoundLogs $tocSel.Found -Context (New-SelfXSessionPrivacyContext -Sid $sid) -AllowedRoots @($tocOwn) -Sid $sid
		Read-ZipTexts $rep.Path
	}
	if ($ownerMockSet) { ${function:Get-SelfXStreamOwnerSid} = $script:realStreamOwner }
	$tocAll = $(if ($tocTexts -is [System.Collections.IDictionary]) { Get-AllText $tocTexts } else { "$tocTexts" })
	Assert-Equal ($tocTexts -is [System.Collections.IDictionary]) $true 'toctou: the package is written although a file changed'
	Assert-Equal ($tocAll.Contains('keep line')) $true 'toctou: the unchanged log is in the package'
	Assert-Equal ($tocAll -match '\[a log was not added: [A-Za-z]+Exception\]') $true 'toctou: a deleted log gives a note with the type of the reason'
	Assert-Equal ($tocAll.Contains('TOCTOUMARK-foreign')) $false 'toctou: a log that another account owns at the open handle is not in the package'
	Assert-Equal ($tocAll.Contains('[a log was not added: owner]')) $true 'toctou: the foreign owner gives a note'
	$tocLinkMade = $false
	$tocLink = Join-Path $tocOwn 'Keep.log'
	$tocSel2 = Invoke-Guarded { Get-SelfXSessionLogSelection -UsersRoot $tocUsers -LocalRoot $localRoot -Sid $sid }
	Remove-Item -LiteralPath $tocLink -Force
	try { New-Item -ItemType SymbolicLink -Path $tocLink -Target (Join-Path $otherFolder 'Self_X-2026-12-04.log') -ErrorAction Stop | Out-Null; $tocLinkMade = $true } catch { $script:skipped++ }
	if ($tocLinkMade) {
		$tocOut2 = New-TestFolder (Join-Path $temp 'OutToctou2')
		$tocTexts2 = Invoke-Guarded {
			$rep = New-SelfXSessionReport -Folder $tocOut2 -Facts (Get-SelfXSessionFacts -CodeRoot $codeRoot) -LogFiles $tocSel2.Files -FoundLogs $tocSel2.Found -Context (New-SelfXSessionPrivacyContext -Sid $sid) -AllowedRoots @($tocOwn) -Sid $sid
			Read-ZipTexts $rep.Path
		}
		Assert-Equal ($(if ($tocTexts2 -is [System.Collections.IDictionary]) { Get-AllText $tocTexts2 } else { "$tocTexts2" }) -match 'OTHERMARK') $false 'toctou: a link put in place after the selection is not in the package'
		Remove-Item -LiteralPath $tocLink -Force
	}
	$openText = [IO.File]::ReadAllText((Join-Path $sources 'SupportReport.ps1'))
	$openBody = $openText.Substring($openText.IndexOf('function Open-SelfXOwnLogFile {'), 2400)
	Assert-Equal ($openBody.Contains('[IO.File]::GetAttributes($stream.SafeFileHandle)') -and $openBody -notmatch 'PSEdition' -and [IO.File]::ReadAllText((Join-Path $sources 'SessionReport.ps1')).Contains('Open-SelfXOwnLogFile -Path $Path -AllowedRoots $AllowedRoots -Sid $Sid')) $true 'handle: the attributes are always read at the open handle (Open-SelfXOwnLogFile, also for the device logs report)'
	# The fixed reasons of the session report are the reasons of the shared check.
	$skipSet = (Get-Command New-SelfXLogSkip).Parameters['Reason'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidateSetAttribute] }
	Assert-Equal (@($skipSet.ValidValues) -join ',') ($Script:SelfXSessionSkipReasons -join ',') 'handle: the reasons of the session report are those of New-SelfXLogSkip'

	# 7: no empty catch block in the two files.
	foreach ($file in @($collectPath, (Join-Path $sources 'SessionReport.ps1'))) {
		$tokens = $null; $parseErrors = $null
		$ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$parseErrors)
		$empty = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CatchClauseAst] -and -not $n.Body.Statements.Count }, $true))
		Assert-Equal $empty.Count 0 "catch: $(Split-Path -Leaf $file) has no empty catch block"
	}
	Assert-Equal ($collectText -match '\$_\.Exception\.Message') $false 'catch: the script never logs the message of an exception'

	# 8: the argument of the window: every Report_Folder_Name of the 24 language files gives a valid Base64 text that round-trips.
	foreach ($langFile in Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml') {
		$langXml = New-Object System.Xml.XmlDocument
		$langXml.XmlResolver = $null
		$langXml.Load($langFile.FullName)
		$folderNode = $langXml.SelectSingleNode('/SelfX_Language/UI/Report_Folder_Name')
		$rawName = $(if ($folderNode) { $folderNode.InnerText } else { '' })
		$checkedName = Get-SelfXReportFolderName $rawName
		$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($checkedName))
		Assert-Equal ($b64 -cmatch '^[A-Za-z0-9+/]{1,400}={0,2}\z') $true "argument: the folder name of $($langFile.BaseName) fits the pattern"
		Assert-Equal (ConvertFrom-SelfXFolderNameBase64 $b64) $checkedName "argument: the folder name of $($langFile.BaseName) round-trips"
	}
	Assert-Equal ($guiText -match '\$Folder_B64 = \[Convert\]::ToBase64String\(\[Text\.Encoding\]::UTF8\.GetBytes\(\$Folder_Name\)\)') $true 'argument: the window builds the value as Base64 of UTF-8'

	# 1d: the overview names the device and holds no row of the class Server.
	$ovText = $texts['SelfX-Session\Overview.txt']
	Assert-Equal ($ovText -match '(?m)^Device\s+:') $true 'overview: the line Device is in Overview.txt'
	Assert-Equal ($ovText.Contains('ServerRowMark')) $false 'overview: no row of the class Server is in Overview.txt'

	# --- the client stays as it is --------------------------------------------------------------------------------------------------------
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'Client' -Environment 'TerminalServer') $false 'client: an entry for a terminal server is never offered'
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'TerminalServer' -Environment 'TerminalServer') $true 'terminal server: the entry is offered'
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'Client' -Environment '') $true 'client: an entry without the element is offered as before'
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'TerminalServer' -Environment '') $true 'terminal server: an entry without the element is offered as before'
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'TerminalServer' -Environment 'terminalserver') $false 'environment: the value is case-sensitive'
	Assert-Equal (Test-SelfXEntryInEnvironment -Mode 'Client' -Environment 'Anything') $false 'environment: an unknown value is never offered'
	# --- ticket path of the e-mail ------------------------------------------------------------------------------------------------------
	$mailFolder = Join-Path $temp 'MailFolder'
	$null = New-Item -ItemType Directory -Path $mailFolder
	$mailFile = Join-Path $mailFolder 'SessionLogs-DEV1-20261206-101010.txt'
	[IO.File]::WriteAllText($mailFile, 'report', $utf8)
	& {
		$script:outlookCalls = @(); $script:manualCalls = @(); $script:outlookFails = $false
		# An elevated runner (CI) makes Administrators the owner of new files: the owner is given by a stub, so the test does not depend
		# on how it runs; the last check below proves that a report of another owner is not taken.
		$mailOwner = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
		function Get-SelfXItemOwnerSid { param($Path) if ($Path -eq $mailFile) { return $mailOwner }; throw 'unexpected path' }
		function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) if ($script:outlookFails) { throw 'no COM' }; $script:outlookCalls += [pscustomobject]@{ To = $To; Cc = $Cc; Subject = $Subject } }
		function Start-SelfXManualMail { param($To, $Subject, $Body, $Attachment, $CutNote, $Cc) $script:manualCalls += [pscustomobject]@{ To = $To; Cc = $Cc; Subject = $Subject } }
		$r = Send-SelfXSessionReport -Folder $mailFolder -To 'it@example.com' -Cc 'cc@example.com' -Subject '[SelfX Session logs] DEV1' -Body 'b'
		Assert-Equal ($r.Status -ne 'NotFound') $true 'ticket path: the session report is found'
		Assert-Equal "$($script:outlookCalls[0].Cc)" 'cc@example.com' 'ticket path: Outlook gets the Cc of the ticket target'
		Assert-Equal "$($script:outlookCalls[0].Subject)" '[SelfX Session logs] DEV1' 'ticket path: Outlook gets the subject of the ticket'
		$script:outlookCalls = @()
		$null = Send-SelfXSessionReport -Folder $mailFolder -To 'it@example.com' -Cc 'a@example.com;b@example.com' -Subject 's' -Body 'b'
		Assert-Equal "$($script:outlookCalls[0].Cc)" '' 'ticket path: a Cc that is not one plain address is left out'
		$script:outlookFails = $true
		$null = Send-SelfXSessionReport -Folder $mailFolder -To 'it@example.com' -Cc 'cc@example.com' -Subject 's' -Body 'b'
		Assert-Equal "$($script:manualCalls[0].Cc)" 'cc@example.com' 'ticket path: the mailto fallback gets the Cc too'
		$script:manualCalls = @()
		$null = Send-SelfXSessionReport -Folder $mailFolder -To 'it@example.com' -Subject 's' -Body 'b'
		Assert-Equal "$($script:manualCalls[0].Cc)" '' 'ticket off: no Cc'
		function Get-SelfXItemOwnerSid { param($Path) return 'S-1-5-21-1000-1000-1000-1001' }
		$script:manualCalls = @(); $script:outlookCalls = @()
		$r = Send-SelfXSessionReport -Folder $mailFolder -To 'it@example.com' -Subject 's' -Body 'b'
		Assert-Equal "$($r.Status)|$($script:outlookCalls.Count)|$($script:manualCalls.Count)" 'NotFound|0|0' 'ticket path: a session report of another owner is not taken and no e-mail is opened'
	}
	$mailBody = $guiText.Substring($guiText.IndexOf('Function Invoke-SelfXSessionReportMail'), 3500)
	Assert-Equal ($mailBody -match 'If\(\$Ticket_Available -and \$Contact -and \$Contact\.Target\)') $true 'ticket path: only with the ticket on'
	Assert-Equal ($mailBody.Contains("New-SelfXTicket -Tag `$Ticket_Tag -KindText (Get-SelfXString 'SessionReport_Ticket_Kind')")) $true 'ticket path: the subject is built like a ticket with its own short type'
	Assert-Equal ($mailBody -notmatch '-UserText|-DeviceInfoText') $true 'ticket path: no free text and no device information in the e-mail text'
	Assert-Equal ($mailBody -match '-Cc \$Cc') $true 'ticket path: the Cc of the target is passed'
	Assert-Equal ($mailBody.Contains("`$Subject = '[SelfX] ' + [string](Get-SelfXString 'SessionReport_Mail_Subject' `$env:COMPUTERNAME)")) $true 'ticket off: the subject starts with the fixed marker [SelfX]'
	Assert-Equal ($mailBody.IndexOf("`$Subject = '[SelfX] '") -lt $mailBody.IndexOf('$Subject = $Ticket.Subject')) $true 'ticket on: the subject of the ticket replaces it (its own marker Ticket_Subject_Tag)'
	Assert-Equal $script:pipeCalled $false 'pipe: the service was not called in the whole test'
} finally {
	Get-ChildItem -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } | ForEach-Object { try { [IO.Directory]::Delete($_.FullName) } catch { try { [IO.File]::Delete($_.FullName) } catch { } } }
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $($script:checks) checks."
	exit 1
}
Write-Output "PASS: $($script:checks) checks ($($script:skipped) skipped). The session report holds only data of the own account and session; nothing else is read, nothing is sent."
