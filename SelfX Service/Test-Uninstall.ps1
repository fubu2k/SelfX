<#
.SYNOPSIS
    Tests that the uninstall deletes the data folders without following junctions.

.DESCRIPTION
    Takes single functions and steps out of Uninstall.ps1 (the script itself is never run: it would uninstall
    SelfX) and runs them in a temporary folder. A user can create a junction in a folder that SYSTEM deletes;
    the junction must be removed, the folder it points to must stay untouched. Uninstall.ps1 deletes nothing below ProgramData\SelfXService
    by path: with -RemoveLogs the folder goes to the delete helper (tested in Test-SafeDelete.ps1). Remove-SelfXEventLog is run with replaced
    registration commands (nothing is removed on the device). Static checks: Uninstall.ps1 handles the
    layout App/Config and the old layout (everything directly in the install folder). Running requests of the AI help are
    ended with a replaced Get-CimInstance and Stop-Process.
    Files are created only in a temporary folder. Windows PowerShell 5.1:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-Uninstall.ps1

.NOTES
    Name    : Test-Uninstall.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.20
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Both layouts: Tool_Config.xml in Config and in the install folder, delete helper in App, pattern of the
                                              open windows for App and the old layout, Tool_Config.xml without DTD.
    3.1.0    2026-11-28  fubu2k               Event log SelfX: log and source removed, a source in the Application log (older version) too, failure reported.
    3.1.0    2026-11-28  fubu2k               Uninstall.ps1 starts sc.exe and icacls.exe with their full path (static check).
    3.1.0    2026-11-29  fubu2k               Running requests of the AI help: only App\Assist\SelfX.Assist.exe of this installation is ended (other
                                              paths, look-alike paths and an empty path are not), before the install folder is removed.
    3.1.0    2026-11-29  fubu2k               AI help removed: Uninstall.ps1 waits only after closing windows and status icons and names no SelfX.Assist.exe.
    3.1.0    2026-11-29  fubu2k               HKLM\SOFTWARE\SelfX\SearchIndex (LastResetUtc) is removed in the 64-bit view; Support stays (static check).
    3.1.1    2026-12-03  fubu2k               B32: SelfX.exe of the install folder (host of the status icon) is ended too; SelfX.exe of another folder
                                              or of Config is not.
    3.1.1    2026-12-03  fubu2k               B32 review: Select-SelfXUninstallProcess with a process list (program file of SelfX.exe, Config, other
                                              folder, SelfX2, no path, own process).
    3.1.2    2026-12-03  fubu2k               R1-R: HKLM\SOFTWARE\SelfX\Diagnostics is removed in the 64-bit view (static check).
    3.1.3    2026-12-03  fubu2k               R3: the work folders of an interrupted update are removed with the delete helper (static check).
    3.1.4    2026-12-03  fubu2k               R3-R: Remove-SelfXInstallWorkFolder runs in the temporary folder (folder, file, junction: target stays).
    3.1.5    2026-12-04  fubu2k               P7: the event log is removed through Unregister-SelfXEventSource and Remove-SelfXClassicEventLog; no *-EventLog cmdlet.
    3.1.6    2026-12-04  fubu2k               P7-R1: Import-SelfXSecurityModule at the start (module path of PowerShell 7)
    3.1.7    2026-12-04  fubu2k               R6b-R2: the folder Cache (with Health.reported.json) is in the list of the delete helper (static check).
    3.1.8    2026-12-04  fubu2k               R6b-R12: the service stop of Uninstall.ps1 waits at most 60 s (static check).
    3.1.9    2026-12-06  fubu2k               -RemoveLogs: ProgramData\SelfX is deleted only by the delete helper, before the install folder, and not at
                                              all without the helper or when the user data could not be removed; no Remove-SelfXTree (delete by path)
                                              any more, its tests are covered by Test-SafeDelete.ps1 (junction inside, junction as the folder, missing folder).
    3.1.10   2026-12-06  fubu2k               F9: HKLM\SOFTWARE\SelfX\Service (key of the published pipe name) is removed in the 64-bit view (static check).
    3.1.11   2026-12-06  fubu2k               F25: Test-SelfXUninstallLogFolder in a test folder (protected, Users write rule, junction, missing) and
                                              Start-Transcript only after the check of ProgramData\SelfX and Logs (static check).
    3.1.12   2026-12-06  fubu2k               F19: -RemoveLogs hands ProgramData\SelfX to /securedata: after the delete (helper missing: one line; replaced
                                              helper: the path and the trusted SIDs; not when the user data could not be removed)
    3.1.13   2026-12-08  fubu2k               Former folders: same functions as Install.ps1, own files only, foreign files, links and rights
    3.1.14   2026-12-08  fubu2k               Remove-SelfXInstallFolder: a file in use keeps App\SelfXService.exe, the folder is accepted again and the next
                                              run removes it; foreign content without the program of SelfX is still refused
    3.1.15   2026-12-09  fubu2k               Without a usable .NET runtime the delete helper is not started and the data folder stays
    3.1.16   2026-12-09  fubu2k               Lock of Install.ps1 in Uninstall.ps1 (same block, before every change, 1618); work folders without the helper:
                                              checked tree, junction, rights of users, read-only file, file in use (1618), no Remove-Item
    3.1.17   2026-12-13  fubu2k               F32: -RemoveLogs protects ProgramData\SelfXService first and empties it afterwards, never deletes it itself;
                                              Protect-SelfXDataFolder and Clear-SelfXDataFolder with a stand-in for the helper (the account of this run
                                              is trusted, so the open transcript is kept; protected with an entry left; not protected; /cleandata:
                                              without /trusted:); the transcript ends after the protection and before the emptying, goes on when the
                                              folder is not protected, and such a folder gives exit code 1
    3.1.18   2026-12-13  fubu2k               F34: the service key keeps only DataFolder while a fallback data folder exists (static); Test-
                                              SelfXFallbackDataFolder with an existing, a missing and a fixed folder and another form of the name
    3.1.19   2026-12-20  fubu2k               -RemoveLogs without the delete helper: new text of the reason, the closing line names the missing helper
    3.1.20   2026-12-25  fubu2k               Place of the delete helper, -KeepHelper and the time limit of the deletion, -RemoveLogs with a file
                                              that a user holds, the folder of the inventory file
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

# Load only single functions and steps, never the rest of Uninstall.ps1.
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Uninstall.ps1'), [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Uninstall.ps1 parses'
if (@($parseErrors).Count) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
# The delete by path is gone: a user can create ProgramData\SelfXService (default rights of ProgramData), also again after a run that ended with
# 1618, and swap a folder in it for a junction while SYSTEM deletes it entry by entry.
$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Remove-SelfXTree' }, $true)
Assert-Equal ($null -eq $definition) $true 'Uninstall.ps1 has no delete by path (Remove-SelfXTree)'
# P7-R1: this process may be Windows PowerShell 5.1 with the module path of PowerShell 7 (CI step of service-ci.yml). Like Uninstall.ps1,
# it loads Microsoft.PowerShell.Security from $PSHOME first.
$securityDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Import-SelfXSecurityModule' }, $true)
Assert-Equal ($null -ne $securityDefinition) $true 'Uninstall.ps1 defines Import-SelfXSecurityModule'
if ($securityDefinition) { . ([scriptblock]::Create($securityDefinition.Extent.Text)); Import-SelfXSecurityModule }

# Event log SelfX (Remove-SelfXEventLog): the registration commands are replaced by functions of this test.
$removeDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Remove-SelfXEventLog' }, $true)
Assert-Equal ($null -ne $removeDefinition) $true 'Uninstall.ps1 defines Remove-SelfXEventLog'
if ($removeDefinition) {
	. ([scriptblock]::Create($removeDefinition.Extent.Text))
	$script:sourceLog = ''; $script:logExists = $false; $script:calls = New-Object System.Collections.Generic.List[string]; $script:failRemove = $false
	function Get-SelfXEventSourceLog { param([string]$Source) return $script:sourceLog }
	function Test-SelfXEventLogExists { param([string]$LogName) return $script:logExists }
	# P7: Uninstall.ps1 calls [System.Diagnostics.EventLog] through these two functions (no Remove-EventLog in PowerShell 7).
	function Unregister-SelfXEventSource { param([string]$Source) $script:calls.Add("Remove |$Source"); if ($script:failRemove) { throw 'access denied' } }
	function Remove-SelfXClassicEventLog { param([string]$LogName) $script:calls.Add("Remove $LogName|"); if ($script:failRemove) { throw 'access denied' } }
	foreach ($case in @(
		@('SelfX', $true, $false, 'Remove SelfX|', 'log SelfX removed', 'the log SelfX with its source is removed'),
		@('Application', $true, $false, 'Remove |SelfXService;Remove SelfX|', "removed from 'Application'", 'a source of an older version in the Application log is removed too'),
		@('Application', $false, $false, 'Remove |SelfXService', "removed from 'Application'", 'an installation of an older version without the log SelfX'),
		@('', $false, $false, '', 'No event log SelfX to remove.', 'nothing to remove'),
		@('SelfX', $true, $true, 'Remove SelfX|', 'could not be removed completely', 'a failure is reported, not thrown'))) {
		$script:sourceLog = $case[0]; $script:logExists = $case[1]; $script:failRemove = $case[2]; $script:calls.Clear()
		$line = "$(Remove-SelfXEventLog)"
		Assert-Equal ($script:calls -join ';') $case[3] "Event log: $($case[5]) (calls)"
		Assert-Equal ($line.Contains($case[4])) $true "Event log: $($case[5]) ('$line')"
	}
	Remove-Item -Path Function:\Unregister-SelfXEventSource, Function:\Remove-SelfXClassicEventLog, Function:\Get-SelfXEventSourceLog, Function:\Test-SelfXEventLogExists
	Assert-Equal ([regex]::IsMatch([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1')), '(?m)^[^#\r\n]*\b(Remove|New|Limit)-EventLog\b')) $false 'P7: Uninstall.ps1 uses no *-EventLog cmdlet (PowerShell 7 has none)'
}
$uninstallSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
Assert-Equal ($uninstallSource.IndexOf('Write-Output (Remove-SelfXEventLog)') -gt $uninstallSource.IndexOf("& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') delete `$ServiceName")) $true 'Event log: removed after the service is stopped and deleted'
# SYSTEM starts the tools of Windows by their full path, never through a search of PATH.
Assert-Equal ([regex]::IsMatch($uninstallSource, '(?m)^[^#\r\n]*&\s*(sc|icacls)\.exe\b')) $false 'Uninstall.ps1 starts sc.exe and icacls.exe with their full path'

# Windows search (29b): the key of LastResetUtc is removed in the 64-bit view; HKLM\SOFTWARE\SelfX\Support (ticket routing) stays.
Assert-Equal $uninstallSource.Contains("`$SearchBase.DeleteSubKeyTree('SOFTWARE\SelfX\SearchIndex', `$false)") $true 'HKLM\SOFTWARE\SelfX\SearchIndex is removed'
Assert-Equal ([regex]::IsMatch($uninstallSource, "(?m)^[^#\r\n]*SearchBase = \[Microsoft\.Win32\.RegistryKey\]::OpenBaseKey\(\[Microsoft\.Win32\.RegistryHive\]::LocalMachine, \[Microsoft\.Win32\.RegistryView\]::Registry64\)")) $true 'SearchIndex: 64-bit view of HKLM'
Assert-Equal $uninstallSource.Contains("`$DiagnosticsBase.DeleteSubKeyTree('SOFTWARE\SelfX\Diagnostics', `$false)") $true 'R1-R: HKLM\SOFTWARE\SelfX\Diagnostics (key of the debug mode) is removed'
Assert-Equal ([regex]::IsMatch($uninstallSource, "(?m)^[^#\r\n]*DiagnosticsBase = \[Microsoft\.Win32\.RegistryKey\]::OpenBaseKey\(\[Microsoft\.Win32\.RegistryHive\]::LocalMachine, \[Microsoft\.Win32\.RegistryView\]::Registry64\)")) $true 'R1-R: Diagnostics: 64-bit view of HKLM'
Assert-Equal $uninstallSource.Contains("`$ServiceKeyBase.DeleteSubKeyTree('SOFTWARE\SelfX\Service', `$false)") $true 'F9: HKLM\SOFTWARE\SelfX\Service (key of the published pipe name) is removed'
Assert-Equal ([regex]::IsMatch($uninstallSource, "(?m)^[^#\r\n]*ServiceKeyBase = \[Microsoft\.Win32\.RegistryKey\]::OpenBaseKey\(\[Microsoft\.Win32\.RegistryHive\]::LocalMachine, \[Microsoft\.Win32\.RegistryView\]::Registry64\)")) $true 'F9: Service: 64-bit view of HKLM'
Assert-Equal ([regex]::IsMatch($uninstallSource, "(?m)^[^#\r\n]*(DeleteSubKey(Tree)?|Remove-Item)[^\r\n]*SelfX\\Support")) $false 'HKLM\SOFTWARE\SelfX\Support is not removed'
# F34: while a fallback data folder exists, the service key stays with the value DataFolder only (a new installation uses that folder again);
# otherwise it is removed as before.
$keepStep = [regex]::Match($uninstallSource, '(?s)If\(\$KeepDataFolderName\)\s*\{.*?\}\s*Else \{ \$ServiceKeyBase\.DeleteSubKeyTree').Value
Assert-Equal ($keepStep.Contains("If(`$Name -cne 'DataFolder') { `$ServiceKey.DeleteValue(`$Name, `$false) }")) $true 'F34: only the values other than DataFolder are removed while a fallback data folder exists'
Assert-Equal ($uninstallSource.Contains('$KeepDataFolderName = Test-SelfXFallbackDataFolder -DataFolder $DataFolder')) $true 'F34: the decision comes from the data folder of Get-SelfXDataRoot'
$fallbackDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXFallbackDataFolder' }, $true)
Assert-Equal ($null -ne $fallbackDefinition) $true 'F34: Uninstall.ps1 defines Test-SelfXFallbackDataFolder'
if ($fallbackDefinition) {
	. ([scriptblock]::Create($fallbackDefinition.Extent.Text))
	$f34Root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFallbackTests-' + [guid]::NewGuid().ToString('N'))
	try {
		$f34Fallback = Join-Path $f34Root ('SelfXService.' + ('0f' * 16))
		[void][IO.Directory]::CreateDirectory($f34Fallback)
		[void][IO.Directory]::CreateDirectory((Join-Path $f34Root 'SelfXService'))
		Assert-Equal (Test-SelfXFallbackDataFolder -DataFolder $f34Fallback) $true 'F34: an existing fallback data folder keeps the name'
		Assert-Equal (Test-SelfXFallbackDataFolder -DataFolder (Join-Path $f34Root 'SelfXService')) $false 'F34: the fixed data folder does not'
		Assert-Equal (Test-SelfXFallbackDataFolder -DataFolder (Join-Path $f34Root ('SelfXService.' + ('1e' * 16)))) $false 'F34: a fallback that is gone does not'
		Assert-Equal (Test-SelfXFallbackDataFolder -DataFolder (Join-Path $f34Root ('SelfXService.' + ('0F' * 16)))) $false 'F34: another form of the name does not'
	} finally { [IO.Directory]::Delete($f34Root, $true) }
}

# Both layouts (3.1.0): App\ and Config\ and, for an installation of an older version, everything directly in the install folder.
$uninstallText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
Assert-Equal $uninstallText.Contains("'Config\Tool_Config.xml'") $true 'Both layouts: Tool_Config.xml is looked for in Config'
Assert-Equal $uninstallText.Contains("(Join-Path `$InstallFolder 'Tool_Config.xml')") $true 'Both layouts: Tool_Config.xml of the old layout is looked for too'
Assert-Equal $uninstallText.Contains("'App\SelfXService.exe'") $true 'Both layouts: the delete helper is looked for in App'
Assert-Equal ($uninstallText -match '\[xml\]\(Get-Content') $false 'Tool_Config.xml is not read with [xml] (DTD processing is prohibited explicitly)'
Assert-Equal $uninstallText.Contains('DtdProcessing]::Prohibit') $true 'Tool_Config.xml is read without DTD'
# R6b-R2: the folder Cache (status cache Health.json and the reported status Health.reported.json of event 4013) is deleted with the helper.
Assert-Equal $uninstallText.Contains("`$DataFolders = @((Join-Path `$DataFolder 'Reports'), (Join-Path `$DataFolder 'Cache'), (Join-Path `$DataFolder 'Inventory'))") $true 'R6b-R2: the folder Cache with Health.reported.json is deleted by the delete helper'
# R6b-R12: the service stop waits at most 60 s (Stop-Service without -NoWait waits without a limit).
Assert-Equal $uninstallText.Contains('Stop-Service -Name $ServiceName -Force -NoWait -ErrorAction SilentlyContinue') $true 'R6b-R12: Uninstall.ps1 sends the stop without waiting'
Assert-Equal ([regex]::Matches($uninstallText, 'Stop-Service -').Count) 1 'R6b-R12: Uninstall.ps1 has no other Stop-Service'
Assert-Equal $uninstallText.Contains('For($i = 0; ($i -lt 60) -and ("$((Get-Service -Name $ServiceName -ErrorAction SilentlyContinue).Status)" -notin @('''', ''Stopped'')); $i++) { Start-Sleep -Seconds 1 }') $true 'R6b-R12: Uninstall.ps1 waits at most 60 s for the stop'
$patternAssignment = $ast.Find({ param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] -and $node.Left.Extent.Text -eq '$SelfXPattern' }, $true)
Assert-Equal ($null -ne $patternAssignment) $true 'Uninstall.ps1 builds the pattern of the open SelfX windows'
Assert-Equal $uninstallText.Contains("Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'SelfX.exe'") $true 'SelfX.exe (host of the status icon, B32) is looked for too'
if ($patternAssignment) {
	$InstallFolder = 'C:\Program Files\SelfXService'
	$pattern = & ([scriptblock]::Create($patternAssignment.Right.Extent.Text))
	foreach ($case in @(
		@('pwsh.exe -File "C:\Program Files\SelfXService\Self_X.ps1"', $true),
		@('pwsh.exe -File "C:\Program Files\SelfXService\SelfX_Tray.ps1"', $true),
		@('pwsh.exe -File "C:\Program Files\SelfXService\App\Self_X.ps1"', $true),
		@('pwsh.exe -File "C:\Program Files\SelfXService\App\SelfX_Tray.ps1"', $true),
		@('pwsh.exe -File "C:\Program Files\SelfXService\Config\Self_X.ps1"', $false),
		@('pwsh.exe -File "C:\Other\Self_X.ps1"', $false),
		@('"C:\Program Files\SelfXService\App\SelfX.exe" /tray', $true),
		@('"C:\Program Files\SelfXService\SelfX.exe"', $true),
		@('"C:\Program Files\SelfXService\Config\SelfX.exe" /tray', $false),
		@('"C:\Other\SelfX.exe" /tray', $false))) {
		Assert-Equal ($case[0] -match $pattern) $case[1] "Window pattern: $($case[0])"
	}
}
# B32 review: the processes to end, chosen by a pure function (Stop-Process is never called here). SelfX.exe also by its program file,
# compared as a whole path without case; never the own process, never a process without a readable path or command line.
$selectNode = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Select-SelfXUninstallProcess' }, $true)
Assert-Equal ($null -ne $selectNode) $true 'Uninstall.ps1 defines Select-SelfXUninstallProcess'
if ($selectNode) {
	. ([scriptblock]::Create($selectNode.Extent.Text))
	$folder = 'C:\Program Files\SelfXService'
	$list = @(
		[pscustomobject]@{ ProcessId = 11; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe /tray'; ExecutablePath = 'c:\program files\selfxservice\app\SELFX.EXE' },
		[pscustomobject]@{ ProcessId = 12; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe'; ExecutablePath = 'C:\Program Files\SelfXService\SelfX.exe' },
		[pscustomobject]@{ ProcessId = 13; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe /tray'; ExecutablePath = 'C:\Program Files\SelfXService\Config\SelfX.exe' },
		[pscustomobject]@{ ProcessId = 14; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe /tray'; ExecutablePath = 'C:\Other\SelfX.exe' },
		[pscustomobject]@{ ProcessId = 15; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe /tray'; ExecutablePath = 'C:\Program Files\SelfX2\App\SelfX.exe' },
		[pscustomobject]@{ ProcessId = 16; Name = 'SelfX.exe'; CommandLine = ''; ExecutablePath = '' },
		[pscustomobject]@{ ProcessId = 17; Name = 'SelfX.exe'; CommandLine = 'SelfX.exe /tray'; ExecutablePath = 'C:\Program Files\SelfXService\App\SelfX.exe.bak' },
		[pscustomobject]@{ ProcessId = 18; Name = 'pwsh.exe'; CommandLine = 'pwsh.exe -File "C:\Program Files\SelfXService\App\SelfX_Tray.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
		[pscustomobject]@{ ProcessId = 19; Name = 'pwsh.exe'; CommandLine = 'pwsh.exe -File "C:\Program Files\SelfX2\App\SelfX_Tray.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
		[pscustomobject]@{ ProcessId = 20; Name = 'pwsh.exe'; CommandLine = 'pwsh.exe -File "C:\Program Files\SelfXService\App\Self_X.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
		[pscustomobject]@{ ProcessId = 21; Name = 'notepad.exe'; CommandLine = 'notepad.exe "C:\Program Files\SelfXService\App\SelfX.exe"'; ExecutablePath = 'C:\Windows\notepad.exe' },
		$null)
	$chosen = @(Select-SelfXUninstallProcess -InstallFolder $folder -OwnId 20 -Processes $list | ForEach-Object ProcessId)
	Assert-Equal ($chosen -join ',') '11,12,18' 'Select-SelfXUninstallProcess: SelfX.exe of App and of the old layout by program file, the status icon by command line; not Config, another folder, SelfX2, no path, a longer name, another program or the own process'
	Assert-Equal @(Select-SelfXUninstallProcess -InstallFolder ($folder + '\') -Processes $list | ForEach-Object ProcessId).Count 4 'Select-SelfXUninstallProcess: a trailing backslash of the install folder changes nothing (the window counts when it is not the own process)'
}
Assert-Equal ([regex]::IsMatch($uninstallText, '\$SelfXProcesses = @\(Select-SelfXUninstallProcess -InstallFolder \$InstallFolder -OwnId \$PID -Processes @\(Get-CimInstance')) $true 'Uninstall.ps1 ends the processes chosen by Select-SelfXUninstallProcess'

# The uninstallation removes the whole install folder (both layouts); App\SelfXService.exe goes last (a run that ended with 1618 can be repeated).
$removeStep = 'Remove-SelfXInstallFolder -Path $InstallFolder'
Assert-Equal $uninstallText.Contains($removeStep) $true 'Both layouts: the whole install folder is removed'
Assert-Equal $uninstallText.Contains('Remove-Item -LiteralPath $InstallFolder') $false 'The install folder is deleted only by Remove-SelfXInstallFolder'
$removeFolderTest = {
	$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-InstallFolder-' + [guid]::NewGuid().ToString('N'))
	$folder = Join-Path $temp 'SelfXService'
	function New-InstallCase([string[]]$Files) {
		if (Test-Path -LiteralPath $folder) { [IO.Directory]::Delete($folder, $true) }
		foreach ($file in $Files) { $path = Join-Path $folder $file; [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path)); [IO.File]::WriteAllText($path, 'x') }
	}
	function Get-Rest { (@(Get-ChildItem -LiteralPath $folder -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object Name | Sort-Object) -join ',') }
	$all = 'App\SelfXService.exe', 'App\SelfX.exe', 'App\SelfX.Code.json', 'App\Native\SelfXNative.dll', 'Config\Tool_Config.xml', 'System\App\SelfXService.exe', 'System\Config\Tool_Config.xml'
	try {
		New-InstallCase $all
		Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0
		Assert-Equal (Test-Path -LiteralPath $folder) $false '1618: without a file in use one run removes the whole folder'
		foreach ($held in 'App\SelfX.Code.json', 'App\Native\SelfXNative.dll', 'System\App\SelfXService.exe') {
			New-InstallCase $all
			$lock = [IO.File]::Open((Join-Path $folder $held), 'Open', 'Read', 'Read')
			try { Remove-SelfXInstallFolder -Path $folder -Attempts 2 -DelaySeconds 0 } finally { $lock.Dispose() }
			Assert-Equal (Get-Rest) ((@((Split-Path -Leaf $held), 'SelfXService.exe') | Sort-Object) -join ',') "1618: $held in use: only this file and App\SelfXService.exe stay"
			Assert-Equal (Test-Path -LiteralPath (Join-Path $folder 'App\SelfXService.exe') -PathType Leaf) $true "1618: $held in use: the program with the delete helper stays"
			Assert-Equal (Test-SelfXInstallFolderTarget -InstallFolder $folder) '' "1618: $held in use: the next run accepts the folder without an entry in Apps & Features"
			Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0
			Assert-Equal (Test-Path -LiteralPath $folder) $false "1618: $held released: the next run removes the folder"
		}
		New-InstallCase $all
		$lock = [IO.File]::Open((Join-Path $folder 'App\SelfXService.exe'), 'Open', 'Read', 'Read')
		try { Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0 } finally { $lock.Dispose() }
		Assert-Equal "$(Get-Rest)|$(Test-SelfXInstallFolderTarget -InstallFolder $folder)" 'SelfXService.exe|' '1618: the program itself in use: it stays alone and the folder is accepted'
		# A folder without App\SelfXService.exe (older layout) is removed as before; its content alone is no reason to accept a folder.
		New-InstallCase @('App\SelfX.Code.json', 'data.txt')
		Assert-Equal ((Test-SelfXInstallFolderTarget -InstallFolder $folder) -like '*holds no installation of SelfX*') $true '1618: a folder without the program of SelfX is still refused'
		Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0
		Assert-Equal (Test-Path -LiteralPath $folder) $false '1618: a folder without App\SelfXService.exe is removed as before'
		Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0
		Assert-Equal (Test-Path -LiteralPath $folder) $false '1618: a missing folder is no error'
		# -KeepHelper (the data folder could not be emptied): App\SelfXService.exe stays alone and the next run accepts the folder.
		New-InstallCase $all
		Remove-SelfXInstallFolder -Path $folder -Attempts 1 -DelaySeconds 0 -KeepHelper
		Assert-Equal "$(Get-Rest)|$(Test-Path -LiteralPath (Join-Path $folder 'App\SelfXService.exe') -PathType Leaf)|$(Test-SelfXInstallFolderTarget -InstallFolder $folder)" 'SelfXService.exe|True|' '-KeepHelper: only App\SelfXService.exe stays, the next run accepts the folder'
		# The whole deletion has a time limit: a file that another program never lets go cannot hold the run.
		$lock = [IO.File]::Open((Join-Path $folder 'App\SelfXService.exe'), 'Open', 'Read', 'Read')
		$watch = [Diagnostics.Stopwatch]::StartNew()
		try { $lines = @(Remove-SelfXInstallFolder -Path $folder -Attempts 20 -DelaySeconds 1 -LimitSeconds 2) } finally { $lock.Dispose() }
		Assert-Equal ($watch.Elapsed.TotalSeconds -lt 15) $true 'the deletion ends at its time limit'
		Assert-Equal (($lines -join ' ') -like "*did not end within 2 seconds*") $true 'the deletion that did not end is reported'
	} finally { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
$removeDefinitions = @('Remove-SelfXInstallFolder', 'Test-SelfXInstallFolderTarget' | ForEach-Object { $functionName = $_; $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $functionName }, $true) } | Where-Object { $_ })
Assert-Equal $removeDefinitions.Count 2 'Uninstall.ps1 defines Remove-SelfXInstallFolder and Test-SelfXInstallFolderTarget'
if ($removeDefinitions.Count -eq 2) { foreach ($definition in $removeDefinitions) { . ([scriptblock]::Create($definition.Extent.Text)) }; & $removeFolderTest }
# The delete helper: the private copy first (users cannot open and so cannot hold it), then App, then the older layout, then the former folder.
$helperDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-SelfXDeleteHelper' }, $true)
Assert-Equal ($null -ne $helperDefinition) $true 'Uninstall.ps1 defines Get-SelfXDeleteHelper'
if ($helperDefinition) {
	. ([scriptblock]::Create($helperDefinition.Extent.Text))
	$helperTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-Helper-' + [guid]::NewGuid().ToString('N'))
	try {
		$new = Join-Path $helperTemp 'SelfXService'; $former = Join-Path $helperTemp 'SelfX'
		foreach ($file in "$new\System\App", "$new\App", $new, "$former\System\App", "$former\App") { [void][IO.Directory]::CreateDirectory($file); [IO.File]::WriteAllText((Join-Path $file 'SelfXService.exe'), 'x') }
		foreach ($expected in "$new\System\App", "$new\App", $new, "$former\System\App", "$former\App") {
			Assert-Equal (Get-SelfXDeleteHelper -InstallFolder $new -Former $former) (Join-Path $expected 'SelfXService.exe') 'the delete helper comes from the first place in the fixed order'
			[IO.File]::Delete((Join-Path $expected 'SelfXService.exe'))
		}
		Assert-Equal (Get-SelfXDeleteHelper -InstallFolder $new) (Join-Path $new 'App\SelfXService.exe') 'without a helper: the place in App'
	} finally { Remove-Item -LiteralPath $helperTemp -Recurse -Force -ErrorAction SilentlyContinue }
}
# R3: the work folders of an interrupted update are removed with the delete helper (no link is followed), before the install folder.
foreach ($suffix in '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed', '.Inventory') { Assert-Equal $uninstallText.Contains("'$suffix'") $true "R3: Uninstall.ps1 removes the work folder $suffix" }
Assert-Equal ($uninstallText.IndexOf("'.UpdateOld'") -lt $uninstallText.IndexOf($removeStep)) $true 'R3: the work folders are removed before the install folder'
Assert-Equal ($uninstallText.Contains('$null = @(Remove-SelfXInstallWorkFolder -InstallFolder $InstallFolder -SafeDeleteExe $SafeDeleteExe)')) $true 'R3-R9: Uninstall.ps1 removes the work folders with Remove-SelfXInstallWorkFolder'
$workDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Remove-SelfXInstallWorkFolder' }, $true)
Assert-Equal ($null -ne $workDefinition) $true 'R3-R9: Uninstall.ps1 defines Remove-SelfXInstallWorkFolder'
if ($workDefinition) { . ([scriptblock]::Create($workDefinition.Extent.Text)) }

# The AI help was removed: nothing of it is ended, and the wait after closing windows and status icons stays.
Assert-Equal $uninstallText.Contains('If($SelfXProcesses.Count -gt 0) { Start-Sleep -Seconds 2 }') $true 'the uninstall waits after closing windows and status icons'
Assert-Equal ($uninstallText.Substring($uninstallText.IndexOf('#>')) -match 'SelfX\.Assist|AssistProcesses') $false 'no request of the removed AI help is looked for'

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXUninstallTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
	# A folder that must never be touched: it stands for a place outside ProgramData\SelfXService.
	$outside = Join-Path $temp 'Outside'
	[void][IO.Directory]::CreateDirectory((Join-Path $outside 'Sub'))
	[IO.File]::WriteAllText((Join-Path $outside 'secret.log'), 'must survive')
	[IO.File]::WriteAllText((Join-Path $outside 'Sub\deep.txt'), 'must survive too')

	# -RemoveLogs: the rest of ProgramData\SelfXService is deleted only by the handle-based delete helper (never by path) and before the
	# install folder with the helper is removed. F32: the folder itself is never deleted (a user could take the free name before it is created
	# again): /securedata: protects it first (Protect-SelfXDataFolder), then /cleandata: without /trusted: empties it (Clear-SelfXDataFolder).
	# The step of Uninstall.ps1 runs here with a data folder in the temporary folder.
	Assert-Equal ([regex]::IsMatch($uninstallText, '(?m)^[^#\r\n]*(Remove-Item|\[IO\.(Directory|File)\]::Delete)[^\r\n]*\$DataFolder')) $false '-RemoveLogs: nothing below ProgramData\SelfXService is deleted by path'
	Assert-Equal ([regex]::IsMatch($uninstallText, '(?m)^[^#\r\n]*Remove-SelfXTreeSafe -Exe \$SafeDeleteExe -Path \$DataFolder\b')) $false 'F32: -RemoveLogs never deletes ProgramData\SelfXService itself'
	$protectAt = $uninstallText.IndexOf('Protect-SelfXDataFolder -Exe $SafeDeleteExe -Path $DataFolder')
	$clearAt = $uninstallText.IndexOf('Clear-SelfXDataFolder -Exe $SafeDeleteExe -Path $DataFolder')
	Assert-Equal ($protectAt -gt 0 -and $protectAt -lt $clearAt) $true 'F32: ProgramData\SelfXService is protected before it is emptied'
	Assert-Equal ($clearAt -lt $uninstallText.IndexOf($removeStep)) $true '-RemoveLogs: ProgramData\SelfXService is emptied before the install folder (with the helper) is removed'
	$removeLogsStep = $ast.Find({ param($node) $node -is [Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -eq '$RemoveLogs' -and $node.Extent.Text.Contains('Protect-SelfXDataFolder') }, $true)
	$exitStep = $ast.Find({ param($node) $node -is [Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -eq '$DataFolderUnprotected' }, $true)
	$safeDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Remove-SelfXTreeSafe' }, $true)
	$protectDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Protect-SelfXDataFolder' }, $true)
	$clearDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Clear-SelfXDataFolder' }, $true)
	Assert-Equal ($null -ne $protectDefinition) $true 'F19: Uninstall.ps1 defines Protect-SelfXDataFolder'
	Assert-Equal ($null -ne $clearDefinition) $true 'F32: Uninstall.ps1 defines Clear-SelfXDataFolder'
	Assert-Equal ($null -ne $removeLogsStep) $true 'Uninstall.ps1 has the -RemoveLogs step for ProgramData\SelfXService'
	Assert-Equal ($null -ne $exitStep) $true 'F32: Uninstall.ps1 counts a data folder that could not be protected in its exit code'
	Assert-Equal ($null -ne $safeDefinition) $true 'Uninstall.ps1 defines Remove-SelfXTreeSafe'
	if ($removeLogsStep -and $exitStep -and $protectDefinition -and $clearDefinition) {
		$data = Join-Path $temp 'ProgramData\SelfXService'
		[void][IO.Directory]::CreateDirectory((Join-Path $data 'Logs'))
		[IO.File]::WriteAllText((Join-Path $data 'Logs\SelfXService.log'), 'machine log')
		$DataFolder = $data
		. ([scriptblock]::Create($protectDefinition.Extent.Text))
		. ([scriptblock]::Create($clearDefinition.Extent.Text))
		# F32: both functions with a stand-in for the helper (a script in the temporary folder that writes down its arguments and answers like
		# SafeTree.Run). The account of this run is trusted below the folder besides SYSTEM and the administrators: the open transcript
		# Logs\Uninstall.log can belong to an administrator who uninstalls by hand, and /securedata: then keeps it instead of judging it for
		# removal (a held entry of a trusted owner is kept without an error: Test-SafeDelete.ps1, F17).
		function Invoke-SelfXWithoutRuntimeVariables { param([scriptblock]$Action) & $Action }
		$fakeHelper = Join-Path $temp 'FakeHelper.ps1'
		[IO.File]::WriteAllText($fakeHelper, '$global:SelfXFakeHelperCalls.Add($args -join ''|''); $global:SelfXFakeHelperOutput; exit $global:SelfXFakeHelperExit')
		$global:SelfXFakeHelperCalls = New-Object System.Collections.Generic.List[string]
		function Invoke-FakeHelper([scriptblock]$Call, [string[]]$Output, [int]$Code) {
			$global:SelfXFakeHelperCalls.Clear(); $global:SelfXFakeHelperOutput = $Output; $global:SelfXFakeHelperExit = $Code
			$all = @(& $Call)
			$lines = @($all | Where-Object { $_ -is [string] })
			[pscustomobject]@{ Lines = $lines; First = "$($lines | Select-Object -First 1)"; Result = (@($all | Where-Object { $_ -is [bool] }) -join ','); Calls = ($global:SelfXFakeHelperCalls -join ';') }
		}
		$runSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
		$runTrusted = @('S-1-5-18', 'S-1-5-32-544'); if ($runTrusted -notcontains $runSid) { $runTrusted += $runSid }
		$r = Invoke-FakeHelper { Protect-SelfXDataFolder -Exe $fakeHelper -Path $data } @('SELFX-SAFEDELETE-OK') 0
		Assert-Equal "$($r.Result)|$($r.Lines.Count)" 'True|0' 'F32: a protected data folder gives $true without a line'
		Assert-Equal $r.Calls "/securedata:$data|/trusted:$($runTrusted -join ';')" 'F32: /securedata: trusts SYSTEM, the administrators and the account of this run, nothing else'
		Assert-Equal (@((($r.Calls -split '/trusted:')[1]) -split ';') -contains $runSid) $true 'F32: the account of this run (owner of the open transcript) is trusted below the data folder'
		# Owner and rules are set, but an entry could not be removed (SafeTree.Run writes SELFX-SAFEDELETE-FAILED only after that): protected.
		$r = Invoke-FakeHelper { Protect-SelfXDataFolder -Exe $fakeHelper -Path $data } @("SELFX-SAFEDELETE-ERROR: $data\Logs\Install.log (Windows error 32)", 'SELFX-SAFEDELETE-FAILED: 1') 1
		$prefixOk = $r.First.StartsWith('Protected, but not every link or entry of another owner in it could be removed yet: ' + $data + ' (')
		Assert-Equal "$($r.Result)|$($r.Lines.Count)|$prefixOk" 'True|1|True' 'F32: protected with an entry that could not be removed: $true, and the line says that it is protected'
		# Not protected (SafeTree.SecureData gave up and SELFX-SAFEDELETE-ERROR ends the output), no marker, another exit code: $false and the reason.
		foreach ($case in @(
			@(@("SELFX-SAFEDELETE-ERROR: $data is owned by an account that is not trusted and is in use: it cannot be replaced"), 1),
			@(@('SELFX-SAFEDELETE-ERROR: UnauthorizedAccessException'), 1),
			@(@('nothing'), 0),
			@(@('SELFX-SAFEDELETE-FAILED: 1'), 2))) {
			$r = Invoke-FakeHelper { Protect-SelfXDataFolder -Exe $fakeHelper -Path $data } $case[0] $case[1]
			$prefixOk = $r.First.StartsWith('Not protected: ' + $data + ' (')
			Assert-Equal "$($r.Result)|$($r.Lines.Count)|$prefixOk" 'False|1|True' "F32: not protected ($($case[0][0]), exit code $($case[1])): `$false and the reason"
		}
		# Clear-SelfXDataFolder: /cleandata: without /trusted: (no owner is kept; the folder itself stays). What stays is named.
		$r = Invoke-FakeHelper { Clear-SelfXDataFolder -Exe $fakeHelper -Path $data } @('SELFX-SAFEDELETE-OK') 0
		Assert-Equal "$($r.Calls)|$($r.Lines.Count)" "/cleandata:$data|0" 'F32: the data folder is emptied with /cleandata: and without /trusted:, without a line'
		foreach ($case in @(
			@(@("SELFX-SAFEDELETE-INUSE: $data\Logs\SelfXService.log (in use in a folder that a user can change; kept)", 'SELFX-SAFEDELETE-OK'), 0),
			@(@("SELFX-SAFEDELETE-ERROR: $data\Logs\SelfXService.log (Windows error 5)", 'SELFX-SAFEDELETE-FAILED: 1'), 1))) {
			$r = Invoke-FakeHelper { Clear-SelfXDataFolder -Exe $fakeHelper -Path $data } $case[0] $case[1]
			$prefixOk = $r.First.StartsWith('Not deleted completely: ' + $data + ' (')
			Assert-Equal "$($r.Lines.Count)|$prefixOk" '1|True' "F32: an entry that stays in the protected folder is named ($($case[0][0]))"
		}
		Remove-Item -Path Function:\Invoke-SelfXWithoutRuntimeVariables, Function:\Invoke-FakeHelper
		Remove-Variable -Name SelfXFakeHelperCalls, SelfXFakeHelperOutput, SelfXFakeHelperExit -Scope Global

		$script:stepCalls = New-Object System.Collections.Generic.List[string]
		function Stop-Transcript { $script:stepCalls.Add('stop transcript') }
		# The helper is missing (for example the install folder is gone already): nothing is deleted, the reason is written, the run fails.
		$RemoveLogs = $true; $DataFoldersSafe = $true; $Transcript = $true; $DataFolderUnprotected = $false; $SafeDeleteExe = Join-Path $temp 'NoInstall\App\SelfXService.exe'
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Logs\SelfXService.log')) $true '-RemoveLogs without the delete helper: nothing is deleted'
		Assert-Equal ($lines -join ' | ') "Not emptied (the delete helper is missing, for example after an uninstallation without -RemoveLogs): $data" '-RemoveLogs without the delete helper: the reason is written'
		Assert-Equal "$($script:stepCalls.Count)|$Transcript|$DataFolderUnprotected|$DataFolderHelperMissing" '0|True|True|True' 'F32: not protected: the transcript goes on (it records the reason), the run fails and the closing line names the missing helper'
		$uninstallText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
		Assert-Equal ($uninstallText.Contains('was not emptied: the delete helper is missing. Install SelfX again and uninstall it with -RemoveLogs, or delete the folder as an administrator.')) $true '-RemoveLogs without the delete helper: the closing line says how to empty the folder'
		# No usable .NET runtime: a helper that is there is not started, nothing is deleted.
		$script:SelfXHelperProblem = 'no runtime'; $DataFolderUnprotected = $false; $SafeDeleteExe = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		$script:SelfXHelperProblem = ''
		Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Logs\SelfXService.log')) $true '-RemoveLogs without a usable .NET runtime: nothing is deleted'
		Assert-Equal ($lines -join ' | ') "Not protected again (the helper cannot run): $data" '-RemoveLogs without a usable .NET runtime: the helper is not started, the reason is written'
		Assert-Equal $DataFolderUnprotected $false '-RemoveLogs without a usable .NET runtime: no failure of the uninstallation (the folder stays as it is)'
		# The helper is replaced. F32: the folder is protected while the transcript still runs (it records the result; its file belongs to a
		# trusted account), then the transcript ends and the folder is emptied. The folder itself never goes to /removetree:.
		function Remove-SelfXTreeSafe { param([string]$Exe, [string]$Path) $script:stepCalls.Add("removetree:$Exe|$Path"); return $true }
		function Protect-SelfXDataFolder { param([string]$Exe, [string]$Path) $script:stepCalls.Add("protect:$Exe|$Path"); return $script:protectResult }
		function Clear-SelfXDataFolder { param([string]$Exe, [string]$Path) $script:stepCalls.Add("clear:$Exe|$Path") }
		$stepExe = 'C:\Program Files\SelfXService\App\SelfXService.exe'
		$script:protectResult = $true; $SafeDeleteExe = $stepExe; $Transcript = $true; $DataFolderUnprotected = $false; $script:stepCalls.Clear()
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal ($script:stepCalls -join ';') "protect:$stepExe|$data;stop transcript;clear:$stepExe|$data" 'F32: protected first (the transcript still runs), then the transcript ends, then the folder is emptied; it is never deleted itself'
		Assert-Equal "$($lines.Count)|$Transcript|$DataFolderUnprotected" '0|False|False' 'F32: protected and emptied: no message, the transcript is not ended a second time at the end, the run does not fail'
		$script:stepCalls.Clear(); $Transcript = $false
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal ($script:stepCalls -join ';') "protect:$stepExe|$data;clear:$stepExe|$data" '-RemoveLogs: no transcript is ended when none runs'
		# Not protected: the folder is not emptied, the transcript goes on, the run fails.
		$script:protectResult = $false; $Transcript = $true; $script:stepCalls.Clear()
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal "$($script:stepCalls -join ';')|$Transcript|$DataFolderUnprotected" "protect:$stepExe|$data|True|True" 'F32: a data folder that could not be protected is not emptied, the transcript records it and the run fails'
		# A folder of the user data could not be removed before (a user holds a file): the folder is protected and emptied all the same.
		$script:protectResult = $true; $DataFolderLeft = $false
		$script:stepCalls.Clear(); $DataFoldersSafe = $false; $Transcript = $true; $DataFolderUnprotected = $false
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal ($script:stepCalls -join ';') "protect:$stepExe|$data;stop transcript;clear:$stepExe|$data" '-RemoveLogs: a held file of a user does not keep the rest of the data'
		Assert-Equal ($lines -join ' | ') 'A part of the user data could not be removed yet; the rest is deleted.' '-RemoveLogs: the reason is written'
		Assert-Equal "$DataFolderUnprotected|$DataFolderLeft" 'False|True' '-RemoveLogs: what is still in the folder is noticed (the run ends with 1618 and keeps the helper)'
		# Without -RemoveLogs nothing happens.
		$script:stepCalls.Clear(); $RemoveLogs = $false; $DataFoldersSafe = $true
		$lines = @(. ([scriptblock]::Create($removeLogsStep.Extent.Text)))
		Assert-Equal "$($script:stepCalls.Count)|$($lines.Count)" '0|0' 'Without -RemoveLogs ProgramData\SelfXService is not touched'
		# F32: the exit code. A data folder that could not be protected gives 1 and a line, also when everything else was removed; otherwise
		# the exit code stays as it was.
		$script:SelfXExitFailed = 1
		foreach ($case in @(@($true, 0, 1, 1), @($true, 1618, 1, 1), @($false, 0, 0, 0), @($false, 1618, 1618, 0))) {
			$DataFolderUnprotected = $case[0]; $ExitCode = $case[1]
			$lines = @(. ([scriptblock]::Create($exitStep.Extent.Text)))
			Assert-Equal "$ExitCode|$($lines.Count)" "$($case[2])|$($case[3])" "F32: exit code with an unprotected data folder = $($case[0]) after $($case[1])"
		}
		Remove-Item -Path Function:\Stop-Transcript, Function:\Remove-SelfXTreeSafe, Function:\Protect-SelfXDataFolder, Function:\Clear-SelfXDataFolder
	}

	# R3-R9: the work folders next to the install folder, run in the temporary folder: a folder, a file and a junction to a folder outside are
	# removed; the target of the junction stays. The delete helper is replaced by a delete that removes a link itself, never its target.
	function Remove-SelfXTreeSafe {
		param([string]$Exe, [string]$Path)
		$item = Get-Item -LiteralPath $Path -Force
		if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($Path) } elseif ($item.PSIsContainer) { [IO.Directory]::Delete($Path, $true) } else { [IO.File]::Delete($Path) }
		return $true
	}
	$install = Join-Path $temp 'SelfX'
	New-Item -ItemType Directory -Path $install, ($install + '.UpdateOld\App'), ($install + '.ConfigStage') -Force | Out-Null
	[IO.File]::WriteAllText(($install + '.UpdateOld\App\SelfX.exe'), 'old')
	[IO.File]::WriteAllText(($install + '.UpdateDone'), 'a file at the place of the folder')
	New-Item -ItemType Junction -Path ($install + '.UpdateStage') -Value $outside | Out-Null
	$found = @(Remove-SelfXInstallWorkFolder -InstallFolder $install -SafeDeleteExe 'helper.exe')
	Assert-Equal $found.Count 4 'R3-R9: the four work folders that were there are found'
	foreach ($suffix in '.ConfigStage', '.ConfigOld', '.ConfigStage.Failed', '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed') { Assert-Equal (Test-Path -LiteralPath ($install + $suffix)) $false "R3-R9: $suffix is gone" }
	Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'secret.log')) $true 'R3-R9: the target of a junction at the place of a work folder is untouched'
	Assert-Equal (Test-Path -LiteralPath $install) $true 'R3-R9: the install folder itself is not touched by this step'

	# Without a usable .NET runtime (no helper): a work folder goes only when every entry in it is as Install.ps1 leaves it, one entry at a time,
	# never through a link. A link or a right of another account keeps the folder (one line); an entry in use is 1618.
	foreach ($name in 'Test-SelfXUninstallEntry', 'Remove-SelfXProtectedTree') {
		$found = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $found) $true "No helper: Uninstall.ps1 defines $name"
		if ($found) { . ([scriptblock]::Create($found.Extent.Text)) }
	}
	$noHelper = Join-Path $temp 'NoHelper'
	New-Item -ItemType Directory -Path $noHelper, ($noHelper + '.UpdateOld\App\Sub'), ($noHelper + '.ConfigStage'), ($noHelper + '.UpdateFailed'), ($noHelper + '.UpdateStage') -Force | Out-Null
	[IO.File]::WriteAllText(($noHelper + '.UpdateOld\App\Sub\SelfX.exe'), 'old')
	[IO.File]::WriteAllText(($noHelper + '.UpdateOld\App\readonly.txt'), 'old')
	[IO.File]::SetAttributes(($noHelper + '.UpdateOld\App\readonly.txt'), [IO.FileAttributes]::ReadOnly)
	$noHelperLink = $noHelper + '.ConfigStage\Link'
	New-Item -ItemType Junction -Path $noHelperLink -Value $outside | Out-Null
	$null = & (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') ($noHelper + '.UpdateFailed') /grant '*S-1-5-32-545:(OI)(CI)M' 2>&1
	[IO.File]::WriteAllText(($noHelper + '.UpdateStage\held.txt'), 'held')
	$held = [IO.File]::Open(($noHelper + '.UpdateStage\held.txt'), 'Open', 'Read', 'None')
	$script:SelfXHelperProblem = 'no runtime'
	try {
		$found = @(Remove-SelfXInstallWorkFolder -InstallFolder $noHelper -SafeDeleteExe 'helper.exe')
		Assert-Equal $found.Count 4 'No helper: the four work folders that were there are found'
		Assert-Equal (Test-Path -LiteralPath ($noHelper + '.UpdateOld')) $false 'No helper: a work folder as Install.ps1 leaves it is removed (also a read-only file)'
		Assert-Equal "$(Test-Path -LiteralPath ($noHelper + '.ConfigStage'))|$(Test-Path -LiteralPath (Join-Path $outside 'secret.log'))|$(Test-Path -LiteralPath (Join-Path $outside 'Sub\deep.txt'))" 'True|True|True' 'No helper: a work folder with a junction in it stays, the target is untouched'
		Assert-Equal (Test-Path -LiteralPath ($noHelper + '.UpdateFailed')) $true 'No helper: a work folder that users may change stays'
		Assert-Equal (Test-Path -LiteralPath ($noHelper + '.UpdateStage\held.txt')) $true 'No helper: a file in use stays'
		Assert-Equal $script:SelfXWorkFolderFailed $true 'No helper: a file in use ends the run with 1618'
		Assert-Equal @($script:SelfXWorkFolderLines | Where-Object { $_ -like 'Not deleted without the delete helper*' }).Count 2 'No helper: one line for each work folder that is refused'
		Assert-Equal (Remove-SelfXProtectedTree -Path $noHelperLink) 'Refused' 'No helper: a junction itself is refused, never entered'
		Assert-Equal (Remove-SelfXProtectedTree -Path (Join-Path $temp 'NoSuchFolder')) 'Removed' 'No helper: a folder that is not there needs nothing'
	}
	finally {
		$held.Dispose()
		$script:SelfXHelperProblem = ''
		if (Test-Path -LiteralPath $noHelperLink) { [IO.Directory]::Delete($noHelperLink) }
	}
	Assert-Equal ([regex]::IsMatch($uninstallText, '(?m)^[^#\r\n]*Remove-Item[^\r\n]*\$WorkFolder')) $false 'No helper: a work folder is never deleted with Remove-Item'
	Assert-Equal ($uninstallText.Contains('-or $script:SelfXWorkFolderFailed ')) $true 'No helper: a work folder that could not be deleted counts for the exit code'
	Assert-Equal ($uninstallText.Contains('-or $script:SelfXWorkFolderFailed -or $DataFolderLeft -or $script:SelfXHelperBusy)')) $true 'data that stayed and a held helper count for the exit code'
} finally {
	Get-ChildItem -LiteralPath $temp -Force -ErrorAction SilentlyContinue | ForEach-Object {
		if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { try { [IO.Directory]::Delete($_.FullName) } catch {} }
	}
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# Former folders (until 3.1.2): the same functions as in Install.ps1, run in a temporary folder with a delete that never follows a link.
$installAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$null, [ref]$null)
$leftDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXFormerLeft' }, $true)
Assert-Equal ($null -ne $leftDefinition) $true 'Former folders: Uninstall.ps1 defines Test-SelfXFormerLeft'
if ($leftDefinition) { . ([scriptblock]::Create($leftDefinition.Extent.Text)) }
foreach ($name in 'Test-SelfXFormerProgram', 'Test-SelfXPrivateData', 'Remove-SelfXFormerInstallation') {
	$find = { param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure()
	$own = $ast.Find($find, $true); $other = $installAst.Find($find, $true)
	Assert-Equal ($null -ne $own -and $null -ne $other -and $own.Extent.Text -ceq $other.Extent.Text) $true "Former folders: $name is the same text in Install.ps1 and Uninstall.ps1"
	if ($own) { . ([scriptblock]::Create($own.Extent.Text)) }
}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFormerTests-' + [guid]::NewGuid().ToString('N'))
try {
	$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$sids = @('S-1-5-18', 'S-1-5-32-544', $me)
	$program = Join-Path $temp 'PF\SelfX'; $data = Join-Path $temp 'PD\SelfX'; $outside = Join-Path $temp 'Outside'
	[void][IO.Directory]::CreateDirectory($outside); [IO.File]::WriteAllText((Join-Path $outside 'keep.txt'), 'keep')
	$script:deleted = New-Object System.Collections.Generic.List[string]
	$delete = {
		param($Path)
		$script:deleted.Add($Path.Substring($temp.Length + 1))
		$item = Get-Item -LiteralPath $Path -Force
		if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($Path) } elseif ($item.PSIsContainer) { [IO.Directory]::Delete($Path, $true) } else { [IO.File]::Delete($Path) }
	}
	function New-FormerCase {
		foreach ($path in $program, $data) { if (Test-Path -LiteralPath $path) { [IO.Directory]::Delete($path, $true) } }
		foreach ($folder in 'App', 'Config', 'System\App') { [void][IO.Directory]::CreateDirectory((Join-Path $program $folder)) }
		foreach ($file in 'App\SelfXService.exe', 'App\SelfX.Code.json', 'Config\SelfX.Config.json', 'System\App\SelfX.Code.json') { [IO.File]::WriteAllText((Join-Path $program $file), 'x') }
		foreach ($folder in 'Reports', 'Cache', 'Inventory', 'Logs', 'Foreign') { [void][IO.Directory]::CreateDirectory((Join-Path $data $folder)) }
		$null = & $icaclsExe $data /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($me):(OI)(CI)F" 2>&1
		$script:deleted.Clear()
	}
	function Invoke-Former([string[]]$Names = @('Reports', 'Cache', 'Inventory')) { return @(Remove-SelfXFormerInstallation -Folder $program -DataFolder $data -Delete $delete -DataNames $Names -TrustedSids $sids -Attempts 1 -DelaySeconds 0) }
	function Get-Names([string]$Path) { return ((@(Get-ChildItem -LiteralPath $Path -Force | ForEach-Object Name) | Sort-Object) -join ',') }

	New-FormerCase
	$null = Invoke-Former
	Assert-Equal "$(Test-Path -LiteralPath $program)|$(Get-Names $data)" 'False|Foreign,Logs' 'Former folders: the program is gone, of the data only Reports, Cache and Inventory'
	Assert-Equal $script:deleted[$script:deleted.Count - 1] 'PF\SelfX.UpdateFailed' 'Former folders: App goes last, after one rename'
	New-FormerCase
	$null = Invoke-Former @('Reports', 'Cache', 'Inventory', 'Logs')
	Assert-Equal (Get-Names $data) 'Foreign' 'Former folders: -RemoveLogs also removes the former logs, nothing else'
	# Another program with the same folder names: nothing is touched.
	New-FormerCase
	[IO.File]::Delete((Join-Path $program 'App\SelfX.Code.json')); [IO.File]::WriteAllText((Join-Path $program 'Tool_Config.xml'), 'foreign')
	$null = & $icaclsExe $data /grant '*S-1-5-32-545:(OI)(CI)RX' 2>&1
	$lines = Invoke-Former
	Assert-Equal "$($script:deleted.Count)|$($lines.Count)|$(Get-Names $program)|$(Get-Names $data)" '0|0|App,Config,System,Tool_Config.xml|Cache,Foreign,Inventory,Logs,Reports' 'Former folders: without the list of SelfX and with other rights nothing is deleted'
	New-FormerCase
	$null = & $icaclsExe $data /inheritance:e 2>&1
	Assert-Equal (Test-SelfXPrivateData -DataFolder $data -TrustedSids $sids) $false 'Former folders: a data folder with inherited rights is not ours'
	# Config without its list and files of another program next to App stay.
	New-FormerCase
	[IO.File]::Delete((Join-Path $program 'Config\SelfX.Config.json')); [IO.File]::WriteAllText((Join-Path $program 'other.exe'), 'foreign')
	$null = Invoke-Former
	Assert-Equal (Get-Names $program) 'Config,other.exe' 'Former folders: a Config without the list of SelfX and a foreign file stay'
	# A link in the place of Config, of App and of the data folder is never followed.
	New-FormerCase
	[IO.Directory]::Delete((Join-Path $program 'Config'), $true); $null = New-Item -ItemType Junction -Path (Join-Path $program 'Config') -Value $outside
	$null = Invoke-Former
	Assert-Equal "$(Get-Names $program)|$(Get-Names $outside)" 'Config|keep.txt' 'Former folders: a junction at the place of Config is left alone'
	[IO.Directory]::Delete((Join-Path $program 'Config'))
	New-FormerCase
	[IO.Directory]::Move((Join-Path $program 'App'), (Join-Path $temp 'RealApp')); $null = New-Item -ItemType Junction -Path (Join-Path $program 'App') -Value (Join-Path $temp 'RealApp')
	Assert-Equal (Test-SelfXFormerProgram -Folder $program) $false 'Former folders: a junction at the place of App is not our program'
	[IO.Directory]::Delete((Join-Path $program 'App'))
	$dataLink = Join-Path $temp 'DataLink'; $null = New-Item -ItemType Junction -Path $dataLink -Value $data
	Assert-Equal (Test-SelfXPrivateData -DataFolder $dataLink -TrustedSids $sids) $false 'Former folders: a junction at the place of the data folder is not used'
	[IO.Directory]::Delete($dataLink)
	# App in use: a line, no error, and App stays as the proof for the next run.
	New-FormerCase
	$lock = [IO.File]::Open((Join-Path $program 'App\SelfXService.exe'), 'Open', 'Read', 'None')
	try { $lines = Invoke-Former } finally { $lock.Dispose() }
	Assert-Equal "$($lines[-1] -like 'The former program of SelfX could not be removed completely:*')|$(Test-SelfXFormerProgram -Folder $program)|$(Test-SelfXFormerLeft -Folder $program)" 'True|True|True' 'Former folders: a file in use is a line in the log, the next run can repeat it, the uninstallation is not complete'
	$null = Invoke-Former
	Assert-Equal "$(Test-Path -LiteralPath $program)|$(Test-SelfXFormerLeft -Folder $program)" 'False|False' 'Former folders: the next run finishes it'
	# A file of Config in use: Config stays complete with its list, App stays as the proof, and the next run removes both.
	New-FormerCase
	[IO.File]::WriteAllText((Join-Path $program 'Config\Tool_Config.xml'), 'x')
	$lock = [IO.File]::Open((Join-Path $program 'Config\Tool_Config.xml'), 'Open', 'Read', 'None')
	try { $null = Invoke-Former } finally { $lock.Dispose() }
	Assert-Equal "$(Get-Names (Join-Path $program 'Config'))|$(Test-SelfXFormerProgram -Folder $program)" 'SelfX.Config.json,Tool_Config.xml|True' 'Former folders: Config with a file in use stays complete'
	$null = Invoke-Former
	Assert-Equal (Test-Path -LiteralPath $program) $false 'Former folders: the next run removes Config and App'
	# A report of a user in use: the other data folders and the program are removed all the same.
	New-FormerCase
	[IO.File]::WriteAllText((Join-Path $data 'Reports\r.txt'), 'x')
	$lock = [IO.File]::Open((Join-Path $data 'Reports\r.txt'), 'Open', 'Read', 'None')
	try { $lines = Invoke-Former } finally { $lock.Dispose() }
	Assert-Equal "$(Test-Path -LiteralPath $program)|$(Get-Names $data)|$(@($lines | Where-Object { $_ -like 'The former data folder could not be removed completely:*' }).Count)" 'False|Foreign,Logs,Reports|1' 'Former folders: a report in use stops only its own folder'
	# -InstallFolder names the former folder itself: only the data.
	New-FormerCase
	$null = @(Remove-SelfXFormerInstallation -Folder $program -DataFolder $data -Delete $delete -TrustedSids $sids -Attempts 1 -DelaySeconds 0 -DataOnly)
	Assert-Equal "$(Get-Names $program)|$(Get-Names $data)" 'App,Config,System|Foreign,Logs' 'Former folders: DataOnly leaves the program alone'
	# Files of another program alone are no rest of SelfX.
	[IO.Directory]::Delete((Join-Path $program 'App'), $true)
	Assert-Equal (Test-SelfXFormerLeft -Folder $program) $false 'Former folders: a folder without the program of SelfX does not count as a rest'
} finally {
	foreach ($path in (Join-Path $temp 'PF\SelfX\Config'), (Join-Path $temp 'PF\SelfX\App'), (Join-Path $temp 'DataLink')) { $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue; if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { [IO.Directory]::Delete($path) } }
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

Assert-Equal $uninstallText.Contains('If(($RemainingFiles.Count -gt 0) -or $ServiceLeft -or $FormerLeft -or $script:SelfXWorkFolderFailed -or $DataFolderLeft -or $script:SelfXHelperBusy)') $true 'Former folders: a rest of the former program is no success (1618, tried again)'
# F25: Uninstall.log is written only into protected folders. -RemoveLogs deletes ProgramData\SelfXService also on a run that ends with 1618; before
# the retry a standard user can create Logs and turn it into a link. Rights are set with icacls on the test folder only (no administrator
# rights needed).
$logFolderDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXUninstallLogFolder' }, $true)
Assert-Equal ($null -ne $logFolderDefinition) $true 'F25: Uninstall.ps1 defines Test-SelfXUninstallLogFolder'
if ($logFolderDefinition) {
	. ([scriptblock]::Create($logFolderDefinition.Extent.Text))
	$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-UninstallLog-' + [guid]::NewGuid().ToString('N'))
	try {
		$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
		$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
		$dataRoot = Join-Path $temp 'SelfX'
		$logs = Join-Path $dataRoot 'Logs'
		[void][IO.Directory]::CreateDirectory($logs)
		$null = & $icaclsExe $dataRoot /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($me):(OI)(CI)F" 2>&1
		Assert-Equal $LASTEXITCODE 0 'F25: the rights of the test data folder are set'
		Assert-Equal (Test-SelfXUninstallLogFolder -Path $dataRoot) $true 'F25: a protected data folder of this account passes'
		Assert-Equal (Test-SelfXUninstallLogFolder -Path $logs) $true 'F25: Logs that inherits the protected rules passes'
		Assert-Equal (Test-SelfXUninstallLogFolder -Path (Join-Path $dataRoot 'Missing')) $false 'F25: a missing folder does not pass'
		$null = & $icaclsExe $dataRoot /grant '*S-1-5-32-545:(OI)(CI)M' 2>&1
		Assert-Equal (Test-SelfXUninstallLogFolder -Path $dataRoot) $false 'F25: a data folder that Users may change does not pass'
		Assert-Equal (Test-SelfXUninstallLogFolder -Path $logs) $false 'F25: Logs that inherits a Users write rule does not pass'
		$null = & $icaclsExe $dataRoot /remove:g '*S-1-5-32-545' 2>&1
		$target = Join-Path $temp 'LinkTarget'
		[void][IO.Directory]::CreateDirectory($target)
		[IO.Directory]::Delete($logs)
		$null = New-Item -ItemType Junction -Path $logs -Value $target
		try { Assert-Equal (Test-SelfXUninstallLogFolder -Path $logs) $false 'F25: a Logs folder that is a junction does not pass' } finally { [IO.Directory]::Delete($logs) }
	} finally {
		Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
	}
}
$uninstallText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
$transcriptAt = $uninstallText.IndexOf('Start-Transcript -Path')

# The lock of Install.ps1: the same text, taken before the log, the service and every folder; held = nothing changed, 1618.
$lockPattern = '(?s)# SELFX-LOCK-BEGIN.*?# SELFX-LOCK-END'
$installLockBlock = [regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1')), $lockPattern).Value
Assert-Equal ($installLockBlock.Length -gt 1000 -and [regex]::Match($uninstallText, $lockPattern).Value.Replace("`r`n", "`n") -ceq $installLockBlock.Replace("`r`n", "`n")) $true 'Lock: the block SELFX-LOCK is the same text in Install.ps1 and Uninstall.ps1'
$uninstallMain = $uninstallText.Substring($uninstallText.IndexOf('$IsAdmin = ([Security.Principal.WindowsPrincipal]'))
$lockAt = $uninstallMain.IndexOf('$script:SelfXInstallLock = Enter-SelfXInstallLock -InstallFolder $InstallFolder')
foreach ($later in 'Start-Transcript -Path', 'Stop-Service -Name $ServiceName', 'Remove-SelfXEventLog', 'Remove-SelfXInstallFolder -Path $InstallFolder') {
	Assert-Equal ($lockAt -gt 0 -and $uninstallMain.IndexOf($later) -gt $lockAt) $true "Lock: Uninstall.ps1 holds the lock before $later"
}
Assert-Equal ($uninstallMain -match "If\(\`$LockBusy\) \{[^\n]*Nothing was changed[^\n]*exit \`$script:SelfXExitRetry \}") $true 'Lock: a held lock changes nothing and ends with 1618'
Assert-Equal ($uninstallMain.Contains('$script:SelfXFormerLock = Enter-SelfXInstallLock -InstallFolder $FormerInstallFolder')) $true 'Lock: the former folder of a version up to 3.1.2 is locked too'
. ([scriptblock]::Create($installLockBlock))
$lockTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXUninstallLock-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($lockTemp)
try {
	$lockSids = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
	$first = Enter-SelfXInstallLock -InstallFolder (Join-Path $lockTemp 'SelfXService') -FullControlSids $lockSids
	try { Assert-Equal "$($null -ne $first)|$($null -eq (Enter-SelfXInstallLock -InstallFolder (Join-Path $lockTemp 'SelfXService') -FullControlSids $lockSids))" 'True|True' 'Lock: a second run finds the lock held' }
	finally { if ($first) { $first.Dispose() } }
}
finally { Remove-Item -LiteralPath $lockTemp -Recurse -Force -ErrorAction SilentlyContinue }
$guard = "(Test-SelfXUninstallLogFolder -Path `$DataFolder) -and (Test-SelfXUninstallLogFolder -Path (Join-Path `$DataFolder 'Logs'))"
Assert-Equal ([regex]::Matches($uninstallText, 'Start-Transcript').Count) 1 'F25: Uninstall.ps1 starts one transcript'
Assert-Equal ($uninstallText.IndexOf($guard) -ge 0 -and $uninstallText.IndexOf($guard) -lt $transcriptAt -and ($transcriptAt - $uninstallText.IndexOf($guard)) -lt 300) $true 'F25: the transcript starts only after the check of ProgramData\SelfXService and Logs'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. Junctions are removed, never followed."
exit 0
