<#
.SYNOPSIS
    Tests the check of the prebuilt programs (.NET 10) of Install.ps1.

.DESCRIPTION
    Takes the function Test-SelfXPrebuiltBinaries out of Install.ps1 (the script itself is never run: it would
    install SelfX) and runs it against a fake package in a temporary folder. Nothing is built or installed.
    Checked: a complete, matching Bin is accepted; a missing Bin folder, a missing file, a changed file, a changed
    source, a broken or missing manifest, an unknown manifest format and the manifest format of the old
    on-device compiler (version 1) are refused. The copy step (Copy-SelfXPayload, Test-SelfXInstalledFiles)
    is run against a package in the layout App/Config and an install folder in the old layout (update 3.0.2 -> 3.1.0).
    Trust mode Signature: the functions for -TrustedSigner, the mode and the downgrade check, the signatures and the two signed
    catalogs of the package and the trust anchor are taken out of Install.ps1. Part 1 replaces Get-AuthenticodeSignature and
    Test-FileCatalog by functions of this test; the anchor is written to a test key below HKCU\Software (removed at the end).
    Part 2 signs a small package with self-signed test certificates of the current user and needs two of them as trusted roots
    (Cert:\LocalMachine\Root with administrator rights, otherwise Cert:\CurrentUser\Root, where Windows asks for confirmation): it
    runs in CI or with SELFX_TEST_ALLOW_ROOT_IMPORT=1 and removes the certificates at the end.
    Windows PowerShell 5.1: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-InstallBinaries.ps1

.NOTES
    Name    : Test-InstallBinaries.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 3.1.30
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Layout App/Config: update from the old layout (3.0.2) and from the new layout, mixed state, empty left-over
                                              folder, locked file, package in the old layout, paths of service, starter, shortcut and uninstall entry.
    3.1.0    2026-11-27  fubu2k               Trust mode Signature: list of -TrustedSigner, mode and downgrade, signatures and both catalogs of the package
                                              (replaced cmdlets and, with a trusted test root, real certificates), copy step, trust anchor in a test key.
    3.1.0    2026-11-27  fubu2k               Trust mode Signature: both catalogs are installed next to their lists and compared after the copy; no
                                              catalog in the mode Hash
    3.1.0    2026-11-28  fubu2k               Windows check: Windows 11 25H2 and Windows Server 2022/2025 with Desktop Experience are accepted; Server Core,
                                              a domain controller, Windows Enterprise multi-session and unreadable values are refused
    3.1.0    2026-11-28  fubu2k               Disturb library (Disturb/SelfXDisturb.dll) in the fake package, the layout test and its refusal cases.
    3.1.0    2026-11-28  fubu2k               Native library (Native/SelfXNative.dll) in the fake package, the layout test and its refusal cases;
                                              Install.ps1 closes SelfX windows and status icons before the folder is emptied.
    3.1.0    2026-11-28  fubu2k               Trust mode Signature: Detection.ps1 at the top without a signature is accepted (and still covered by
                                              SelfX.Code.cat); a Detection.ps1 elsewhere and files with similar names are refused
    3.1.0    2026-11-28  fubu2k               Event log SelfX: new installation, move of the source out of the Application log, existing log, failures
                                              (warning only), order in Install.ps1; the registration commands are replaced by functions of the test.
    3.1.0    2026-11-28  fubu2k               Install.ps1 starts sc.exe and icacls.exe with their full path (static check).
    3.1.0    2026-11-29  fubu2k               AI help client (Assist/SelfX.Assist.exe) in the fake package, the layout test and its refusal cases; a running
                                              request is ended (found by the path of the program) before the payload is replaced; event source SelfXAssist.
    3.1.0    2026-11-29  fubu2k               Search library (Search/SelfXSearch.dll) in the fake package, the layout test and its refusal cases.
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no Assist/SelfX.Assist.exe in the fake package and the layout test; a
                                              manifest that still lists it is refused; Install.ps1 ends no AI help request and registers no source SelfXAssist.
    3.1.0    2026-11-29  fubu2k               Windows SDK projection removed: no WinRT/SelfXWinRT.dll; a manifest that lists a projection DLL and a package with
                                              Bin\WinRT are refused; an installation with App\WinRT\Microsoft.Windows.SDK.NET.dll is gone after the update;
                                              the cleanup removes a junction without following it; Select-SelfXProcess (which processes are ended before
                                              the cleanup) and its place in Install.ps1; licence texts are installed into App\Licenses.
    3.1.0    2026-11-29  fubu2k               S1: Set-SelfXInstallFolderRights removes rules of other identities from before on the install folder and App
                                              (no /T: a junction below App is not followed), a failed reset stops; its place after the copy step.
                                              S4: a failed icacls for Logs\Users stops the installation; every icacls.exe and sc.exe checks its exit code.
    3.1.1    2026-12-01  fubu2k               App\Licenses holds THIRD-PARTY-NOTICES.txt.
    3.1.1    2026-12-02  fubu2k               B47: the privilege list of the service holds exactly ten privileges, SeLoadDriverPrivilege among them.
    3.1.2    2026-12-03  fubu2k               W1: the check of PowerShell 7 without -MinimumVersion uses the minimum of Install.ps1 (the only place),
                                              which is still major 7, minor 6 (read from the syntax tree).
    3.1.3    2026-12-03  fubu2k               R1-R: the key of the debug mode (Set-SelfXDiagnosticsKey): created, rights, DebugUntilUtc kept, foreign values
                                              and sub keys removed, unsafe and inherited rights repaired, a clean key untouched, a failed check stops
    3.1.4    2026-12-03  fubu2k               R1-R review: a repair of unsafe rights, of inherited rights or of the owner deletes DebugUntilUtc; the stop
                                              comes after the rights were written
    3.1.5    2026-12-03  fubu2k               R3: update with a way back (Invoke-SelfXPayloadExchange): order of the steps (service stops only after the
                                              stage was checked), failures while copying, at the rights, at the check of the installed files and at the
                                              service (the version of before comes back with its service), a locked file, a new installation, the old
                                              layout, a junction; left-over, junction, file and unprotected work folders; every state of an interrupted run
                                              (undone or finished); SelfX.Update.json; the path of SelfX.exe stays. Clear-SelfXInstallFolder is gone.
    3.1.6    2026-12-03  fubu2k               R3-R: way back in two phases (SelfX.Undo.json; a failure in RestoreService or a stop between the moves back keeps
                                              the version of before), state file written with flush and read as unreadable/valid (limit 64 KB, one byte over),
                                              unreadable state with content, the real steps with replaced Windows commands (service kept with the same path,
                                              registered anew for another path or Restricted -> Default, a service that stays registered, Revert and
                                              RestoreService twice, layout before 3.1.0, Tool_Config.xml unreadable, tray restart truth table), mark UpdateDone,
                                              missing states (Failed rest, Done with Old, Old writable for users, link below Old, Done as junction), a junction
                                              below a work folder is not entered, trust mode after an interrupted update, checks before the data folder
    3.1.7    2026-12-03  fubu2k               R3-R2: a way back with UpdateDone beside it that fails (red before the fix), account and type of a kept service,
                                              Restore-SelfXInterruptedUpdate inside the Try of the status icon, Done as a file or with inherited rights, Z10
                                              as the start state, clean-up after a complete update that cannot remove UpdateOld (Done stays)
    3.1.8    2026-12-04  fubu2k               P7: the checks before any change in Windows PowerShell 5.1 started with the module path of PowerShell 7 (as from
                                              cmd.exe or Start-Process in PowerShell 7): Bin, the PowerShell 7 check and a work folder check (red before the fix)
    3.1.9    2026-12-04  fubu2k               P7: SHA256 through .NET equals Get-FileHash (empty, large, held open; locked, unreadable and missing files stop
                                              with their path); the decision to continue in PowerShell 7 (missing, too old, unsafe, link, unsigned, other
                                              root, values that cannot be passed, edition Core: no start), the fixed command line, exit codes 0/1/7 and one
                                              start, PSModulePath of the child, end to end in Windows PowerShell 5.1 with the real PowerShell 7; same text of
                                              the functions in Install.ps1, Uninstall.ps1 and Collect-DeviceLogs.ps1; no Core refusal, no *-EventLog cmdlet
    3.1.10   2026-12-04  fubu2k               P7-R1: checksums through Get-SelfXFileSha256 and Import-SelfXSecurityModule at the start (runs in Windows PowerShell 5.1 with the
                                              module path of PowerShell 7); Get-FileHash only for the comparison, from the fixed folder of $PSHOME
    3.1.10   2026-12-04  fubu2k               P7-R: probe before the restart (exit code, no answer, missing program, real pwsh.exe, line, static), signer
                                              Microsoft Corporation (other name, signer Microsoft Windows), 32-bit PowerShell, working folder System32 and
                                              full paths only, Uninstall.ps1 leaves its folder before the restart (static and from its own folder),
                                              Import-SelfXSecurityModule before the restart (static, real Install.ps1 with the module path of PowerShell 7),
                                              pwsh.exe as a symbolic link, end to end of Uninstall.ps1 and Collect-DeviceLogs.ps1, child ended from outside,
                                              exit codes -1073741510 and 2147483647, waiting parent not ended (Select-SelfXProcess -ExcludeIds),
                                              every command of the three scripts loads in 5.1 with the module path of PowerShell 7
    3.1.10   2026-12-04  fubu2k               P7-R6: PSModulePath of the real PowerShell 7 (three fixed folders in order, nothing of the parent); the
                                              comparison of the same text covers New-SelfXPowerShell7StartInfo and Test-SelfXPowerShell7Start
    3.1.11   2026-12-04  fubu2k               P7-R14: Install.ps1 and Uninstall.ps1 stop on an -InstallFolder that is not a full path (static: before the working
                                              folder and the restart; behaviour of the check in PowerShell 7 and Windows PowerShell 5.1)
    3.1.12   2026-12-04  fubu2k               P7-N2: Test-SelfXSignerSubject (made-up subject with lines CN and O inside a value, comma in quotation marks,
                                              two CN, missing O, other spelling, CR LF and LF, real pwsh.exe); it is one of the shared functions
    3.1.13   2026-12-04  fubu2k               R5b (from main): Restore-SelfXService on Windows Server: the Run entry only with TerminalServer_Tray = On (Test-SelfXTrayWanted); Windows 11 unchanged
    3.1.14   2026-12-04  fubu2k               P7-N3: Test-SelfXInstallFolderTarget (refused roots, Windows folder, Program Files, ProgramData, paths that
                                              GetFullPath changes, device paths, folders with other content; accepted marks, work folders, the folder of
                                              Apps & Features); same text in Install.ps1 and Uninstall.ps1, before the working folder and the restart
    3.1.15   2026-12-04  fubu2k               R6b, R6b-R4: exit code of every update case (Get-SelfXFailureExitCode, the flag cleared first): folder in use with
                                              way back = 1618; stage refused (missing file, wrong hash in the copy), hash failure after the exchange,
                                              folder in use with a failed way back = 1; service that does not stop before the exchange = 1618; an
                                              interrupted way back that stops at a folder in use = 1618 and the next try finishes it
    3.1.16   2026-12-04  fubu2k               R6b-R12: Stop-SelfXService stops without waiting and waits a limited time; a service that hangs in
                                              its stop ends with 1618; the service mocks know -NoWait and a delayed stop
    3.1.17   2026-12-05  fubu2k               R7: the fake packages hold the source of the service as the folder Service\SelfXService (two parts);
                                              a changed, missing or extra part, a sub folder, another file, a link and an empty folder are refused
    3.1.18   2026-12-06  fubu2k               F1: Initialize-SelfXDataFolder looks at no path itself (static; wrappers of Get-Item, Get-Acl, Test-Path and
                                              New-Item that switch the folder to a junction are never called); a junction to a folder that would be kept,
                                              a folder that users may change and a folder held open without share-delete; the kept folder of an
                                              installation of before; owner and protected rights of every prepared folder
    3.1.19   2026-12-06  fubu2k               F15/F16/F24: Copy-SelfXPayload writes the private copy System (private, same files and catalogs); the
                                              install folder holds App, Config and System after an update
    3.1.20   2026-12-06  fubu2k               F9: the service key (Set-SelfXServiceKey, Test-SelfXServiceKeyState): created with owner and rights, PipeName kept
                                              on a clean key, foreign values and sub keys, unsafe and inherited rights and CREATOR OWNER lead to a key
                                              created again (PipeName gone), a failed check stops; called once after the diagnostics key, not in -ConfigOnly
    3.1.21   2026-12-08  fubu2k               SELFX_TEST_TRACE (CI): every check with the seconds since the start, so a run stopped at its time limit shows where
    3.1.22   2026-12-08  fubu2k               Move from the former folders: layout Former, way back, removal of own files only, foreign files stay
    3.1.23   2026-12-08  fubu2k               Rest of an uninstallation that ended with 1618: empty folders are accepted, a link is not; Test-SelfXUninstallRest
    3.1.24   2026-12-09  fubu2k               Desktop of a server: Server-Gui-Shell and ServerGuiShell (Get-SelfXServerGuiShell)
    3.1.25   2026-12-09  fubu2k               Loads Invoke-SelfXWithoutRuntimeVariables (the delete helper runs without DOTNET_* and others)
    3.1.26   2026-12-09  fubu2k               P7c: the first Start-Transcript of the script body counts (not one inside a function definition)
    3.1.27   2026-12-13  fubu2k               F33: another path, account or type changes the registered service in place (no delete, also while a program holds
                                              it); a change that fails or does not hold stops before the start and keeps the service of before; Restricted ->
                                              Default removes the privilege list (one that stays stops the step); old layout: a failed change keeps its service
    3.1.28   2026-12-13  fubu2k               F34: Publish-SelfXDataFolder writes only a fallback name of the fixed form and removes it for the fixed
                                              name; DataFolder belongs to the service key; New-SelfXFallbackDataName
    3.1.29   2026-12-20  fubu2k               Status icon after the installation: SelfXSessionStarter gives SelfX.exe empty standard handles, so the
                                              output file or pipe of the installer is not kept open by the status icon
    3.1.30   2026-12-25  fubu2k               Held SelfXService.exe (the service never stops, 1618), held shortcut, failed Revert of the way back,
                                              rights of the event log, folders above the installation, work folders without a right for users; the
                                              rights follow the check of the installed files.
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
# An exception that ends the test early must not hide the checks that failed before it.
trap { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; break }
$script:traceWatch = [Diagnostics.Stopwatch]::StartNew()
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	# The CI sets SELFX_TEST_TRACE: the output of a run that was stopped shows the last check and where the time went.
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine(('done after {0} s: {1}' -f [int]$script:traceWatch.Elapsed.TotalSeconds, $Message)) }
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

# Load only the one function, never the rest of Install.ps1.
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Install.ps1 parses'
foreach ($name in 'Invoke-SelfXWithoutRuntimeVariables', 'Get-SelfXFileSha256', 'Import-SelfXSecurityModule', 'Test-SelfXPowerShell7Signature', 'ConvertTo-SelfXRestartArgument', 'Get-SelfXPowerShell7Restart', 'Start-SelfXPowerShell7', 'Get-SelfXProgramSourceFiles', 'Test-SelfXPrebuiltBinaries', 'Test-SelfXPowerShell7', 'Get-SelfXWindowsInfo', 'Get-SelfXServerGuiShell', 'Test-SelfXWindowsSupport', 'Invoke-SelfXSafeDelete', 'Initialize-SelfXDataFolder', 'Get-SelfXServicePrivileges', 'Set-SelfXServicePrivileges') {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	. ([scriptblock]::Create($definition.Extent.Text))
}
# P7-R1: this process may be Windows PowerShell 5.1 with the module path of PowerShell 7 (CI step of service-ci.yml). Like Install.ps1,
# it loads Microsoft.PowerShell.Security from $PSHOME first; checksums of this test use Get-SelfXFileSha256.
Import-SelfXSecurityModule
# P7-R: functions added by the review fixes. A missing one is a failure of this test, not a stop (red proof before the fix).
foreach ($name in 'New-SelfXPowerShell7StartInfo', 'Test-SelfXPowerShell7Start', 'Get-SelfXRestartParentId', 'Test-SelfXSignerSubject', 'Test-SelfXInstallFolderTarget') {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "P7-R: Install.ps1 defines $name"
	if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
}

# Privileges of the service: a fixed list; the strong LocalSystem privileges must not be in it.
$privileges = @(Get-SelfXServicePrivileges)
Assert-Equal ($privileges.Count -ge 5) $true 'N5: the privilege list is not empty'
Assert-Equal (@($privileges | Where-Object { $_ -notmatch '^Se[A-Za-z]+Privilege$' }).Count) 0 'N5: all entries are privilege names'
Assert-Equal (@($privileges | Select-Object -Unique).Count) $privileges.Count 'N5: no duplicate privilege'
foreach ($required in 'SeChangeNotifyPrivilege', 'SeImpersonatePrivilege', 'SeCreateGlobalPrivilege') { Assert-Equal ($privileges -contains $required) $true "N5: $required is kept (the service needs it)" }
# B47: the restart of the network adapters (MSFT_NetAdapter.Restart, Plug and Play) needs SeLoadDriverPrivilege. The service keeps it,
# but removes it from every child except the network script (ChildPrivileges in SelfXService.cs, checked in Test-ServicePipe.ps1).
Assert-Equal ($privileges -contains 'SeLoadDriverPrivilege') $true 'B47: SeLoadDriverPrivilege is kept for the restart of the network adapters'
Assert-Equal @($privileges | Where-Object { $_ -notin @('SeChangeNotifyPrivilege', 'SeImpersonatePrivilege', 'SeCreateGlobalPrivilege', 'SeShutdownPrivilege', 'SeSystemtimePrivilege', 'SeBackupPrivilege', 'SeRestorePrivilege', 'SeTakeOwnershipPrivilege', 'SeManageVolumePrivilege', 'SeLoadDriverPrivilege') }).Count 0 'B47: no privilege besides the ten of the list'
foreach ($forbidden in 'SeTcbPrivilege', 'SeDebugPrivilege', 'SeCreateTokenPrivilege', 'SeSecurityPrivilege', 'SeAuditPrivilege', 'SeSystemEnvironmentPrivilege', 'SeCreatePermanentPrivilege', 'SeLockMemoryPrivilege') {
	Assert-Equal ($privileges -contains $forbidden) $false "N5: $forbidden is removed from the service"
}
Assert-Equal ("$(Set-SelfXServicePrivileges -Name 'SelfXTestNoSuchService' -Mode 'Default')" -like 'Default*') $true 'N5: Service_Privileges = Default leaves the privileges unchanged (no sc.exe call)'

# Event log SelfX (Initialize-SelfXEventLog): the registration functions (P7: Register-SelfXEventSource, Unregister-SelfXEventSource,
# Set-SelfXEventLogLimit over [System.Diagnostics.EventLog]) are replaced by functions of this test; nothing is
# registered on the device. State: the log in which the source is registered ('' = not registered) and the calls.
$eventDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Initialize-SelfXEventLog' }, $true)
Assert-Equal ($null -ne $eventDefinition) $true 'Install.ps1 defines Initialize-SelfXEventLog'
Assert-Equal ($null -ne $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-SelfXEventSourceLog' }, $true)) $true 'Install.ps1 defines Get-SelfXEventSourceLog'
if ($eventDefinition) {
	. ([scriptblock]::Create($eventDefinition.Extent.Text))
	$script:eventSourceLog = ''
	$script:eventCalls = New-Object System.Collections.Generic.List[string]
	$script:eventFail = ''
	function Get-SelfXEventSourceLog { param([string]$Source) return $script:eventSourceLog }
	function Unregister-SelfXEventSource { param([string]$Source) $LogName = ''; $script:eventCalls.Add("Remove $LogName|$Source"); if ($script:eventFail -eq 'Remove') { throw 'access denied' }; if ($Source) { $script:eventSourceLog = '' } }
	function Register-SelfXEventSource { param([string]$LogName, [string]$Source) $script:eventCalls.Add("New $LogName|$Source"); if ($script:eventFail -eq 'New') { throw 'access denied' }; if ($script:eventFail -ne 'Elsewhere') { $script:eventSourceLog = $LogName } }
	function Set-SelfXEventLogLimit { param([string]$LogName, [long]$MaximumSize) $script:eventCalls.Add("Limit $LogName|$MaximumSize|OverwriteAsNeeded") }
	function Set-SelfXEventLogRights { param([string]$LogName) $script:eventCalls.Add("Rights $LogName"); if ($script:eventFail -eq 'Rights') { throw 'access denied' } }
	function Invoke-EventCase([string]$Before, [string]$Fail = '') {
		$script:eventSourceLog = $Before; $script:eventFail = $Fail; $script:eventCalls.Clear()
		$result = "$(Initialize-SelfXEventLog 3>$null)"
		return [pscustomobject]@{ Result = $result; Calls = ($script:eventCalls -join ';'); After = $script:eventSourceLog }
	}
	$limit = "Limit SelfX|$(20MB)|OverwriteAsNeeded;Rights SelfX"
	$case = Invoke-EventCase ''
	Assert-Equal $case.Calls "New SelfX|SelfXService;$limit" 'Event log: a new installation creates the log SelfX with the source SelfXService, 20 MB, overwrite as needed'
	Assert-Equal ($case.Result -like 'SelfX (log SelfX with source SelfXService created*') $true "Event log: the result names the new log ($($case.Result))"
	$case = Invoke-EventCase 'Application'
	Assert-Equal $case.Calls "Remove |SelfXService;New SelfX|SelfXService;$limit" 'Event log: an update moves the source out of the Application log (registration only), then creates it in SelfX'
	Assert-Equal ($case.Result -like "*moved from the log 'Application'*") $true "Event log: the move is named ($($case.Result))"
	Assert-Equal $case.After 'SelfX' 'Event log: after the update the source belongs to SelfX'
	$case = Invoke-EventCase 'SelfX'
	Assert-Equal $case.Calls $limit 'Event log: an existing log SelfX is only limited again (nothing removed, nothing doubled)'
	Assert-Equal ($case.Result -like '*already in place*') $true 'Event log: an existing log is reported as in place'
	$case = Invoke-EventCase 'SelfX' 'Rights'
	Assert-Equal ($case.Result -like '*already in place*') $true "Event log: rights that cannot be limited are a warning, the log stays usable ($($case.Result))"
	$case = Invoke-EventCase '' 'New'
	Assert-Equal $case.Result 'not ready.' 'Event log: a failed creation is a warning only, the installation continues (no exception)'
	$case = Invoke-EventCase 'Application' 'Remove'
	Assert-Equal $case.Result 'not ready.' 'Event log: a failed move is a warning only'
	Assert-Equal ($case.Calls -like '*New *') $false 'Event log: after a failed move nothing is created (a source cannot be in two logs)'
	$case = Invoke-EventCase '' 'Elsewhere'
	Assert-Equal $case.Result 'not ready.' 'Event log: a source that is not in SelfX after the step is reported as not ready'
	Remove-Item -Path Function:\Unregister-SelfXEventSource, Function:\Register-SelfXEventSource, Function:\Set-SelfXEventLogLimit, Function:\Set-SelfXEventLogRights, Function:\Get-SelfXEventSourceLog
}
$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
# The rights of the log: only SYSTEM and Administrators may write or clear (static; the real call needs administrator rights).
$eventRights = [regex]::Match($installText, "\`$Rights = '(O:BAG:SYD:[^']+)'").Groups[1].Value
Assert-Equal ($eventRights -ne '') $true 'Event log: Install.ps1 names the rights of the log in SDDL'
if ($eventRights) {
	$eventWriters = @((New-Object Security.AccessControl.RawSecurityDescriptor($eventRights)).DiscretionaryAcl | Where-Object { ($_.AccessMask -band 0x6) -ne 0 } | ForEach-Object { $_.SecurityIdentifier.Value } | Sort-Object)
	Assert-Equal ($eventWriters -join ',') 'S-1-5-18,S-1-5-32-544' 'Event log: only SYSTEM and Administrators may write or clear the log'
}
$eventAt = $installText.IndexOf('"Windows event log: " + (Initialize-SelfXEventLog)')
# R3-R5: the service is stopped (it stays registered when its path is the same); an event source is a registry entry of the log and needs
# no unregistered service. The log is prepared before the service is set up (Install-SelfXRegistration).
Assert-Equal ($eventAt -gt 0 -and $eventAt -lt $installText.IndexOf('	Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe $ServiceExe')) $true 'Event log: Install.ps1 prepares the log after the old service is removed and before the new one is registered'
# SYSTEM starts the tools of Windows by their full path, never through a search of PATH.
Assert-Equal ([regex]::IsMatch($installText, '(?m)^[^#\r\n]*&\s*(sc|icacls)\.exe\b')) $false 'Install.ps1 starts sc.exe and icacls.exe with their full path'
# Every SelfX process (windows and status icons keep App\Native\SelfXNative.dll loaded; a check or action of the service can keep a library
# of an older version open) is ended before the payload is replaced, after the service was stopped.
# R3: in the exchange the service stops and the processes end only after the new version was staged and checked, and before the
# content of the install folder is moved; rights, the check of the installed files and the service follow (Invoke-SelfXPayloadExchange).
$exchangeText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-SelfXPayloadExchange' }, $true).Extent.Text
$position = -1
foreach ($step in @('Copy-SelfXPayload -PackageFolder $PackageFolder -InstallFolder $Work.Stage', 'Test-SelfXInstalledFiles -InstallFolder $Work.Stage', 'Open-SelfXServicePin -InstallFolder $Work.Root -Strict', '& $Steps.StopService', '& $Steps.StopProcesses', 'Move-SelfXFolderContent -From $Work.Root -To $Work.Old', '$Count = Test-SelfXInstalledFiles -InstallFolder $Work.Root', 'Test-SelfXInstalledLists -InstallFolder $Work.Root', 'Set-SelfXInstallFolderRights -InstallFolder $Work.Root', '& $Steps.Apply', 'New-SelfXProtectedFolder -Path $Work.Done')) {
	$found = $exchangeText.IndexOf($step, [StringComparison]::Ordinal)
	Assert-Equal ($found -gt $position) $true "R3: Invoke-SelfXPayloadExchange runs '$step' after the step before it"
	if ($found -gt $position) { $position = $found }
}
Assert-Equal ($installText -match 'StopProcesses = \{\s+\$script:SelfXProcessesStopped = \$true\s+Stop-SelfXInstallProcess -InstallFolder \$InstallFolder\s') $true 'Install.ps1 ends every SelfX process in the step StopProcesses of the exchange'
Assert-Equal ($installText.Contains("ForEach(`$Part in @('App', 'Config', 'System')) { Stop-SelfXInstallProcess -InstallFolder (Join-Path `$FormerInstallFolder `$Part) }")) $true 'Move: of the former folder only processes below App, Config and System are ended'
$formerLayoutAt = $installText.IndexOf('$Saved.Layout = Get-SelfXFormerLayout -FormerFolder $FormerInstallFolder')
$mainExchangeAt = $installText.IndexOf('$InstalledFiles = Invoke-SelfXPayloadExchange')
$configGuardAt = $installText.IndexOf('If(-not (Test-SelfXPrivateData -DataFolder $DataFolder) -or ((Get-Item -LiteralPath $LogFolder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw')
$configTranscriptAt = $installText.IndexOf('Start-Transcript')
while (($configTranscriptAt -ge 0) -and ($configTranscriptAt -lt $installText.IndexOf("`nIf(`$ConfigOnly)"))) { $configTranscriptAt = $installText.IndexOf('Start-Transcript', $configTranscriptAt + 1) }
Assert-Equal (($configGuardAt -gt 0) -and ($configTranscriptAt -gt $configGuardAt)) $true '-ConfigOnly: the log is written only after the data folder was checked (a user can create it before the full package ran)'
$formerRemoveAt = $installText.IndexOf('(Remove-SelfXFormerInstallation -Folder $FormerInstallFolder -DataFolder $FormerDataFolder')
Assert-Equal (($formerLayoutAt -gt 0) -and ($formerLayoutAt -lt $mainExchangeAt) -and ($formerRemoveAt -gt $mainExchangeAt)) $true 'Move: the former layout is stored before the exchange, the former files are removed only after it'
$selectDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Select-SelfXProcess' }, $true)
Assert-Equal ($null -ne $selectDefinition) $true 'Install.ps1 defines Select-SelfXProcess'
. ([scriptblock]::Create($selectDefinition.Extent.Text))
$candidates = @(
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 11; CommandLine = '"C:\Program Files\PowerShell\7\pwsh.exe" -File "C:\Program Files\SelfXService\App\Self_X.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 12; CommandLine = 'pwsh.exe -NoProfile -File "C:\PROGRAM FILES\SELFXSERVICE\App\HealthStatus.ps1" -Collect'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 13; CommandLine = 'pwsh.exe -File C:\Program Files\SelfXService\App\Scripts_to_run\SelfX_Device_FreeSpace.ps1'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
	[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 14; CommandLine = 'powershell.exe -File "C:\Program Files\SelfXService\Self_X.ps1"'; ExecutablePath = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' },
	[pscustomobject]@{ Name = 'SelfX.exe'; ProcessId = 15; CommandLine = $null; ExecutablePath = 'C:\Program Files\SelfXService\App\SelfX.exe' },
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 21; CommandLine = 'pwsh.exe -File "C:\Program Files\SelfX2\App\Self_X.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 22; CommandLine = 'pwsh.exe -File "D:\Other\C:\Program Files\SelfXy.ps1"'; ExecutablePath = 'C:\Program Files\PowerShell\7\pwsh.exe' },
	[pscustomobject]@{ Name = 'notepad.exe'; ProcessId = 23; CommandLine = 'notepad.exe "C:\Program Files\SelfXService\App\Licenses\NOTICE.md"'; ExecutablePath = 'C:\Windows\notepad.exe' },
	[pscustomobject]@{ Name = 'pwsh.exe'; ProcessId = 24; CommandLine = $null; ExecutablePath = $null },
	[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 99; CommandLine = 'powershell.exe -File "C:\Program Files\SelfXService\App\Uninstall.ps1"'; ExecutablePath = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' }
)
$selected = @(Select-SelfXProcess -InstallFolder 'C:\Program Files\SelfXService\' -OwnId 99 -Processes $candidates | ForEach-Object { $_.ProcessId }) -join ','
Assert-Equal $selected '11,12,13,14,15' 'Select-SelfXProcess: window, check and action of the service (any case, with and without quotes), old layout and SelfX.exe; not SelfX2, not other programs, not an unreadable process, not the installer itself'
Assert-Equal @(Select-SelfXProcess -InstallFolder 'C:\Program Files\SelfXService' -Processes @()).Count 0 'Select-SelfXProcess: an empty process list selects nothing'
# P7-R11: the waiting Windows PowerShell 5.1 that started this run in PowerShell 7 is never ended, even when the package lies below the
# install folder; only that one process is excluded (Get-SelfXRestartParentId), a foreign PowerShell with the same command line is not.
try {
	$parentScript = 'C:\Program Files\SelfXService\App\Package\Install.ps1'
	$systemPowerShell = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
	$parentCandidates = @($candidates) + @(
		[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 31; CommandLine = ('"{0}" -NoProfile -ExecutionPolicy Bypass -File "{1}"' -f $systemPowerShell, $parentScript); ExecutablePath = $systemPowerShell },
		[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 32; CommandLine = ('"{0}" -NoProfile -ExecutionPolicy Bypass -File "{1}"' -f $systemPowerShell, $parentScript); ExecutablePath = $systemPowerShell },
		[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 33; CommandLine = ('powershell.exe -File "{0}"' -f $parentScript); ExecutablePath = 'C:\Tools\powershell.exe' },
		[pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 34; CommandLine = 'powershell.exe -File "C:\Program Files\SelfXService\App\Other.ps1"'; ExecutablePath = $systemPowerShell }
	)
	$selected = @(Select-SelfXProcess -InstallFolder 'C:\Program Files\SelfXService' -OwnId 99 -ExcludeIds @(31) -Processes $parentCandidates | ForEach-Object { $_.ProcessId }) -join ','
	Assert-Equal $selected '11,12,13,14,15,32,33,34' 'P7-R11: the waiting parent (31) is not selected; another PowerShell with the same command line (32) still is'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 31 -ScriptPath $parentScript -Processes $parentCandidates) 31 'P7-R11: the parent is powershell.exe of System32 and names this script: it is excluded'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 33 -ScriptPath $parentScript -Processes $parentCandidates) -1 'P7-R11: a parent that is not powershell.exe of System32 is not excluded'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 34 -ScriptPath $parentScript -Processes $parentCandidates) -1 'P7-R11: a parent whose command line does not name this script is not excluded'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 77 -ScriptPath $parentScript -Processes $parentCandidates) -1 'P7-R11: a parent that is not in the list is not excluded'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 0 -ScriptPath $parentScript -Processes $parentCandidates) -1 'P7-R11: no parent: nothing is excluded'
	Assert-Equal (Get-SelfXRestartParentId -ParentId 31 -ScriptPath '' -Processes $parentCandidates) -1 'P7-R11: without the path of the script nothing is excluded'
	$stopText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Stop-SelfXInstallProcess' }, $true).Extent.Text
	Assert-Equal ($stopText -match 'Get-SelfXRestartParentId' -and $stopText -match '-ExcludeIds') $true 'P7-R11: Stop-SelfXInstallProcess excludes the waiting parent'
}
catch { $script:checks++; $script:errors.Add("P7-R11: $($_.Exception.Message)") }
# The on-premises AI interface was removed: Install.ps1 neither ends a request of it nor registers its event source.
Assert-Equal ($installText.Contains('Get-SelfXAssistProcess') -or $installText.Contains("Initialize-SelfXEventLog -Source 'SelfXAssist'")) $false 'Install.ps1 ends no AI help request and registers no event source SelfXAssist'

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXInstallBinariesTest_' + [guid]::NewGuid().ToString('N'))
$package = Join-Path $root 'package'
$bin = Join-Path $package 'Bin'
$files = [ordered]@{
	'SelfXService.exe'        = 'Service/SelfXService'
	'SelfX.exe'               = 'Service/SelfXLauncher.cs'
	'SelfXSessionStarter.dll' = 'Service/SelfXSessionStarter.cs'
	'Audio/SelfXAudio.dll'    = 'Service/SelfXAudio.cs'
	'Disturb/SelfXDisturb.dll' = 'Service/SelfXDisturb.cs'
	'Native/SelfXNative.dll'   = 'Service/SelfXNative.cs'
	'Search/SelfXSearch.dll'   = 'Service/SelfXSearch.cs'
}

function Reset-Package {
	# A complete, consistent fake package: sources, programs and manifest.
	if (Test-Path -LiteralPath $package) { Remove-Item -LiteralPath $package -Recurse -Force }
	New-Item -ItemType Directory -Path (Join-Path $package 'Service'), $bin -Force | Out-Null
	$sources = [ordered]@{}
	$binaries = [ordered]@{}
	foreach ($name in $files.Keys) {
		# R7: a source folder (the service) holds two parts, like the partial files of SelfXService.
		$sourceFiles = if ($files[$name].EndsWith('.cs')) { @($files[$name]) } else { @("$($files[$name])/SelfXService.cs", "$($files[$name])/SelfXService.Pipe.cs") }
		foreach ($sourceFile in $sourceFiles) {
			$sourcePath = Join-Path $package ($sourceFile.Replace('/', '\'))
			New-Item -ItemType Directory -Path (Split-Path -Parent $sourcePath) -Force | Out-Null
			[IO.File]::WriteAllText($sourcePath, "// source $sourceFile of $name")
			$sources[$sourceFile] = (Get-SelfXFileSha256 -LiteralPath $sourcePath)
		}
		$binaryPath = Join-Path $bin $name.Replace('/', '\')
		New-Item -ItemType Directory -Path (Split-Path -Parent $binaryPath) -Force | Out-Null
		[IO.File]::WriteAllText($binaryPath, "binary $name")
		$binaries[$name] = (Get-SelfXFileSha256 -LiteralPath $binaryPath)
	}
	$manifest = [ordered]@{ ManifestVersion = 3; ToolVersion = 'test'; BuiltUtc = ''; Sources = $sources; Binaries = $binaries }
	[IO.File]::WriteAllText((Join-Path $bin 'SelfX.Binaries.json'), ($manifest | ConvertTo-Json -Depth 4))
}

function Test-Accepted {
	try { $null = Test-SelfXPrebuiltBinaries -BinFolder $bin -PackageFolder $package; return 'accepted' }
	catch { return 'refused: ' + $_.Exception.Message }
}

try {
	Reset-Package
	Assert-Equal (Test-Accepted) 'accepted' 'Complete, matching Bin is accepted'

	# N4: the check returns the verified hashes; Install.ps1 compares the bytes of SelfXSessionStarter.dll with this value before loading them.
	Reset-Package
	$verified = Test-SelfXPrebuiltBinaries -BinFolder $bin -PackageFolder $package
	Assert-Equal $verified['SelfXSessionStarter.dll'] (Get-SelfXFileSha256 -LiteralPath (Join-Path $bin 'SelfXSessionStarter.dll')) 'N4: the check returns the verified SHA256 of SelfXSessionStarter.dll'
	Assert-Equal $verified.Count 7 'N4: the check returns one hash per checked file'

	# P7 (device test M15): Windows PowerShell 5.1 that is not started directly by PowerShell 7 (through cmd.exe or Start-Process, as an
	# administrator does from an elevated PowerShell 7 window) keeps the module path of PowerShell 7. It then finds the modules of
	# PowerShell 7 first, cannot load them, and the cmdlets of Microsoft.PowerShell.Utility (script part) and Microsoft.PowerShell.Security
	# are missing. A child powershell.exe gets exactly that module path and runs only the checks that come before any change (against the
	# fake package and a folder of this test; nothing is installed). Skipped when PowerShell 7 is not installed at its fixed path.
	$ps7Modules = Join-Path $env:ProgramFiles 'PowerShell\7\Modules'
	$windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	if (-not (Test-Path -LiteralPath (Join-Path $ps7Modules 'Microsoft.PowerShell.Utility') -PathType Container) -or -not (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
		Write-Output 'SKIP: P7 module path test (PowerShell 7 or Windows PowerShell 5.1 not found at its fixed path).'
	}
	else {
		Reset-Package
		$probeFolder = Join-Path $root 'p7probe'
		New-Item -ItemType Directory -Path (Join-Path $probeFolder '7') -Force | Out-Null
		[IO.File]::WriteAllText((Join-Path $probeFolder '7\pwsh.exe'), 'not a program')
		$childScript = Join-Path $root 'p7child.ps1'
		$childText = @'
param([string]$InstallScript, [string]$Package, [string]$Probe)
$ErrorActionPreference = 'Stop'
$tokens = $null; $parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($InstallScript, [ref]$tokens, [ref]$parseErrors)
foreach ($name in 'Get-SelfXFileSha256', 'Import-SelfXSecurityModule', 'Get-SelfXProgramSourceFiles', 'Test-SelfXPrebuiltBinaries', 'Test-SelfXPowerShell7', 'Test-SelfXWorkFolderSafe') {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
	. ([scriptblock]::Create($definition.Extent.Text))
}
# Install.ps1 loads Microsoft.PowerShell.Security from $PSHOME before the checks (P7).
Import-SelfXSecurityModule
'edition=' + $PSVersionTable.PSEdition
'ps7path=' + [bool]($env:PSModulePath -match '\\PowerShell\\7\\Modules')
try { $null = Test-SelfXPrebuiltBinaries -BinFolder (Join-Path $Package 'Bin') -PackageFolder $Package; 'binaries=accepted' } catch { 'binaries=refused: ' + $_.Exception.Message }
try { $null = Test-SelfXPowerShell7 -Executable (Join-Path $Probe '7\pwsh.exe') -MinimumVersion '0.0.0' -StopBefore $Probe; 'pwsh7=ready' } catch { 'pwsh7=' + $_.Exception.Message }
try { $null = Test-SelfXWorkFolderSafe -Path $Probe; 'workfolder=answer' } catch { 'workfolder=threw: ' + $_.Exception.GetType().Name }
'@
		[IO.File]::WriteAllText($childScript, $childText, (New-Object System.Text.UTF8Encoding($true)))
		$documents = [Environment]::GetFolderPath('MyDocuments')
		$start = New-Object System.Diagnostics.ProcessStartInfo
		$start.FileName = $windowsPowerShell
		$start.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -InstallScript "{1}" -Package "{2}" -Probe "{3}"' -f $childScript, (Join-Path $PSScriptRoot 'Install.ps1'), $package, $probeFolder
		$start.UseShellExecute = $false
		$start.RedirectStandardOutput = $true
		$start.CreateNoWindow = $true
		# The module path of PowerShell 7 as it is inherited by a grandchild (user, all users, PowerShell 7, then Windows PowerShell).
		$start.EnvironmentVariables['PSModulePath'] = (@((Join-Path $documents 'PowerShell\Modules'), (Join-Path $env:ProgramFiles 'PowerShell\Modules'), $ps7Modules, (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules'), (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules')) -join ';')
		$child = [Diagnostics.Process]::Start($start)
		$childOutput = $child.StandardOutput.ReadToEnd()
		if (-not $child.WaitForExit(120000)) { try { $child.Kill() } catch { Write-Output "The child process could not be ended: $($_.Exception.Message)" } }
		$childLines = @{}
		foreach ($line in ($childOutput -split "`r?`n")) { if ($line -match '^(\w+)=(.*)$') { $childLines[$Matches[1]] = $Matches[2] } }
		Assert-Equal $childLines['edition'] 'Desktop' 'P7: the child runs in Windows PowerShell 5.1'
		Assert-Equal $childLines['ps7path'] 'True' 'P7: the child has the module path of PowerShell 7'
		Assert-Equal $childLines['binaries'] 'accepted' 'P7: Windows PowerShell 5.1 with the module path of PowerShell 7 checks Bin (no missing Get-FileHash)'
		Assert-Equal ("$($childLines['pwsh7'])" -like '*can be changed by normal users*') $true "P7: Windows PowerShell 5.1 with the module path of PowerShell 7 reads the rights of pwsh.exe (found '$($childLines['pwsh7'])')"
		Assert-Equal $childLines['workfolder'] 'answer' 'P7: Windows PowerShell 5.1 with the module path of PowerShell 7 checks a work folder (no missing Get-Acl)'
	}

	# P7-R1: Get-FileHash for the comparison below and for tools\SelfXPackage.Common.ps1 (build machine, loaded later): Microsoft.PowerShell.Utility
	# from the fixed folder of the running PowerShell, so it loads also in Windows PowerShell 5.1 with the module path of PowerShell 7.
	# Everything above ran without it.
	Import-Module -Name (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1') -ErrorAction Stop
	# P7b: SHA256 through .NET (Get-SelfXFileSha256) gives the value of Get-FileHash: an empty file, a large file and a file that another
	# process holds open for reading; a file that cannot be read stops with its path.
	$hashFolder = Join-Path $root 'p7hash'
	New-Item -ItemType Directory -Path $hashFolder -Force | Out-Null
	$emptyFile = Join-Path $hashFolder 'empty.bin'
	[IO.File]::WriteAllBytes($emptyFile, [byte[]]@())
	$largeFile = Join-Path $hashFolder 'large.bin'
	$largeBytes = New-Object byte[] (5MB + 17)
	(New-Object System.Random 7).NextBytes($largeBytes)
	[IO.File]::WriteAllBytes($largeFile, $largeBytes)
	foreach ($file in @($emptyFile, $largeFile, (Join-Path $bin 'SelfX.exe'))) {
		Assert-Equal (Get-SelfXFileSha256 -LiteralPath $file) (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash "P7b: the SHA256 of $(Split-Path -Leaf $file) is the value of Get-FileHash"
	}
	Assert-Equal (Get-SelfXFileSha256 -LiteralPath $emptyFile) 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855' 'P7b: the SHA256 of an empty file, upper case'
	$heldOpen = [IO.File]::Open($largeFile, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
	try { Assert-Equal (Get-SelfXFileSha256 -LiteralPath $largeFile) (Get-FileHash -LiteralPath $largeFile -Algorithm SHA256).Hash 'P7b: a file that another process holds open for reading is hashed' }
	finally { $heldOpen.Dispose() }
	$heldOpen = [IO.File]::Open($largeFile, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
	try {
		try { $null = Get-SelfXFileSha256 -LiteralPath $largeFile; $lockedResult = 'read' } catch { $lockedResult = $_.Exception.Message }
		Assert-Equal ($lockedResult -like "The file '*large.bin' could not be read for its SHA256 (IOException).") $true "P7b: a file that another process holds open exclusively stops with its path ($lockedResult)"
	}
	finally { $heldOpen.Dispose() }
	$noReadFile = Join-Path $hashFolder 'noread.bin'
	[IO.File]::WriteAllText($noReadFile, 'secret')
	$icacls = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$null = & $icacls $noReadFile /deny "*$($me):(R)" 2>&1
	try {
		try { $null = Get-SelfXFileSha256 -LiteralPath $noReadFile; $noReadResult = 'read' } catch { $noReadResult = $_.Exception.Message }
		Assert-Equal ($noReadResult -like "The file '*noread.bin' could not be read for its SHA256 (UnauthorizedAccessException).") $true "P7b: a file without the right to read stops with its path ($noReadResult)"
	}
	finally { $null = & $icacls $noReadFile /remove:d "*$me" 2>&1 }
	try { $null = Get-SelfXFileSha256 -LiteralPath (Join-Path $hashFolder 'missing.bin'); $missingResult = 'read' } catch { $missingResult = $_.Exception.Message }
	Assert-Equal ($missingResult -like "The file '*missing.bin' could not be read for its SHA256 (FileNotFoundException).") $true "P7b: a missing file stops with its path ($missingResult)"
	Assert-Equal @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-FileHash' }, $true)).Count 0 'P7b: Install.ps1 does not call Get-FileHash'

	# P7c: the decision whether a run continues in PowerShell 7 (Get-SelfXPowerShell7Restart). Test-SelfXPowerShell7 and the signature check
	# are replaced by functions of this block where a case needs it; the executable is a file of this test (no PowerShell is started).
	$restartFolder = Join-Path $root 'p7restart'
	$fakePwsh = Join-Path $restartFolder '7\pwsh.exe'
	New-Item -ItemType Directory -Path (Split-Path -Parent $fakePwsh) -Force | Out-Null
	[IO.File]::WriteAllText($fakePwsh, 'not a program')
	$fakeScript = Join-Path $restartFolder 'Install.ps1'
	[IO.File]::WriteAllText($fakeScript, '# test')
	$installAllowed = @{ InstallFolder = 'Text'; TrustedSigner = 'TextList'; AllowHashMode = 'Switch'; ConfigOnly = 'Switch' }
	# P7-R: the probe (Test-SelfXPowerShell7Start) is replaced too; 'cmd:<arguments>' runs the real probe with cmd.exe as a stand-in.
	$script:realProbe = ${function:Test-SelfXPowerShell7Start}
	function Invoke-RestartCase([hashtable]$Bound, [string]$Ready = 'Ready', [string]$Signature = '', [string]$Edition = 'Desktop', [string]$Executable = $fakePwsh, [hashtable]$Allowed = $installAllowed, [string]$Probe = '', [object]$Is64BitProcess = $null) {
		$script:p7Ready = $Ready; $script:p7Signature = $Signature; $script:p7Probe = $Probe
		$bitness = @{}
		if ($null -ne $Is64BitProcess) { $bitness['Is64BitProcess'] = [bool]$Is64BitProcess; $bitness['Is64BitSystem'] = $true }
		& {
			function Test-SelfXPowerShell7 { param([string]$Executable) if ($script:p7Ready -eq 'Throw') { throw "'x' can be changed by normal users (S-1-5-32-545)." }; if ($script:p7Ready -eq 'Ready') { return [pscustomobject]@{ Ready = $true; Version = [version]'7.6.6'; Reason = '' } }; return [pscustomobject]@{ Ready = $false; Version = $null; Reason = $script:p7Ready } }
			function Test-SelfXPowerShell7Signature { param([string]$Path) return $script:p7Signature }
			function Test-SelfXPowerShell7Start { param([string]$Executable) if ($script:p7Probe -like 'cmd:*') { return (& $script:realProbe -Executable (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') -Arguments $script:p7Probe.Substring(4) -TimeoutSeconds 2) }; return $script:p7Probe }
			Get-SelfXPowerShell7Restart -ScriptPath $fakeScript -Bound $Bound -Allowed $Allowed -Edition $Edition -Executable $Executable @bitness
		}
	}
	$case = Invoke-RestartCase @{ InstallFolder = 'D:\Apps\SelfX'; TrustedSigner = @('AAAA', 'BBBB'); AllowHashMode = [switch]$true; ConfigOnly = [switch]$false }
	Assert-Equal $case.Restart $true 'P7c: Windows PowerShell 5.1 with a checked PowerShell 7 starts it'
	Assert-Equal $case.Executable $fakePwsh 'P7c: the fixed path is started'
	Assert-Equal $case.Arguments ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $fakeScript + '" -AllowHashMode -InstallFolder "D:\Apps\SelfX" -TrustedSigner "AAAA,BBBB"') 'P7c: fixed command line: no profile, not interactive, -File with the own path, the bound parameters (a switch that is off is left out)'
	Assert-Equal ($case.Line -like 'PowerShell 7.6.6 was found and checked*') $true "P7c: the line names PowerShell 7 ($($case.Line))"
	$case = Invoke-RestartCase @{} -Edition 'Core'
	Assert-Equal "$($case.Restart)|$($case.Line -like 'This run uses PowerShell*')" 'False|True' 'P7c: PowerShell 7 never starts itself again (no loop, no second run)'
	$case = Invoke-RestartCase @{} -Ready 'PowerShell 7 was not found.'
	Assert-Equal "$($case.Restart)|$($case.Line -like '*not found.*stays in Windows PowerShell 5.1.')" 'False|True' "P7c: PowerShell 7 missing: no start, the run stays in 5.1 with the reason ($($case.Line))"
	$case = Invoke-RestartCase @{} -Ready 'PowerShell 7.4.1 was found; version 7.6.0 or newer is required.'
	Assert-Equal "$($case.Restart)|$($case.Line -like '*7.6.0 or newer*stays*')" 'False|True' 'P7c: PowerShell 7 too old: no start'
	$case = Invoke-RestartCase @{} -Ready 'Throw'
	Assert-Equal "$($case.Restart)|$($case.Line -like '*can be changed by normal users*stays*')" 'False|True' 'P7c: PowerShell 7 in a folder that users can change: no start (Install.ps1 stops later in Test-SelfXPowerShell7)'
	$case = Invoke-RestartCase @{} -Signature 'it has no valid signature (NotSigned)'
	Assert-Equal "$($case.Restart)|$($case.Line -like '*no valid signature*')" 'False|True' 'P7c: pwsh.exe without a signature: no start'
	$case = Invoke-RestartCase @{} -Signature 'it is not signed under a Microsoft root of the list (root 0123)'
	Assert-Equal "$($case.Restart)|$($case.Line -like '*not signed under a Microsoft root*')" 'False|True' 'P7c: pwsh.exe signed by someone else: no start'
	$case = Invoke-RestartCase @{} -Executable (Join-Path $restartFolder 'missing\pwsh.exe')
	Assert-Equal "$($case.Restart)|$($case.Line -like '*missing or a link*')" 'False|True' 'P7c: a path that is not there: no start'
	$linkFolder = Join-Path $restartFolder '7link'
	$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "`"$linkFolder`"" "`"$(Split-Path -Parent $fakePwsh)`"" 2>&1
	if (Test-Path -LiteralPath $linkFolder) {
		$case = Invoke-RestartCase @{} -Executable (Join-Path $linkFolder 'pwsh.exe')
		Assert-Equal "$($case.Restart)|$($case.Line -like '*is missing or a link*')" 'False|True' "P7c: pwsh.exe in a folder that is a junction: no start ($($case.Line))"
		[IO.Directory]::Delete($linkFolder)
	}
	foreach ($bad in @(
		@(@{ InstallFolder = 'C:\Program Files\Self"X' }, 'a quotation mark'),
		@(@{ InstallFolder = 'C:\Program Files\SelfXService\' }, 'a trailing backslash'),
		@(@{ InstallFolder = '-Command' }, 'a leading dash'),
		@(@{ InstallFolder = "C:\x`ny" }, 'a line break'),
		@(@{ InstallFolder = '' }, 'an empty value'),
		@(@{ Verbose = [switch]$true }, 'a parameter that is not in the list'),
		@(@{ AllowHashMode = 'yes' }, 'a switch that is text'))) {
		$case = Invoke-RestartCase $bad[0]
		Assert-Equal "$($case.Restart)|$($case.Line -like '*stays in Windows PowerShell 5.1.')" 'False|True' "P7c: $($bad[1]) is not passed on; the run stays in 5.1 ($($case.Line))"
	}
	$collectAllowed = @{ Days = 'Int'; Deep = 'Switch'; OutputPath = 'Text'; UserView = 'Switch'; CallerSid = 'Sid' }
	$case = Invoke-RestartCase @{ Days = 3; UserView = [switch]$true; CallerSid = 'S-1-5-21-1-2-3-1001' } -Allowed $collectAllowed
	Assert-Equal $case.Arguments ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $fakeScript + '" -CallerSid "S-1-5-21-1-2-3-1001" -Days "3" -UserView') 'P7c: whole number and SID are passed (Collect-DeviceLogs.ps1)'
	$case = Invoke-RestartCase @{ CallerSid = 'S-1-5-21-1 -Deep' } -Allowed $collectAllowed
	Assert-Equal $case.Restart $false 'P7c: a value that is not a SID is not passed on'
	$case = Invoke-RestartCase @{ Days = '3' } -Allowed $collectAllowed
	Assert-Equal $case.Restart $false 'P7c: a whole number that is text is not passed on'

	# P7c: the signature check itself (real files): pwsh.exe of PowerShell 7 is signed under a Microsoft root; a root that is not in the list,
	# an unsigned file and a missing file are refused.
	Assert-Equal ((Test-SelfXPowerShell7Signature -Path $fakePwsh) -like 'it has no valid signature*') $true 'P7c: an unsigned file has no valid signature'
	Assert-Equal ((Test-SelfXPowerShell7Signature -Path (Join-Path $restartFolder 'missing.exe')) -ne '') $true 'P7c: a missing file is refused'
	$realPwsh = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe'
	if (Test-Path -LiteralPath $realPwsh -PathType Leaf) {
		Assert-Equal (Test-SelfXPowerShell7Signature -Path $realPwsh) '' 'P7c: pwsh.exe of PowerShell 7 is signed under a Microsoft root of the list'
		Assert-Equal ((Test-SelfXPowerShell7Signature -Path $realPwsh -RootThumbprint @('0000000000000000000000000000000000000000')) -like 'it is not signed under a Microsoft root of the list*') $true 'P7c: a signature under another root is refused'
	}
	else { Write-Output 'SKIP: P7c signature of the real pwsh.exe (PowerShell 7 not found at its fixed path).' }

	# P7c: Start-SelfXPowerShell7 starts the program once with the fixed command line and returns its exit code unchanged; the installer passes
	# only the module folders of PowerShell 7 and of Windows. The program here is cmd.exe (it does not change PSModulePath at its start), so
	# this checks what the installer passes; what the real PowerShell 7 adds is checked end to end (P7-R6).
	$startLog = Join-Path $restartFolder 'child.log'
	$cmd = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'
	foreach ($code in 0, 1, 7, -1073741510, 2147483647) {
		if (Test-Path -LiteralPath $startLog) { Remove-Item -LiteralPath $startLog -Force }
		$result = Start-SelfXPowerShell7 -Restart ([pscustomobject]@{ Executable = $cmd; Arguments = ('/d /s /c "echo %PSModulePath%>>"' + $startLog + '" & exit /b ' + $code + '"') })
		Assert-Equal $result $code "P7c: the exit code $code of the child comes back unchanged"
		Assert-Equal @(Get-Content -LiteralPath $startLog).Count 1 "P7c: the child ran exactly once (exit code $code)"
	}
	$expectedPath = @((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\Modules'), (Join-Path (Split-Path -Parent $cmd) 'Modules'), (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\Modules')) -join ';'
	Assert-Equal "$(Get-Content -LiteralPath $startLog -TotalCount 1)".Trim() $expectedPath 'P7c: the installer passes PSModulePath with only the module folders of PowerShell 7 (next to the program) and of Windows (what PowerShell 7 adds at its start: P7-R6 end to end)'
	Assert-Equal (Start-SelfXPowerShell7 -Restart ([pscustomobject]@{ Executable = (Join-Path $restartFolder 'missing.exe'); Arguments = '' })) $null 'P7c: a program that cannot be started gives $null (the run stays in 5.1)'

	# P7c end to end in Windows PowerShell 5.1: a small script with the functions of Install.ps1 restarts itself in the real PowerShell 7
	# once, passes its parameters and returns the exit code of PowerShell 7. Skipped without a usable PowerShell 7.
	if ((Test-Path -LiteralPath $realPwsh -PathType Leaf) -and (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
		$e2eScript = Join-Path $restartFolder 'e2e.ps1'
		$e2eLog = Join-Path $restartFolder 'e2e.log'
		$e2eFunctions = foreach ($name in 'Test-SelfXPowerShell7', 'Import-SelfXSecurityModule', 'Test-SelfXSignerSubject', 'Test-SelfXPowerShell7Signature', 'ConvertTo-SelfXRestartArgument', 'Get-SelfXPowerShell7Restart', 'New-SelfXPowerShell7StartInfo', 'Test-SelfXPowerShell7Start', 'Start-SelfXPowerShell7') {
			$ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true).Extent.Text
		}
		$e2eText = "param([string]`$Name, [switch]`$Flag, [string]`$Log)`r`n" + ($e2eFunctions -join "`r`n") + "`r`n" + @'
Import-SelfXSecurityModule
$run = Get-SelfXPowerShell7Restart -ScriptPath $PSCommandPath -Bound $PSBoundParameters -Allowed @{ Name = 'Text'; Flag = 'Switch'; Log = 'Text' }
if ($run.Restart) { $code = Start-SelfXPowerShell7 -Restart $run; if ($null -ne $code) { exit $code } }
Add-Content -LiteralPath $Log -Value ('{0}|{1}|{2}' -f $PSVersionTable.PSEdition, $Name, [bool]$Flag)
Set-Content -LiteralPath ($Log + '.path') -Value $env:PSModulePath
exit 5
'@
		[IO.File]::WriteAllText($e2eScript, $e2eText, (New-Object System.Text.UTF8Encoding($true)))
		# P7-R6: the parent gets a made-up module folder in front; the real PowerShell 7 must not see it.
		$madeUpModules = Join-Path $restartFolder 'made-up-modules'
		$savedModulePath = $env:PSModulePath
		$env:PSModulePath = $madeUpModules + ';' + $savedModulePath
		try { $null = & $windowsPowerShell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $e2eScript -Name 'Program Files' -Flag -Log $e2eLog 2>&1; $e2eExit = $LASTEXITCODE }
		finally { $env:PSModulePath = $savedModulePath }
		Assert-Equal $e2eExit 5 'P7c end to end: Windows PowerShell 5.1 returns the exit code of PowerShell 7'
		Assert-Equal ((@(Get-Content -LiteralPath $e2eLog -ErrorAction SilentlyContinue)) -join ';') 'Core|Program Files|True' 'P7c end to end: the script ran exactly once, in PowerShell 7, with its parameters'
		# P7-R6: PowerShell 7 puts the module folder of the running account in front at its start (Documents\PowerShell\Modules; as SYSTEM the
		# one of the system profile); after it come the three fixed folders of the installer, in this order, and nothing of the parent.
		$childPath = @("$(Get-Content -LiteralPath ($e2eLog + '.path') -Raw -ErrorAction SilentlyContinue)".Trim() -split ';' | Where-Object { $_ })
		$fixedFolders = @((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\Modules'), (Join-Path (Split-Path -Parent $realPwsh) 'Modules'), (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\Modules'))
		$positions = @($fixedFolders | ForEach-Object { $folder = $_; $index = -1; for ($i = 0; $i -lt $childPath.Count; $i++) { if ($childPath[$i].TrimEnd('\') -ieq $folder) { $index = $i; break } }; $index })
		Assert-Equal (($positions -notcontains -1) -and $positions[0] -lt $positions[1] -and $positions[1] -lt $positions[2]) $true "P7-R6: PSModulePath of the real PowerShell 7 holds the three fixed folders in their order ($($childPath -join ';'))"
		Assert-Equal (@($childPath | Where-Object { $_ -ieq $madeUpModules }).Count) 0 'P7-R6: PSModulePath of the real PowerShell 7 holds no folder of the parent'
	}
	else { Write-Output 'SKIP: P7c end to end (PowerShell 7 or Windows PowerShell 5.1 not found at its fixed path).' }

	# P7c static: the functions of the restart are the same text in Install.ps1, Uninstall.ps1 and Collect-DeviceLogs.ps1 (indentation
	# aside), each script lists exactly its own parameters as allowed, and the decision comes before any change.
	$p7Files = @((Join-Path $PSScriptRoot 'Install.ps1'), (Join-Path $PSScriptRoot 'Uninstall.ps1'), (Join-Path $PSScriptRoot 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1'))
	$p7Trees = @{}
	foreach ($file in $p7Files) { $t = $null; $e = $null; $p7Trees[$file] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$t, [ref]$e) }
	foreach ($name in 'Test-SelfXPowerShell7', 'Import-SelfXSecurityModule', 'Test-SelfXSignerSubject', 'Test-SelfXPowerShell7Signature', 'ConvertTo-SelfXRestartArgument', 'Get-SelfXPowerShell7Restart', 'New-SelfXPowerShell7StartInfo', 'Test-SelfXPowerShell7Start', 'Start-SelfXPowerShell7') {
		$texts = foreach ($file in $p7Files) {
			$found = $p7Trees[$file].Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
			if ($found) { (($found.Extent.Text -split "`r?`n") | ForEach-Object { $_.Trim() }) -join "`n" } else { '' }
		}
		Assert-Equal (@($texts | Where-Object { $_ }).Count) 3 "P7c: $name is defined in all three scripts"
		Assert-Equal (@($texts | Select-Object -Unique).Count) 1 "P7c: $name is the same text in all three scripts"
	}
	$restartText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-SelfXPowerShell7Restart' }, $true).Extent.Text
	Assert-Equal ($restartText -match "'-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ") $true 'P7c: the command line is fixed (-NoProfile -NonInteractive -ExecutionPolicy Bypass -File)'
	# Only the code counts (the comments of the function say "never -Command").
	$restartDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-SelfXPowerShell7Restart' }, $true)
	$restartStrings = @($restartDefinition.FindAll({ param($node) $node -is [Management.Automation.Language.StringConstantExpressionAst] -or $node -is [Management.Automation.Language.ExpandableStringExpressionAst] }, $true) | ForEach-Object { $_.Value })
	Assert-Equal (@($restartStrings | Where-Object { $_ -match '(?i)-Command|-EncodedCommand' }).Count) 0 'P7c: the restart never uses -Command'
	foreach ($file in $p7Files) {
		$tree = $p7Trees[$file]
		$params = @($tree.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath } | Sort-Object)
		$call = $tree.Find({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-SelfXPowerShell7Restart' }, $true)
		$table = $call.Find({ param($node) $node -is [Management.Automation.Language.HashtableAst] }, $true)
		$allowed = @($table.KeyValuePairs | ForEach-Object { "$($_.Item1.Value)" } | Sort-Object)
		Assert-Equal ($allowed -join ',') ($params -join ',') "P7c: $(Split-Path -Leaf $file) passes exactly its own parameters on"
		# The first statement that changes something: the admin check of Install.ps1 and Uninstall.ps1 comes right before it, the report of
		# Collect-DeviceLogs.ps1 starts after $ScriptVersion.
		$text = [IO.File]::ReadAllText($file)
		$at = $text.IndexOf('$PowerShellRun = Get-SelfXPowerShell7Restart')
		$marker = $(if ($file -like '*Collect-DeviceLogs.ps1') { '$ScriptVersion = ' } else { '$IsAdmin = ' })
		# The first Start-Transcript of the script body (a function such as Start-SelfXCheckedTranscript only defines one).
		$bodyAst = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null)
		$transcriptAt = @($bodyAst.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Start-Transcript' }, $true) | Where-Object {
				$parent = $_.Parent
				while ($null -ne $parent -and $parent -isnot [Management.Automation.Language.FunctionDefinitionAst]) { $parent = $parent.Parent }
				$null -eq $parent
			} | ForEach-Object { $_.Extent.StartOffset } | Sort-Object | Select-Object -First 1)
		Assert-Equal ($at -gt 0 -and $at -lt $text.IndexOf($marker) -and ($file -like '*Collect-DeviceLogs.ps1' -or ($transcriptAt.Count -eq 1 -and $text.IndexOf($marker) -lt $transcriptAt[0]))) $true "P7c: $(Split-Path -Leaf $file) decides about PowerShell 7 before it changes anything"
	}
	$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
	Assert-Equal ([regex]::IsMatch($installText, "(?m)^[^#\r\n]*PSEdition -eq 'Core'\) \{ throw")) $false 'P7c: Install.ps1 runs in PowerShell 7 (no refusal of the edition Core)'
	Assert-Equal ([regex]::IsMatch($installText, '(?m)^[^#\r\n]*\b(New|Limit|Remove)-EventLog\b')) $false 'P7c: Install.ps1 uses no *-EventLog cmdlet (PowerShell 7 has none)'

	# P7-R: review fixes of P7. Each case runs on its own: a failing or missing function is a failure of this test, never a stop.
	function Invoke-P7RCase([string]$Name, [scriptblock]$Body) {
		try { & $Body } catch { $script:checks++; $script:errors.Add("${Name}: $($_.Exception.Message)") }
	}
	$cmd = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'

	# P7-R4: the probe before the restart (Test-SelfXPowerShell7Start). cmd.exe stands in for pwsh.exe with its own arguments (test parameter).
	Invoke-P7RCase 'P7-R4 probe with exit code 3' {
		Assert-Equal (Test-SelfXPowerShell7Start -Executable $cmd -Arguments '/d /c exit 3' -TimeoutSeconds 20) 'exit code 3' 'P7-R4: a program that ends with exit code 3 fails the probe'
	}
	Invoke-P7RCase 'P7-R4 probe without answer' {
		$marker = 'p7probe' + [guid]::NewGuid().ToString('N')
		$watch = [Diagnostics.Stopwatch]::StartNew()
		# cmd.exe /k waits for input: the probe gives it an input that never ends, so it does not end by itself.
		$result = Test-SelfXPowerShell7Start -Executable $cmd -Arguments ('/d /k rem ' + $marker) -TimeoutSeconds 2
		$watch.Stop()
		Assert-Equal $result 'no answer within 2 s' 'P7-R4: a program that does not end fails the probe after the time limit'
		Assert-Equal ($watch.Elapsed.TotalSeconds -lt 15) $true "P7-R4: the probe waits for the time limit, not much longer ($([int]$watch.Elapsed.TotalSeconds) s)"
		Start-Sleep -Milliseconds 500
		$left = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'cmd.exe'" | Where-Object { "$($_.CommandLine)" -like "*$marker*" })
		Assert-Equal $left.Count 0 'P7-R4: the process of the probe was ended (no process left)'
		foreach ($process in $left) { Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue }
	}
	Invoke-P7RCase 'P7-R4 probe of a missing program' {
		Assert-Equal ((Test-SelfXPowerShell7Start -Executable (Join-Path $restartFolder 'missing.exe')) -ne '') $true 'P7-R4: a program that cannot be started fails the probe'
	}
	if (Test-Path -LiteralPath $realPwsh -PathType Leaf) {
		Invoke-P7RCase 'P7-R4 probe of the real pwsh.exe' { Assert-Equal (Test-SelfXPowerShell7Start -Executable $realPwsh) '' 'P7-R4: the real pwsh.exe passes the probe (-Version, exit code 0)' }
	}
	else { Write-Output 'SKIP: P7-R4 probe of the real pwsh.exe (PowerShell 7 not found at its fixed path).' }
	Invoke-P7RCase 'P7-R4 restart after a failed probe' {
		$case = Invoke-RestartCase @{} -Probe 'cmd:/d /c exit 3'
		Assert-Equal "$($case.Restart)|$($case.Line)" 'False|PowerShell 7 is not used: it could not be started (exit code 3). This run stays in Windows PowerShell 5.1.' 'P7-R4: pwsh.exe that ends with an error code at once: no restart, the line names the code'
		$case = Invoke-RestartCase @{} -Probe ('cmd:/d /k rem p7probe' + [guid]::NewGuid().ToString('N'))
		Assert-Equal "$($case.Restart)|$($case.Line)" 'False|PowerShell 7 is not used: it could not be started (no answer within 2 s). This run stays in Windows PowerShell 5.1.' 'P7-R4: pwsh.exe that does not answer: no restart after the time limit'
		$case = Invoke-RestartCase @{}
		Assert-Equal $case.Restart $true 'P7-R4: a probe that passes keeps the restart'
	}
	Invoke-P7RCase 'P7-R4 static' {
		$probeDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXPowerShell7Start' }, $true)
		$probeArgument = @($probeDefinition.Body.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'Arguments' })
		Assert-Equal "$($probeArgument[0].DefaultValue.Value)" '-NoProfile -NonInteractive -Version' 'P7-R4: the probe runs the fixed text -NoProfile -NonInteractive -Version'
		$probeStrings = @($probeDefinition.FindAll({ param($node) $node -is [Management.Automation.Language.StringConstantExpressionAst] -or $node -is [Management.Automation.Language.ExpandableStringExpressionAst] }, $true) | ForEach-Object { $_.Value })
		Assert-Equal (@($probeStrings | Where-Object { $_ -match '(?i)-Command|-EncodedCommand' }).Count) 0 'P7-R4: the probe never uses -Command'
		foreach ($file in $p7Files) {
			$calls = @($p7Trees[$file].FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Test-SelfXPowerShell7Start' }, $true))
			Assert-Equal $calls.Count 1 "P7-R4: $(Split-Path -Leaf $file) runs the probe once (in Get-SelfXPowerShell7Restart)"
			$named = @($calls | ForEach-Object { $_.CommandElements } | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] } | ForEach-Object { $_.ParameterName })
			Assert-Equal ($named -join ',') 'Executable' "P7-R4: $(Split-Path -Leaf $file) passes only the executable to the probe (fixed arguments, fixed time limit)"
		}
		$restartBody = $restartDefinition.Extent.Text
		$probeAt = $restartBody.IndexOf('Test-SelfXPowerShell7Start -Executable')
		Assert-Equal ($probeAt -gt $restartBody.IndexOf('Test-SelfXPowerShell7Signature -Path') -and $probeAt -gt $restartBody.IndexOf('ConvertTo-SelfXRestartArgument -Bound') -and $probeAt -lt $restartBody.IndexOf('$Arguments = ')) $true 'P7-R4: the probe is the last step before the restart'
	}

	# P7-R5: the signer of pwsh.exe must be Microsoft Corporation (name and organization of the certificate), in addition to the root.
	if (Test-Path -LiteralPath $realPwsh -PathType Leaf) {
		Invoke-P7RCase 'P7-R5 other expected signer' {
			$result = Test-SelfXPowerShell7Signature -Path $realPwsh -SignerName 'Contoso Ltd'
			Assert-Equal ($result -like "its signer is 'Microsoft Corporation', not Contoso Ltd (root *)") $true "P7-R5: another expected signer refuses pwsh.exe and names the signer and the root ($result)"
		}
	}
	$windowsSigned = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
	$windowsSignature = Get-AuthenticodeSignature -LiteralPath $windowsSigned
	if ("$($windowsSignature.Status)" -eq 'Valid' -and "$($windowsSignature.SignerCertificate.Subject)" -like 'CN=Microsoft Windows,*') {
		Invoke-P7RCase 'P7-R5 signer Microsoft Windows' {
			$result = Test-SelfXPowerShell7Signature -Path $windowsSigned
			Assert-Equal ($result -like "its signer is 'Microsoft Windows', not Microsoft Corporation (root *)") $true "P7-R5: a file that Microsoft signed with another signer (Microsoft Windows) is refused ($result)"
		}
	}
	else { Write-Output "SKIP: P7-R5 file with the signer Microsoft Windows (powershell.exe of System32 has no valid signature of that signer here: $($windowsSignature.Status))." }

	# P7-N2: the subject of the signer as Decode(UseNewLines) gives it. Windows puts a value with a separator or a line break in quotation
	# marks, but the line break stays inside the value, so a value can hold lines that look like fields. A subject with a quotation mark is
	# refused; otherwise exactly one line CN=<name> and one line O=<name> (exact, case-sensitive), with CR LF or LF as line end.
	Invoke-P7RCase 'P7-N2 subject of the signer' {
		$subjectCheck = {
			param([string]$Subject, [string]$Name = 'Microsoft Corporation')
			if (Get-Command -Name Test-SelfXSignerSubject -CommandType Function -ErrorAction SilentlyContinue) { Test-SelfXSignerSubject -Subject $Subject -SignerName $Name } else { '<function missing>' }
		}
		$useNewLines = [System.Security.Cryptography.X509Certificates.X500DistinguishedNameFlags]::UseNewLines
		$madeUp = New-Object -TypeName System.Security.Cryptography.X509Certificates.X500DistinguishedName -ArgumentList ("OU=`"a`r`nCN=Microsoft Corporation`r`nO=Microsoft Corporation`r`nb`", C=US")
		$madeUpText = $madeUp.Decode($useNewLines)
		Assert-Equal ([regex]::IsMatch($madeUpText, '(?m)^CN=Microsoft Corporation\r?$') -and [regex]::IsMatch($madeUpText, '(?m)^O=Microsoft Corporation\r?$')) $true 'P7-N2: the made-up subject has lines CN=... and O=... inside the value of OU'
		Assert-Equal (& $subjectCheck $madeUpText) 'its signer name cannot be read safely' 'P7-N2: a subject whose OU makes up the lines CN and O is refused (CR LF)'
		Assert-Equal (& $subjectCheck ($madeUpText -replace "`r`n", "`n")) 'its signer name cannot be read safely' 'P7-N2: the same subject with LF is refused'
		$comma = (New-Object -TypeName System.Security.Cryptography.X509Certificates.X500DistinguishedName -ArgumentList ('CN="Microsoft Corporation, Inc.", O=Microsoft Corporation')).Decode($useNewLines)
		Assert-Equal (& $subjectCheck $comma) 'its signer name cannot be read safely' "P7-N2: a value with a comma (in quotation marks) is refused ($($comma -replace '\s+', ' '))"
		Assert-Equal (& $subjectCheck "C=US`r`nS=Washington`r`nL=Redmond`r`nO=Microsoft Corporation`r`nCN=Microsoft Corporation") '' 'P7-N2: CN and O Microsoft Corporation pass (CR LF)'
		Assert-Equal (& $subjectCheck "C=US`nO=Microsoft Corporation`nCN=Microsoft Corporation") '' 'P7-N2: CN and O Microsoft Corporation pass (LF)'
		Assert-Equal (& $subjectCheck "CN=Microsoft Corporation`r`nCN=Microsoft Corporation`r`nO=Microsoft Corporation") 'its signer is not Microsoft Corporation' 'P7-N2: two lines CN are refused'
		Assert-Equal (& $subjectCheck "C=US`r`nCN=Microsoft Corporation") 'its signer is not Microsoft Corporation' 'P7-N2: a missing O is refused'
		Assert-Equal (& $subjectCheck "O=microsoft corporation`r`nCN=Microsoft Corporation") 'its signer is not Microsoft Corporation' 'P7-N2: another spelling (case) is refused'
		Assert-Equal (& $subjectCheck "O=Microsoft Corporation`r`nCN=Microsoft Windows") 'its signer is not Microsoft Corporation' 'P7-N2: the signer Microsoft Windows is refused'
		Assert-Equal (& $subjectCheck "O=Contoso Ltd`r`nCN=Contoso Ltd" 'Contoso Ltd') '' 'P7-N2: the expected name is a parameter'
		Assert-Equal (& $subjectCheck '') 'its signer is not Microsoft Corporation' 'P7-N2: an empty subject is refused'
		# Test-SelfXPowerShell7Signature reads the subject only through Test-SelfXSignerSubject (no second parser).
		$signatureDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXPowerShell7Signature' }, $true)
		$signatureCalls = @($signatureDefinition.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })
		Assert-Equal ($signatureCalls -contains 'Test-SelfXSignerSubject') $true 'P7-N2: Test-SelfXPowerShell7Signature calls Test-SelfXSignerSubject'
		Assert-Equal ($signatureDefinition.Extent.Text -match "StartsWith\('CN='") $false 'P7-N2: Test-SelfXPowerShell7Signature has no parser of its own'
		if (Test-Path -LiteralPath $realPwsh -PathType Leaf) {
			$realSubject = (Get-AuthenticodeSignature -LiteralPath $realPwsh).SignerCertificate.SubjectName.Decode($useNewLines)
			Assert-Equal $realSubject.Contains([string][char]34) $false 'P7-N2: the subject of the real pwsh.exe holds no quotation mark'
			Assert-Equal (& $subjectCheck $realSubject) '' 'P7-N2: the subject of the real pwsh.exe passes'
		}
	}

	# P7-R7: a 32-bit Windows PowerShell on 64-bit Windows never starts PowerShell 7; Install.ps1 checks the bitness before the restart.
	Invoke-P7RCase 'P7-R7 32-bit' {
		$case = Invoke-RestartCase @{} -Is64BitProcess $false
		Assert-Equal "$($case.Restart)|$($case.Line)" 'False|PowerShell 7 is not used: this is a 32-bit PowerShell. This run stays in Windows PowerShell 5.1.' 'P7-R7: a 32-bit PowerShell on 64-bit Windows does not restart'
		$case = Invoke-RestartCase @{} -Is64BitProcess $true
		Assert-Equal $case.Restart $true 'P7-R7: a 64-bit PowerShell restarts'
	}
	Invoke-P7RCase 'P7-R7 static' {
		$top = @($ast.EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
		$bits = -1; $import = -1; $restart = -1
		for ($i = 0; $i -lt $top.Count; $i++) {
			$text = $top[$i].Extent.Text
			if ($bits -lt 0 -and $text -match 'Is64BitProcess' -and $text -match 'throw') { $bits = $i }
			if ($import -lt 0 -and $text -match '^\s*Import-SelfXSecurityModule') { $import = $i }
			if ($restart -lt 0 -and $text -match 'Get-SelfXPowerShell7Restart') { $restart = $i }
		}
		Assert-Equal ($bits -ge 0 -and $bits -lt $import -and $import -lt $restart) $true "P7-R7: Install.ps1 checks for a 64-bit PowerShell before Import-SelfXSecurityModule and the restart (statements $bits, $import, $restart)"
	}

	# P7-R3: the restart works in System32, a relative path is not passed on, and Uninstall.ps1 leaves the install folder before the restart.
	Invoke-P7RCase 'P7-R3 working folder' {
		Assert-Equal (New-SelfXPowerShell7StartInfo -Executable $cmd -Arguments '').WorkingDirectory ([Environment]::SystemDirectory) 'P7-R3: PowerShell 7 starts in System32 (probe and restart)'
	}
	Invoke-P7RCase 'P7-R3 full paths only' {
		$pathAllowed = @{ InstallFolder = 'Path' }
		$case = Invoke-RestartCase @{ InstallFolder = 'SelfX' } -Allowed $pathAllowed
		Assert-Equal "$($case.Restart)|$($case.Line -like '*the value of -InstallFolder is not a full path*stays in Windows PowerShell 5.1.')" 'False|True' "P7-R3: a relative path is not passed on ($($case.Line))"
		$case = Invoke-RestartCase @{ InstallFolder = '..\SelfX' } -Allowed $pathAllowed
		Assert-Equal $case.Restart $false 'P7-R3: a path with .. at the start is not passed on'
		$case = Invoke-RestartCase @{ InstallFolder = '\SelfX' } -Allowed $pathAllowed
		Assert-Equal $case.Restart $false 'P7-R3: a path without a drive is not passed on'
		$case = Invoke-RestartCase @{ InstallFolder = 'D:\Apps\SelfX' } -Allowed $pathAllowed
		Assert-Equal "$($case.Restart)|$($case.Arguments -like '*-InstallFolder "D:\Apps\SelfX"')" 'True|True' 'P7-R3: a full path with a drive is passed on'
		$case = Invoke-RestartCase @{ InstallFolder = '\\server\share\SelfX' } -Allowed $pathAllowed
		Assert-Equal $case.Restart $true 'P7-R3: a full UNC path is passed on'
		foreach ($pair in @(@((Join-Path $PSScriptRoot 'Install.ps1'), 'InstallFolder'), @((Join-Path $PSScriptRoot 'Uninstall.ps1'), 'InstallFolder'), @((Join-Path $PSScriptRoot 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1'), 'OutputPath'))) {
			$call = $p7Trees[$pair[0]].Find({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-SelfXPowerShell7Restart' }, $true)
			$table = $call.Find({ param($node) $node -is [Management.Automation.Language.HashtableAst] }, $true)
			$kind = @($table.KeyValuePairs | Where-Object { "$($_.Item1.Value)" -eq $pair[1] } | ForEach-Object { $_.Item2.Extent.Text.Trim("'") })
			Assert-Equal "$kind" 'Path' "P7-R3: $(Split-Path -Leaf $pair[0]) passes -$($pair[1]) as a full path only"
		}
	}
	Invoke-P7RCase 'P7-R3 Uninstall.ps1 leaves the folder first (static)' {
		$tree = $p7Trees[(Join-Path $PSScriptRoot 'Uninstall.ps1')]
		$top = @($tree.EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
		$location = -1; $restart = -1
		for ($i = 0; $i -lt $top.Count; $i++) {
			if ($location -lt 0 -and $top[$i].Extent.Text -match '^Set-Location ') { $location = $i }
			if ($restart -lt 0 -and $top[$i].Extent.Text -match 'Get-SelfXPowerShell7Restart') { $restart = $i }
		}
		Assert-Equal ($location -ge 0 -and $location -lt $restart) $true "P7-R3: Uninstall.ps1 leaves the install folder before the restart (statements $location, $restart)"
		Assert-Equal ([regex]::IsMatch(($top | ForEach-Object { $_.Extent.Text }) -join "`n", "GetFolderPath\('Windows'\)")) $true 'P7-R3: Uninstall.ps1 takes the Windows folder from GetFolderPath, not from the environment'
	}
	# P7-R14: Install.ps1 and Uninstall.ps1 stop when -InstallFolder is not a full path, before anything else (static, from the syntax
	# tree). Uninstall.ps1 changes its working folder to the Windows folder: a relative path would be deleted there.
	Invoke-P7RCase 'P7-R14 full path of -InstallFolder (static)' {
		foreach ($file in @((Join-Path $PSScriptRoot 'Install.ps1'), (Join-Path $PSScriptRoot 'Uninstall.ps1'))) {
			$top = @($p7Trees[$file].EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
			$check = -1; $first = -1
			for ($i = 0; $i -lt $top.Count; $i++) {
				if ($check -lt 0 -and $top[$i].Extent.Text -match '^If\(\$InstallFolder -notmatch ') { $check = $i }
				if ($first -lt 0 -and $top[$i].Extent.Text -match 'Set-Location|CurrentDirectory|Import-SelfXSecurityModule|Get-SelfXPowerShell7Restart|Is64BitProcess|IsAdmin') { $first = $i }
			}
			Assert-Equal ($check -ge 0 -and $check -lt $first) $true "P7-R14: $(Split-Path -Leaf $file) checks -InstallFolder before the working folder, the restart and the other checks (statements $check, $first)"
			if ($check -ge 0) { Assert-Equal ($top[$check].Extent.Text.Contains("'^([A-Za-z]:\\|\\\\[^\\])'")) $true "P7-R14: $(Split-Path -Leaf $file) uses the same rule as the kind Path of the restart" }
		}
	}
	# The same check as a script of its own (parameters and the statement of the check, copied from the syntax tree) in both editions.
	Invoke-P7RCase 'P7-R14 full path of -InstallFolder (behaviour)' {
		# The error text of a stopped run comes on stderr; in Windows PowerShell 5.1 with 'Stop' that would end this test.
		$ErrorActionPreference = 'Continue'
		foreach ($source in 'Install.ps1', 'Uninstall.ps1') {
			$tree = $p7Trees[(Join-Path $PSScriptRoot $source)]
			$checkText = @($tree.EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] -and $_.Extent.Text -match '^If\(\$InstallFolder -notmatch ' } | ForEach-Object { $_.Extent.Text })
			Assert-Equal $checkText.Count 1 "P7-R14: $source has exactly one check of -InstallFolder"
			$checkPath = Join-Path $restartFolder ('r14-' + [IO.Path]::GetFileNameWithoutExtension($source) + '.ps1')
			# R6b-R10: the early exits use the constants of the exit code block, which comes before them in the script.
			$exitBlock = [regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot $source)), '(?s)# SELFX-EXITCODES-BEGIN.*?# SELFX-EXITCODES-END').Value
			[IO.File]::WriteAllText($checkPath, ($tree.ParamBlock.Extent.Text + "`r`n" + $exitBlock + "`r`n" + ($checkText -join "`r`n") + "`r`nexit 4`r`n"), (New-Object System.Text.UTF8Encoding($true)))
			$editions = @()
			if (Test-Path -LiteralPath $realPwsh -PathType Leaf) { $editions += , @('pwsh', $realPwsh) }
			if (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf) { $editions += , @('5.1', $windowsPowerShell) }
			Assert-Equal ($editions.Count -gt 0) $true 'P7-R14: at least one edition of PowerShell is found at its fixed path'
			foreach ($edition in $editions) {
				foreach ($value in '.', 'SelfX', '..\SelfX', '\SelfX', 'C:SelfX', '\\') {
					$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath -InstallFolder $value 2>&1
					Assert-Equal $LASTEXITCODE 1 "P7-R14: $source ($($edition[0])) stops on -InstallFolder '$value'"
				}
				foreach ($value in 'C:\Program Files\SelfXService', 'd:\SelfX Test', '\\server\share\SelfX') {
					$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath -InstallFolder $value 2>&1
					Assert-Equal $LASTEXITCODE 4 "P7-R14: $source ($($edition[0])) goes on with -InstallFolder '$value'"
				}
				$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath 2>&1
				Assert-Equal $LASTEXITCODE 4 "P7-R14: $source ($($edition[0])) goes on with the default install folder"
			}
		}
	}
	# P7-N3: Install.ps1 and Uninstall.ps1 check the target of -InstallFolder before anything else (Test-SelfXInstallFolderTarget, the same
	# text in both). Both move or delete everything in that folder: a root, the Windows folder, Program Files, ProgramData, a path that
	# GetFullPath changes, a device path or a folder with other content than SelfX must stop them.
	$targetCheck = {
		param([string]$Folder, [string]$Registered = '')
		if (Get-Command -Name Test-SelfXInstallFolderTarget -CommandType Function -ErrorAction SilentlyContinue) { Test-SelfXInstallFolderTarget -InstallFolder $Folder -RegisteredFolder $Registered } else { '<function missing>' }
	}
	$n3Root = Join-Path $root 'p7n3'
	New-Item -ItemType Directory -Path $n3Root -Force | Out-Null
	Invoke-P7RCase 'P7-N3 target of -InstallFolder (refused paths)' {
		$windows = [Environment]::GetFolderPath('Windows')
		$programFiles = [Environment]::GetFolderPath('ProgramFiles')
		foreach ($case in @(
			@([IO.Path]::GetPathRoot($windows), 'root'),
			@('\\server\share', 'root'),
			@('\\server\share\', 'root'),
			@($windows, 'Windows folder'),
			@((Join-Path $windows 'Temp\SelfX'), 'Windows folder'),
			@($programFiles, 'protected folder'),
			@(($programFiles + '\'), 'protected folder'),
			@([Environment]::GetFolderPath('ProgramFilesX86'), 'protected folder'),
			@([Environment]::GetFolderPath('CommonApplicationData'), 'protected folder'),
			@((Join-Path $programFiles 'SelfX\..'), 'full path'),
			@((Join-Path $programFiles '.\SelfX'), 'full path'),
			@((Join-Path $programFiles 'SelfX\Sub\..\..'), 'full path'),
			@(((Join-Path $programFiles 'SelfX') -replace '\\', '/'), 'full path'),
			@(($programFiles + '\\SelfX'), 'full path'),
			@('\\?\C:\SelfX', 'device path'),
			@('\\.\C:\SelfX', 'device path'),
			@('SelfX', 'full path'))) {
			$result = & $targetCheck $case[0]
			Assert-Equal ($result -like "*$($case[1])*") $true "P7-N3: '$($case[0])' is refused ($($case[1])): $result"
		}
	}
	Invoke-P7RCase 'P7-N3 target of -InstallFolder (folder content)' {
		Assert-Equal (& $targetCheck (Join-Path $n3Root 'missing\SelfX')) '' 'P7-N3: a folder that does not exist yet is accepted (new installation)'
		$empty = Join-Path $n3Root 'empty'
		New-Item -ItemType Directory -Path $empty -Force | Out-Null
		Assert-Equal (& $targetCheck $empty) '' 'P7-N3: an empty folder is accepted'
		Assert-Equal (& $targetCheck ($empty + '\')) '' 'P7-N3: a trailing backslash is accepted'
		$other = Join-Path $n3Root 'other'
		New-Item -ItemType Directory -Path $other -Force | Out-Null
		Set-Content -LiteralPath (Join-Path $other 'data.txt') -Value 'x'
		Assert-Equal ((& $targetCheck $other) -like '*holds no installation of SelfX*') $true 'P7-N3: a folder with other content is refused'
		Assert-Equal (& $targetCheck $other $other) '' 'P7-N3: the folder that Apps & Features names is accepted'
		Assert-Equal (& $targetCheck $other ($other + '\')) '' 'P7-N3: the named folder with a trailing backslash is accepted'
		Assert-Equal ((& $targetCheck $other (Join-Path $n3Root 'else')) -like '*holds no installation of SelfX*') $true 'P7-N3: another named folder does not help'
		foreach ($mark in 'App\SelfXService.exe', 'Config\Tool_Config.xml', 'SelfXService.exe', 'Tool_Config.xml') {
			$folder = Join-Path $n3Root ('mark-' + ($mark -replace '[\\.]', '-'))
			New-Item -ItemType Directory -Path (Split-Path -Parent (Join-Path $folder $mark)) -Force | Out-Null
			Set-Content -LiteralPath (Join-Path $folder $mark) -Value 'x'
			Set-Content -LiteralPath (Join-Path $folder 'data.txt') -Value 'x'
			Assert-Equal (& $targetCheck $folder) '' "P7-N3: a folder with $mark is accepted"
		}
		$markFolder = Join-Path $n3Root 'mark-is-folder'
		New-Item -ItemType Directory -Path (Join-Path $markFolder 'App\SelfXService.exe') -Force | Out-Null
		Assert-Equal (& $targetCheck $markFolder) '' 'P7-N3: a folder that holds only empty folders is accepted (rest of an uninstallation)'
		Set-Content -LiteralPath (Join-Path $markFolder 'App\data.txt') -Value 'x'
		Assert-Equal ((& $targetCheck $markFolder) -like '*holds no installation of SelfX*') $true 'P7-N3: App\SelfXService.exe as a folder is no mark'
		foreach ($suffix in '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed', '.ConfigStage', '.ConfigOld') {
			$folder = Join-Path $n3Root ('work' + $suffix.Replace('.', '-'))
			New-Item -ItemType Directory -Path $folder -Force | Out-Null
			Set-Content -LiteralPath (Join-Path $folder 'data.txt') -Value 'x'
			New-Item -ItemType Directory -Path ($folder + $suffix) -Force | Out-Null
			Assert-Equal (& $targetCheck $folder) '' "P7-N3: a folder with the work folder $suffix next to it is accepted (interrupted update)"
		}
		$linkFolder = Join-Path $n3Root 'with-link'
		New-Item -ItemType Directory -Path $linkFolder -Force | Out-Null
		New-Item -ItemType Junction -Path (Join-Path $linkFolder 'App') -Value $empty | Out-Null
		try { Assert-Equal ((& $targetCheck $linkFolder) -like '*holds no installation of SelfX*') $true 'P7-N3: a link to an empty folder is not an empty folder' }
		finally { [IO.Directory]::Delete((Join-Path $linkFolder 'App')) }
		$restDefinition = $p7Trees[(Join-Path $PSScriptRoot 'Install.ps1')].Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXUninstallRest' }, $true)
		Assert-Equal ($null -ne $restDefinition) $true 'Install.ps1 defines Test-SelfXUninstallRest'
		if ($restDefinition) {
			. ([scriptblock]::Create($restDefinition.Extent.Text))
			foreach ($case in @(
				@('Current', '', '', $true, 'neither service nor entry: rest of an uninstallation'),
				@('Current', '"C:\PF\SelfXService\App\SelfXService.exe"', '', $false, 'the service of this folder: an installation to go back to'),
				@('Current', '"c:\pf\selfxservice\app\selfxservice.exe"', '', $false, 'the service path in another spelling'),
				@('Current', '', 'C:\PF\SelfXService\', $false, 'the entry in Apps & Features of this folder: an installation to go back to'),
				@('Current', '"C:\PF\SelfX\App\SelfXService.exe"', 'C:\PF\SelfX', $true, 'service and entry of the version in the former folder: still a rest'),
				@('None', '', '', $false, 'no program: nothing to change'),
				@('Old', '', '', $false, 'the old layout is not touched'))) {
				Assert-Equal (Test-SelfXUninstallRest -Layout $case[0] -InstallFolder 'C:\PF\SelfXService' -ServicePath $case[1] -RegisteredFolder $case[2]) $case[3] "Rest of an uninstallation: $($case[4])"
			}
			# The trust anchor stays after a failed installation, so it must not decide; the former version is looked for after the rest was recognised.
			Assert-Equal ($restDefinition.Extent.Text -match 'HasAnchor|Get-SelfXTrustAnchor') $false 'Rest of an uninstallation: the trust anchor does not decide'
			$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
			$restAt = $installText.IndexOf('If(Test-SelfXUninstallRest ')
			Assert-Equal ($restAt -gt 0 -and $restAt -lt $installText.IndexOf('$Saved.Layout = Get-SelfXFormerLayout')) $true 'Rest of an uninstallation: checked before the former folder, so its version can come back'
		}
		$file = Join-Path $n3Root 'a-file'
		Set-Content -LiteralPath $file -Value 'x'
		Assert-Equal ((& $targetCheck $file) -like '*not a folder*') $true 'P7-N3: a file is refused'
	}
	Invoke-P7RCase 'P7-N3 static' {
		$n3Texts = foreach ($file in @((Join-Path $PSScriptRoot 'Install.ps1'), (Join-Path $PSScriptRoot 'Uninstall.ps1'))) {
			$found = $p7Trees[$file].Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXInstallFolderTarget' }, $true)
			if ($found) { (($found.Extent.Text -split "`r?`n") | ForEach-Object { $_.Trim() }) -join "`n" } else { '' }
			$top = @($p7Trees[$file].EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
			$fullPath = -1; $target = -1; $first = -1
			for ($i = 0; $i -lt $top.Count; $i++) {
				if ($fullPath -lt 0 -and $top[$i].Extent.Text -match '^If\(\$InstallFolder -notmatch ') { $fullPath = $i }
				if ($target -lt 0 -and $top[$i].Extent.Text -match 'Test-SelfXInstallFolderTarget') { $target = $i }
				if ($first -lt 0 -and $top[$i].Extent.Text -match 'Set-Location|CurrentDirectory|Import-SelfXSecurityModule|Get-SelfXPowerShell7Restart|Is64BitProcess|IsAdmin') { $first = $i }
			}
			Assert-Equal ($fullPath -ge 0 -and $target -gt $fullPath -and $target -lt $first) $true "P7-N3: $(Split-Path -Leaf $file) checks the target after the full path and before the working folder, the restart and the other checks (statements $fullPath, $target, $first)"
		}
		Assert-Equal (@($n3Texts | Where-Object { $_ }).Count) 2 'P7-N3: Test-SelfXInstallFolderTarget is defined in Install.ps1 and Uninstall.ps1'
		Assert-Equal (@($n3Texts | Select-Object -Unique).Count) 1 'P7-N3: Test-SelfXInstallFolderTarget is the same text in both scripts'
	}
	# The check as a script of its own (parameters, the key of Apps & Features, the function and the statements of the check, copied from the
	# syntax tree), in both editions: a folder with other content stops the script with exit code 1 and keeps its content.
	Invoke-P7RCase 'P7-N3 behaviour' {
		$ErrorActionPreference = 'Continue'
		$selfxFolder = Join-Path $n3Root 'mark-App-SelfXService-exe'
		foreach ($source in 'Install.ps1', 'Uninstall.ps1') {
			$tree = $p7Trees[(Join-Path $PSScriptRoot $source)]
			$function = $tree.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXInstallFolderTarget' }, $true)
			$statements = @($tree.EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] -and ($_.Extent.Text -match '^\$UninstallKey = ' -or $_.Extent.Text -match 'InstallFolderProblem') } | ForEach-Object { $_.Extent.Text })
			Assert-Equal ($null -ne $function -and $statements.Count -ge 3) $true "P7-N3: $source has the function, the key and the statements of the check ($($statements.Count))"
			$checkPath = Join-Path $n3Root ('n3-' + [IO.Path]::GetFileNameWithoutExtension($source) + '.ps1')
			$functionText = $(if ($function) { $function.Extent.Text } else { '' })
			$exitBlock = [regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot $source)), '(?s)# SELFX-EXITCODES-BEGIN.*?# SELFX-EXITCODES-END').Value
			[IO.File]::WriteAllText($checkPath, ($tree.ParamBlock.Extent.Text + "`r`n" + $exitBlock + "`r`n" + $functionText + "`r`n" + ($statements -join "`r`n") + "`r`nexit 4`r`n"), (New-Object System.Text.UTF8Encoding($true)))
			$editions = @()
			if (Test-Path -LiteralPath $realPwsh -PathType Leaf) { $editions += , @('pwsh', $realPwsh) }
			if (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf) { $editions += , @('5.1', $windowsPowerShell) }
			foreach ($edition in $editions) {
				$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath -InstallFolder (Join-Path $n3Root 'other') 2>&1
				Assert-Equal $LASTEXITCODE 1 "P7-N3: $source ($($edition[0])) stops on a folder with other content"
				Assert-Equal (Test-Path -LiteralPath (Join-Path $n3Root 'other\data.txt')) $true "P7-N3: $source ($($edition[0])) keeps the content of that folder"
				$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath -InstallFolder $selfxFolder 2>&1
				Assert-Equal $LASTEXITCODE 4 "P7-N3: $source ($($edition[0])) goes on with a folder that holds SelfX"
				$null = & $edition[1] -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $checkPath -InstallFolder ([Environment]::GetFolderPath('Windows')) 2>&1
				Assert-Equal $LASTEXITCODE 1 "P7-N3: $source ($($edition[0])) stops on the Windows folder"
			}
		}
	}
	if ((Test-Path -LiteralPath $realPwsh -PathType Leaf) -and (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
		Invoke-P7RCase 'P7-R3 Uninstall.ps1 from its own folder' {
			# A script with the parameters, the functions and the first statements of Uninstall.ps1 in their order runs in Windows PowerShell
			# 5.1 with its working folder in a folder of this test; PowerShell 7 then deletes that folder, as Uninstall.ps1 deletes the install
			# folder. The statements of the admin check are left out (the test has no administrator rights).
			$cwdRoot = Join-Path $root 'p7cwd'
			$cwdWork = Join-Path $cwdRoot 'work'
			New-Item -ItemType Directory -Path $cwdWork -Force | Out-Null
			$tree = $p7Trees[(Join-Path $PSScriptRoot 'Uninstall.ps1')]
			$functionTexts = foreach ($name in 'Test-SelfXPowerShell7', 'Import-SelfXSecurityModule', 'Test-SelfXSignerSubject', 'Test-SelfXPowerShell7Signature', 'ConvertTo-SelfXRestartArgument', 'Get-SelfXPowerShell7Restart', 'New-SelfXPowerShell7StartInfo', 'Test-SelfXPowerShell7Start', 'Start-SelfXPowerShell7') {
				$found = $tree.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
				if ($found) { $found.Extent.Text }
			}
			$top = @($tree.EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
			$marked = @(for ($i = 0; $i -lt $top.Count; $i++) { if ($top[$i].Extent.Text -match 'Import-SelfXSecurityModule|Get-SelfXPowerShell7Restart|\$PowerShellRun\.Restart|Set-Location|CurrentDirectory|WindowsFolder') { $i } })
			$statements = for ($i = ($marked | Measure-Object -Minimum).Minimum; $i -le ($marked | Measure-Object -Maximum).Maximum; $i++) { if ($top[$i].Extent.Text -notmatch 'IsAdmin') { $top[$i].Extent.Text } }
			$tail = @'
if ($PSVersionTable.PSEdition -eq 'Core') {
	try { [IO.Directory]::Delete((Join-Path $PSScriptRoot 'work'), $true); exit 7 }
	catch { Add-Content -LiteralPath (Join-Path $PSScriptRoot 'cwd.log') -Value $_.Exception.GetType().Name; exit 1 }
}
exit 9
'@
			$cwdScript = Join-Path $cwdRoot 'uninstall-order.ps1'
			[IO.File]::WriteAllText($cwdScript, ($tree.ParamBlock.Extent.Text + "`r`n" + ($functionTexts -join "`r`n") + "`r`n" + ($statements -join "`r`n") + "`r`n" + $tail), (New-Object System.Text.UTF8Encoding($true)))
			$process = Start-Process -FilePath $windowsPowerShell -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$cwdScript`"") -WorkingDirectory $cwdWork -WindowStyle Hidden -PassThru
			$null = $process.Handle
			if (-not $process.WaitForExit(120000)) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
			Assert-Equal "$($process.ExitCode)|$(Test-Path -LiteralPath $cwdWork)" '7|False' "P7-R3: Windows PowerShell 5.1 started in the folder that PowerShell 7 deletes: the folder is gone and the exit code of PowerShell 7 comes back ($(Get-Content -LiteralPath (Join-Path $cwdRoot 'cwd.log') -ErrorAction SilentlyContinue))"
		}
	}
	else { Write-Output 'SKIP: P7-R3 Uninstall.ps1 from its own folder (PowerShell 7 or Windows PowerShell 5.1 not found at its fixed path).' }

	# P7-R8: every script loads Microsoft.PowerShell.Security before the decision about PowerShell 7 (static, from the syntax tree).
	Invoke-P7RCase 'P7-R8 static' {
		foreach ($file in $p7Files) {
			$top = @($p7Trees[$file].EndBlock.Statements | Where-Object { $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] })
			$import = -1; $restart = -1
			for ($i = 0; $i -lt $top.Count; $i++) {
				$calls = @($top[$i].FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })
				if ($import -lt 0 -and $calls -contains 'Import-SelfXSecurityModule') { $import = $i }
				if ($restart -lt 0 -and $calls -contains 'Get-SelfXPowerShell7Restart') { $restart = $i }
			}
			Assert-Equal ($import -ge 0 -and $import -lt $restart) $true "P7-R8: $(Split-Path -Leaf $file) calls Import-SelfXSecurityModule before Get-SelfXPowerShell7Restart (statements $import, $restart)"
		}
	}

	# P7-R9: more cases of the restart.
	Invoke-P7RCase 'P7-R9 pwsh.exe as a symbolic link' {
		$symbolicFolder = Join-Path $restartFolder '7sym'
		New-Item -ItemType Directory -Path $symbolicFolder -Force | Out-Null
		$symbolicPwsh = Join-Path $symbolicFolder 'pwsh.exe'
		$made = $true
		try { New-Item -ItemType SymbolicLink -Path $symbolicPwsh -Target $fakePwsh -ErrorAction Stop | Out-Null } catch { $made = $false; Write-Output "SKIP: P7-R9 pwsh.exe as a symbolic link (this account may not create symbolic links: $($_.Exception.GetType().Name))." }
		if ($made) {
			$case = Invoke-RestartCase @{} -Executable $symbolicPwsh
			Assert-Equal "$($case.Restart)|$($case.Line -like '*is missing or a link*')" 'False|True' "P7-R9: pwsh.exe that is a symbolic link: no start ($($case.Line))"
			[IO.File]::Delete($symbolicPwsh)
		}
	}
	if ((Test-Path -LiteralPath $realPwsh -PathType Leaf) -and (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
		# A script with the parameters and the functions of one of the three scripts and the same restart: it runs exactly once in
		# PowerShell 7, gets its parameters and returns its exit code.
		function New-P7EndToEndScript([string]$Source, [string]$Path, [string]$Tail) {
			$t = $null; $e = $null
			$tree = [Management.Automation.Language.Parser]::ParseFile($Source, [ref]$t, [ref]$e)
			$functionTexts = foreach ($name in 'Test-SelfXPowerShell7', 'Import-SelfXSecurityModule', 'Test-SelfXSignerSubject', 'Test-SelfXPowerShell7Signature', 'ConvertTo-SelfXRestartArgument', 'Get-SelfXPowerShell7Restart', 'New-SelfXPowerShell7StartInfo', 'Test-SelfXPowerShell7Start', 'Start-SelfXPowerShell7') {
				$found = $tree.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
				if ($found) { $found.Extent.Text }
			}
			$call = $tree.Find({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-SelfXPowerShell7Restart' }, $true)
			$allowedText = $call.Find({ param($node) $node -is [Management.Automation.Language.HashtableAst] }, $true).Extent.Text
			$restartText = "Import-SelfXSecurityModule`r`n`$run = Get-SelfXPowerShell7Restart -ScriptPath `$PSCommandPath -Bound `$PSBoundParameters -Allowed $allowedText`r`nif (`$run.Restart) { `$code = Start-SelfXPowerShell7 -Restart `$run; if (`$null -ne `$code) { exit `$code } }"
			$logText = "`$log = Join-Path `$PSScriptRoot ([IO.Path]::GetFileNameWithoutExtension(`$PSCommandPath) + '.log')"
			[IO.File]::WriteAllText($Path, ($tree.ParamBlock.Extent.Text + "`r`n" + ($functionTexts -join "`r`n") + "`r`n" + $restartText + "`r`n" + $logText + "`r`n" + $Tail), (New-Object System.Text.UTF8Encoding($true)))
		}
		$e2eTail = @'
Add-Content -LiteralPath $log -Value ('{0}|{1}' -f $PSVersionTable.PSEdition, ((@($PSBoundParameters.Keys | Sort-Object) | ForEach-Object { '{0}={1}' -f $_, $PSBoundParameters[$_] }) -join ';'))
exit 5
'@
		foreach ($e2eCase in @(
			@('Uninstall.ps1', @('-InstallFolder', 'C:\Program Files\SelfX Test', '-RemoveLogs'), 'Core|InstallFolder=C:\Program Files\SelfX Test;RemoveLogs=True'),
			@('Sources\Scripts_to_run\Collect-DeviceLogs.ps1', @('-Days', '3', '-Deep', '-OutputPath', 'C:\Temp\Device Logs', '-UserView', '-CallerSid', 'S-1-5-21-1-2-3-1001'), 'Core|CallerSid=S-1-5-21-1-2-3-1001;Days=3;Deep=True;OutputPath=C:\Temp\Device Logs;UserView=True'))) {
			Invoke-P7RCase "P7-R9 end to end $($e2eCase[0])" {
				$e2eName = 'e2e-' + [IO.Path]::GetFileNameWithoutExtension($e2eCase[0])
				$e2ePath = Join-Path $restartFolder "$e2eName.ps1"
				New-P7EndToEndScript -Source (Join-Path $PSScriptRoot $e2eCase[0]) -Path $e2ePath -Tail $e2eTail
				$null = & $windowsPowerShell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $e2ePath @($e2eCase[1]) 2>&1
				Assert-Equal $LASTEXITCODE 5 "P7-R9 end to end ($($e2eCase[0])): Windows PowerShell 5.1 returns the exit code of PowerShell 7"
				Assert-Equal ((@(Get-Content -LiteralPath (Join-Path $restartFolder "$e2eName.log") -ErrorAction SilentlyContinue)) -join ';;') $e2eCase[2] "P7-R9 end to end ($($e2eCase[0])): exactly one run, in PowerShell 7, with the parameters of the script"
			}
		}
		Invoke-P7RCase 'P7-R9 child ended from outside' {
			$killPath = Join-Path $restartFolder 'e2e-kill.ps1'
			$killTail = @'
if ($PSVersionTable.PSEdition -eq 'Core') { Add-Content -LiteralPath $log -Value 'Core-wait'; Start-Sleep -Seconds 120; exit 5 }
Add-Content -LiteralPath $log -Value 'Desktop'
exit 6
'@
			New-P7EndToEndScript -Source (Join-Path $PSScriptRoot 'Uninstall.ps1') -Path $killPath -Tail $killTail
			$killLog = Join-Path $restartFolder 'e2e-kill.log'
			$parent = Start-Process -FilePath $windowsPowerShell -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$killPath`"") -WindowStyle Hidden -PassThru
			$null = $parent.Handle
			$waited = 0
			while ($waited -lt 120 -and -not (Select-String -LiteralPath $killLog -Pattern 'Core-wait' -SimpleMatch -Quiet -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 500; $waited++ }
			$children = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'pwsh.exe'" | Where-Object { "$($_.CommandLine)" -like "*$killPath*" })
			Assert-Equal $children.Count 1 'P7-R9: the run waits in PowerShell 7 (one child)'
			foreach ($child in $children) { Stop-Process -Id $child.ProcessId -Force }
			if (-not $parent.WaitForExit(60000)) { Stop-Process -Id $parent.Id -Force -ErrorAction SilentlyContinue }
			Assert-Equal ($parent.HasExited -and $parent.ExitCode -notin @(0, 5, 6)) $true "P7-R9: the parent ends with the exit code of the ended child, not with its own ($($parent.ExitCode))"
			Assert-Equal ((@(Get-Content -LiteralPath $killLog -ErrorAction SilentlyContinue)) -join ';') 'Core-wait' 'P7-R9: after the end of PowerShell 7 the script does not go on in Windows PowerShell 5.1 (no second run)'
		}
	}
	else { Write-Output 'SKIP: P7-R9 end to end of Uninstall.ps1 and Collect-DeviceLogs.ps1 (PowerShell 7 or Windows PowerShell 5.1 not found at its fixed path).' }

	# P7-R8: the real Install.ps1 in Windows PowerShell 5.1 with the module path of PowerShell 7. The copy lies alone in a folder of this
	# test (a package without Bin) and gets an install folder of this test: it stops before any change, at the admin check without
	# administrator rights, otherwise at the check of Bin. A second copy without the call of Import-SelfXSecurityModule shows that the
	# test sees the missing call (Get-Acl is missing, the run stays in 5.1). Needs PowerShell 7.6 or newer, otherwise the check of
	# PowerShell 7 never reads the rights.
	$realPwshVersion = $null
	if (Test-Path -LiteralPath $realPwsh -PathType Leaf) { $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($realPwsh); $realPwshVersion = [version]('{0}.{1}.{2}' -f $info.FileMajorPart, $info.FileMinorPart, $info.FileBuildPart) }
	if ($null -ne $realPwshVersion -and $realPwshVersion -ge [version]'7.6.0' -and (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
		Invoke-P7RCase 'P7-R8 real Install.ps1 with the module path of PowerShell 7' {
			$runs = @{}
			foreach ($variant in 'real', 'without-import') {
				$variantFolder = Join-Path $root "p7install-$variant"
				New-Item -ItemType Directory -Path $variantFolder -Force | Out-Null
				$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
				if ($variant -eq 'without-import') { $installText = [regex]::Replace($installText, '(?m)^Import-SelfXSecurityModule\r?$', '# (removed by the test)') }
				[IO.File]::WriteAllText((Join-Path $variantFolder 'Install.ps1'), $installText, (New-Object System.Text.UTF8Encoding($false)))
				$target = Join-Path $root "p7install-target-$variant\SelfX"
				$start = New-Object System.Diagnostics.ProcessStartInfo
				$start.FileName = $windowsPowerShell
				$start.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -InstallFolder "{1}"' -f (Join-Path $variantFolder 'Install.ps1'), $target
				$start.UseShellExecute = $false
				$start.RedirectStandardOutput = $true
				$start.RedirectStandardError = $true
				$start.CreateNoWindow = $true
				$start.EnvironmentVariables['PSModulePath'] = (@((Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Modules'), (Join-Path $env:ProgramFiles 'PowerShell\Modules'), $ps7Modules, (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules'), (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules')) -join ';')
				$process = [Diagnostics.Process]::Start($start)
				$standardOutput = $process.StandardOutput.ReadToEndAsync()
				$standardError = $process.StandardError.ReadToEndAsync()
				if (-not $process.WaitForExit(180000)) { try { $process.Kill() } catch { Write-Output "The test installation could not be ended: $($_.Exception.Message)" } }
				# The console wraps long lines: blanks and line breaks count as one blank.
				$runs[$variant] = [pscustomobject]@{ Exit = $process.ExitCode; Text = (($standardOutput.Result + "`n" + $standardError.Result) -replace '\s+', ' '); Target = $target }
			}
			Assert-Equal ($runs['real'].Text -match 'CommandNotFoundException|Get-Acl|Get-AuthenticodeSignature|stays in Windows PowerShell 5\.1') $false "P7-R8: the real Install.ps1 reads the rights of pwsh.exe in 5.1 with the module path of PowerShell 7 and does not stay in 5.1 ($($runs['real'].Text.Substring(0, [Math]::Min(300, $runs['real'].Text.Length))))"
			Assert-Equal ($runs['real'].Exit -ne 0) $true 'P7-R8: the real Install.ps1 stops before any change (admin check or check of Bin)'
			Assert-Equal ($runs['without-import'].Text -match 'stays in Windows PowerShell 5\.1' -and $runs['without-import'].Text -match 'CommandNotFoundException|Get-Acl') $true "P7-R8: without Import-SelfXSecurityModule the test sees the missing Get-Acl (the run stays in 5.1) ($($runs['without-import'].Text.Substring(0, [Math]::Min(300, $runs['without-import'].Text.Length))))"
			foreach ($variant in 'real', 'without-import') { Assert-Equal (Test-Path -LiteralPath $runs[$variant].Target) $false "P7-R8: the test installation ($variant) changed nothing (no install folder)" }
		}
	}
	else { Write-Output 'SKIP: P7-R8 real Install.ps1 with the module path of PowerShell 7 (PowerShell 7.6 or newer or Windows PowerShell 5.1 not found at its fixed path).' }

	# P7-R13: every command of Install.ps1, Uninstall.ps1 and Collect-DeviceLogs.ps1 that is not an own function or a program can be found
	# and loaded in Windows PowerShell 5.1 with the module path of PowerShell 7 after Import-SelfXSecurityModule. Exceptions: commands that
	# exist only on some editions of Windows (Collect-DeviceLogs.ps1 calls them in try).
	if (Test-Path -LiteralPath (Join-Path $ps7Modules 'Microsoft.PowerShell.Utility') -PathType Container) {
		Invoke-P7RCase 'P7-R13 commands of the three scripts' {
			$ownFunctions = @(foreach ($file in $p7Files) { $p7Trees[$file].FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name } })
			$commandNames = @(foreach ($file in $p7Files) { $p7Trees[$file].FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } }) | Where-Object { $_ -and $ownFunctions -notcontains $_ } | Sort-Object -Unique
			$namesFile = Join-Path $root 'p7names.txt'
			[IO.File]::WriteAllLines($namesFile, [string[]]$commandNames)
			$inventoryScript = Join-Path $root 'p7inventory.ps1'
			$securityText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Import-SelfXSecurityModule' }, $true).Extent.Text
			$inventoryText = "param([string]`$Names)`r`n" + $securityText + "`r`n" + @'
Import-SelfXSecurityModule
foreach ($name in [IO.File]::ReadAllLines($Names)) {
	try {
		$command = Get-Command -Name $name -ErrorAction Stop | Select-Object -First 1
		if ($command.CommandType -eq 'Application') { '{0}=program' -f $name; continue }
		if ($command.Module -and $command.Module.Path) { $null = Import-Module -Name $command.Module.Path -ErrorAction Stop -PassThru }
		'{0}=ok' -f $name
	}
	catch { '{0}=fail {1}' -f $name, $_.Exception.GetType().Name }
}
'@
			[IO.File]::WriteAllText($inventoryScript, $inventoryText, (New-Object System.Text.UTF8Encoding($true)))
			$start = New-Object System.Diagnostics.ProcessStartInfo
			$start.FileName = $windowsPowerShell
			$start.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -Names "{1}"' -f $inventoryScript, $namesFile
			$start.UseShellExecute = $false
			$start.RedirectStandardOutput = $true
			$start.CreateNoWindow = $true
			$start.EnvironmentVariables['PSModulePath'] = (@((Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Modules'), (Join-Path $env:ProgramFiles 'PowerShell\Modules'), $ps7Modules, (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules'), (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules')) -join ';')
			$process = [Diagnostics.Process]::Start($start)
			$inventoryOutput = $process.StandardOutput.ReadToEnd()
			if (-not $process.WaitForExit(120000)) { try { $process.Kill() } catch { Write-Output "The inventory could not be ended: $($_.Exception.Message)" } }
			$results = @{}
			foreach ($line in ($inventoryOutput -split "`r?`n")) { if ($line -match '^([\w-]+)=(.*)$') { $results[$Matches[1]] = $Matches[2] } }
			# Commands of Windows features (Appx, DISM, language and region) that a server or a reduced Windows may lack; Collect-DeviceLogs.ps1
			# calls each of them in try and reports what it could not read.
			$editionOnly = @('Get-AppxDefaultVolume', 'Get-AppxPackage', 'Get-AppxProvisionedPackage', 'Get-AppxVolume', 'Get-InstalledLanguage', 'Get-SystemPreferredUILanguage', 'Get-WinDefaultInputMethodOverride', 'Get-WindowsCapability', 'Get-WindowsPackage', 'Get-WinHomeLocation', 'Get-WinSystemLocale', 'Get-WinUILanguageOverride', 'Get-WinUserLanguageList')
			Assert-Equal ($commandNames.Count -gt 20) $true "P7-R13: the three scripts call more than 20 commands ($($commandNames.Count))"
			foreach ($name in $commandNames) {
				$state = "$($results[$name])"
				if ($editionOnly -contains $name -and $state -notmatch '^(ok|program)$') { Write-Output "P7-R13: $name is not available here ($state); allowed (edition of Windows)."; continue }
				Assert-Equal ($state -match '^(ok|program)$') $true "P7-R13: $name can be found and loaded in Windows PowerShell 5.1 with the module path of PowerShell 7 ($state)"
			}
		}
	}
	else { Write-Output 'SKIP: P7-R13 commands of the three scripts (PowerShell 7 not found at its fixed path).' }

	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'SelfX.exe')
	Assert-Equal ((Test-Accepted) -like 'refused*') $true 'Missing program is refused'

	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'SelfX.Binaries.json')
	Assert-Equal ((Test-Accepted) -like 'refused*') $true 'Missing manifest is refused'

	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'SelfX.Binaries.json'), '{ not json')
	Assert-Equal ((Test-Accepted) -like 'refused*') $true 'Broken manifest is refused'

	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'SelfXService.exe'), 'replaced')
	Assert-Equal ((Test-Accepted) -like 'refused*SHA256*') $true 'Changed program is refused'

	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService\SelfXService.cs'), '// changed source')
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*') $true 'Program built from other sources is refused'

	# --- R7: the source of the service is the folder Service\SelfXService; every .cs file in it counts, and nothing else may be there ---
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService\SelfXService.Pipe.cs'), '// changed part')
	Assert-Equal ((Test-Accepted) -like 'refused*SelfXService.exe was not built from the Service/SelfXService/SelfXService.Pipe.cs*') $true 'R7: a changed part of the service is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService\SelfXService.Extra.cs'), '// extra part')
	Assert-Equal ((Test-Accepted) -like 'refused*Service/SelfXService/SelfXService.Extra.cs*') $true 'R7: a part that the manifest does not list is refused'
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $package 'Service\SelfXService\SelfXService.Pipe.cs')
	Assert-Equal ((Test-Accepted) -like 'refused*Service/SelfXService/SelfXService.Pipe.cs is missing*') $true 'R7: a listed part that the package does not have is refused'
	Reset-Package
	New-Item -ItemType Directory -Path (Join-Path $package 'Service\SelfXService\More') | Out-Null
	Assert-Equal ((Test-Accepted) -like "refused*holds 'More', which is no source file*") $true 'R7: a sub folder in the source folder is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService\notes.txt'), 'text')
	Assert-Equal ((Test-Accepted) -like "refused*holds 'notes.txt', which is no source file*") $true 'R7: another file in the source folder is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService\Upper.CS'), '// upper case extension')
	Assert-Equal ((Test-Accepted) -like "refused*holds 'Upper.CS'*") $true 'R7: a .CS file (that the project would also build) is refused, not skipped'
	Reset-Package
	Get-ChildItem -LiteralPath (Join-Path $package 'Service\SelfXService') -File | Remove-Item -Force
	Assert-Equal ((Test-Accepted) -like 'refused*Source folder Service/SelfXService is empty*') $true 'R7: an empty source folder is refused'
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $package 'Service\SelfXService') -Recurse -Force
	Assert-Equal ((Test-Accepted) -like 'refused*Source folder Service/SelfXService is missing*') $true 'R7: a missing source folder is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXService.cs'), '// the old single file')
	Remove-Item -LiteralPath (Join-Path $package 'Service\SelfXService') -Recurse -Force
	Assert-Equal ((Test-Accepted) -like 'refused*Source folder Service/SelfXService is missing*') $true 'R7: the old single file Service\SelfXService.cs does not replace the folder'
	# A junction in place of the source folder, pointing to a copy with the same files: refused, the check follows no link.
	Reset-Package
	$linkTarget = Join-Path $root 'linked-sources'
	if (Test-Path -LiteralPath $linkTarget) { Remove-Item -LiteralPath $linkTarget -Recurse -Force }
	Move-Item -LiteralPath (Join-Path $package 'Service\SelfXService') -Destination $linkTarget
	New-Item -ItemType Junction -Path (Join-Path $package 'Service\SelfXService') -Target $linkTarget | Out-Null
	Assert-Equal ((Test-Accepted) -like 'refused*Source folder Service/SelfXService is a link*') $true 'R7: a junction in place of the source folder is refused'
	[IO.Directory]::Delete((Join-Path $package 'Service\SelfXService'))
	Remove-Item -LiteralPath $linkTarget -Recurse -Force
	# The manifest must list the parts: a manifest of the old layout (one entry Service/SelfXService.cs) is refused.
	Reset-Package
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$oldLayout = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$oldSources = [ordered]@{ 'Service/SelfXService.cs' = $oldLayout.Sources.'Service/SelfXService/SelfXService.cs' }
	foreach ($property in $oldLayout.Sources.PSObject.Properties) { if (-not $property.Name.StartsWith('Service/SelfXService/')) { $oldSources[$property.Name] = $property.Value } }
	$oldLayout.Sources = [pscustomobject]$oldSources
	[IO.File]::WriteAllText($manifestPath, ($oldLayout | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*') $true 'R7: a manifest that lists the service as one file is refused'
	# The rule of Install.ps1 and of tools\SelfXPackage.Common.ps1 is the same text.
	$commonText = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1'))
	foreach ($pattern in "'^Service/[A-Za-z0-9_]+\.cs$'", "'^Service/[A-Za-z0-9_]+$'", "'^[A-Za-z0-9_.-]+\.cs$'") {
		Assert-Equal ($installText.Contains($pattern) -and $commonText.Contains($pattern)) $true "R7: Install.ps1 and SelfXPackage.Common.ps1 use the same pattern $pattern"
	}

	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'SelfX.Binaries.json'), '{ "ManifestVersion": 4, "Sources": {}, "Binaries": {} }')
	Assert-Equal ((Test-Accepted) -like 'refused*unknown format*') $true 'Unknown manifest format is refused'

	Reset-Package
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.ManifestVersion = 1
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unknown format*') $true 'Manifest of the old on-device build (version 1) is refused'
	$manifest.ManifestVersion = 2
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unknown format*') $true 'Manifest of version 2 is refused'

	# --- No Windows SDK projection and no other third-party DLL: nothing but the expected files may be listed, no folder Bin\WinRT ---
	foreach ($extraName in 'WinRT/SelfXWinRT.dll', 'WinRT/Microsoft.Windows.SDK.NET.dll', 'WinRT/WinRT.Runtime.dll', 'msalruntime.dll', 'Audio/Microsoft.Extensions.Logging.dll', '..\..\evil.dll') {
		Reset-Package
		$extra = Join-Path $bin ($extraName.Replace('/', '\').Replace('..\..\', ''))
		New-Item -ItemType Directory -Path (Split-Path -Parent $extra) -Force | Out-Null
		[IO.File]::WriteAllText($extra, 'third-party')
		$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
		$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
		$manifest.Binaries | Add-Member -NotePropertyName $extraName -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $extra)
		[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
		Assert-Equal ((Test-Accepted) -like "refused*unexpected file '$([System.Management.Automation.WildcardPattern]::Escape($extraName))'*") $true "A manifest that lists $extraName is refused (also when the hash matches)"
	}
	Reset-Package
	New-Item -ItemType Directory -Path (Join-Path $bin 'WinRT') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $bin 'WinRT\Microsoft.Windows.SDK.NET.dll'), 'projection')
	Assert-Equal ((Test-Accepted) -like 'refused*Bin\WinRT*') $true 'A package with Bin\WinRT\Microsoft.Windows.SDK.NET.dll (not listed) is refused'

	# --- Audio library: expected like the programs, nothing else may be listed below Audio ---
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'Audio\SelfXAudio.dll')
	Assert-Equal ((Test-Accepted) -like 'refused*Audio/SelfXAudio.dll is missing*') $true 'A missing audio library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'Audio\SelfXAudio.dll'), 'replaced')
	Assert-Equal ((Test-Accepted) -like 'refused*Audio/SelfXAudio.dll does not match*') $true 'A changed audio library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXAudio.cs'), '// changed source')
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*SelfXAudio.cs*') $true 'An audio library built from other sources is refused'
	Reset-Package
	$extraAudio = Join-Path $bin 'Audio\Other.dll'
	[IO.File]::WriteAllText($extraAudio, 'other')
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries | Add-Member -NotePropertyName 'Audio/Other.dll' -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $extraAudio)
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unexpected file*Audio/Other.dll*') $true 'An additional file listed below Audio is refused'

	# --- Disturb library: expected like the programs, nothing else may be listed below Disturb ---
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'Disturb\SelfXDisturb.dll')
	Assert-Equal ((Test-Accepted) -like 'refused*Disturb/SelfXDisturb.dll is missing*') $true 'A missing disturb library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'Disturb\SelfXDisturb.dll'), 'replaced')
	Assert-Equal ((Test-Accepted) -like 'refused*Disturb/SelfXDisturb.dll does not match*') $true 'A changed disturb library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXDisturb.cs'), '// changed source')
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*SelfXDisturb.cs*') $true 'A disturb library built from other sources is refused'
	Reset-Package
	$extraDisturb = Join-Path $bin 'Disturb\Other.dll'
	[IO.File]::WriteAllText($extraDisturb, 'other')
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries | Add-Member -NotePropertyName 'Disturb/Other.dll' -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $extraDisturb)
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unexpected file*Disturb/Other.dll*') $true 'An additional file listed below Disturb is refused'

	# --- Native library: expected like the programs, nothing else may be listed below Native ---
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'Native\SelfXNative.dll')
	Assert-Equal ((Test-Accepted) -like 'refused*Native/SelfXNative.dll is missing*') $true 'A missing native library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'Native\SelfXNative.dll'), 'replaced')
	Assert-Equal ((Test-Accepted) -like 'refused*Native/SelfXNative.dll does not match*') $true 'A changed native library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXNative.cs'), '// changed source')
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*SelfXNative.cs*') $true 'A native library built from other sources is refused'
	Reset-Package
	$extraNative = Join-Path $bin 'Native\Other.dll'
	[IO.File]::WriteAllText($extraNative, 'other')
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries | Add-Member -NotePropertyName 'Native/Other.dll' -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $extraNative)
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unexpected file*Native/Other.dll*') $true 'An additional file listed below Native is refused'

	# --- Search library: expected like the programs, nothing else may be listed below Search ---
	Reset-Package
	Remove-Item -LiteralPath (Join-Path $bin 'Search\SelfXSearch.dll')
	Assert-Equal ((Test-Accepted) -like 'refused*Search/SelfXSearch.dll is missing*') $true 'A missing search library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $bin 'Search\SelfXSearch.dll'), 'replaced')
	Assert-Equal ((Test-Accepted) -like 'refused*Search/SelfXSearch.dll does not match*') $true 'A changed search library is refused'
	Reset-Package
	[IO.File]::WriteAllText((Join-Path $package 'Service\SelfXSearch.cs'), '// changed source')
	Assert-Equal ((Test-Accepted) -like 'refused*not built from*SelfXSearch.cs*') $true 'A search library built from other sources is refused'
	Reset-Package
	$extraSearch = Join-Path $bin 'Search\version.dll'
	[IO.File]::WriteAllText($extraSearch, 'other')
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries | Add-Member -NotePropertyName 'Search/version.dll' -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $extraSearch)
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*unexpected file*Search/version.dll*') $true 'An additional file listed below Search is refused'

	# --- The removed AI help client: a manifest that still lists it is refused (unexpected file) ---
	Reset-Package
	New-Item -ItemType Directory -Path (Join-Path $bin 'Assist') -Force | Out-Null
	$oldAssist = Join-Path $bin 'Assist\SelfX.Assist.exe'
	[IO.File]::WriteAllText($oldAssist, 'old AI help client')
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries | Add-Member -NotePropertyName 'Assist/SelfX.Assist.exe' -NotePropertyValue (Get-SelfXFileSha256 -LiteralPath $oldAssist)
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*Assist/SelfX.Assist.exe*') $true 'A manifest that still lists the removed AI help client is refused'

	Reset-Package
	Remove-Item -LiteralPath $bin -Recurse -Force
	Assert-Equal ((Test-Accepted) -like 'refused*folder Bin is missing*') $true 'Missing Bin folder is refused'

	Reset-Package
	$manifestPath = Join-Path $bin 'SelfX.Binaries.json'
	$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
	$manifest.Binaries.'SelfX.exe' = ''
	[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4))
	Assert-Equal ((Test-Accepted) -like 'refused*SHA256*') $true 'Empty hash in the manifest is refused'
	# --- PowerShell 7 prerequisite (fixed path, minimum version, folder not writable by normal users) ---
	$ps7Folder = Join-Path $root 'ps7'
	New-Item -ItemType Directory -Path $ps7Folder -Force | Out-Null
	$fakeExe = Join-Path $ps7Folder 'pwsh.exe'
	# cmd.exe is a signed system program with a known version: a stand-in for a version check.
	Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\cmd.exe') -Destination $fakeExe
	$currentUser = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	# Only SYSTEM, administrators and the current user: the same as an installation below Program Files.
	& icacls.exe $ps7Folder /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($currentUser):(OI)(CI)F" | Out-Null
	function Test-PowerShell7Result {
		param([string]$Path, [string]$Minimum)
		# accepted = ready; not ready = missing or too old (the installation goes on with a warning); refused = unsafe rights (stops).
		# The test folder lies below %TEMP%: the folders above are not judged (StopBefore) and the current user counts as trusted.
		# Without -Minimum the default of Install.ps1 applies (W1: the minimum version stands only there).
		$versionArgument = @{}; if ($Minimum) { $versionArgument.MinimumVersion = $Minimum }
		try { $check = Test-SelfXPowerShell7 -Executable $Path @versionArgument -StopBefore $root -TrustedSids @('S-1-5-18', 'S-1-5-32-544', $currentUser); if ($check.Ready) { return 'accepted' } else { return 'not ready: ' + $check.Reason } }
		catch { return 'refused: ' + $_.Exception.Message }
	}
	Assert-Equal (Test-PowerShell7Result $fakeExe '1.0.0') 'accepted' 'PowerShell 7 check accepts a protected folder with a new enough version'
	# W1: the minimum version of the installation is the default of Test-SelfXPowerShell7 and still major 7, minor 6 (.NET 10 LTS).
	$minimumParameter = $ast.Find({ param($node) $node -is [Management.Automation.Language.ParameterAst] -and $node.Name.VariablePath.UserPath -eq 'MinimumVersion' }, $true)
	Assert-Equal ($null -ne $minimumParameter -and $null -ne $minimumParameter.DefaultValue -and ([version]$minimumParameter.DefaultValue.SafeGetValue()) -eq [version]::new(7, 6, 0)) $true 'W1: the minimum version of PowerShell 7 in Install.ps1 is major 7, minor 6'
	Assert-Equal ((Test-PowerShell7Result (Join-Path $ps7Folder 'missing.exe')) -like 'not ready*was not found*') $true 'Missing pwsh.exe: not ready, installation goes on (Autopilot)'
	Assert-Equal ((Test-PowerShell7Result $fakeExe '99.0.0') -like 'not ready*version 99.0.0 or newer is required*') $true 'Too old version: not ready, installation goes on (Autopilot)'
	& icacls.exe $ps7Folder /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	Assert-Equal ((Test-PowerShell7Result $fakeExe '1.0.0') -like 'refused*can be changed by normal users*') $true 'Folder that Users can change is refused'
	& icacls.exe $ps7Folder /remove:g '*S-1-5-32-545' | Out-Null
	& icacls.exe $ps7Folder /grant '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
	Assert-Equal (Test-PowerShell7Result $fakeExe '1.0.0') 'accepted' 'Users may read and run the folder'
	# Not only Users: Everyone (S-1-1-0), Authenticated Users (S-1-5-11) and any other identity that may write are refused.
	foreach ($group in @('S-1-1-0', 'S-1-5-11', 'S-1-5-4', 'S-1-5-32-547')) {
		& icacls.exe $ps7Folder /grant "*$($group):(OI)(CI)W" | Out-Null
		Assert-Equal ((Test-PowerShell7Result $fakeExe '1.0.0') -like 'refused*can be changed by normal users*') $true "Write for $group on the folder is refused"
		& icacls.exe $ps7Folder /remove:g "*$group" | Out-Null
	}
	# pwsh.exe itself: Modify for Everyone only on the file.
	& icacls.exe $fakeExe /grant '*S-1-1-0:M' | Out-Null
	Assert-Equal ((Test-PowerShell7Result $fakeExe '1.0.0') -like 'refused*can be changed by normal users*') $true 'Everyone may change pwsh.exe: refused'
	& icacls.exe $fakeExe /remove:g '*S-1-1-0' | Out-Null
	# The folder above (Program Files\PowerShell): whoever may delete or take over it can replace the folder below. The folder
	# 'ps7' lies in $root; $root itself is the checked "parent" here (StopBefore = the folder above it).
	& icacls.exe $root /grant '*S-1-1-0:(DC)' | Out-Null
	$parentCheck = try { $null = Test-SelfXPowerShell7 -Executable $fakeExe -MinimumVersion '1.0.0' -StopBefore (Split-Path -Parent $root) -TrustedSids @('S-1-5-18', 'S-1-5-32-544', $currentUser); 'accepted' } catch { 'refused: ' + $_.Exception.Message }
	Assert-Equal ($parentCheck -like 'refused*can be changed by normal users*') $true 'Everyone may delete subfolders of the folder above: refused'
	& icacls.exe $root /remove:g '*S-1-1-0' | Out-Null
	# Delete on the folder above itself: it could be renamed away and another folder put in its place.
	& icacls.exe $root /grant '*S-1-1-0:(DE)' | Out-Null
	$parentCheck = try { $null = Test-SelfXPowerShell7 -Executable $fakeExe -MinimumVersion '1.0.0' -StopBefore (Split-Path -Parent $root) -TrustedSids @('S-1-5-18', 'S-1-5-32-544', $currentUser); 'accepted' } catch { 'refused: ' + $_.Exception.Message }
	Assert-Equal ($parentCheck -like 'refused*can be changed by normal users*') $true 'Everyone may delete the folder above itself: refused'
	# The folders above the install folder (Get-SelfXParentFolderProblem) follow the same rule.
	$parentTrusted = @('S-1-5-18', 'S-1-5-32-544', $currentUser)
	$parentDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-SelfXParentFolderProblem' }, $true)
	Assert-Equal ($null -ne $parentDefinition) $true 'Install.ps1 defines Get-SelfXParentFolderProblem'
	. ([scriptblock]::Create($parentDefinition.Extent.Text))
	$parentInstall = Join-Path $root 'missing\SelfXService'
	Assert-Equal ((Get-SelfXParentFolderProblem -InstallFolder $parentInstall -StopBefore (Split-Path -Parent $root) -TrustedSids $parentTrusted) -like '*can be changed by normal users (S-1-1-0)') $true 'Install folder: Everyone may delete a folder above it: refused'
	& icacls.exe $root /remove:g '*S-1-1-0' | Out-Null
	& icacls.exe $root /grant '*S-1-1-0:(RX)' | Out-Null
	Assert-Equal (Get-SelfXParentFolderProblem -InstallFolder $parentInstall -StopBefore (Split-Path -Parent $root) -TrustedSids $parentTrusted) '' 'Install folder: read rights above it are accepted, a folder that does not exist yet is skipped'
	& icacls.exe $root /remove:g '*S-1-1-0' | Out-Null
	Assert-Equal (Get-SelfXParentFolderProblem -InstallFolder (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'SelfXService')) '' 'Install folder: the default place below Program Files is accepted'
	Assert-Equal (Test-PowerShell7Result $fakeExe '1.0.0') 'accepted' 'After removing the extra rights the folder is accepted again'

	# Windows 11 25H2 (build 26200) and Windows Server 2022 or 2025 with Desktop Experience (build 20348) are the minimum; everything else
	# stops the installation (hard abort): older builds, Server Core, a domain controller, Windows Enterprise multi-session, unreadable values.
	function Test-WindowsSupportResult {
		param([int]$Build, [string]$ProductType, [string]$InstallationType = '', [string]$EditionId = '', [int]$ServerGuiShell = 0)
		$info = [pscustomobject]@{ Build = $Build; ProductType = $ProductType; InstallationType = $InstallationType; EditionId = $EditionId; ServerGuiShell = $ServerGuiShell }
		try { $result = Test-SelfXWindowsSupport -Info $info; return "accepted $($result.Kind) $($result.Build)" } catch { return 'refused: ' + $_.Exception.Message }
	}
	Assert-Equal (Test-WindowsSupportResult 26200 'WinNT' 'Client' 'Enterprise') 'accepted Client 26200' 'Windows 11 25H2 (build 26200) is accepted'
	Assert-Equal (Test-WindowsSupportResult 26300 'WinNT' 'Client' 'Professional') 'accepted Client 26300' 'A newer Windows 11 build is accepted'
	Assert-Equal ((Test-WindowsSupportResult 26199 'WinNT' 'Client' 'Enterprise') -like 'refused*Windows build 26199 is not supported*') $true 'Build 26199 is refused'
	Assert-Equal ((Test-WindowsSupportResult 26100 'WinNT' 'Client' 'Enterprise') -like 'refused*25H2*') $true 'Windows 11 24H2 (build 26100) is refused'
	Assert-Equal ((Test-WindowsSupportResult 19045 'WinNT' 'Client' 'Enterprise') -like 'refused*') $true 'Windows 10 is refused'
	Assert-Equal (Test-WindowsSupportResult 20348 'ServerNT' 'Server' 'ServerDatacenter' 1) 'accepted Server 20348' 'Windows Server 2022 with Desktop Experience is accepted'
	Assert-Equal (Test-WindowsSupportResult 26100 'ServerNT' 'Server' 'ServerStandard' 1) 'accepted Server 26100' 'Windows Server 2025 with Desktop Experience is accepted'
	Assert-Equal ((Test-WindowsSupportResult 17763 'ServerNT' 'Server' 'ServerStandard' 1) -like 'refused*Windows Server build 17763 is not supported*') $true 'Windows Server 2019 is refused'
	Assert-Equal ((Test-WindowsSupportResult 20348 'ServerNT' 'Server Core' 'ServerDatacenter' 0) -like 'refused*Server Core*') $true 'Windows Server Core is refused'
	Assert-Equal ((Test-WindowsSupportResult 26100 'ServerNT' 'Server' 'ServerStandard' 0) -like 'refused*Server Core*') $true 'A server without the desktop (no ServerGuiShell) is refused'
	Assert-Equal ((Test-WindowsSupportResult 26200 'ServerNT' 'Client' 'ServerRdsh') -like 'refused*multi-session*') $true 'Windows Enterprise multi-session (product type of a server) is refused'
	Assert-Equal ((Test-WindowsSupportResult 26200 'WinNT' 'Client' 'ServerRdsh') -like 'refused*multi-session*') $true 'Windows Enterprise multi-session is refused for any product type'
	Assert-Equal ((Test-WindowsSupportResult 26200 'ServerNT' 'Client' 'Enterprise') -like 'refused*installation type*') $true 'A server product type with another installation type is refused'
	Assert-Equal ((Test-WindowsSupportResult 20348 'LanmanNT' 'Server' 'ServerDatacenter' 1) -like 'refused*domain controller*') $true 'A domain controller is refused'
	Assert-Equal ((Test-WindowsSupportResult 26200 '' 'Client' 'Enterprise') -like 'refused*product type of Windows cannot be read*') $true 'A product type that cannot be read is refused'
	Assert-Equal ((Test-WindowsSupportResult 26200 'Other' 'Client' 'Enterprise') -like "refused*product type 'Other'*") $true 'An unknown product type is refused'
	Assert-Equal ((Test-WindowsSupportResult 0 'WinNT' 'Client' 'Enterprise') -like 'refused*build number cannot be read*') $true 'A build that cannot be read is refused'
	Assert-Equal (Test-WindowsSupportResult 26200 'winnt' 'Client' 'Enterprise') 'accepted Client 26200' 'The product type is compared without case'
	# The desktop of a server: Windows writes Server-Gui-Shell, Microsoft Learn names ServerGuiShell. Both count, only with the value 1.
	$levelsKey = 'HKCU:\Software\SelfXTest_' + [guid]::NewGuid().ToString('N')
	try {
		$null = New-Item -Path $levelsKey -Force
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 0 'Server Core (ServerLevels without a desktop value): no desktop'
		Assert-Equal (Get-SelfXServerGuiShell -Path ($levelsKey + '\Missing')) 0 'ServerLevels missing: no desktop'
		Set-ItemProperty -LiteralPath $levelsKey -Name 'ServerCore' -Value 1 -Type DWord
		Set-ItemProperty -LiteralPath $levelsKey -Name 'Server-Gui-Mgmt' -Value 1 -Type DWord
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 0 'Minimal Server Interface (Server-Gui-Mgmt only): no desktop'
		Set-ItemProperty -LiteralPath $levelsKey -Name 'Server-Gui-Shell' -Value 1 -Type DWord
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 1 'Server-Gui-Shell = 1 (as Windows Server 2022 and 2025 write it): desktop'
		Set-ItemProperty -LiteralPath $levelsKey -Name 'Server-Gui-Shell' -Value 0 -Type DWord
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 0 'Server-Gui-Shell = 0: no desktop'
		Set-ItemProperty -LiteralPath $levelsKey -Name 'Server-Gui-Shell' -Value 'yes' -Type String
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 0 'Server-Gui-Shell that is no number: no desktop'
		Remove-ItemProperty -LiteralPath $levelsKey -Name 'Server-Gui-Shell'
		Set-ItemProperty -LiteralPath $levelsKey -Name 'ServerGuiShell' -Value 1 -Type DWord
		Assert-Equal (Get-SelfXServerGuiShell -Path $levelsKey) 1 'ServerGuiShell = 1 (the name of Microsoft Learn): desktop'
	}
	finally { Remove-Item -LiteralPath $levelsKey -Recurse -Force -ErrorAction SilentlyContinue }
	# The facts of this computer are read from the registry (the result is not judged: the CI runs on Windows Server).
	$readInfo = Get-SelfXWindowsInfo
	Assert-Equal ($readInfo.Build -is [int] -and $readInfo.Build -gt 0 -and @('WinNT', 'ServerNT', 'LanmanNT') -contains $readInfo.ProductType) $true "The build number and the product type of this computer are read from the registry ($($readInfo.ProductType) $($readInfo.Build))"
	# A server with the desktop (the CI runners: Windows Server 2022 and 2025 with explorer.exe) must be recognised as such from the real key.
	if ($readInfo.ProductType -eq 'ServerNT' -and $readInfo.InstallationType -eq 'Server' -and (Test-Path -LiteralPath (Join-Path $env:SystemRoot 'explorer.exe') -PathType Leaf)) {
		Assert-Equal $readInfo.ServerGuiShell 1 'This Windows Server with Desktop Experience is recognised from ServerLevels'
		Assert-Equal ((Test-SelfXWindowsSupport -Info $readInfo).Kind) 'Server' 'This Windows Server with Desktop Experience is accepted'
	}
	$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
	Assert-Equal ($installText.IndexOf('$SelfXWindows = Test-SelfXWindowsSupport') -ge 0 -and $installText.IndexOf('$SelfXWindows = Test-SelfXWindowsSupport') -lt $installText.IndexOf('New-Item -ItemType Directory -Path $LogFolder')) $true 'The check of Windows runs before the installer changes anything'

# Initialize-SelfXDataFolder (F1): one call of the helper (/securedata:) decides on one handle of ProgramData\SelfXService. A missing folder is
# created with owner Administrators and protected rights; a link, a folder that other accounts may change and a folder of another owner
# are replaced; links and foreign-owned entries below a kept folder are removed. Needs administrator rights (owner Administrators);
# without them these checks are skipped. The static check below runs always.
$dataDefinition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Initialize-SelfXDataFolder' }, $true)
$dataCode = ((($dataDefinition.Extent.Text -split "`r?`n") | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Equal ($dataCode -match '(?i)\b(Get-Item|Get-Acl|Test-Path|New-Item|icacls)\b|/cleandata:|/removetree:') $false 'F1: Initialize-SelfXDataFolder does not look at the path itself (no Get-Item, Get-Acl, Test-Path, New-Item, icacls, /cleandata: or /removetree:)'
Assert-Equal ($dataCode.Contains('"/securedata:$Path"')) $true 'F1: Initialize-SelfXDataFolder is one call of the helper with /securedata:'
$isAdminTest = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
# The delete helper is SelfXService.exe of the build (Bin of the package, or SELFX_TEST_SAFEDELETE_EXE).
$safeExe = $env:SELFX_TEST_SAFEDELETE_EXE
if (-not $safeExe) { $safeExe = Join-Path $PSScriptRoot 'Bin\SelfXService.exe' }
if (-not $isAdminTest) { Write-Output 'Skipped: Initialize-SelfXDataFolder checks need administrator rights.' }
elseif (-not (Test-Path -LiteralPath $safeExe -PathType Leaf)) {
	if ($env:SELFX_REQUIRE_BIN -eq '1') { $script:errors.Add("The delete helper '$safeExe' is missing.") }
	else { Write-Output "Skipped: Initialize-SelfXDataFolder checks need the delete helper ($safeExe; build with tools\Build-SelfXBinaries.ps1)." }
}
else {
	$missingHelper = try { Invoke-SelfXSafeDelete -Exe (Join-Path $root 'missing.exe') -Arguments @('/removetree:C:\x\y'); 'no error' } catch { "$($_.Exception.Message)" }
	Assert-Equal ($missingHelper -match 'is missing') $true 'Invoke-SelfXSafeDelete: a missing helper is an error (fail closed)'
	$dataTest = Join-Path $root 'DataTests'
	function New-TestJunction($Link, $Target) { $null = & cmd.exe /c mklink /J "`"$Link`"" "`"$Target`"" 2>&1; if ($LASTEXITCODE -ne 0) { throw "mklink failed for '$Link'." } }
	function Get-TestOwner($Path) { (Get-Acl -LiteralPath $Path).GetOwner([Security.Principal.SecurityIdentifier]).Value }
	$icaclsTest = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	# The rights of a prepared data folder: owner Administrators, not inherited, only SYSTEM and Administrators.
	function Test-TestDataProtected($Path, $Label) {
		$acl = Get-Acl -LiteralPath $Path
		Assert-Equal (Get-TestOwner $Path) 'S-1-5-32-544' "$Label : owner is Administrators"
		Assert-Equal $acl.AreAccessRulesProtected $true "$Label : rights are not inherited"
		$rules = @($acl.Access)
		Assert-Equal (@($rules | Where-Object { $_.IsInherited }).Count) 0 "$Label : no inherited rights"
		Assert-Equal (@($rules | ForEach-Object { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value } | Sort-Object -Unique) -join ',') 'S-1-5-18,S-1-5-32-544' "$Label : only SYSTEM and Administrators"
	}

	# 1. A folder that does not exist is created; owner = Administrators, only SYSTEM and Administrators have explicit rights.
	$data1 = Join-Path $dataTest 'new\SelfX'
	New-Item -ItemType Directory -Path (Split-Path -Parent $data1) -Force | Out-Null
	Initialize-SelfXDataFolder -Path $data1 -SafeDeleteExe $safeExe
	Assert-Equal (Test-Path -LiteralPath $data1 -PathType Container) $true 'data folder is created'
	Test-TestDataProtected $data1 'data folder'

	# 2. The data folder is a junction (created in advance): the link is removed, its target stays untouched. The target would be kept if
	#    the link were followed (owner Administrators, only SYSTEM and Administrators): then its rights would be set and the link in it removed.
	$target2 = Join-Path $dataTest 'target2'
	New-Item -ItemType Directory -Path (Join-Path $target2 'innerTarget') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $target2 'keep.txt') -Value 'x'
	New-TestJunction (Join-Path $target2 'inner') (Join-Path $target2 'innerTarget')
	& $icaclsTest $target2 /setowner '*S-1-5-32-544' | Out-Null
	& $icaclsTest $target2 /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
	$acl2Before = (Get-Acl -LiteralPath $target2).Sddl
	$data2 = Join-Path $dataTest 'junction\SelfX'
	New-Item -ItemType Directory -Path (Split-Path -Parent $data2) -Force | Out-Null
	New-TestJunction $data2 $target2
	Initialize-SelfXDataFolder -Path $data2 -SafeDeleteExe $safeExe
	Assert-Equal (([IO.File]::GetAttributes($data2) -band [IO.FileAttributes]::ReparsePoint) -eq 0) $true 'junction as data folder: replaced by a real folder'
	Test-TestDataProtected $data2 'junction as data folder, the new folder'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $target2 'keep.txt')) $true 'junction as data folder: target content is kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $target2 'inner')) $true 'junction as data folder: the target is not cleaned (its link stays)'
	Assert-Equal ((Get-Acl -LiteralPath $target2).Sddl) $acl2Before 'junction as data folder: rights of the target are unchanged'

	# 2b. F1: the folder is switched between a real folder and a junction (to target2, which would be kept) whenever a PowerShell command
	#     looks at its path: Get-Item, Get-Acl, Test-Path and New-Item are replaced by wrappers that do the switch at that moment. Before F1
	#     the installer looked at the path (Get-Item, New-Item) and then acted on it; now the helper decides on one handle, so no wrapper is
	#     called for the folder, the switch never happens, the folder (users may change it) is replaced and target2 is not touched.
	$data2b = Join-Path $dataTest 'switch\SelfX'
	New-Item -ItemType Directory -Path $data2b -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $data2b 'user.txt') -Value 'x'
	& $icaclsTest $data2b /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	$script:switchCalls = New-Object System.Collections.Generic.List[string]
	function Invoke-TestSwitch([object[]]$Arguments) {
		foreach ($argument in $Arguments) {
			if ("$argument".TrimEnd('\') -ne $data2b) { continue }
			$script:switchCalls.Add("$argument")
			if (-not ([IO.File]::GetAttributes($data2b) -band [IO.FileAttributes]::ReparsePoint)) { [IO.Directory]::Move($data2b, $data2b + '.moved'); New-TestJunction $data2b $target2 }
		}
	}
	function Get-Item { Invoke-TestSwitch $args; Microsoft.PowerShell.Management\Get-Item @args }
	function Get-Acl { Invoke-TestSwitch $args; Microsoft.PowerShell.Security\Get-Acl @args }
	function Test-Path { Invoke-TestSwitch $args; Microsoft.PowerShell.Management\Test-Path @args }
	function New-Item { Invoke-TestSwitch $args; Microsoft.PowerShell.Management\New-Item @args }
	try { Initialize-SelfXDataFolder -Path $data2b -SafeDeleteExe $safeExe }
	finally { foreach ($name in 'Get-Item', 'Get-Acl', 'Test-Path', 'New-Item') { Remove-Item -LiteralPath "function:\$name" } }
	Assert-Equal $script:switchCalls.Count 0 'F1: no PowerShell command looks at the path of the data folder (Get-Item, Get-Acl, Test-Path, New-Item)'
	Assert-Equal (([IO.File]::GetAttributes($data2b) -band [IO.FileAttributes]::ReparsePoint) -eq 0) $true 'F1 switch: the data folder is a real folder'
	Test-TestDataProtected $data2b 'F1 switch: the data folder'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data2b 'user.txt')) $false 'F1 switch: a folder that users may change is replaced (its content is gone)'
	Assert-Equal ((Get-Acl -LiteralPath $target2).Sddl) $acl2Before 'F1 switch: rights of the junction target are unchanged'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $target2 'inner')) $true 'F1 switch: the junction target is not cleaned'

	# 3. An installation of before (the folder was prepared, it is kept): a link below the data folder (Logs\evil) is removed, its target
	#    stays; a folder and a file that are not owned by a trusted owner are deleted; the user area Logs\Users is not entered; owned by a
	#    trusted owner: kept.
	$target3 = Join-Path $dataTest 'target3'
	New-Item -ItemType Directory -Path $target3 -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $target3 'keep.txt') -Value 'x'
	$data3 = Join-Path $dataTest 'tree\SelfX'
	New-Item -ItemType Directory -Path (Split-Path -Parent $data3) -Force | Out-Null
	Initialize-SelfXDataFolder -Path $data3 -SafeDeleteExe $safeExe
	New-Item -ItemType Directory -Path (Join-Path $data3 'Logs\Users\S-1-5-21-1-2-3-1001'), (Join-Path $data3 'Cache'), (Join-Path $data3 'Reports\S-1-5-21-1-2-3-1001') -Force | Out-Null
	New-TestJunction (Join-Path $data3 'Logs\evil') $target3
	Set-Content -LiteralPath (Join-Path $data3 'Logs\Users\S-1-5-21-1-2-3-1001\user.log') -Value 'x'
	Set-Content -LiteralPath (Join-Path $data3 'Cache\Health.json') -Value '{}'
	Set-Content -LiteralPath (Join-Path $data3 'Reports\S-1-5-21-1-2-3-1001\r.txt') -Value 'x'
	Initialize-SelfXDataFolder -Path $data3 -SafeDeleteExe $safeExe
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Logs\evil')) $false 'link below the data folder: removed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $target3 'keep.txt')) $true 'link below the data folder: target content is kept'
	# Files created by an elevated administrator belong to the group Administrators (trusted); otherwise this check does not apply.
	if ((Get-TestOwner (Join-Path $data3 'Cache\Health.json')) -in 'S-1-5-18', 'S-1-5-32-544') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Cache\Health.json')) $true 'trusted owner (default list): file is kept'
		Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Reports\S-1-5-21-1-2-3-1001\r.txt')) $true 'trusted owner (default list): nested file is kept'
	}
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Logs\Users\S-1-5-21-1-2-3-1001\user.log')) $true 'user area: content is kept'
	Test-TestDataProtected $data3 'kept data folder'

	# 4. With a list that does not contain the owner of the test files, all of them count as foreign (also Logs, with the user
	#    area below it) and are deleted; the data folder itself is kept (owner Administrators, only SYSTEM and Administrators).
	$ownerFile = Get-TestOwner (Join-Path $data3 'Cache\Health.json')
	Initialize-SelfXDataFolder -Path $data3 -SafeDeleteExe $safeExe -TrustedOwnerSids @('S-1-5-99-1')
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Cache')) $false "foreign-owned folder (owner $ownerFile): deleted"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Reports')) $false 'foreign-owned folder with content: deleted'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data3 'Logs')) $false 'foreign-owned Logs folder: deleted'
	Assert-Equal (Test-Path -LiteralPath $data3 -PathType Container) $true 'data folder itself is kept (owner and rights are set again)'
	Test-TestDataProtected $data3 'data folder after cleaning'

	# 5. F1: a data folder of a trusted owner that other accounts may change (Users: modify) is replaced: such an account could keep a
	#    handle on it that new rights do not take back. Its content is gone; the new folder is protected.
	$data5 = Join-Path $dataTest 'open\SelfX'
	New-Item -ItemType Directory -Path (Join-Path $data5 'Cache') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $data5 'Cache\Health.json') -Value '{}'
	& $icaclsTest $data5 /setowner '*S-1-5-32-544' | Out-Null
	& $icaclsTest $data5 /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	Initialize-SelfXDataFolder -Path $data5 -SafeDeleteExe $safeExe
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data5 'Cache')) $false 'F1: a data folder that users may change is replaced (its content is gone)'
	Test-TestDataProtected $data5 'F1: a data folder that users may change, created again'

	# 6. F1: a data folder that must be replaced but is held open without share-delete (here: the working folder of the helper, as a
	#    user process could hold it): the installation stops and nothing is changed. A protected folder that is held open is prepared.
	$data6 = Join-Path $dataTest 'held\SelfX'
	New-Item -ItemType Directory -Path $data6 -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $data6 'keep.txt') -Value 'x'
	& $icaclsTest $data6 /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	$heldError = ''
	Push-Location -LiteralPath $data6
	try { Initialize-SelfXDataFolder -Path $data6 -SafeDeleteExe $safeExe } catch { $heldError = "$($_.Exception.Message)" } finally { Pop-Location }
	Assert-Equal ($heldError -match 'in use: it cannot be replaced') $true "F1: a data folder that must be replaced but is held open stops the installation ($heldError)"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data6 'keep.txt')) $true 'F1: the held data folder is not changed'
	$keptError = ''
	Push-Location -LiteralPath $data1
	try { Initialize-SelfXDataFolder -Path $data1 -SafeDeleteExe $safeExe } catch { $keptError = "$($_.Exception.Message)" } finally { Pop-Location }
	Assert-Equal $keptError '' 'F1: a protected data folder is prepared also while it is held open'
	Test-TestDataProtected $data1 'F1: a protected data folder that is held open'
}
	# --- S1 and S4: rights of the install folder and of Logs\Users (functions of Install.ps1, real icacls below the test folder) ---
	foreach ($name in 'Set-SelfXInstallFolderRights', 'Initialize-SelfXUserLogFolder') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
		if ($definition -and $name -eq 'Set-SelfXInstallFolderRights') { Assert-Equal ((($definition.Extent.Text -split "`r?`n") | Where-Object { $_ -notmatch '^\s*#' }) -join ' ' -match '(?i)\s/T\b') $false 'S1: the reset of the install folder never uses /T (it would follow a junction below it as SYSTEM)' }
	}
	function Get-TestRules($Path) { @((Get-Acl -LiteralPath $Path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) }
	$writeRights = [Security.AccessControl.FileSystemRights]'WriteData, AppendData, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
	function Get-TestWriters($Path) { @(Get-TestRules $Path | Where-Object { ($_.FileSystemRights -band $writeRights) -ne 0 -and ($_.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -eq 0 -and @('S-1-5-18', 'S-1-5-32-544') -notcontains $_.IdentityReference.Value } | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique) }
	$rightsRoot = Join-Path $root 'rights'
	$rightsInstall = Join-Path $rightsRoot 'SelfX'
	$rightsApp = Join-Path $rightsInstall 'App'
	$rightsConfig = Join-Path $rightsInstall 'Config'
	$rightsOutside = Join-Path $rightsRoot 'Outside'
	$rightsLink = Join-Path $rightsApp 'Link'
	New-Item -ItemType Directory -Path (Join-Path $rightsApp 'Scripts_to_run'), $rightsConfig, $rightsOutside -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $rightsApp 'Scripts_to_run\a.ps1') -Value 'exit 0'
	Set-Content -LiteralPath (Join-Path $rightsConfig 'Tool_Config.xml') -Value '<GUI_Config />'
	Set-Content -LiteralPath (Join-Path $rightsOutside 'f.txt') -Value 'x'
	# The test account may no longer delete in App after the reset: it gets the right to delete the junction itself (/L: the rule is set on
	# the link, the target is not touched).
	function Remove-TestLink {
		& icacls.exe $rightsLink /grant "*$($currentUser):(D)" /L | Out-Null
		[IO.Directory]::Delete($rightsLink)
	}
	try {
		# A device whose rights were made weaker after an installation: a rule of Authenticated Users on the install folder, a rule of
		# Users on App (a folder that was in use during the update keeps its own rules), and a junction below App to a folder outside
		# with an own rule on a file.
		& icacls.exe $rightsInstall /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' "*$($currentUser):(OI)(CI)F" | Out-Null
		& icacls.exe $rightsInstall /grant '*S-1-5-11:(OI)(CI)M' | Out-Null
		& icacls.exe $rightsApp /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
		& icacls.exe (Join-Path $rightsOutside 'f.txt') /grant '*S-1-1-0:(R)' | Out-Null
		New-Item -ItemType Junction -Path $rightsLink -Target $rightsOutside | Out-Null
		Assert-Equal ((Get-TestWriters $rightsApp) -join ',') ((@('S-1-5-11', 'S-1-5-32-545', $currentUser) | Sort-Object -Unique) -join ',') 'S1: test setup: Authenticated Users and Users may change App'
		Set-SelfXInstallFolderRights -InstallFolder $rightsInstall
		$installRules = Get-TestRules $rightsInstall
		Assert-Equal ((@($installRules | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ',') 'S-1-5-18,S-1-5-32-544,S-1-5-32-545' 'S1: install folder after Set-SelfXInstallFolderRights: only SYSTEM, Administrators and Users (the rule of Authenticated Users and of the test account from before are gone)'
		Assert-Equal (@($installRules | Where-Object { $_.IsInherited }).Count) 0 'S1: install folder: nothing inherited from the folder above'
		foreach ($folder in @($rightsInstall, $rightsApp, $rightsConfig, (Join-Path $rightsApp 'Scripts_to_run'), (Join-Path $rightsApp 'Scripts_to_run\a.ps1'), (Join-Path $rightsConfig 'Tool_Config.xml'))) {
			Assert-Equal ((Get-TestWriters $folder) -join ',') '' "S1: only SYSTEM and Administrators may change '$(Split-Path -Leaf $folder)'"
		}
		Assert-Equal (@(Get-TestRules $rightsApp | Where-Object { -not $_.IsInherited }).Count) 0 'S1: App has no rules of its own any more (all inherited from the install folder)'
		Assert-Equal (@(Get-TestRules (Join-Path $rightsOutside 'f.txt') | Where-Object { -not $_.IsInherited -and $_.IdentityReference.Value -eq 'S-1-1-0' }).Count) 1 'S1: the reset does not follow the junction below App (the rule on the file outside stays)'
		# A failure stops: App missing (the reset of a folder that is not there fails).
		Remove-TestLink
		$missingInstall = Join-Path $rightsRoot 'Missing'
		New-Item -ItemType Directory -Path $missingInstall -Force | Out-Null
		$refusal = $null
		try { Set-SelfXInstallFolderRights -InstallFolder $missingInstall } catch { $refusal = $_.Exception.Message }
		Assert-Equal ("$refusal" -like "icacls /reset failed for '*App' (exit code *).") $true 'S1: a failed reset stops the installation with a clear message'
		# S4: a failed icacls for Logs\Users stops the installation (here: the folder is not there).
		$refusal = $null
		try { Initialize-SelfXUserLogFolder -Path (Join-Path $rightsRoot 'NoUsers') } catch { $refusal = $_.Exception.Message }
		Assert-Equal ("$refusal" -like "icacls /setowner failed for '*NoUsers' (exit code *).") $true 'S4: a failed icacls /setowner for Logs\Users stops the installation with a clear message'
		if ($isAdminTest) {
			$usersFolder = Join-Path $rightsRoot 'Users'
			New-Item -ItemType Directory -Path $usersFolder -Force | Out-Null
			Initialize-SelfXUserLogFolder -Path $usersFolder
			Assert-Equal ((Get-Acl -LiteralPath $usersFolder).GetOwner([Security.Principal.SecurityIdentifier]).Value) 'S-1-5-32-544' 'S4: Logs\Users: owner is Administrators'
			Assert-Equal ((@(Get-TestRules $usersFolder | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ',') 'S-1-3-0,S-1-5-18,S-1-5-32-544,S-1-5-32-545' 'S4: Logs\Users: only SYSTEM, Administrators, Users (create a folder) and CREATOR OWNER'
		}
		else { Write-Output 'Skipped: the positive case of Initialize-SelfXUserLogFolder needs administrator rights (icacls /setowner).' }
	}
	finally {
		if (Test-Path -LiteralPath $rightsLink) { Remove-TestLink }
		# The test account has no rule on the test folders any more: it gets full control back (owner), so the folder can be removed.
		& icacls.exe $rightsRoot /grant "*$($currentUser):(OI)(CI)F" /T /C /Q | Out-Null
	}
	# Every icacls.exe and sc.exe in Install.ps1 checks its exit code on the same or the next line, with two exceptions (below).
	$installLines = $installText -split "`r?`n"
	for ($i = 0; $i -lt $installLines.Count - 1; $i++) {
		$line = $installLines[$i]
		if ($line -match "^\s*#" -or $line -notmatch "'(icacls|sc)\.exe'") { continue }
		# sc.exe delete: New-Service fails when the old service is still there; sc.exe qprivs: its output is compared with the list.
		if ($line -match "'sc\.exe'\) (delete|qprivs) ") { continue }
		Assert-Equal ($installLines[$i + 1].Contains('$LASTEXITCODE') -or $line.Contains('$LASTEXITCODE')) $true "S4: Install.ps1 line $($i + 1) checks the exit code of $($Matches[1]).exe"
	}
	# --- Layout App/Config (3.1.0): update from an installation in the old layout, update in the new layout, no mixed state ---
	# The functions of the copy step are taken out of Install.ps1; the package is built like tools\New-SelfXIntuneWin.ps1 does it.
	. (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1')
	foreach ($name in 'Test-SelfXListPlacement', 'Read-SelfXFileList', 'Test-SelfXFileManifest', 'Open-SelfXFileLimited', 'Get-SelfXPackageToolVersion', 'Test-SelfXInstalledFiles', 'Copy-SelfXPayload',
		'Get-SelfXPrivateSecurity', 'Get-SelfXPrivateProblem', 'New-SelfXPrivateFolder', 'Copy-SelfXPrivateFile', 'Copy-SelfXPrivateTree', 'Test-SelfXPrivateTree', 'Copy-SelfXSystemCopy') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	# F15/F16/F24: Copy-SelfXPayload writes the private copy System; this test runs without administrator rights, so its own account is
	# added to SYSTEM and the administrators (the parameters for the tests of these functions).
	$privateSids = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
	$PSDefaultParameterValues['Copy-SelfXSystemCopy:FullControlSids'] = $privateSids
	$PSDefaultParameterValues['Test-SelfXInstalledFiles:PrivateSids'] = $privateSids
	$layoutRoot = Join-Path $root 'layout'
	$layoutPackage = Join-Path $layoutRoot 'package'
	$layoutBin = Join-Path $layoutPackage 'Bin'
	New-Item -ItemType Directory -Path (Join-Path $layoutBin 'Audio'), (Join-Path $layoutBin 'Disturb'), (Join-Path $layoutBin 'Native'), (Join-Path $layoutBin 'Search'), (Join-Path $layoutBin 'Licenses') -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources') -Destination (Join-Path $layoutPackage 'Sources') -Recurse
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall.ps1') -Destination $layoutPackage
	foreach ($name in 'SelfXService.exe', 'SelfX.exe', 'Audio\SelfXAudio.dll', 'Disturb\SelfXDisturb.dll', 'Native\SelfXNative.dll', 'Search\SelfXSearch.dll', 'SelfXSessionStarter.dll') { [IO.File]::WriteAllText((Join-Path $layoutBin $name), "binary $name") }
	$layoutLicences = [ordered]@{}
	foreach ($licence in @($script:SelfXLicenseFileNames | ForEach-Object { $_.Substring('Licenses/'.Length) } | Where-Object { $script:SelfXRepositoryLicenseFiles -notcontains $_ })) {
		[IO.File]::WriteAllText((Join-Path $layoutBin "Licenses\$licence"), "licence $licence")
		$layoutLicences[$licence] = (Get-SelfXFileSha256 -LiteralPath (Join-Path $layoutBin "Licenses\$licence"))
	}
	[IO.File]::WriteAllText((Join-Path $layoutBin 'SelfX.Binaries.json'), ([ordered]@{ ManifestVersion = 3; Sources = @{}; Binaries = [ordered]@{ 'Audio/SelfXAudio.dll' = '00'; 'Disturb/SelfXDisturb.dll' = '00'; 'Native/SelfXNative.dll' = '00'; 'Search/SelfXSearch.dll' = '00' }; Licenses = $layoutLicences } | ConvertTo-Json -Depth 3))
	$licenceCount = Add-SelfXLicenseFolder -Stage $layoutPackage -LicenseSource (Split-Path -Parent $PSScriptRoot)
	$sorted = ConvertTo-SelfXPackageLayout -Stage $layoutPackage
	[void](New-SelfXCodeManifest -Stage $layoutPackage -Version '3.1.0')
	[void](New-SelfXConfigManifest -Stage $layoutPackage)
	$packageCount = Test-SelfXFileManifest -PackageFolder $layoutPackage
	Assert-Equal ($packageCount -eq ($sorted.Code + $sorted.Config + 7)) $true "layout: the package lists the sorted files with the $licenceCount licence texts, Uninstall.ps1 and the six files of Bin ($packageCount)"
	Assert-Equal (Get-SelfXPackageToolVersion -PackageFolder $layoutPackage) '3.1.0' 'layout: the version comes from App\SelfX.Code.json'

	$device = Join-Path $layoutRoot 'SelfX'
	function New-OldLayout {
		# An installation of version 3.0.2: everything directly in the install folder.
		if (Test-Path -LiteralPath $device) { Remove-Item -LiteralPath $device -Recurse -Force }
		foreach ($folder in 'Scripts_to_run', 'HealthChecks', 'Branding', 'Languages', 'WinRT', 'Audio') { New-Item -ItemType Directory -Path (Join-Path $device $folder) -Force | Out-Null }
		foreach ($name in 'SelfXService.exe', 'SelfX.exe', 'Self_X.ps1', 'SelfX_Tray.ps1', 'Uninstall.ps1', 'Tool_Config.xml', 'Issues_List.xml', 'Health_Config.xml', 'SelfX.Code.json', 'SelfX.Config.json', 'SelfX.Files.json',
			'Scripts_to_run\SelfX_Device_Restart.ps1', 'Scripts_to_run\Own_Old.ps1', 'HealthChecks\Check-Compliance.ps1', 'Branding\company_logo.png', 'Languages\de.xml', 'WinRT\SelfXWinRT.dll', 'Audio\SelfXAudio.dll') {
			[IO.File]::WriteAllText((Join-Path $device $name), "old $name")
		}
	}
	function Get-TopEntries { return ((@(Get-ChildItem -LiteralPath $device -Force | ForEach-Object { $_.Name }) | Sort-Object) -join ',') }
	# Empties the install folder of the test before a copy (the update itself is tested below with Invoke-SelfXPayloadExchange).
	function Clear-TestDevice { New-Item -ItemType Directory -Path $device -Force | Out-Null; foreach ($item in @(Get-ChildItem -LiteralPath $device -Force)) { Remove-Item -LiteralPath $item.FullName -Recurse -Force } }

	# Update 3.0.2 -> 3.1.0: the old layout is removed completely, the new one is complete and checked.
	New-OldLayout
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	Assert-Equal (Get-TopEntries) 'App,Config,System' 'old layout -> new: the install folder holds only App, Config and the private copy System'
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $device 'System') -TrustedSids $privateSids) '' 'F15: Copy-SelfXPayload writes a private copy (owner, rules by SID, not inherited, no link)'
	Assert-Equal ((Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'System\Config\Issues_List.xml')) -eq (Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'Config\Issues_List.xml'))) $true 'F15: the private copy holds the same catalog'
	try { $installedCount = Test-SelfXInstalledFiles -InstallFolder $device } catch { $installedCount = "refused: $($_.Exception.Message)" }
	Assert-Equal $installedCount $packageCount 'old layout -> new: the installed folders match both lists'
	foreach ($name in 'App\SelfXService.exe', 'App\SelfX.exe', 'App\Uninstall.ps1', 'App\SelfX.Code.json', 'App\SelfXPaths.ps1', 'App\Licenses\NOTICE.en.md', 'App\Licenses\THIRD-PARTY-NOTICES.txt', 'App\Licenses\dotnet-runtime.LICENSE.TXT', 'App\Audio\SelfXAudio.dll', 'App\Disturb\SelfXDisturb.dll', 'App\Native\SelfXNative.dll', 'App\Search\SelfXSearch.dll', 'App\Scripts_to_run\SelfX_Device_Restart.ps1', 'Config\Tool_Config.xml', 'Config\Issues_List.xml', 'Config\SelfX.Config.json', 'Config\Branding\company_logo.png') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $device $name) -PathType Leaf) $true "old layout -> new: $name is installed"
	}
	foreach ($name in 'App\Tool_Config.xml', 'Config\Self_X.ps1', 'Config\SelfX.Code.json', 'App\SelfX.Config.json', 'App\SelfX.Files.json', 'App\Scripts_to_run\Own_Old.ps1', 'Config\Scripts_to_run\Own_Old.ps1', 'App\WinRT\Microsoft.Windows.SDK.NET.dll', 'App\WinRT\WinRT.Runtime.dll', 'App\WinRT\SelfXWinRT.dll', 'App\WinRT') {
		Assert-Equal (Test-Path -LiteralPath (Join-Path $device $name)) $false "old layout -> new: $name does not exist"
	}
	# Update of a 3.1.0 build with App\WinRT (Windows SDK projection) in the new layout: the folder is gone after the update.
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	New-Item -ItemType Directory -Path (Join-Path $device 'App\WinRT') -Force | Out-Null
	foreach ($old in 'SelfXWinRT.dll', 'Microsoft.Windows.SDK.NET.dll', 'WinRT.Runtime.dll') { [IO.File]::WriteAllText((Join-Path $device "App\WinRT\$old"), "old $old") }
	try { Test-SelfXInstalledFiles -InstallFolder $device | Out-Null; $withWinRT = 'accepted' } catch { $withWinRT = $_.Exception.Message }
	Assert-Equal ($withWinRT -match 'WinRT/') $true "an installation with App\WinRT does not match the new lists ($withWinRT)"
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	Assert-Equal (Test-Path -LiteralPath (Join-Path $device 'App\WinRT')) $false 'update from a build with App\WinRT: App\WinRT\Microsoft.Windows.SDK.NET.dll and the folder are gone'
	try { $installedCount = Test-SelfXInstalledFiles -InstallFolder $device } catch { $installedCount = "refused: $($_.Exception.Message)" }
	Assert-Equal $installedCount $packageCount 'update from a build with App\WinRT: the installed folders match both lists'
	# Update 3.1.0 -> 3.1.0 (new layout over new layout).
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	try { $installedCount = Test-SelfXInstalledFiles -InstallFolder $device } catch { $installedCount = "refused: $($_.Exception.Message)" }
	Assert-Equal $installedCount $packageCount 'new layout -> new: the installed folders match both lists'
	# Mixed state: a copy over an old layout without the cleanup is refused after the copy (fail closed).
	New-OldLayout
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	try { Test-SelfXInstalledFiles -InstallFolder $device | Out-Null; $mixed = 'accepted' } catch { $mixed = $_.Exception.Message }
	Assert-Equal ($mixed -match 'left over from an older installation') $true "mixed state: files of the old layout next to App and Config are refused ($mixed)"
	# An empty folder of the old layout that is still in use (working directory) is allowed.
	Clear-TestDevice
	New-Item -ItemType Directory -Path (Join-Path $device 'Scripts_to_run') -Force | Out-Null
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $device
	try { $installedCount = Test-SelfXInstalledFiles -InstallFolder $device } catch { $installedCount = "refused: $($_.Exception.Message)" }
	Assert-Equal $installedCount $packageCount 'empty folder of the old layout: accepted'
	# --- R3: update with a way back (Invoke-SelfXPayloadExchange, Undo-SelfXPayloadExchange, Restore-SelfXInterruptedUpdate) ---
	# The service, the processes, the anchor and Apps & Features are replaced by steps of this test that write into a list; the rights and
	# the delete helper by functions that work inside the temporary folder. Nothing on the device is changed.
	# R6b-R4: the exit code block of Install.ps1 (constants, Register-SelfXTransientFailure, Get-SelfXFailureExitCode).
	. ([scriptblock]::Create([regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1')), '(?s)# SELFX-EXITCODES-BEGIN.*?# SELFX-EXITCODES-END').Value))
	foreach ($name in 'Test-SelfXFolderInUse', 'Get-SelfXUpdateWorkFolder', 'New-SelfXProtectedFolder', 'Test-SelfXWorkFolderSafe', 'Remove-SelfXWorkFolder', 'Move-SelfXFolderWithRetry', 'Move-SelfXFolderContent', 'ConvertTo-SelfXTrustedSignerList', 'Read-SelfXUpdateState', 'Test-SelfXNewRootEntry', 'Open-SelfXServicePin', 'Reset-SelfXConfigFolderRights', 'Undo-SelfXPayloadExchange', 'Restore-SelfXInterruptedUpdate', 'Invoke-SelfXPayloadExchange', 'Write-SelfXUpdateState', 'Get-SelfXInstallLayout', 'Get-SelfXInterruptedTrustMode', 'Get-SelfXUndoFailureText', 'Resolve-SelfXTrustMode') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	$meSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	# Without administrator rights the test account needs its own rule in the protected work folders (parameters for the tests only).
	$PSDefaultParameterValues['New-SelfXProtectedFolder:FullControlSids'] = @('S-1-5-18', 'S-1-5-32-544', $meSid)
	$PSDefaultParameterValues['Test-SelfXWorkFolderSafe:OwnerSids'] = @('S-1-5-18', 'S-1-5-32-544', $meSid)
	$PSDefaultParameterValues['Test-SelfXWorkFolderSafe:WriterSids'] = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464', $meSid)
	# R3-R: the limits are constants at the top of Install.ps1; the tests use the same values.
	$limits = @{}
	foreach ($constant in 'UpdateStateMaxBytes', 'ServiceDeleteWaitSeconds', 'UpdateMoveAttempts', 'UpdateMoveDelaySeconds') { if ($installText -match "(?m)^\`$$constant = (\d+)") { $limits[$constant] = [long]$Matches[1] } }
	Assert-Equal $limits.Count 4 'R3-R: Install.ps1 defines the four limits of the update as constants'
	Assert-Equal "$($limits['UpdateStateMaxBytes'])/$($limits['ServiceDeleteWaitSeconds'])/$($limits['UpdateMoveAttempts'])/$($limits['UpdateMoveDelaySeconds'])" '65536/30/10/2' 'R3-R: the limits are 64 KB, 30 s, 10 tries, 2 s'
	$maxBytes = $limits['UpdateStateMaxBytes']
	function Invoke-Restore { return Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null }
	function Set-SelfXInstallFolderRights { param([string]$InstallFolder) $script:x.Add('Rights'); if ($script:fail -eq 'Rights') { throw 'icacls /reset failed (test)' } }
	function Invoke-SelfXSafeDelete {
		param([string]$Exe, [string[]]$Arguments)
		$Target = ($Arguments[0] -replace '^/removetree:', '')
		if ($Target -notlike "$root*") { throw "test: delete outside the temporary folder: $Target" }
		if ($script:deleteFails -and ($Target -eq $script:deleteFails)) { return }
		if (Test-Path -LiteralPath $Target) { Remove-Item -LiteralPath $Target -Recurse -Force }
	}
	$work = Get-SelfXUpdateWorkFolder -InstallFolder $device
	$script:deleteFails = ''
	$script:x = New-Object System.Collections.Generic.List[string]
	$script:fail = ''
	$script:service = 'None'
	function Get-DeviceVersion { $list = Join-Path $device 'App\SelfX.Code.json'; if (Test-Path -LiteralPath $list) { return "$((Get-Content -LiteralPath $list -Raw | ConvertFrom-Json).ToolVersion)" } return '' }
	$steps = @{
		StopService = { $script:x.Add("StopService stage=$(Test-Path -LiteralPath (Join-Path $work.Stage 'App\SelfX.exe'))"); if ($script:fail -eq 'Stop') { Register-SelfXTransientFailure; throw 'The service does not stop (test).' }; if ($script:service -ne 'None') { $script:service = 'Stopped' } }
		StopProcesses = { $script:x.Add('StopProcesses'); $staged = Join-Path $work.Stage 'App\SelfX.exe'; if (($script:fail -eq 'Verify') -and (Test-Path -LiteralPath $staged)) { [IO.File]::AppendAllText($staged, 'changed') } }
		StartService = { $script:x.Add('StartService'); if ($script:service -eq 'Stopped') { $script:service = 'Running' } }
		Apply = { $script:x.Add("Apply $(Get-DeviceVersion)"); if ($script:fail -eq 'Service') { throw 'New-Service failed (test)' }; $script:service = 'Running'; "applied" }
		Revert = { param($Saved) $script:x.Add("Revert $($Saved.Mode) $($Saved.DisplayVersion)") }
		RestoreService = { param($Saved) $script:x.Add("RestoreService $($Saved.Layout) $(Get-DeviceVersion)"); if ($script:failRestore) { throw 'New-Service failed again (test)' }; $script:service = $(if ($Saved.Layout -ne 'None') { 'Running' } else { 'None' }) }
		ServiceStatus = { switch ($script:service) { 'Running' { 'Running' } 'None' { 'not registered' } default { 'Stopped' } } }
	}
	$savedOld = [pscustomobject]@{ Layout = 'Current'; Mode = 'Hash'; Signers = @(); DisplayVersion = '3.0.9' }
	function New-Device {
		# An installation of the version 3.0.9 in the layout App/Config with a running service.
		foreach ($path in @($device, $work.Stage, $work.Old, $work.Done, $work.Failed)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
		New-Item -ItemType Directory -Path (Join-Path $device 'App'), (Join-Path $device 'Config') -Force | Out-Null
		[IO.File]::WriteAllText((Join-Path $device 'App\SelfX.Code.json'), '{"ManifestVersion":1,"ToolVersion":"3.0.9","Files":{}}')
		[IO.File]::WriteAllText((Join-Path $device 'App\SelfX.exe'), 'old starter')
		[IO.File]::WriteAllText((Join-Path $device 'Config\Tool_Config.xml'), '<GUI_Config />')
		$script:service = 'Running'; $script:fail = ''; $script:x.Clear()
	}
	function Invoke-Update([object]$Saved = $savedOld) {
		$script:SelfXTransientFailure = $false
		try { $n = Invoke-SelfXPayloadExchange -PackageFolder $layoutPackage -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Saved $Saved -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 6>$null 3>$null; return "installed $n" }
		catch { return "refused: $($_.Exception.Message)" }
	}
	function Get-WorkLeft { return (@(@($work.Stage, $work.Old, $work.Done, $work.Failed) | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Split-Path -Leaf $_ }) -join ',') }

	# Update: the new version is staged and checked before the service stops; the path of SelfX.exe stays the same.
	New-Device
	$launcherBefore = Join-Path $device 'App\SelfX.exe'
	Assert-Equal (Invoke-Update) "installed $packageCount" 'R3 update: installed and checked'
	Assert-Equal (Get-DeviceVersion) '3.1.0' 'R3 update: the new version is in the install folder'
	Assert-Equal (Get-TopEntries) 'App,Config,System' 'R3 update: the install folder holds App, Config and System only'
	Assert-Equal (Test-Path -LiteralPath $launcherBefore -PathType Leaf) $true 'R3 update: SelfX.exe has the same path as before (taskbar entry of the status icon)'
	Assert-Equal ([IO.File]::ReadAllText($launcherBefore)) 'binary SelfX.exe' 'R3 update: SelfX.exe at that path is the new one'
	Assert-Equal ($script:x -join ';') 'StopService stage=True;StopProcesses;Rights;Apply 3.1.0' 'R3 update: the service stops only after the new version was staged; rights and service follow the exchange'
	Assert-Equal (Get-WorkLeft) '' 'R3 update: no work folder is left'
	Assert-Equal $script:service 'Running' 'R3 update: the service runs'
	Assert-Equal (Invoke-Update) "installed $packageCount" 'R3 update: the same package can be installed again'

	# A failure while copying or checking the stage: the installed version is not touched, the service never stops.
	New-Device
	Rename-Item -LiteralPath (Join-Path $layoutBin 'SelfX.exe') -NewName 'SelfX.exe.away'
	try { $result = Invoke-Update } finally { Rename-Item -LiteralPath (Join-Path $layoutBin 'SelfX.exe.away') -NewName 'SelfX.exe' }
	Assert-Equal ($result -like 'refused: The new version was refused before the installed one was touched:*') $true "R3 copy failure: refused before the installation was touched ($result)"
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3 copy failure: the old version stays'
	Assert-Equal ($script:x -join ';') '' 'R3 copy failure: the service was not stopped, no process was ended'
	Assert-Equal (Get-WorkLeft) '' 'R3 copy failure: the stage folder is removed'
	Assert-Equal $script:service 'Running' 'R3 copy failure: the service keeps running'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: the stage is refused (a file is missing in the copy): exit code 1'
	# R6b-R4: a wrong hash in the copy of the package: the stage is refused before anything is touched, exit code 1.
	New-Device
	$binFile = Join-Path $layoutBin 'SelfX.exe'
	$binBytes = [IO.File]::ReadAllBytes($binFile)
	try { [IO.File]::AppendAllText($binFile, 'changed'); $result = Invoke-Update } finally { [IO.File]::WriteAllBytes($binFile, $binBytes) }
	Assert-Equal ($result -like 'refused: The new version was refused before the installed one was touched:*') $true "R6b-R4 wrong hash in the copy: refused before the installation was touched ($result)"
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: the stage is refused (wrong hash in the copy): exit code 1'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R6b-R4 wrong hash in the copy: the old version stays'

	# Failures after the exchange: rights, check of the installed files (a file changed between check and move), service. The old version comes back.
	foreach ($case in @('Rights', 'Verify', 'Service')) {
		New-Device
		$script:fail = $case
		$result = Invoke-Update
		Assert-Equal ($result -like 'refused: The update failed, the version of before was put back and runs again:*') $true "R3 failure ($case): the version of before was put back ($result)"
		Assert-Equal (Get-DeviceVersion) '3.0.9' "R3 failure ($case): the old version is in the install folder"
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'App\SelfX.exe'))) 'old starter' "R3 failure ($case): the old SelfX.exe is back at its path"
		Assert-Equal (Get-TopEntries) 'App,Config' "R3 failure ($case): the install folder holds App and Config only"
		Assert-Equal (Get-WorkLeft) '' "R3 failure ($case): no work folder is left"
		Assert-Equal ($script:x -contains 'Revert Hash 3.0.9') $true "R3 failure ($case): anchor and Apps & Features of before are written back"
		Assert-Equal ($script:x -contains 'RestoreService Current 3.0.9') $true "R3 failure ($case): the service of the old version is registered and started"
		Assert-Equal $script:service 'Running' "R3 failure ($case): the service runs"
		Assert-Equal (Get-SelfXFailureExitCode) 1 "R6b-R4 failure ($case) after the exchange with a way back that worked: exit code 1"
	}
	# SelfXService.exe of the old version held without read sharing (every user may open it): the run ends before the service stops, 1618.
	New-Device
	[IO.File]::WriteAllText((Join-Path $device 'App\SelfXService.exe'), 'old service')
	$lock = [IO.File]::Open((Join-Path $device 'App\SelfXService.exe'), 'Open', 'Read', 'None')
	try { $result = Invoke-Update } finally { $lock.Dispose() }
	Assert-Equal ($result -like 'refused: The update stopped before the installed version was touched:*is held by another program*') $true "Held SelfXService.exe: nothing touched ($result)"
	Assert-Equal "$($script:x -join ';')|$script:service|$(Get-DeviceVersion)|$(Get-WorkLeft)|$(Get-SelfXFailureExitCode)" 'StartService|Running|3.0.9||1618' 'Held SelfXService.exe: the service never stopped, the old version stays, exit code 1618'
	# Without a holder the same installation is updated (the pin is released before the folder is renamed).
	Assert-Equal (Invoke-Update) "installed $packageCount" 'SelfXService.exe of the old version: held by the run only while the service stops, the update installs'
	# A way back whose Revert fails still starts the service of before and stays unfinished for the next run.
	New-Device
	$stepsRevert = $steps.Clone()
	$stepsRevert.Revert = { param($Saved) $script:x.Add('Revert'); throw 'the registration cannot be written (test)' }
	$script:fail = 'Service'
	$result = try { $null = Invoke-SelfXPayloadExchange -PackageFolder $layoutPackage -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $stepsRevert -Saved $savedOld -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 6>$null 3>$null; 'installed' } catch { $_.Exception.Message }
	$script:fail = ''
	Assert-Equal "$($result -like '*the way back did not finish*')|$script:service|$(Get-DeviceVersion)" 'True|Running|3.0.9' "Failed Revert: the service of before runs all the same, the way back counts as unfinished ($result)"
	Assert-Equal (Invoke-Restore) 'RolledBack' 'Failed Revert: the next run finishes the way back'

	# A locked file in the old App (a SelfX.exe that still runs): the old folder cannot be moved, the old version stays and runs.
	New-Device
	$lock = [IO.File]::Open((Join-Path $device 'App\SelfX.exe'), 'Open', 'Read', 'None')
	try { $result = Invoke-Update } finally { $lock.Dispose() }
	Assert-Equal ($result -like 'refused: The update failed, the version of before was put back*') $true "R3 locked file: refused, the old version is put back ($result)"
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3 locked file: the old version is in the install folder'
	Assert-Equal (Get-TopEntries) 'App,Config' 'R3 locked file: App and Config are both there'
	Assert-Equal (Get-WorkLeft) '' 'R3 locked file: no work folder is left'
	Assert-Equal $script:service 'Running' 'R3 locked file: the service runs'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'R6b-R4: a folder in use at the exchange with a way back that worked: exit code 1618'
	# R6b-R4: a folder in use and then a way back that fails (the service of before cannot be registered again): exit code 1.
	New-Device
	$script:failRestore = $true
	$lock = [IO.File]::Open((Join-Path $device 'App\SelfX.exe'), 'Open', 'Read', 'None')
	try { $result = Invoke-Update } finally { $lock.Dispose(); $script:failRestore = $false }
	Assert-Equal ($result -like 'refused: The update failed*and the way back did not finish*') $true "R6b-R4 folder in use, way back fails: reported ($result)"
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: a folder in use with a failed way back: exit code 1'
	$null = Invoke-Restore
	# R6b-R4: the service does not stop before the exchange: nothing is touched, the service of before runs again, exit code 1618.
	New-Device
	$script:fail = 'Stop'
	$result = Invoke-Update
	$script:fail = ''
	Assert-Equal ($result -like 'refused: The update stopped before the installed version was touched:*') $true "R6b-R4 service does not stop: nothing touched ($result)"
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'R6b-R4: a service that does not stop before the exchange: exit code 1618'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R6b-R4 service does not stop: the old version stays'
	Assert-Equal (Get-WorkLeft) '' 'R6b-R4 service does not stop: no work folder is left'

	# A new installation without a version before: a failure leaves nothing installed (and no service).
	foreach ($path in @($device, $work.Stage, $work.Old, $work.Done, $work.Failed)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
	$script:service = 'None'; $script:x.Clear(); $script:fail = 'Service'
	$savedNone = [pscustomobject]@{ Layout = 'None'; Mode = ''; Signers = @(); DisplayVersion = '' }
	$result = Invoke-Update $savedNone
	Assert-Equal ($result -like 'refused: The update failed, there was no installation before; nothing is installed:*') $true "R3 new installation, failure: nothing installed ($result)"
	Assert-Equal @(Get-ChildItem -LiteralPath $device -Force).Count 0 'R3 new installation, failure: the install folder is empty'
	Assert-Equal ($script:x -contains 'RestoreService None ') $true 'R3 new installation, failure: no service is registered'
	Assert-Equal (Get-WorkLeft) '' 'R3 new installation, failure: no work folder is left'
	$script:fail = ''; $script:x.Clear()
	Assert-Equal (Invoke-Update $savedNone) "installed $packageCount" 'R3 new installation: installed'
	Assert-Equal ($script:x -join ';') 'StopService stage=True;StopProcesses;Rights;Apply 3.1.0' 'R3 new installation: same steps'

	# Update from an installation in the old layout (everything directly in the install folder): all of it is moved out, then removed.
	New-OldLayout
	$script:service = 'Running'; $script:x.Clear()
	Assert-Equal (Invoke-Update) "installed $packageCount" 'R3 old layout -> new: installed'
	Assert-Equal (Get-TopEntries) 'App,Config,System' 'R3 old layout -> new: only App, Config and System'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $device 'App\WinRT')) $false 'R3 old layout -> new: no WinRT folder'
	# The old layout comes back completely after a failure.
	New-OldLayout
	$script:service = 'Running'; $script:x.Clear(); $script:fail = 'Service'
	Assert-Equal ((Invoke-Update) -like 'refused: The update failed, the version of before was put back*') $true 'R3 old layout, failure: refused'
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'Scripts_to_run\Own_Old.ps1'))) 'old Scripts_to_run\Own_Old.ps1' 'R3 old layout, failure: the old files are back'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $device 'App')) $false 'R3 old layout, failure: no new App is left'
	$script:fail = ''

	# A junction in the install folder is moved with the rest and removed as a link: the folder it points to stays.
	New-Device
	$outside = Join-Path $layoutRoot 'outside'
	New-Item -ItemType Directory -Path $outside -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $outside 'keep.txt'), 'keep')
	$linked = Join-Path $device 'Linked'
	$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$linked" "$outside" 2>&1
	if ((Test-Path -LiteralPath $linked) -and ((Get-Item -LiteralPath $linked -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
		Assert-Equal (Invoke-Update) "installed $packageCount" "R3 junction in the install folder ($($PSVersionTable.PSEdition)): installed"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf) $true "R3 junction in the install folder ($($PSVersionTable.PSEdition)): not followed, the target file stays"
		Assert-Equal (Get-TopEntries) 'App,Config,System' 'R3 junction in the install folder: removed with the old content'
	} else { Write-Output 'SKIP junction test (mklink /J did not create the junction)' }

	# Work folders that are there before the run: a plain folder, a junction, a file; a stage folder is never used.
	foreach ($kind in @('Folder', 'Junction', 'File')) {
		New-Device
		switch ($kind) {
			'Folder' { New-Item -ItemType Directory -Path $work.Stage | Out-Null; [IO.File]::WriteAllText((Join-Path $work.Stage 'planted.ps1'), 'planted') }
			'Junction' { $null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$($work.Stage)" "$outside" 2>&1 }
			'File' { [IO.File]::WriteAllText($work.Stage, 'planted') }
		}
		Assert-Equal (Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null) 'Clean' "R3 stage left over ($kind): removed, nothing to put back"
		Assert-Equal (Test-Path -LiteralPath $work.Stage) $false "R3 stage left over ($kind): gone"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf) $true "R3 stage left over ($kind): a junction is not followed"
		Assert-Equal (Invoke-Update) "installed $packageCount" "R3 stage left over ($kind): the update runs afterwards"
	}
	# Invoke-SelfXPayloadExchange itself never uses a work folder that is there (Restore-SelfXInterruptedUpdate must run first).
	New-Device
	New-Item -ItemType Directory -Path $work.Stage | Out-Null
	Assert-Equal ((Invoke-Update) -like "refused: The work folder '*SelfX.UpdateStage' is left over*") $true 'R3: a left-over stage folder is never used by the exchange'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3: left-over stage folder: nothing changed'
	# A folder that is not protected (inherited rights, as a user or a script could leave it) is not safe; a protected one is.
	Remove-Item -LiteralPath $work.Stage -Recurse -Force
	New-Item -ItemType Directory -Path $work.Stage | Out-Null
	Assert-Equal (Test-SelfXWorkFolderSafe -Path $work.Stage) 'its rights are inherited' 'R3: a work folder with inherited rights is not safe'
	Remove-Item -LiteralPath $work.Stage -Recurse -Force
	New-SelfXProtectedFolder -Path $work.Stage
	Assert-Equal (Test-SelfXWorkFolderSafe -Path $work.Stage) '' 'R3: a new protected work folder is safe'
	$rules = @((Get-Acl -LiteralPath $work.Stage).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
	Assert-Equal ((Get-Acl -LiteralPath $work.Stage).AreAccessRulesProtected) $true 'R3: the work folder does not inherit rights'
	Assert-Equal (@($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::WriteData) }).Count) 0 'R3: users cannot write to the work folder'
	Assert-Equal ((@($rules | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ',') ((@('S-1-5-18', 'S-1-5-32-544', $meSid) | Sort-Object -Unique) -join ',') 'R3: the work folder has the rules of SYSTEM and Administrators only (and the test account)'
	Assert-Equal (Test-SelfXWorkFolderSafe -Path $work.Stage -OwnerSids @('S-1-5-99-1')) "its owner is $((Get-Acl -LiteralPath $work.Stage).GetOwner([Security.Principal.SecurityIdentifier]).Value)" 'R3: a work folder of another owner is not safe'
	$refusal = try { New-SelfXProtectedFolder -Path $work.Stage; 'created' } catch { $_.Exception.Message }
	Assert-Equal ($refusal -like '*already exists.') $true 'R3: an existing work folder is never taken over'
	Remove-Item -LiteralPath $work.Stage -Recurse -Force

	# Interrupted runs (power loss): each state of the work folders is undone or finished at the next start.
	function New-Interrupted([string]$State) {
		# Stage (new version, checked) and Old (version of before) as Invoke-SelfXPayloadExchange leaves them at that point.
		New-Device
		New-SelfXProtectedFolder -Path $work.Stage
		Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $work.Stage
		if ($State -eq 'Staged') { return }
		New-SelfXProtectedFolder -Path $work.Old
		Write-SelfXUpdateState -Path (Join-Path $work.Old 'SelfX.Update.json') -State $savedOld
		Move-SelfXFolderWithRetry -From (Join-Path $device 'App') -To (Join-Path $work.Old 'App') -Attempts 1 -DelaySeconds 0
		if ($State -eq 'OneMoved') { return }
		Move-SelfXFolderWithRetry -From (Join-Path $device 'Config') -To (Join-Path $work.Old 'Config') -Attempts 1 -DelaySeconds 0
		Move-SelfXFolderWithRetry -From (Join-Path $work.Stage 'App') -To (Join-Path $device 'App') -Attempts 1 -DelaySeconds 0
		if ($State -eq 'HalfIn') { return }
		Move-SelfXFolderWithRetry -From (Join-Path $work.Stage 'Config') -To (Join-Path $device 'Config') -Attempts 1 -DelaySeconds 0
		if ($State -eq 'AllIn') { return }
		New-SelfXProtectedFolder -Path $work.Done
	}
	foreach ($case in @(@('Staged', 'Clean', '3.0.9'), @('OneMoved', 'RolledBack', '3.0.9'), @('HalfIn', 'RolledBack', '3.0.9'), @('AllIn', 'RolledBack', '3.0.9'), @('Committed', 'Completed', '3.1.0'))) {
		New-Interrupted $case[0]
		$script:x.Clear()
		$state = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
		Assert-Equal $state $case[1] "R3 interrupted ($($case[0])): $($case[1])"
		Assert-Equal (Get-DeviceVersion) $case[2] "R3 interrupted ($($case[0])): version $($case[2]) in the install folder"
		Assert-Equal (Get-TopEntries) 'App,Config' "R3 interrupted ($($case[0])): App and Config are both there"
		Assert-Equal (Get-WorkLeft) '' "R3 interrupted ($($case[0])): no work folder is left"
		if ($case[1] -eq 'RolledBack') {
			Assert-Equal (($script:x -join ';') -replace 'stage=\w+', 'stage') 'StopService stage;StopProcesses;Rights;Revert Hash 3.0.9;RestoreService Current 3.0.9' "R3 interrupted ($($case[0])): service stopped, anchor and service of before back"
			Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'Config\Tool_Config.xml'))) '<GUI_Config />' "R3 interrupted ($($case[0])): the old Config is back"
		}
		Assert-Equal (Invoke-Update) "installed $packageCount" "R3 interrupted ($($case[0])): the next update installs"
	}
	# R6b-R4 (E5): an interrupted update whose way back stops at a folder in use (a file of the old App is open): 1618, and the next try
	# finishes the way back.
	New-Interrupted 'OneMoved'
	$script:x.Clear()
	$script:SelfXTransientFailure = $false
	$lockOld = [IO.File]::Open((Join-Path $work.Old 'App\SelfX.exe'), 'Open', 'Read', 'None')
	try { $state = try { Invoke-Restore } catch { 'thrown: ' + $_.Exception.Message } } finally { $lockOld.Dispose() }
	Assert-Equal ($state -like 'thrown:*') $true "R6b-R4 interrupted way back, folder in use: stops ($state)"
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'R6b-R4: an interrupted way back that stops at a folder in use: exit code 1618'
	Assert-Equal (Invoke-Restore) 'RolledBack' 'R6b-R4: the next try finishes the interrupted way back'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R6b-R4: after the next try the version of before is in the install folder'
	# R3-R1: a way back that fails at the service (the files are back already), then the next run: the version of before must stay.
	New-Device
	$script:fail = 'Service'; $script:failRestore = $true
	$first = Invoke-Update
	$script:fail = ''; $script:failRestore = $false
	Assert-Equal ($first -like 'refused:*') $true "R3-R1: the way back fails at the service ($first)"
	$state = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
	Assert-Equal (Get-DeviceVersion) '3.0.9' "R3-R1: after a way back that failed at the service, the next run keeps version 3.0.9 ($state)"
	Assert-Equal $(if (Test-Path -LiteralPath (Join-Path $device 'App\SelfX.exe')) { [IO.File]::ReadAllText((Join-Path $device 'App\SelfX.exe')) } else { 'missing' }) 'old starter' 'R3-R1: after a way back that failed at the service, the old SelfX.exe stays'
	# R3-R1: a way back that stopped after the first move back (App back, Config still in Old), then the next run.
	New-Interrupted 'AllIn'
	New-SelfXProtectedFolder -Path $work.Failed
	foreach ($name in 'App', 'Config') { Move-SelfXFolderWithRetry -From (Join-Path $device $name) -To (Join-Path $work.Failed $name) -Attempts 1 -DelaySeconds 0 }
	# The way back marks its phase before the first entry comes back (SelfX.Undo.json).
	[IO.File]::Move((Join-Path $work.Old 'SelfX.Update.json'), (Join-Path $work.Old 'SelfX.Undo.json'))
	Move-SelfXFolderWithRetry -From (Join-Path $work.Old 'App') -To (Join-Path $device 'App') -Attempts 1 -DelaySeconds 0
	$state = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
	Assert-Equal ((Test-Path -LiteralPath (Join-Path $device 'App\SelfX.exe')) -and (Test-Path -LiteralPath (Join-Path $device 'Config\Tool_Config.xml'))) $true "R3-R1: after a stop between the moves back, App and Config of the version of before are both there ($state)"
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3-R1: after a stop between the moves back, the version is 3.0.9'
	Assert-Equal (Get-WorkLeft) '' 'R3-R1: after a stop between the moves back, no work folder is left (nothing of the version of before in Failed)'
	# R3-N4: a way back that runs with a safe Done beside it (Done was created, then the check after creating it failed) and then fails at the
	# service: the next run must not take Done for a complete update.
	New-Interrupted 'Committed'
	$script:failRestore = $true
	$undo = try { $null = Undo-SelfXPayloadExchange -Work $work -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null; 'finished' } catch { 'failed' }
	$script:failRestore = $false
	Assert-Equal $undo 'failed' 'R3-N4: the way back with Done beside it fails at the service'
	$script:x.Clear()
	$state = Invoke-Restore
	Assert-Equal $state 'RolledBack' 'R3-N4: after a way back with Done beside it that failed, the next run finishes the way back (not Completed)'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3-N4: after a way back with Done beside it that failed, version 3.0.9 is in the install folder'
	Assert-Equal (Get-WorkLeft) '' 'R3-N4: after the second run no work folder is left'
	# R3-R2 review: the clean-up after a complete update stops at the first work folder it cannot remove, so Done stays while Old is there
	# (Old without Done would make the next run take the new version out again).
	New-Device
	$script:deleteFails = $work.Old
	$cleanup = Invoke-Update
	$script:deleteFails = ''
	Assert-Equal "$cleanup|$(Test-Path -LiteralPath $work.Old)|$(Test-Path -LiteralPath $work.Done)" "installed $packageCount|True|True" 'R3-R2 review: Old cannot be removed after a complete update: installed, Done stays beside Old'
	$script:x.Clear()
	Assert-Equal "$(Invoke-Restore)|$(Get-DeviceVersion)|$(Get-WorkLeft)|$($script:x.Count)" 'Completed|3.1.0||0' 'R3-R2 review: the next run finishes the clean-up (Completed), the new version stays, the service is not touched'
	# Interrupted before the first move of a new installation (Old empty): nothing comes back, nothing is installed.
	foreach ($path in @($device, $work.Stage, $work.Old, $work.Done, $work.Failed)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
	New-Item -ItemType Directory -Path $device | Out-Null
	New-SelfXProtectedFolder -Path $work.Stage
	Copy-SelfXPayload -PackageFolder $layoutPackage -InstallFolder $work.Stage
	New-SelfXProtectedFolder -Path $work.Old
	[IO.File]::WriteAllText((Join-Path $work.Old 'SelfX.Update.json'), ($savedNone | ConvertTo-Json))
	Move-SelfXFolderWithRetry -From (Join-Path $work.Stage 'App') -To (Join-Path $device 'App') -Attempts 1 -DelaySeconds 0
	$script:x.Clear()
	Assert-Equal (Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null) 'RolledBack' 'R3 interrupted new installation: undone'
	Assert-Equal @(Get-ChildItem -LiteralPath $device -Force).Count 0 'R3 interrupted new installation: the half new App is taken out'
	Assert-Equal ($script:x -contains 'RestoreService None ') $true 'R3 interrupted new installation: no service'
	# Old that is not safe (inherited rights, or a junction at its place) is never used: it is removed, the install folder stays as it is.
	foreach ($kind in @('Inherited', 'Junction')) {
		New-Device
		if ($kind -eq 'Inherited') { New-Item -ItemType Directory -Path (Join-Path $work.Old 'App') -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $work.Old 'App\SelfX.exe'), 'planted') }
		else { $null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$($work.Old)" "$outside" 2>&1 }
		$script:x.Clear()
		Assert-Equal (Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $steps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null) 'Discarded' "R3 unsafe Old ($kind): not used"
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'App\SelfX.exe'))) 'old starter' "R3 unsafe Old ($kind): nothing of it is moved into the install folder"
		Assert-Equal (Get-WorkLeft) '' "R3 unsafe Old ($kind): removed"
		Assert-Equal ($script:x.Count) 0 "R3 unsafe Old ($kind): the service is not touched"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf) $true "R3 unsafe Old ($kind): a junction is not followed"
	}
	# R3-R2: the state file is read with the rules of the installation; anything else is "unreadable" (never "no installation").
	$stateFolder = Join-Path $layoutRoot 'state'
	New-Item -ItemType Directory -Path $stateFolder -Force | Out-Null
	$signer = 'A' * 40
	foreach ($case in @(
			@(('{"Layout":"Current","Mode":"Signature","Signers":["' + $signer + '"],"DisplayVersion":"3.0.9"}'), ('True|Current|Signature|' + $signer + '|3.0.9')),
			@('{"Layout":"None","Mode":"","Signers":[],"DisplayVersion":""}', 'True|None|||'),
			@('{"Layout":"Old","Mode":"Hash","Signers":[],"DisplayVersion":""}', 'True|Old|Hash||'),
			@('{"Layout":"Current","Mode":"Signature","Signers":["bad"],"DisplayVersion":"3.0.9"}', 'False||||'),
			@('{"Layout":"Current","Mode":"Admin","DisplayVersion":"3.0.9"}', 'False||||'),
			@('{"Layout":"Current","Mode":"Hash","DisplayVersion":"3.0.9 | x"}', 'False||||'),
			@('{"Layout":"Former","Mode":"Hash","Signers":[],"DisplayVersion":"3.1.2"}', 'True|Former|Hash||3.1.2'),
			@('{"Layout":"former","Mode":"Hash","Signers":[],"DisplayVersion":"3.1.2"}', 'False||||'),
			@('{"Layout":"Other","Mode":"Hash","DisplayVersion":"3.0.9"}', 'False||||'),
			@('{"Installed":true,"Mode":"Hash","DisplayVersion":"3.0.9"}', 'False||||'),
			@('not json', 'False||||'),
			@('', 'False||||'))) {
		Remove-Item -Path (Join-Path $stateFolder '*') -Force -ErrorAction SilentlyContinue
		[IO.File]::WriteAllText((Join-Path $stateFolder 'SelfX.Update.json'), $case[0])
		$read = Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes
		Assert-Equal "$($read.Readable)|$($read.Layout)|$($read.Mode)|$(@($read.Signers) -join ',')|$($read.DisplayVersion)" $case[1] "R3-R2: state file '$($case[0])' is read as $($case[1])"
	}
	Remove-Item -Path (Join-Path $stateFolder '*') -Force
	Assert-Equal (Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes).Readable $false 'R3-R2: a missing state file is unreadable'
	Write-SelfXUpdateState -Path (Join-Path $stateFolder 'SelfX.Update.json') -State $savedOld
	$written = Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes
	Assert-Equal "$($written.Readable)|$($written.Layout)|$($written.Mode)|$($written.DisplayVersion)" 'True|Current|Hash|3.0.9' 'R3-R2: Write-SelfXUpdateState writes what Read-SelfXUpdateState reads'
	$refusal = try { Write-SelfXUpdateState -Path (Join-Path $stateFolder 'SelfX.Update.json') -State $savedNone; 'written' } catch { 'refused' }
	Assert-Equal $refusal 'refused' 'R3-R2: an existing state file is never overwritten'
	[IO.File]::WriteAllText((Join-Path $stateFolder 'SelfX.Undo.json'), '{"Layout":"None","Mode":"","Signers":[],"DisplayVersion":""}')
	Assert-Equal (Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes).Layout 'None' 'R3-R1: SelfX.Undo.json is read before SelfX.Update.json'
	Remove-Item -Path (Join-Path $stateFolder '*') -Force
	$bigText = '{"Layout":"Current","Mode":"Hash","Signers":[],"DisplayVersion":"3.0.9"}'
	[IO.File]::WriteAllText((Join-Path $stateFolder 'SelfX.Update.json'), $bigText + (' ' * ($maxBytes - $bigText.Length)))
	Assert-Equal (Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes).Readable $true 'R3-R10: a state file of exactly the limit is read'
	[IO.File]::WriteAllText((Join-Path $stateFolder 'SelfX.Update.json'), $bigText + (' ' * ($maxBytes - $bigText.Length + 1)))
	Assert-Equal (Read-SelfXUpdateState -Folder $stateFolder -MaxBytes $maxBytes).Readable $false 'R3-R10: a state file one byte over the limit is unreadable'
	Remove-Item -LiteralPath $stateFolder -Recurse -Force

	# R3-R1: a way back that fails in RestoreService leaves Old with SelfX.Undo.json (no Stage); the message says that the files are back.
	New-Device
	$script:fail = 'Service'; $script:failRestore = $true
	$first = Invoke-Update
	$script:fail = ''; $script:failRestore = $false
	Assert-Equal ($first -like '*the files of the version of before are back in the install folder*') $true "R3-R1: the message says the files are back ($first)"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $work.Old 'SelfX.Undo.json')) $true 'R3-R1: SelfX.Undo.json marks the phase'
	Assert-Equal (Test-Path -LiteralPath $work.Stage) $false 'R3-R1: Stage is removed also when the way back fails'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3-R1: the files of before are in the install folder'
	$script:x.Clear()
	Assert-Equal (Invoke-Restore) 'RolledBack' 'R3-R1: the next run finishes the way back'
	Assert-Equal (($script:x -join ';') -replace 'stage=\w+', 'stage') 'StopService stage;StopProcesses;Rights;Revert Hash 3.0.9;RestoreService Current 3.0.9' 'R3-R1: the next run repeats only Revert and RestoreService'
	Assert-Equal (Get-WorkLeft) '' 'R3-R1: after the second run no work folder is left'
	# A way back that fails already in phase 1 (an entry cannot be moved): Old keeps SelfX.Update.json and Stage stays for the next run.
	New-Device
	$script:fail = 'Service'
	$lockedNew = $null
	$stepsLock = $steps.Clone()
	$stepsLock.StopProcesses = { $script:x.Add('StopProcesses'); if ((Test-Path -LiteralPath (Join-Path $work.Old 'App')) -and -not $script:lockedNew) { $script:lockedNew = [IO.File]::Open((Join-Path $device 'App\SelfX.exe'), 'Open', 'Read', 'None') } }
	$script:lockedNew = $null
	try { $locked = try { $n = Invoke-SelfXPayloadExchange -PackageFolder $layoutPackage -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $stepsLock -Saved $savedOld -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 6>$null 3>$null; "installed $n" } catch { $_.Exception.Message } }
	finally { if ($script:lockedNew) { $script:lockedNew.Dispose() }; $script:fail = '' }
	Assert-Equal ($locked -like "*the version of before is kept in '*SelfX.UpdateOld'*") $true "R3-R1: a way back stopped in phase 1 says where the version of before is ($locked)"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $work.Old 'SelfX.Update.json')) $true 'R3-R1: phase 1 not finished: SelfX.Update.json stays'
	Assert-Equal (Test-Path -LiteralPath $work.Stage) $true 'R3-R1: phase 1 not finished: Stage stays for the next run'
	$script:x.Clear()
	Assert-Equal (Invoke-Restore) 'RolledBack' 'R3-R1: the next run puts the version of before back'
	Assert-Equal (Get-DeviceVersion) '3.0.9' 'R3-R1: after phase 1 was repeated the version is 3.0.9'
	Assert-Equal (Get-WorkLeft) '' 'R3-R1: after phase 1 was repeated no work folder is left'

	# R3-R2: Old with the content of before and a state file that is empty, missing or no JSON: the files come back, the steps get "unreadable".
	$stepsSpy = $steps.Clone()
	$stepsSpy.Revert = { param($Saved) $script:x.Add("Revert readable=$($Saved.Readable)") }
	$stepsSpy.RestoreService = { param($Saved) $script:x.Add("RestoreService readable=$($Saved.Readable) $(Get-DeviceVersion)") }
	foreach ($kind in @('Empty', 'Missing', 'NotJson')) {
		New-Interrupted 'AllIn'
		Remove-Item -LiteralPath (Join-Path $work.Old 'SelfX.Update.json') -Force
		if ($kind -eq 'Empty') { [IO.File]::WriteAllText((Join-Path $work.Old 'SelfX.Update.json'), '') }
		if ($kind -eq 'NotJson') { [IO.File]::WriteAllText((Join-Path $work.Old 'SelfX.Update.json'), 'not json') }
		$script:x.Clear()
		$state = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $stepsSpy -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
		Assert-Equal $state 'RolledBack' "R3-R2 state file ${kind}: put back"
		Assert-Equal (Get-DeviceVersion) '3.0.9' "R3-R2 state file ${kind}: the files of before are back"
		Assert-Equal (($script:x -join ';') -replace 'stage=\w+', 'stage') 'StopService stage;StopProcesses;Rights;Revert readable=False;RestoreService readable=False 3.0.9' "R3-R2 state file ${kind}: Revert and RestoreService get an unreadable state (they decide from the files)"
		Assert-Equal (Get-WorkLeft) '' "R3-R2 state file ${kind}: no work folder is left"
	}

	# R3-R9 / R3-R16: states that were missing: Failed as a rest, Done and Old together, Old writable for users, a link below Old, Done as a junction.
	New-Device
	New-SelfXProtectedFolder -Path $work.Failed
	[IO.File]::WriteAllText((Join-Path $work.Failed 'left.txt'), 'left')
	Assert-Equal (Invoke-Restore) 'Clean' 'R3-R9: Failed as a rest: removed'
	Assert-Equal (Get-WorkLeft) '' 'R3-R9: Failed as a rest: no work folder is left'
	New-Interrupted 'Committed'
	$script:x.Clear()
	Assert-Equal (Invoke-Restore) 'Completed' 'R3-R6: Done and Old together: the new version counts'
	Assert-Equal (Get-DeviceVersion) '3.1.0' 'R3-R6: Done and Old together: the new version stays'
	Assert-Equal $script:x.Count 0 'R3-R6: Done and Old together: no way back, the service is not touched'
	Assert-Equal (Get-WorkLeft) '' 'R3-R6: Done and Old together: Old, Stage and Done are removed'
	foreach ($kind in @('UsersWrite', 'LinkBelow')) {
		New-Device
		New-SelfXProtectedFolder -Path $work.Old
		New-Item -ItemType Directory -Path (Join-Path $work.Old 'App') | Out-Null
		[IO.File]::WriteAllText((Join-Path $work.Old 'App\SelfX.exe'), 'planted')
		if ($kind -eq 'UsersWrite') { $null = & (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $work.Old /grant '*S-1-5-32-545:(OI)(CI)M' }
		else { $null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$(Join-Path $work.Old 'App\Linked')" "$outside" 2>&1 }
		$script:x.Clear()
		Assert-Equal (Invoke-Restore) 'Discarded' "R3-R9 Old ($kind): not used"
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'App\SelfX.exe'))) 'old starter' "R3-R9 Old ($kind): nothing of it is moved into the install folder"
		Assert-Equal (Get-WorkLeft) '' "R3-R9 Old ($kind): removed"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf) $true "R3-R9 Old ($kind): a junction below it is not followed"
	}
	foreach ($withOld in @($false, $true)) {
		if ($withOld) { New-Interrupted 'AllIn' } else { New-Device }
		$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$($work.Done)" "$outside" 2>&1
		$script:x.Clear()
		$expected = $(if ($withOld) { 'RolledBack' } else { 'Clean' })
		Assert-Equal (Invoke-Restore) $expected "R3-R6: Done as a junction (Old: $withOld) is no mark: $expected"
		Assert-Equal (Get-DeviceVersion) '3.0.9' "R3-R6: Done as a junction (Old: $withOld): the version of before is installed"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf) $true "R3-R6: Done as a junction (Old: $withOld): not followed"
		Assert-Equal (Get-WorkLeft) '' "R3-R6: Done as a junction (Old: $withOld): no work folder is left"
	}
	# Z4: Done as a file or with inherited rights (no Old) is no mark either: removed, nothing else happens.
	foreach ($kind in @('File', 'Inherited')) {
		New-Device
		if ($kind -eq 'File') { [IO.File]::WriteAllText($work.Done, 'planted') } else { New-Item -ItemType Directory -Path $work.Done | Out-Null }
		$script:x.Clear()
		Assert-Equal (Invoke-Restore) 'Clean' "Z4: Done as $kind without Old is no mark: Clean"
		Assert-Equal "$(Get-DeviceVersion)|$(Get-WorkLeft)|$($script:x.Count)" '3.0.9||0' "Z4: Done as ${kind}: removed, the installation and the service are not touched"
	}
	# Z10 as the start state: Old with the content of before and an empty SelfX.Undo.json (phase 1 was finished with a missing state file).
	New-Interrupted 'AllIn'
	New-SelfXProtectedFolder -Path $work.Failed
	foreach ($name in 'App', 'Config') { Move-SelfXFolderWithRetry -From (Join-Path $device $name) -To (Join-Path $work.Failed $name) -Attempts 1 -DelaySeconds 0 }
	Remove-Item -LiteralPath (Join-Path $work.Old 'SelfX.Update.json') -Force
	[IO.File]::WriteAllText((Join-Path $work.Old 'SelfX.Undo.json'), '')
	$script:x.Clear()
	$state = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $stepsSpy -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
	Assert-Equal "$state|$(Get-DeviceVersion)|$(Get-WorkLeft)" 'RolledBack|3.0.9|' 'Z10: Old with an empty SelfX.Undo.json: the rest comes back, no work folder is left'
	Assert-Equal (($script:x -join ';') -replace 'stage=\w+', 'stage') 'StopService stage;StopProcesses;Rights;Revert readable=False;RestoreService readable=False 3.0.9' 'Z10: Revert and RestoreService get an unreadable state'
	# R3-R16: a junction below a work folder is reported without reading anything behind it (the target cannot be listed by the test account).
	$denied = Join-Path $layoutRoot 'denied'
	New-Item -ItemType Directory -Path $denied -Force | Out-Null
	foreach ($i in 1..50) { [IO.File]::WriteAllText((Join-Path $denied "f$i.txt"), 'x') }
	$null = & (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $denied /deny "*$($meSid):(RD)"
	New-SelfXProtectedFolder -Path $work.Stage
	New-Item -ItemType Directory -Path (Join-Path $work.Stage 'App') | Out-Null
	$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$(Join-Path $work.Stage 'App\Behind')" "$denied" 2>&1
	$reason = try { Test-SelfXWorkFolderSafe -Path $work.Stage } catch { "error: $($_.Exception.Message)" }
	Assert-Equal $reason 'App\Behind in it is a junction or a link' "R3-R16 ($($PSVersionTable.PSEdition)): a junction below the work folder is reported, nothing behind it is read"
	Remove-Item -LiteralPath $work.Stage -Recurse -Force
	$null = & (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $denied /remove:d "*$meSid"
	Remove-Item -LiteralPath $denied -Recurse -Force

	# R3-R7: after an interrupted update the trust mode of the state of before is compared with the package (read only).
	foreach ($case in @(@('Hash', 'Signature', 'Hash'), @('Signature', 'Signature', 'refused'), @('Unreadable', 'Signature', 'refused'))) {
		New-Interrupted 'AllIn'
		Remove-Item -LiteralPath (Join-Path $work.Old 'SelfX.Update.json') -Force
		if ($case[0] -eq 'Unreadable') { [IO.File]::WriteAllText((Join-Path $work.Old 'SelfX.Update.json'), 'not json') }
		else { Write-SelfXUpdateState -Path (Join-Path $work.Old 'SelfX.Update.json') -State ([pscustomobject]@{ Layout = 'Current'; Mode = $case[0]; Signers = $(if ($case[0] -eq 'Signature') { @($signer) } else { @() }); DisplayVersion = '3.0.9' }) }
		# The anchor of the device is the one of the interrupted run ($case[1]); the package comes without -TrustedSigner and without -AllowHashMode.
		$interrupted = Get-SelfXInterruptedTrustMode -InstallFolder $device -MaxBytes $maxBytes
		$installedMode = $(if ($null -ne $interrupted) { $interrupted.Mode } else { $case[1] })
		$mode = try { Resolve-SelfXTrustMode -InstalledMode $installedMode -SignatureRequested $false -AllowHashMode $false } catch { 'refused' }
		Assert-Equal $mode $case[2] "R3-R7: state of before $($case[0]), anchor $($case[1]), package without -TrustedSigner: $($case[2])"
		$null = Invoke-Restore
	}
	New-Interrupted 'Committed'
	Assert-Equal ($null -eq (Get-SelfXInterruptedTrustMode -InstallFolder $device -MaxBytes $maxBytes)) $true 'R3-R7: with Done the anchor of the device counts'
	$null = Invoke-Restore

	# --- R3-R4: the real steps (Install-SelfXRegistration, Restore-SelfXRegistration, Restore-SelfXService, Set-SelfXServiceRegistration,
	# Remove-SelfXService, Start-SelfXServiceOfPath, Test-SelfXTrayRestart). The commands of Windows are replaced by functions of this test:
	# the service is a table in memory, the registry is a test key below HKCU, the shortcuts go into the temporary folder. Nothing on the device.
	foreach ($name in 'Invoke-SelfXServiceTool', 'Get-SelfXServiceStatus', 'Stop-SelfXService', 'Remove-SelfXService', 'Set-SelfXServiceRegistration', 'Start-SelfXServiceOfPath', 'Set-SelfXTrayRunEntry', 'Test-SelfXTrayWanted', 'Install-SelfXRegistration', 'Restore-SelfXRegistration', 'Restore-SelfXService', 'Write-SelfXShortcut', 'Get-SelfXPrivateRoot', 'Test-SelfXTrayRestart', 'Get-SelfXInstallTimeSettings', 'Read-SelfXXmlFile', 'Resolve-SelfXInstalledImage', 'Remove-SelfXOwnShortcut', 'Remove-SelfXLegacyShortcut') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	$svc = @{}
	function Reset-Svc([string]$Path = '', [string]$Status = 'Running') { $script:svc = @{ Exists = ($Path -ne ''); Path = $Path; Status = $Status; Stays = $false; PrivList = $false; Account = 'LocalSystem'; Type = 16; NewFails = $false; StartFails = $false; ChangeFails = $false; ChangeIgnored = $false; PrivStays = $false; StopReads = 0; Reads = 0; Log = (New-Object System.Collections.Generic.List[string]) } }
	# R6b-R12: StopReads = reads of the state until a stop takes effect (0 at once, -1 never).
	function Get-Service { [CmdletBinding()] param([string]$Name) if ($script:svc.Exists) { $script:svc.Reads++; if ($script:svc.Status -eq 'StopPending' -and $script:svc.StopReads -ge 0 -and $script:svc.Reads -gt $script:svc.StopReads) { $script:svc.Status = 'Stopped' }; return [pscustomobject]@{ Name = $Name; Status = $script:svc.Status } } }
	function Stop-Service { [CmdletBinding()] param([string]$Name, [switch]$Force, [switch]$NoWait) $script:svc.Log.Add($(if ($NoWait) { 'Stop' } else { 'Stop without a limit' })); if ($script:svc.StopReads -eq 0) { $script:svc.Status = 'Stopped' } else { $script:svc.Status = 'StopPending'; $script:svc.Reads = 0 } }
	function Start-Service { [CmdletBinding()] param([string]$Name) $script:svc.Log.Add('Start'); if ($script:svc.StartFails) { throw 'Start-Service failed (test)' }; $script:svc.Status = 'Running' }
	function Set-Service { [CmdletBinding()] param([string]$Name, [string]$DisplayName, [string]$StartupType) $script:svc.Log.Add("Set $DisplayName $StartupType") }
	function New-Service { [CmdletBinding()] param([string]$Name, [string]$DisplayName, [string]$BinaryPathName, [string]$StartupType) $script:svc.Log.Add("New $BinaryPathName"); if ($script:svc.NewFails -or $script:svc.Exists) { throw 'New-Service failed (test)' }; $script:svc.Exists = $true; $script:svc.Path = $BinaryPathName; $script:svc.Status = 'Stopped'; $script:svc.PrivList = $false; $script:svc.Account = 'LocalSystem'; $script:svc.Type = 16; [pscustomobject]@{ Name = $Name } }
	function Invoke-SelfXServiceTool { param([string[]]$Arguments) $script:svc.Log.Add("sc $($Arguments[0])"); if ($Arguments[0] -eq 'delete' -and -not $script:svc.Stays) { $script:svc.Exists = $false; $script:svc.Path = '' }; return [pscustomobject]@{ ExitCode = 0; Output = '' } }
	function Get-SelfXServiceConfig { param([string]$Name) if ($script:svc.Exists) { return [pscustomobject]@{ Path = $script:svc.Path; Account = $script:svc.Account; Type = $script:svc.Type } } return $null }
	function Test-SelfXServicePrivilegeList { param([string]$Name) return [bool]$script:svc.PrivList }
	function Set-SelfXServicePrivileges { param([string]$Name, [string]$Mode) $script:svc.Log.Add("Privileges $Mode"); if ($Mode -eq 'Restricted') { $script:svc.PrivList = $true }; return $Mode }
	# F33: the in-place change of a registered service (ChangeFails: it throws; ChangeIgnored: it returns without a change) and the removal of
	# the privilege list (PrivStays: the list is still there afterwards).
	function Set-SelfXServiceConfig { param([string]$Name, [string]$BinaryPathName) $script:svc.Log.Add("Change $BinaryPathName"); if ($script:svc.ChangeFails) { throw 'Win32_Service.Change failed (test)' }; if (-not $script:svc.ChangeIgnored) { $script:svc.Path = $BinaryPathName; $script:svc.Account = 'LocalSystem'; $script:svc.Type = 16 } }
	function Remove-SelfXServicePrivilegeList { param([string]$Name) $script:svc.Log.Add('Remove privilege list'); if (-not $script:svc.PrivStays) { $script:svc.PrivList = $false } }
	function Start-Sleep { [CmdletBinding()] param([int]$Seconds) }
	function Initialize-SelfXEventLog { $script:svc.Log.Add('EventLog'); return 'ok' }
	function Set-SelfXTrustAnchor { param([string]$Mode, [string[]]$Signers) $script:svc.Log.Add("Anchor $Mode") }
	function Set-SelfXDiagnosticsKey { $script:svc.Log.Add('Diagnostics'); return 'unchanged' }
	# F9: the service key (tested in 11c); no entry in the log, so the expected logs of these cases stay as they were.
	function Set-SelfXServiceKey { return 'unchanged' }
	$testKey = 'HKCU:\Software\SelfXTestR3R'
	$uninstallTest = "$testKey\Uninstall"
	$runTest = "$testKey\Run"
	function Reset-Keys { if (Test-Path -LiteralPath $testKey) { Remove-Item -LiteralPath $testKey -Recurse -Force }; New-Item -Path $runTest -Force | Out-Null }
	$shortcutFolder = Join-Path $layoutRoot 'shortcuts'
	$PSDefaultParameterValues['New-SelfXPrivateFolder:FullControlSids'] = $privateSids
	New-Item -ItemType Directory -Path $shortcutFolder -Force | Out-Null
	$exe = Join-Path $device 'App\SelfXService.exe'
	$quoted = '"' + $exe + '"'
	function Get-Log { return ($script:svc.Log -join ';') }

	# R6b-R12: Stop-SelfXService sends the stop without waiting and waits a limited time; a service that does not stop is 1618.
	Reset-Svc $quoted
	$script:SelfXTransientFailure = $false
	Stop-SelfXService -Name 'SelfXService' -StopSeconds 3
	Assert-Equal "$(Get-Log) $($script:svc.Status) $(Get-SelfXFailureExitCode)" 'Stop Stopped 1' 'R6b-R12: a service that stops at once: stop without waiting, no failure'
	Reset-Svc $quoted
	$script:svc.StopReads = 2
	Stop-SelfXService -Name 'SelfXService' -StopSeconds 3
	Assert-Equal "$($script:svc.Status) $(Get-SelfXFailureExitCode)" 'Stopped 1' 'R6b-R12: a service that stops within the limit: no failure'
	Reset-Svc $quoted
	$script:svc.StopReads = -1
	$stopError = ''
	try { Stop-SelfXService -Name 'SelfXService' -StopSeconds 3 } catch { $stopError = $_.Exception.Message }
	Assert-Equal "$($stopError -like '*did not stop within 3 seconds (state StopPending)*') $(Get-SelfXFailureExitCode) $($script:svc.Reads)" 'True 1618 4' 'R6b-R12: a service that hangs in its stop ends the step after the limit with 1618 (one read a second and a last read)'
	Reset-Svc $quoted 'Stopped'
	$script:SelfXTransientFailure = $false
	Stop-SelfXService -Name 'SelfXService' -StopSeconds 3
	Assert-Equal "$(Get-Log) $(Get-SelfXFailureExitCode)" ' 1' 'R6b-R12: a stopped service gets no stop'
	Reset-Svc ''
	Stop-SelfXService -Name 'SelfXService' -StopSeconds 3
	Assert-Equal "$(Get-Log) $(Get-SelfXFailureExitCode)" ' 1' 'R6b-R12: no service, nothing to stop'
	$script:SelfXTransientFailure = $false

	# Set-SelfXServiceRegistration: same path (case ignored) keeps the service; F33: another path changes the registered service in place and never
	# deletes it (a handle that a user holds on it would keep a deleted service marked for deletion); Default after Restricted removes the privilege
	# list; a change or a removal that fails or does not hold stops the step before the start, and the service of before stays registered.
	function Get-SvcCalls([string[]]$Names) { return @($script:svc.Log | Where-Object { $Names -contains $_ -or "$_" -like 'New *' }).Count }
	Reset-Svc $quoted.ToUpperInvariant()
	$null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null
	Assert-Equal (Get-Log) 'Stop;Set SelfX Service Automatic;sc description;sc failure;Privileges Restricted;Start' 'R3-R5: same path: the service stays registered (no delete, no New-Service)'
	Reset-Svc '"C:\Program Files\SelfXService\SelfXService.exe"'
	$lines = @(Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null)
	Assert-Equal (Get-Log) "Stop;Change $quoted;Set SelfX Service Automatic;sc description;sc failure;Privileges Restricted;Start" 'F33: another path: changed in place (no delete, no New-Service)'
	Assert-Equal "$($lines -contains 'Service SelfXService changed in place (another path).')|$($script:svc.Path)|$($script:svc.Status)" "True|$quoted|Running" 'F33: another path: the log line says so, the service points to App and runs'
	Reset-Svc ''
	$null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null
	Assert-Equal (Get-Log) "New $quoted;sc description;sc failure;Privileges Restricted;Start" 'R3-R5: no service: registered'
	# F33: a program holds a handle to the service (Stays: a delete would leave it registered, marked for deletion): it is changed in place and runs.
	Reset-Svc '"C:\Other\SelfXService.exe"'; $script:svc.Stays = $true
	$refusal = try { $null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 2 3>$null; 'done' } catch { $_.Exception.Message }
	Assert-Equal "$refusal|$(Get-SvcCalls @('sc delete'))|$($script:svc.Path)|$($script:svc.Status)" "done|0|$quoted|Running" "F33: a service held open by another program is changed in place and runs ($refusal)"
	# F33: the change fails: the step stops, nothing is deleted or registered, the service of before stays registered with its path.
	Reset-Svc '"C:\Other\SelfXService.exe"'; $script:svc.ChangeFails = $true
	$refusal = try { $null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null; 'done' } catch { $_.Exception.Message }
	Assert-Equal "$refusal|$(Get-SvcCalls @('sc delete', 'Start'))|$($script:svc.Exists)|$($script:svc.Path)" 'Win32_Service.Change failed (test)|0|True|"C:\Other\SelfXService.exe"' 'F33: a change that fails stops the step; the service of before stays registered, nothing is deleted'
	# F33: the change returns, but the service still differs (read again): the step stops before the start (fail closed).
	Reset-Svc '"C:\Other\SelfXService.exe"'; $script:svc.ChangeIgnored = $true
	$refusal = try { $null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null; 'done' } catch { $_.Exception.Message }
	Assert-Equal "$($refusal -like 'The service SelfXService was changed, but it does not point to*')|$(Get-SvcCalls @('sc delete', 'Start'))" 'True|0' "F33: a change that does not hold stops the step before the start ($refusal)"
	# R3-R10: Remove-SelfXService (way back without an installation before): a service that stays registered after the wait stops the step.
	Reset-Svc '"C:\Other\SelfXService.exe"'; $script:svc.Stays = $true
	$refusal = try { Remove-SelfXService -Name 'SelfXService' -WaitSeconds 2; 'done' } catch { $_.Exception.Message }
	Assert-Equal ($refusal -like 'The service SelfXService is still registered 2 seconds after it was deleted*') $true "R3-R10: a service that stays registered after the wait stops the step ($refusal)"
	Reset-Svc $quoted; $script:svc.PrivList = $true
	$lines = @(Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Default' -WaitSeconds 1 3>$null)
	Assert-Equal "$(Get-Log)|$($script:svc.PrivList)" 'Stop;Remove privilege list;Set SelfX Service Automatic;sc description;sc failure;Privileges Default;Start|False' 'F33: Restricted -> Default: the privilege list is removed, the service is not deleted'
	Assert-Equal ($lines -contains 'Service SelfXService: list of required privileges removed (Service_Privileges = Default).') $true 'F33: Restricted -> Default: the log line says so'
	Reset-Svc $quoted; $script:svc.PrivList = $true; $script:svc.PrivStays = $true
	$refusal = try { $null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Default' -WaitSeconds 1 3>$null; 'done' } catch { $_.Exception.Message }
	Assert-Equal "$($refusal -like 'The list of required privileges of the service SelfXService is still set*')|$(Get-SvcCalls @('sc delete', 'Start'))" 'True|0' "F33: a privilege list that stays stops the step before the start ($refusal)"
	Reset-Svc '"C:\Program Files\SelfXService\SelfXService.exe"'; $script:svc.PrivList = $true
	$null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Default' -WaitSeconds 1 3>$null
	Assert-Equal "$(Get-Log)|$($script:svc.PrivList)" "Stop;Change $quoted;Remove privilege list;Set SelfX Service Automatic;sc description;sc failure;Privileges Default;Start|False" 'F33: another path and Restricted -> Default: changed in place, then the privilege list is removed'
	Reset-Svc $quoted; $script:svc.PrivList = $false
	$null = Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Default' -WaitSeconds 1 3>$null
	Assert-Equal ((Get-Log) -like 'Stop;Set SelfX Service Automatic;*') $true 'R3-R5: Default without a privilege list: kept'
	# R3-N2: a kept service must run as LocalSystem in its own process; another account, another type or a value that cannot be read
	# changes it in place (F33; fail closed), and the log line names the reason without the name of the account.
	foreach ($case in @(@('LocalSystem', 16, 'kept'), @('localsystem', 16, 'kept'), @('.\svcuser', 16, 'another account'), @('NT AUTHORITY\NetworkService', 16, 'another account'), @('', 16, 'another account'), @('LocalSystem', 32, 'another type'), @('LocalSystem', 272, 'another type'), @('LocalSystem', -1, 'another type'))) {
		Reset-Svc $quoted; $script:svc.Account = $case[0]; $script:svc.Type = $case[1]
		$lines = @(Set-SelfXServiceRegistration -Name 'SelfXService' -DisplayName 'SelfX Service' -ServiceExe $exe -PrivilegeMode 'Restricted' -WaitSeconds 1 3>$null)
		if ($case[2] -eq 'kept') {
			Assert-Equal (Get-Log) 'Stop;Set SelfX Service Automatic;sc description;sc failure;Privileges Restricted;Start' "R3-N2: account '$($case[0])', type $($case[1]): kept"
		}
		else {
			Assert-Equal (Get-Log) "Stop;Change $quoted;Set SelfX Service Automatic;sc description;sc failure;Privileges Restricted;Start" "R3-N2: account '$($case[0])', type $($case[1]): changed in place (F33: no delete)"
			Assert-Equal ($lines -contains "Service SelfXService changed in place ($($case[2]))." ) $true "R3-N2: account '$($case[0])', type $($case[1]): the log line says $($case[2])"
			Assert-Equal "$($script:svc.Account)|$($script:svc.Type)" 'LocalSystem|16' "R3-N2: account '$($case[0])', type $($case[1]): LocalSystem, own process afterwards"
			if ($case[0] -ne '') { Assert-Equal (@($lines | Where-Object { "$_" -like "*$($case[0])*" -and $case[0] -ne 'LocalSystem' }).Count) 0 "R3-N2: account '$($case[0])': the log line does not name the account" }
		}
	}

	# Restore-SelfXRegistration (Revert): readable state writes the anchor and the version; Layout None removes the entry; unreadable changes nothing. Twice.
	foreach ($round in 1, 2) {
		Reset-Keys; New-Item -Path $uninstallTest -Force | Out-Null; Set-ItemProperty -Path $uninstallTest -Name DisplayVersion -Value '3.1.0'
		Reset-Svc $quoted
		$null = Restore-SelfXRegistration -Saved ([pscustomobject]@{ Readable = $true; Layout = 'Current'; Mode = 'Hash'; Signers = @(); DisplayVersion = '3.0.9' }) -UninstallKey $uninstallTest
		$null = Restore-SelfXRegistration -Saved ([pscustomobject]@{ Readable = $true; Layout = 'Current'; Mode = 'Hash'; Signers = @(); DisplayVersion = '3.0.9' }) -UninstallKey $uninstallTest
		Assert-Equal "$(Get-Log)|$((Get-ItemProperty -Path $uninstallTest).DisplayVersion)" 'Anchor Hash;Anchor Hash|3.0.9' "R3-R4 Revert, round ${round}: anchor and version of before, twice without harm"
		Reset-Svc $quoted
		$null = Restore-SelfXRegistration -Saved ([pscustomobject]@{ Readable = $false; Layout = ''; Mode = ''; Signers = @(); DisplayVersion = '' }) -UninstallKey $uninstallTest 3>$null
		Assert-Equal "$(Get-Log)|$(Test-Path -LiteralPath $uninstallTest)" '|True' "R3-R2 Revert, round ${round}: unreadable state: no anchor written, the entry in Apps & Features is kept"
		$null = Restore-SelfXRegistration -Saved ([pscustomobject]@{ Readable = $true; Layout = 'None'; Mode = ''; Signers = @(); DisplayVersion = '' }) -UninstallKey $uninstallTest
		$null = Restore-SelfXRegistration -Saved ([pscustomobject]@{ Readable = $true; Layout = 'None'; Mode = ''; Signers = @(); DisplayVersion = '' }) -UninstallKey $uninstallTest
		Assert-Equal (Test-Path -LiteralPath $uninstallTest) $false "R3-R4 Revert, round ${round}: no installation before: the entry is removed, twice without harm"
	}

	# Restore-SelfXService (RestoreService), each twice.
	$readCurrent = [pscustomobject]@{ Readable = $true; Layout = 'Current'; Mode = 'Hash'; Signers = @(); DisplayVersion = '3.0.9' }
	$readNone = [pscustomobject]@{ Readable = $true; Layout = 'None'; Mode = ''; Signers = @(); DisplayVersion = '' }
	$readOld = [pscustomobject]@{ Readable = $true; Layout = 'Old'; Mode = 'Hash'; Signers = @(); DisplayVersion = '' }
	$unreadable = [pscustomobject]@{ Readable = $false; Layout = ''; Mode = ''; Signers = @(); DisplayVersion = '' }
	function Invoke-RestoreService($Saved, [string]$Kind = 'Client') { return "$(Restore-SelfXService -Saved $Saved -ServiceName 'SelfXService' -ServiceDisplayName 'SelfX Service' -InstallFolder $device -WaitSeconds 1 -WindowsKind $Kind -RunKey $runTest 3>$null)" }
	New-Device
	[IO.File]::WriteAllText($exe, 'old service')
	[IO.File]::WriteAllText((Join-Path $device 'Config\Tool_Config.xml'), '<GUI_Config><Show_Tray_Icon>False</Show_Tray_Icon><Service_Privileges>Default</Service_Privileges></GUI_Config>')
	foreach ($case in @(@('Current', $readCurrent), @('unreadable state, App\SelfXService.exe there', $unreadable))) {
		Reset-Keys; Set-ItemProperty -Path $runTest -Name 'SelfXTray' -Value 'x'
		Reset-Svc ''
		$null = Invoke-RestoreService $case[1]; $null = Invoke-RestoreService $case[1]
		Assert-Equal "$($script:svc.Exists)|$($script:svc.Path)|$($script:svc.Status)" "True|$quoted|Running" "R3-R4 RestoreService ($($case[0])): the service of App is registered and runs (twice without harm)"
		Assert-Equal ((Get-Log) -like '*Privileges Default*') $true "R3-R4 RestoreService ($($case[0])): the privileges come from Tool_Config.xml of before"
		Assert-Equal ([bool](Get-ItemProperty -Path $runTest -Name 'SelfXTray' -ErrorAction SilentlyContinue)) $false "R3-R4 RestoreService ($($case[0])): Show_Tray_Icon of before (False) is applied"
	}
	# R5b (T2): on Windows Server the Run entry of the version of before only with TerminalServer_Tray = On; Windows 11 is unchanged.
	# Fields: kind, Show_Tray_Icon, TerminalServer_Tray, expected entry.
	foreach ($case in @(@('Server', 'True', '', $false), @('Server', 'True', 'Off', $false), @('Server', 'True', 'On', $true), @('Server', 'True', 'on', $true), @('Server', 'True', 'Yes', $false),
		@('Server', 'False', 'On', $false), @('Client', 'True', '', $true), @('Client', 'True', 'Off', $true), @('Client', 'False', 'On', $false))) {
		[IO.File]::WriteAllText((Join-Path $device 'Config\Tool_Config.xml'), "<GUI_Config><Show_Tray_Icon>$($case[1])</Show_Tray_Icon><TerminalServer_Tray>$($case[2])</TerminalServer_Tray></GUI_Config>")
		Reset-Keys; Set-ItemProperty -Path $runTest -Name 'SelfXTray' -Value 'x'
		Reset-Svc ''
		$null = Invoke-RestoreService $readCurrent $case[0]; $null = Invoke-RestoreService $readCurrent $case[0]
		Assert-Equal ([bool](Get-ItemProperty -Path $runTest -Name 'SelfXTray' -ErrorAction SilentlyContinue)) $case[3] "R5b RestoreService ($($case[0]), Show_Tray_Icon $($case[1]), TerminalServer_Tray '$($case[2])'): Run entry $(if ($case[3]) { 'set' } else { 'removed' }) (twice without harm)"
	}
	[IO.File]::WriteAllText((Join-Path $device 'Config\Tool_Config.xml'), '<GUI_Config><broken')
	Reset-Keys; Set-ItemProperty -Path $runTest -Name 'SelfXTray' -Value 'x'
	Reset-Svc $quoted 'Stopped'
	$null = Invoke-RestoreService $readCurrent
	Assert-Equal "$($script:svc.Status)|$((Get-Log) -like '*Privileges Restricted*')|$([bool](Get-ItemProperty -Path $runTest -Name 'SelfXTray' -ErrorAction SilentlyContinue))" 'Running|True|True' 'R3-R4 RestoreService (Tool_Config.xml unreadable): Restricted, the service runs, the Run entry is not changed'
	Reset-Keys; Set-ItemProperty -Path $runTest -Name 'SelfXTray' -Value 'x'
	Reset-Svc $quoted
	$null = Invoke-RestoreService $readNone; $null = Invoke-RestoreService $readNone
	Assert-Equal "$($script:svc.Exists)|$([bool](Get-ItemProperty -Path $runTest -Name 'SelfXTray' -ErrorAction SilentlyContinue))" 'False|False' 'R3-R4 RestoreService (no installation before): no service, no Run entry (twice without harm)'
	# Without App\SelfXService.exe (a version before 3.1.0, or an unreadable state): the registration is never changed; started only when its program exists.
	Remove-Item -LiteralPath $exe -Force
	$oldExe = Join-Path $device 'SelfXService.exe'
	[IO.File]::WriteAllText($oldExe, 'old layout service')
	foreach ($case in @(@('Old', $readOld), @('unreadable', $unreadable), @('Current without SelfXService.exe', $readCurrent))) {
		Reset-Svc ('"' + $oldExe + '"') 'Stopped'
		$line = Invoke-RestoreService $case[1]; $null = Invoke-RestoreService $case[1]
		Assert-Equal "$($script:svc.Exists)|$($script:svc.Path)|$($script:svc.Status)|$((Get-Log) -match 'New|delete|Set ')" ("True|`"$oldExe`"|Running|False") "R3-R3 RestoreService ($($case[0])): the registered service of before is started, never deleted or changed ($line)"
		Reset-Svc '"C:\Missing\SelfXService.exe"' 'Stopped'
		$null = Invoke-RestoreService $case[1]
		Assert-Equal "$($script:svc.Exists)|$($script:svc.Status)" 'True|Stopped' "R3-R3 RestoreService ($($case[0])): a service whose program is missing is not started and not deleted"
	}
	Remove-Item -LiteralPath $oldExe -Force

	# Test-SelfXTrayRestart: all 16 combinations.
	foreach ($bits in 0..15) {
		$e = [bool]($bits -band 1); $p = [bool]($bits -band 2); $l = [bool]($bits -band 4); $r = [bool]($bits -band 8)
		Assert-Equal (Test-SelfXTrayRestart -Exchanged $e -ProcessesStopped $p -LauncherPresent $l -RunEntryPresent $r) (($e -or $p) -and $l -and $r) "R3-R4 tray restart: exchanged=$e stopped=$p launcher=$l run=$r"
	}

	# The cases of the exchange once more with the real steps (only the commands of Windows replaced).
	$installToolConfig = Read-SelfXXmlFile -Path (Join-Path $layoutPackage 'Config\Tool_Config.xml')
	$realSteps = @{
		StopService = { Stop-SelfXService -Name 'SelfXService' }
		StopProcesses = { $script:x.Add('StopProcesses'); $staged = Join-Path $work.Stage 'App\SelfX.exe'; if (($script:fail -eq 'Verify') -and (Test-Path -LiteralPath $staged)) { [IO.File]::AppendAllText($staged, 'changed') } }
		StartService = { If(Get-Service -Name 'SelfXService' -ErrorAction SilentlyContinue) { Start-Service -Name 'SelfXService' } }
		Apply = { Install-SelfXRegistration -ServiceName 'SelfXService' -ServiceDisplayName 'SelfX Service' -InstallFolder $device -TrustMode 'Hash' -ToolVersion '3.1.0' -ToolConfig $installToolConfig -UninstallKey $uninstallTest -PowerShellExe 'powershell.exe' -LegacyShortcutName ('SelfX (Self ' + 'fix)') -WaitSeconds 1 -RunKey $runTest -DesktopFolder $shortcutFolder -StartMenuFolder $shortcutFolder }
		Revert = { param($Saved) Restore-SelfXRegistration -Saved $Saved -UninstallKey $uninstallTest }
		RestoreService = { param($Saved) Restore-SelfXService -Saved $Saved -ServiceName 'SelfXService' -ServiceDisplayName 'SelfX Service' -InstallFolder $device -WaitSeconds 1 -RunKey $runTest }
		ServiceStatus = { Get-SelfXServiceStatus -Name 'SelfXService' }
	}
	function Invoke-RealUpdate([object]$Saved = $savedOld) {
		try { $n = Invoke-SelfXPayloadExchange -PackageFolder $layoutPackage -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $realSteps -Saved $Saved -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 6>$null 3>$null; return "installed $n" }
		catch { return "refused: $($_.Exception.Message)" }
	}
	function Invoke-SelfXNextRun { return Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $realSteps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null }
	function New-RealDevice { New-Device; [IO.File]::WriteAllText($exe, 'old service'); Reset-Keys; New-Item -Path $uninstallTest -Force | Out-Null; Set-ItemProperty -Path $uninstallTest -Name DisplayVersion -Value '3.0.9'; Reset-Svc $quoted }
	New-RealDevice
	Assert-Equal (Invoke-RealUpdate) "installed $packageCount" 'R3-R4 real steps: update installed'
	Assert-Equal "$($script:svc.Path)|$($script:svc.Status)|$((Get-ItemProperty -Path $uninstallTest).DisplayVersion)|$((Get-Log) -match 'New ')" "$quoted|Running|3.1.0|False" 'R3-R4 real steps: the service is kept (same path) and runs, Apps & Features says 3.1.0'
	Assert-Equal ((Get-Log) -like 'Stop;EventLog;Anchor Hash;Diagnostics;Set SelfX Service Automatic;*;Start') $true "R3-R4 real steps: order of Apply: event log, anchor, debug key, service ($(Get-Log))"
	foreach ($case in @('Rights', 'Verify', 'Service')) {
		New-RealDevice
		$script:fail = $case
		if ($case -eq 'Service') { $script:svc.StartFails = $true }
		$result = Invoke-RealUpdate
		$script:fail = ''; $script:svc.StartFails = $false
		if ($case -eq 'Service') {
			# The service does not start (also not the one of before): the files are back, the message says that the service is stopped.
			Assert-Equal ($result -like '*the way back did not finish*the files of the version of before are back in the install folder*') $true "R3-R4 real steps, failure ($case): the way back stops at the service, the message says the files are back ($result)"
			$null = Restore-SelfXInterruptedUpdate -InstallFolder $device -SafeDeleteExe 'helper.exe' -Steps $realSteps -Attempts 1 -DelaySeconds 0 -MaxBytes $maxBytes 3>$null 6>$null
		}
		else { Assert-Equal ($result -like 'refused: The update failed, the version of before was put back and runs again:*') $true "R3-R4 real steps, failure ($case): the version of before runs again ($result)" }
		Assert-Equal (Get-DeviceVersion) '3.0.9' "R3-R4 real steps, failure ($case): version 3.0.9"
		Assert-Equal "$($script:svc.Exists)|$($script:svc.Path)|$($script:svc.Status)" "True|$quoted|Running" "R3-R4 real steps, failure ($case): the service of before is registered with its path and runs"
		Assert-Equal ((Get-ItemProperty -Path $uninstallTest).DisplayVersion) '3.0.9' "R3-R4 real steps, failure ($case): Apps & Features says 3.0.9"
		Assert-Equal (Get-WorkLeft) '' "R3-R4 real steps, failure ($case): no work folder is left"
	}
	New-RealDevice
	$lock = [IO.File]::Open((Join-Path $device 'App\SelfX.exe'), 'Open', 'Read', 'None')
	try { $result = Invoke-RealUpdate } finally { $lock.Dispose() }
	Assert-Equal "$($result -like 'refused: The update failed, the version of before was put back and runs again*')|$(Get-DeviceVersion)|$($script:svc.Status)" 'True|3.0.9|Running' "R3-R4 real steps, locked file: the version of before runs ($result)"
	# New installation, failure: nothing installed, no service, no entry.
	foreach ($path in @($device, $work.Stage, $work.Old, $work.Done, $work.Failed)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
	Reset-Keys; Reset-Svc ''
	$script:svc.StartFails = $true
	$result = Invoke-RealUpdate $savedNone
	$script:svc.StartFails = $false
	Assert-Equal "$($result -like 'refused: The update failed, there was no installation before; nothing is installed:*')|$($script:svc.Exists)|$(Test-Path -LiteralPath $uninstallTest)|$(@(Get-ChildItem -LiteralPath $device -Force).Count)" 'True|False|False|0' "R3-R4 real steps, new installation fails: nothing installed, no service, no entry ($result)"
	# R3-R3: update from the layout before 3.1.0 (service registered for InstallFolder\SelfXService.exe), failure after the exchange. F33: a change
	# of the service that fails leaves the service of before registered, so it runs again; without a service before, a failed registration leaves none.
	foreach ($case in @(@('Rights', 'Running'), @('Service', 'Running'), @('NoService', 'not registered'))) {
		New-OldLayout
		Reset-Keys; Reset-Svc ('"' + (Join-Path $device 'SelfXService.exe') + '"')
		$script:fail = $case[0]
		if ($case[0] -eq 'Service') { $script:svc.ChangeFails = $true }
		if ($case[0] -eq 'NoService') { Reset-Svc ''; $script:svc.NewFails = $true }
		$result = Invoke-RealUpdate ([pscustomobject]@{ Layout = 'Old'; Mode = ''; Signers = @(); DisplayVersion = '' })
		$script:fail = ''; $script:svc.NewFails = $false; $script:svc.ChangeFails = $false
		Assert-Equal ($result -like "refused: The update failed, the files of the version before 3.1.0 were put back, its service is $($case[1]):*") $true "R3-R3 old layout, failure ($($case[0])): the message says what holds ($result)"
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $device 'Scripts_to_run\Own_Old.ps1'))) 'old Scripts_to_run\Own_Old.ps1' "R3-R3 old layout, failure ($($case[0])): the files are back"
		Assert-Equal (Get-WorkLeft) '' "R3-R3 old layout, failure ($($case[0])): no work folder is left"
	}
	# Move from the former folder (until 3.1.2): the install folder is new, the service runs from the former one, whose files stay until the end.
	foreach ($name in 'Test-SelfXFormerProgram', 'Test-SelfXPrivateData', 'Remove-SelfXFormerInstallation', 'Get-SelfXFormerLayout', 'Restore-SelfXFormerRegistration', 'Remove-SelfXFormerShortcut', 'Get-SelfXPackageToolVersion') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	$former = Join-Path $layoutRoot 'Former\SelfX'
	$formerExe = Join-Path $former 'App\SelfXService.exe'
	$formerQuoted = '"' + $formerExe + '"'
	function Get-LinkTarget([string]$Name) {
		$link = Join-Path $shortcutFolder "$Name.lnk"
		if (-not (Test-Path -LiteralPath $link)) { return '' }
		$shell = New-Object -ComObject WScript.Shell
		try { return "$($shell.CreateShortcut($link).TargetPath)" } finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
	}
	function New-FormerDevice {
		foreach ($path in @($device, $former, $work.Stage, $work.Old, $work.Done, $work.Failed)) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
		Get-ChildItem -LiteralPath $shortcutFolder -Filter '*.lnk' | Remove-Item -Force
		foreach ($folder in 'App', 'Config', 'System\App') { New-Item -ItemType Directory -Path (Join-Path $former $folder) -Force | Out-Null }
		foreach ($name in 'App\SelfXService.exe', 'App\SelfX.exe', 'Config\SelfX.Config.json', 'System\App\SelfX.Code.json', 'foreign.txt') { [IO.File]::WriteAllText((Join-Path $former $name), "former $name") }
		[IO.File]::WriteAllText((Join-Path $former 'App\SelfX.Code.json'), '{"ManifestVersion":1,"ToolVersion":"3.1.2","Files":{}}')
		[IO.File]::WriteAllText((Join-Path $former 'Config\Tool_Config.xml'), '<GUI_Config><Shortcut_Name>Former Help</Shortcut_Name><Shortcut_Desktop>True</Shortcut_Desktop><Shortcut_StartMenu>True</Shortcut_StartMenu><Show_Tray_Icon>True</Show_Tray_Icon></GUI_Config>')
		Reset-Keys; Reset-Svc $formerQuoted
		$null = Install-SelfXRegistration -ServiceName 'SelfXService' -ServiceDisplayName 'SelfX Service' -InstallFolder $former -TrustMode 'Hash' -ToolVersion '3.1.2' -ToolConfig (Read-SelfXXmlFile -Path (Join-Path $former 'Config\Tool_Config.xml')) -UninstallKey $uninstallTest -PowerShellExe 'powershell.exe' -LegacyShortcutName 'unused' -WaitSeconds 1 -RunKey $runTest -DesktopFolder $shortcutFolder -StartMenuFolder $shortcutFolder
	}
	$newShortcut = (Get-SelfXInstallTimeSettings -ToolConfig $installToolConfig).Shortcut_Name
	$normalRestore = $realSteps.RestoreService
	$realSteps.RestoreService = { param($Saved) if ($Saved.Readable -and ($Saved.Layout -ceq 'Former')) { Restore-SelfXFormerRegistration -Saved $Saved -FormerFolder $former -InstallFolder $device -ServiceName 'SelfXService' -ServiceDisplayName 'SelfX Service' -UninstallKey $uninstallTest -PowerShellExe 'powershell.exe' -LegacyShortcutName 'unused' -NewShortcutName $newShortcut -WaitSeconds 1 -RunKey $runTest -DesktopFolder $shortcutFolder -StartMenuFolder $shortcutFolder } else { & $normalRestore $Saved } }
	$savedFormer = [pscustomobject]@{ Layout = 'Former'; Mode = 'Hash'; Signers = @(); DisplayVersion = '3.1.2' }
	New-FormerDevice
	Assert-Equal (Get-SelfXFormerLayout -FormerFolder $former -ServiceName 'SelfXService') 'Former' 'Move: the service runs from the former folder: layout Former'
	$script:svc.Path = '"C:\Other\App\SelfXService.exe"'
	Assert-Equal (Get-SelfXFormerLayout -FormerFolder $former -ServiceName 'SelfXService') 'None' 'Move: a service with another path: not the former layout'
	$script:svc.Path = $formerQuoted + ' /x'
	Assert-Equal (Get-SelfXFormerLayout -FormerFolder $former -ServiceName 'SelfXService') 'None' 'Move: a service with an argument: not the former layout'
	Remove-Item -LiteralPath (Join-Path $former 'App\SelfX.Code.json') -Force; $script:svc.Path = $formerQuoted
	Assert-Equal (Get-SelfXFormerLayout -FormerFolder $former -ServiceName 'SelfXService') 'None' 'Move: a folder without the list of SelfX is not ours'
	# An existing shortcut that a user holds open: the installation goes on, the shortcut keeps its content, no temporary folder is left.
	$heldLink = Join-Path $shortcutFolder 'Held.lnk'
	$linkArguments = @{ Path = $heldLink; LauncherExe = (Join-Path $former 'App\SelfX.exe'); AppFolder = (Join-Path $former 'App'); Icon = (Join-Path $former 'App\SelfX.exe') }
	Assert-Equal "$(Write-SelfXShortcut @linkArguments)|$((Get-LinkTarget 'Held') -ieq (Join-Path $former 'App\SelfX.exe'))" '|True' 'Shortcut: written'
	$linkBytes = [Convert]::ToBase64String([IO.File]::ReadAllBytes($heldLink))
	$linkLock = [IO.File]::Open($heldLink, 'Open', 'Read', 'Read')
	try { $linkProblem = Write-SelfXShortcut @linkArguments } finally { $linkLock.Dispose() }
	Assert-Equal "$($linkProblem -ne '')|$([Convert]::ToBase64String([IO.File]::ReadAllBytes($heldLink)) -ceq $linkBytes)" 'True|True' "Shortcut held by another program: a reason is returned, the file is unchanged ($linkProblem)"
	Assert-Equal @(Get-ChildItem -LiteralPath (Join-Path ([Environment]::GetFolderPath('Windows')) 'Temp') -Directory -Filter 'SelfXShortcut_*' -ErrorAction SilentlyContinue).Count 0 'Shortcut: no temporary folder is left'
	Remove-Item -LiteralPath $heldLink -Force
	# Success: new folder, then the clean-up; a file of another program stays.
	New-FormerDevice
	Assert-Equal (Invoke-RealUpdate $savedFormer) "installed $packageCount" 'Move: installed into the new folder'
	Assert-Equal "$($script:svc.Path)|$($script:svc.Status)|$((Get-ItemProperty -Path $uninstallTest).InstallLocation)|$(Test-Path -LiteralPath $formerExe)" "$quoted|Running|$device|True" 'Move: service and Apps & Features name the new folder; the former files are still there'
	$null = @(Remove-SelfXFormerShortcut -FormerFolder $former -Folder @($shortcutFolder))
	Assert-Equal "$(Get-LinkTarget 'Former Help')|$((Get-LinkTarget $newShortcut) -ieq (Join-Path $device 'App\SelfX.exe'))" '|True' 'Move: the shortcut to the former folder is gone, the new one stays'
	$formerDelete = { param($Path) Invoke-SelfXSafeDelete -Exe 'helper.exe' -Arguments @("/removetree:$Path") }
	$lines = @(Remove-SelfXFormerInstallation -Folder $former -DataFolder (Join-Path $layoutRoot 'NoData') -Delete $formerDelete -Attempts 1 -DelaySeconds 0)
	Assert-Equal "$((@(Get-ChildItem -LiteralPath $former -Force | ForEach-Object Name)) -join ',')|$($lines -join ' ')" "foreign.txt|Former program of SelfX removed from $former; other files in that folder were kept." 'Move: only App, Config and System of SelfX are removed, the foreign file stays'
	# Failures after the exchange and a run that stopped: the version in the former folder is registered again.
	foreach ($case in 'Rights', 'Start', 'Interrupted') {
		New-FormerDevice
		if ($case -eq 'Rights') { $script:fail = 'Rights' } else { $script:svc.StartFails = $true }
		$result = Invoke-RealUpdate $savedFormer
		$script:fail = ''; $script:svc.StartFails = $false
		if ($case -ne 'Rights') {
			Assert-Equal "$($result -like '*the way back did not finish*')|$((Read-SelfXUpdateState -Folder $work.Old -MaxBytes $maxBytes).Layout)" 'True|Former' "Move, failure ($case): the state for the next run says Former"
			# The service is gone as after a power loss between delete and registration: the stored state is enough.
			if ($case -eq 'Interrupted') { Reset-Svc '' }
			Assert-Equal (Invoke-SelfXNextRun) 'RolledBack' "Move, failure ($case): the next run finishes the way back"
		}
		else { Assert-Equal ($result -like 'refused: The update failed, the version of before was put back and runs again:*') $true "Move, failure ($case): message ($result)" }
		$entry = Get-ItemProperty -Path $uninstallTest
		Assert-Equal "$($script:svc.Path)|$($script:svc.Status)|$($entry.InstallLocation)|$($entry.DisplayVersion)" "$formerQuoted|Running|$former|3.1.2" "Move, failure ($case): service and Apps & Features name the former folder again"
		Assert-Equal "$((Get-ItemProperty -Path $runTest).SelfXTray)|$((Get-LinkTarget 'Former Help') -ieq (Join-Path $former 'App\SelfX.exe'))|$(Get-LinkTarget $newShortcut)" "`"$(Join-Path $former 'App\SelfX.exe')`" /tray|True|" "Move, failure ($case): status icon and shortcut of the former version, none to the new folder"
		Assert-Equal "$(@(Get-ChildItem -LiteralPath $device -Force).Count)|$(Get-WorkLeft)|$([IO.File]::ReadAllText($formerExe))" '0||former App\SelfXService.exe' "Move, failure ($case): the new folder is empty, the former files are unchanged"
	}
	# Unreadable settings of the former version: at least its service runs again.
	New-FormerDevice
	[IO.File]::WriteAllText((Join-Path $former 'Config\Tool_Config.xml'), '<GUI_Config><broken'); Reset-Svc ''
	$null = & $realSteps.RestoreService ([pscustomobject]@{ Readable = $true; Layout = 'Former'; Mode = 'Hash'; Signers = @(); DisplayVersion = '' }) 3>$null
	Assert-Equal "$($script:svc.Path)|$($script:svc.Status)" "$formerQuoted|Running" 'Move, way back with a broken Tool_Config.xml: the service runs again'
	# The former version was removed by somebody after the run that stopped: the next run goes on, nothing is registered, no state stays.
	New-FormerDevice
	$script:svc.StartFails = $true; $null = Invoke-RealUpdate $savedFormer; $script:svc.StartFails = $false
	Remove-Item -LiteralPath $former -Recurse -Force
	Assert-Equal "$(Invoke-SelfXNextRun)|$($script:svc.Exists)|$(Test-Path -LiteralPath $uninstallTest)|$([bool](Get-ItemProperty -Path $runTest -Name 'SelfXTray' -ErrorAction SilentlyContinue))|$(Get-WorkLeft)" 'RolledBack|False|False|False|' 'Move, former version removed meanwhile: the next run does not stop there'
	Assert-Equal (Invoke-RealUpdate $savedNone) "installed $packageCount" 'Move, former version removed meanwhile: the package can be installed'
	$realSteps.RestoreService = $normalRestore
	Remove-Item -LiteralPath (Split-Path -Parent $former) -Recurse -Force -ErrorAction SilentlyContinue
	# Junction in the install folder with the real steps: moved and removed as a link.
	New-RealDevice
	$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J "$(Join-Path $device 'Linked')" "$outside" 2>&1
	Assert-Equal "$(Invoke-RealUpdate)|$(Test-Path -LiteralPath (Join-Path $outside 'keep.txt') -PathType Leaf)|$(Get-TopEntries)" "installed $packageCount|True|App,Config,System" 'R3-R4 real steps, junction in the install folder: not followed, removed with the old content'
	if (Test-Path -LiteralPath $testKey) { Remove-Item -LiteralPath $testKey -Recurse -Force }
	Remove-Item -LiteralPath $shortcutFolder -Recurse -Force -ErrorAction SilentlyContinue
	Remove-Item -Path Function:\Get-Service, Function:\Stop-Service, Function:\Start-Service, Function:\Set-Service, Function:\New-Service, Function:\Start-Sleep, Function:\Invoke-SelfXServiceTool, Function:\Get-SelfXServiceConfig, Function:\Test-SelfXServicePrivilegeList, Function:\Set-SelfXServiceConfig, Function:\Remove-SelfXServicePrivilegeList, Function:\Initialize-SelfXEventLog, Function:\Set-SelfXTrustAnchor, Function:\Set-SelfXDiagnosticsKey, Function:\Set-SelfXServiceKey, Function:\Set-SelfXServicePrivileges

	if (Test-Path -LiteralPath $work.Old) { Remove-Item -LiteralPath $work.Old -Force -Recurse -ErrorAction SilentlyContinue }
	Remove-Item -LiteralPath $outside -Recurse -Force
	$PSDefaultParameterValues.Remove('New-SelfXProtectedFolder:FullControlSids')
	$PSDefaultParameterValues.Remove('New-SelfXPrivateFolder:FullControlSids')
	$PSDefaultParameterValues.Remove('Test-SelfXWorkFolderSafe:OwnerSids')
	$PSDefaultParameterValues.Remove('Test-SelfXWorkFolderSafe:WriterSids')
	Remove-Item -Path Function:\Set-SelfXInstallFolderRights, Function:\Invoke-SelfXSafeDelete
	# A package in the old layout (Sources, lists at the top) is refused before anything is changed.
	$oldPackage = Join-Path $layoutRoot 'oldpackage'
	New-Item -ItemType Directory -Path (Join-Path $oldPackage 'Sources') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $oldPackage 'SelfX.Code.json'), '{"ManifestVersion":1,"ToolVersion":"3.0.2","Files":{"Uninstall.ps1":"00"}}')
	try { Test-SelfXFileManifest -PackageFolder $oldPackage | Out-Null; $old = 'accepted' } catch { $old = $_.Exception.Message }
	Assert-Equal ($old -match 'old layout') $true "old package layout: refused ($old)"
	# The main part of Install.ps1 uses the layout: service, starter, shortcut, uninstall entry and status icon point into App.
	$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
	foreach ($expected in @('$ServiceExe = Join-Path $AppFolder ''SelfXService.exe''', '$LauncherExe = Join-Path $AppFolder ''SelfX.exe''', '$Shortcut.WorkingDirectory = $AppFolder', '$AppFolder\Uninstall.ps1', 'Invoke-SelfXPayloadExchange -PackageFolder $PackageFolder -InstallFolder $InstallFolder', 'Copy-SelfXPayload -PackageFolder $PackageFolder -InstallFolder $Work.Stage', '$Count = Test-SelfXInstalledFiles -InstallFolder $Work.Root')) {
		Assert-Equal $installText.Contains($expected) $true "Install.ps1 contains: $expected"
	}
	Assert-Equal ($installText -match '\[xml\]\(Get-Content') $false 'Install.ps1 reads no XML with [xml] (DTD processing is prohibited explicitly)'
	Assert-Equal ($installText.Contains('Select-SelfXProcess -InstallFolder $InstallFolder')) $true 'Install.ps1 closes the SelfX processes of both layouts (Select-SelfXProcess matches every file below the install folder, tested above)'
	$trayPattern = [regex]::Escape('C:\Program Files\SelfXService') + '\\(App\\)?SelfX_Tray\.ps1'
	Assert-Equal ('pwsh.exe -File "C:\Program Files\SelfXService\SelfX_Tray.ps1"' -match $trayPattern) $true 'tray pattern: old layout'
	Assert-Equal ('pwsh.exe -File "C:\Program Files\SelfXService\App\SelfX_Tray.ps1"' -match $trayPattern) $true 'tray pattern: new layout'
	Assert-Equal ('pwsh.exe -File "C:\Program Files\SelfXService\Config\SelfX_Tray.ps1"' -match $trayPattern) $false 'tray pattern: not below Config'

	# --- Trust mode Signature: -TrustedSigner, signatures of the package, signed catalogs, trust anchor, downgrade ---
	# Part 1 replaces Get-AuthenticodeSignature and Test-FileCatalog by functions of this test (a function is found before a cmdlet),
	# so every status can be produced without a certificate. Part 2 (further down) uses real test certificates.
	foreach ($name in 'ConvertTo-SelfXTrustedSignerList', 'Get-SelfXTrustAnchor', 'Resolve-SelfXTrustMode', 'Test-SelfXFileSignature', 'Test-SelfXPackageCatalog', 'Test-SelfXUnsignedPackageFile', 'Test-SelfXPackageSignatures', 'Test-SelfXInstalledLists', 'Set-SelfXTrustAnchor', 'Test-SelfXTrustAnchorState', 'Test-SelfXDiagnosticsKeyState', 'Set-SelfXDiagnosticsKey', 'Test-SelfXServiceKeyState', 'Set-SelfXServiceKey', 'New-SelfXFallbackDataName', 'Publish-SelfXDataFolder') {
		$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	. (Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXSigning.ps1')
	function Get-Refusal([scriptblock]$Action) { try { $null = & $Action; return 'accepted' } catch { return "$($_.Exception.Message)" } }
	$signerA = 'A' * 40
	$signerB = 'B' * 40
	$signerC = '0123456789abcdef0123456789abcdef01234567'

	# 1. The list of -TrustedSigner.
	Assert-Equal ((ConvertTo-SelfXTrustedSignerList -TrustedSigner $signerC) -join '|') $signerC.ToUpperInvariant() 'signers: one thumbprint, returned in upper case'
	Assert-Equal ((ConvertTo-SelfXTrustedSignerList -TrustedSigner "$signerA,$signerC") -join '|') "$signerA|$($signerC.ToUpperInvariant())" 'signers: "A,B" as one string (powershell.exe -File) gives two entries'
	Assert-Equal ((ConvertTo-SelfXTrustedSignerList -TrustedSigner @($signerA, $signerB)) -join '|') "$signerA|$signerB" 'signers: an array gives two entries'
	Assert-Equal ((ConvertTo-SelfXTrustedSignerList -TrustedSigner " $signerA , $signerB ") -join '|') "$signerA|$signerB" 'signers: spaces around an entry are ignored'
	Assert-Equal @(ConvertTo-SelfXTrustedSignerList -TrustedSigner @($signerA, $signerA.ToLowerInvariant(), "$signerA,$signerA")).Count 1 'signers: duplicates are removed (any case)'
	$badLists = [ordered]@{
		'empty string'               = @('')
		'empty list'                 = @()
		'39 characters'              = @('A' * 39)
		'41 characters'              = @('A' * 41)
		'not hexadecimal'            = @('G' * 40)
		'trailing comma'             = @("$signerA,")
		'space inside a thumbprint'  = @(('A' * 20) + ' ' + ('A' * 20))
		'two thumbprints with space' = @("$signerA $signerB")
		'SHA256 thumbprint'          = @('A' * 64)
		'one bad entry of two'       = @($signerA, 'xyz')
		'eleven entries'             = @(0..10 | ForEach-Object { '{0:X40}' -f $_ })
	}
	foreach ($case in $badLists.Keys) {
		$list = $badLists[$case]
		$answer = Get-Refusal { ConvertTo-SelfXTrustedSignerList -TrustedSigner $list }
		Assert-Equal ($answer -match '^-TrustedSigner') $true "signers: $case stops ($answer)"
	}
	Assert-Equal @(ConvertTo-SelfXTrustedSignerList -TrustedSigner @(0..9 | ForEach-Object { '{0:X40}' -f $_ })).Count 10 'signers: ten entries are allowed'

	# 2. The mode of the installation and the protection against a downgrade.
	foreach ($installed in '', 'Hash', 'Signature', 'Invalid') {
		Assert-Equal (Resolve-SelfXTrustMode -InstalledMode $installed -SignatureRequested $true -AllowHashMode $false) 'Signature' "mode: -TrustedSigner gives Signature (device: '$installed')"
		Assert-Equal ((Get-Refusal { Resolve-SelfXTrustMode -InstalledMode $installed -SignatureRequested $true -AllowHashMode $true }) -match 'cannot be used together') $true "mode: -TrustedSigner with -AllowHashMode stops (device: '$installed')"
	}
	Assert-Equal (Resolve-SelfXTrustMode -InstalledMode '' -SignatureRequested $false -AllowHashMode $false) 'Hash' 'mode: no anchor and no -TrustedSigner gives Hash (as before)'
	Assert-Equal (Resolve-SelfXTrustMode -InstalledMode 'Hash' -SignatureRequested $false -AllowHashMode $false) 'Hash' 'mode: Hash stays Hash'
	Assert-Equal (Resolve-SelfXTrustMode -InstalledMode '' -SignatureRequested $false -AllowHashMode $true) 'Hash' 'mode: -AllowHashMode without an anchor is harmless'
	foreach ($installed in 'Signature', 'Invalid', 'hash') {
		$answer = Get-Refusal { Resolve-SelfXTrustMode -InstalledMode $installed -SignatureRequested $false -AllowHashMode $false }
		Assert-Equal ($answer -match '-AllowHashMode' -and $answer -match 'Nothing was changed') $true "downgrade: device '$installed', no -TrustedSigner, no -AllowHashMode stops ($answer)"
		Assert-Equal (Resolve-SelfXTrustMode -InstalledMode $installed -SignatureRequested $false -AllowHashMode $true) 'Hash' "downgrade: device '$installed' with -AllowHashMode gives Hash"
	}

	# 3. Replacements for the two cmdlets. A "signature" is an entry in a table (status, thumbprint, hash of the file when it was
	#    "signed"); a "catalog" is a JSON file with the relative names and SHA256 of the files of its folder.
	$script:fakeSignatures = @{}
	$script:fakeSignatureError = ''
	$script:fakeCatalogError = $false
	function Get-FakeKey([string]$Path) { return (Get-Item -LiteralPath $Path -Force).FullName.ToLowerInvariant() }
	function Set-FakeSignature([string]$Path, [string]$Thumbprint, [string]$Status = 'Valid') {
		$script:fakeSignatures[(Get-FakeKey $Path)] = @{ Status = $Status; Thumbprint = $Thumbprint; Hash = (Get-SelfXFileSha256 -LiteralPath $Path) }
	}
	function Get-AuthenticodeSignature {
		param([string]$LiteralPath, $ErrorAction)
		if ($script:fakeSignatureError -and ($LiteralPath -like $script:fakeSignatureError)) { throw 'simulated error of Get-AuthenticodeSignature' }
		$entry = $script:fakeSignatures[(Get-FakeKey $LiteralPath)]
		if (-not $entry) { return [pscustomobject]@{ Status = 'NotSigned'; SignerCertificate = $null } }
		$status = $entry.Status
		# A file changed after it was signed has the status HashMismatch, like a real signature.
		if (($status -eq 'Valid') -and ($entry.Hash -ne (Get-SelfXFileSha256 -LiteralPath $LiteralPath))) { $status = 'HashMismatch' }
		$certificate = $null
		if ($entry.Thumbprint) { $certificate = [pscustomobject]@{ Thumbprint = $entry.Thumbprint } }
		return [pscustomobject]@{ Status = $status; SignerCertificate = $certificate }
	}
	function Test-FileCatalog {
		param([string]$Path, [string]$CatalogFilePath, [switch]$Detailed, [string[]]$FilesToSkip, $ErrorAction)
		if ($script:fakeCatalogError) { throw 'simulated error of Test-FileCatalog' }
		$catalog = Get-Content -LiteralPath $CatalogFilePath -Raw | ConvertFrom-Json
		$catalogItems = New-Object 'System.Collections.Generic.Dictionary[string,string]'
		foreach ($property in @($catalog.Files.PSObject.Properties)) { $catalogItems[$property.Name] = "$($property.Value)" }
		$pathItems = New-Object 'System.Collections.Generic.Dictionary[string,string]'
		$folder = (Get-Item -LiteralPath $Path -Force).FullName.TrimEnd('\')
		foreach ($file in @(Get-ChildItem -LiteralPath $folder -Recurse -File -Force)) {
			$relative = $file.FullName.Substring($folder.Length + 1)
			if ($FilesToSkip -contains $relative) { continue }
			$pathItems[$relative] = (Get-SelfXFileSha256 -LiteralPath $file.FullName)
		}
		return [pscustomobject]@{ Status = 'Valid'; HashAlgorithm = "$($catalog.HashAlgorithm)"; CatalogItems = $catalogItems; PathItems = $pathItems }
	}
	function New-FakeCatalog([string]$Folder, [string]$CatalogPath, [string]$Thumbprint, [string[]]$Skip = @(), [string]$HashName = 'SHA256', [switch]$Empty) {
		$rootFolder = (Get-Item -LiteralPath $Folder -Force).FullName.TrimEnd('\')
		$entries = [ordered]@{}
		if (-not $Empty) {
			foreach ($file in @(Get-ChildItem -LiteralPath $rootFolder -Recurse -File -Force | Sort-Object FullName)) {
				$relative = $file.FullName.Substring($rootFolder.Length + 1)
				if ($file.FullName -ieq $CatalogPath) { continue }
				if (@($Skip | Where-Object { $relative.StartsWith($_ + '\', [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0) { continue }
				$entries[$relative] = (Get-SelfXFileSha256 -LiteralPath $file.FullName)
			}
		}
		[IO.File]::WriteAllText($CatalogPath, (([ordered]@{ HashAlgorithm = $HashName; Files = $entries }) | ConvertTo-Json -Depth 4))
		if ($Thumbprint) { Set-FakeSignature $CatalogPath $Thumbprint }
	}
	# P7-R1: Microsoft.PowerShell.Security was loaded at the start (Import-SelfXSecurityModule); the functions of this test still come first.
	Assert-Equal "$((Get-Command -Name Get-AuthenticodeSignature).CommandType)|$((Get-Command -Name Test-FileCatalog).CommandType)" 'Function|Function' 'P7-R1: the stand-ins for Get-AuthenticodeSignature and Test-FileCatalog are used, not the loaded cmdlets'
	$signedPackage = Join-Path $root 'signed\package'
	$configCatalog = Join-Path $signedPackage 'Config\SelfX.Config.cat'
	$codeCatalog = Join-Path $signedPackage 'SelfX.Code.cat'
	function New-SignedPackage([string]$Signer = $signerA, [switch]$Full) {
		# A small package with the names the cases below use (default) or, with -Full, the package of the layout tests with all scripts
		# of the project; plus Install.ps1, Detection.ps1 and a source file. Every program and script is "signed" by Signer, also the
		# catalog of Config and the catalog of everything else. The small package keeps the many cases fast.
		$script:fakeSignatures = @{}
		$script:fakeSignatureError = ''
		$script:fakeCatalogError = $false
		if (Test-Path -LiteralPath $signedPackage) { Remove-Item -LiteralPath $signedPackage -Recurse -Force }
		New-Item -ItemType Directory -Path (Split-Path -Parent $signedPackage) -Force | Out-Null
		if ($Full) { Copy-Item -LiteralPath $layoutPackage -Destination $signedPackage -Recurse }
		else {
			foreach ($name in 'Uninstall.ps1', 'App\Self_X.ps1', 'App\SelfX_Tray.ps1', 'App\Localization.ps1', 'App\Scripts_to_run\SelfX_Device_Restart.ps1', 'App\SelfX.Code.json', 'App\Languages\de.xml', 'App\Languages\fr.xml', 'App\logo.png',
				'Bin\SelfXService.exe', 'Bin\SelfX.exe', 'Bin\SelfXSessionStarter.dll', 'Bin\Native\SelfXNative.dll', 'Bin\Audio\SelfXAudio.dll', 'Bin\SelfX.Binaries.json', 'Config\Tool_Config.xml', 'Config\Health_Config.xml', 'Config\SelfX.Config.json') {
				$path = Join-Path $signedPackage $name
				New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
				[IO.File]::WriteAllText($path, "content of $name")
			}
		}
		New-Item -ItemType Directory -Path (Join-Path $signedPackage 'Service\SelfXService') -Force | Out-Null
		[IO.File]::WriteAllText((Join-Path $signedPackage 'Install.ps1'), "# installer`r`n")
		[IO.File]::WriteAllText((Join-Path $signedPackage 'Detection.ps1'), "# detection`r`n")
		[IO.File]::WriteAllText((Join-Path $signedPackage 'Service\SelfXService\SelfXService.cs'), '// source')
		foreach ($file in @(Get-ChildItem -LiteralPath $signedPackage -Recurse -File -Force | Where-Object { $_.Extension -in '.exe', '.dll', '.ps1' })) { Set-FakeSignature $file.FullName $Signer }
		New-FakeCatalog (Join-Path $signedPackage 'Config') $configCatalog $Signer
		New-FakeCatalog $signedPackage $codeCatalog $Signer -Skip @('Config')
	}
	function Test-Signed([string[]]$Allowed = @($signerA)) { return (Get-Refusal { Test-SelfXPackageSignatures -PackageFolder $signedPackage -AllowedThumbprint $Allowed }) }

	# 4. A completely signed package is accepted (the package with all scripts of the project).
	New-SignedPackage -Full
	# Detection.ps1 at the top is the one file without the need of an embedded signature (Test-SelfXUnsignedPackageFile): not counted.
	$signableCount = @(Get-ChildItem -LiteralPath $signedPackage -Recurse -File -Force | Where-Object { $_.Extension -in '.exe', '.dll', '.ps1' -and $_.FullName -ne (Join-Path $signedPackage 'Detection.ps1') }).Count
	$verified = Test-SelfXPackageSignatures -PackageFolder $signedPackage -AllowedThumbprint $signerA
	Assert-Equal $verified.Files $signableCount "signature: every program and script of the package except Detection.ps1 at the top was checked ($signableCount)"
	Assert-Equal ($signableCount -gt 60) $true 'signature: the test package holds the scripts of the project'
	Assert-Equal $verified.CodeListHash (Get-SelfXFileSha256 -LiteralPath (Join-Path $signedPackage 'App\SelfX.Code.json')) 'signature: the SHA256 of the checked SelfX.Code.json is returned'
	Assert-Equal $verified.ConfigListHash (Get-SelfXFileSha256 -LiteralPath (Join-Path $signedPackage 'Config\SelfX.Config.json')) 'signature: the SHA256 of the checked SelfX.Config.json is returned'
	Assert-Equal (Test-Signed @($signerB, $signerA.ToLowerInvariant())) 'accepted' 'signature: the signer is one of several allowed signers (any case)'
	Assert-Equal ((Get-Refusal { Test-SelfXPackageSignatures -PackageFolder $signedPackage -AllowedThumbprint @('') }) -ne 'accepted') $true 'signature: an empty entry in the list of signers never means "everything is allowed"'
	Assert-Equal ((Get-Refusal { Test-SelfXPackageSignatures -PackageFolder $signedPackage -AllowedThumbprint @('xyz') }) -match '^-TrustedSigner') $true 'signature: an invalid list of signers stops the check'

	# 5. Negative cases of the signatures (the cases of the signing library: not signed, changed, wrong signer, not trusted).
	New-SignedPackage
	$slimCount = @(Get-ChildItem -LiteralPath $signedPackage -Recurse -File -Force | Where-Object { $_.Extension -in '.exe', '.dll', '.ps1' }).Count
	Assert-Equal $slimCount 12 'the small test package has 12 programs and scripts'
	Assert-Equal (Test-Signed) 'accepted' 'the small signed test package is accepted'
	$answer = Test-Signed @($signerB)
	$checkedCount = $slimCount - 1
	Assert-Equal ($answer -match 'SignerNotAllowed' -and $answer -match "$checkedCount of $checkedCount" -and $answer -match 'Nothing was changed') $true "wrong signer: valid signatures of a signer that is not allowed are refused, Detection.ps1 at the top is not counted ($answer)"
	Assert-Equal ($answer -match 'Detection\.ps1') $false 'wrong signer: Detection.ps1 at the top is not named'
	Assert-Equal ($answer -match ' and \d+ more') $true 'many problems: the message names ten files and the number of the rest'
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey (Join-Path $signedPackage 'App\Self_X.ps1')))
	$answer = Test-Signed
	Assert-Equal ($answer -match 'App\\Self_X\.ps1 \(NotSigned\)' -and $answer -match '^Trust mode Signature: 1 of ') $true "not signed: one unsigned script stops ($answer)"
	New-SignedPackage
	Add-Content -LiteralPath (Join-Path $signedPackage 'App\Scripts_to_run\SelfX_Device_Restart.ps1') -Value '# changed after signing'
	$answer = Test-Signed
	Assert-Equal ($answer -match 'SelfX_Device_Restart\.ps1 \(HashMismatch\)') $true "changed file: a script changed after signing stops ($answer)"
	foreach ($status in 'NotTrusted', 'UnknownError', 'Incompatible') {
		New-SignedPackage
		Set-FakeSignature (Join-Path $signedPackage 'Bin\SelfXService.exe') $signerA $status
		$answer = Test-Signed
		Assert-Equal ($answer -match 'Bin\\SelfXService\.exe \(NotTrusted\)') $true "status $status (untrusted root, expired without time stamp): the program is refused ($answer)"
	}
	New-SignedPackage
	Set-FakeSignature (Join-Path $signedPackage 'Bin\SelfXService.exe') $signerA 'NotSupportedFileFormat'
	Assert-Equal ((Test-Signed) -match 'SelfXService\.exe \(NotSupported\)') $true 'status NotSupportedFileFormat is refused'
	New-SignedPackage
	Set-FakeSignature (Join-Path $signedPackage 'Bin\Native\SelfXNative.dll') $signerB
	$answer = Test-Signed
	Assert-Equal ($answer -match 'Bin\\Native\\SelfXNative\.dll \(SignerNotAllowed\)') $true "library of another publisher: a valid signature of another signer is refused ($answer)"
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey (Join-Path $signedPackage 'Install.ps1')))
	Assert-Equal ((Test-Signed) -match 'Install\.ps1 \(NotSigned\)') $true 'Install.ps1 itself must be signed'
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey (Join-Path $signedPackage 'Bin\SelfXSessionStarter.dll')))
	Assert-Equal ((Test-Signed) -match 'SelfXSessionStarter\.dll \(NotSigned\)') $true 'a library that is loaded but not installed must be signed'
	New-SignedPackage
	$script:fakeSignatureError = '*\Uninstall.ps1'
	Assert-Equal ((Test-Signed) -match 'Uninstall\.ps1 \(Error\)') $true 'an error of the signature check is a refusal (fail closed)'
	New-SignedPackage
	Set-FakeSignature (Join-Path $signedPackage 'Uninstall.ps1') '' 'Valid'
	Assert-Equal ((Test-Signed) -match 'Uninstall\.ps1 \(Error\)') $true 'status Valid without a signer certificate is refused'
	New-SignedPackage
	[IO.File]::WriteAllText((Join-Path $signedPackage 'App\Scripts_to_run\Added.psm1'), '# module')
	Assert-Equal ((Test-Signed) -match 'Added\.psm1 \(NotSigned\)') $true 'a module file (.psm1) must be signed too'

	# 5a. Detection.ps1: the one exception is exactly the file at the top of the package (fixed path, no name or extension rule).
	foreach ($case in @(@('Detection.ps1', $true), @('DETECTION.PS1', $true), @('detection.ps1', $true), @('App\Detection.ps1', $false), @('Config\Detection.ps1', $false),
			@('Bin\Detection.ps1', $false), @('.\Detection.ps1', $false), @('Detection.ps1 ', $false), @(' Detection.ps1', $false), @('Detection.ps1.', $false), @('Detection.ps1:x', $false),
			@('Detection.psm1', $false), @('Detection2.ps1', $false), @('XDetection.ps1', $false), @('Detection.ps1.ps1', $false), @('Detection', $false), @('Install.ps1', $false))) {
		Assert-Equal (Test-SelfXUnsignedPackageFile -RelativePath $case[0]) $case[1] "unsigned exception: '$($case[0])' = $($case[1])"
	}
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey (Join-Path $signedPackage 'Detection.ps1')))
	Assert-Equal (Test-Signed) 'accepted' 'Detection.ps1 at the top without a signature is accepted'
	New-SignedPackage
	Set-FakeSignature (Join-Path $signedPackage 'Detection.ps1') $signerB
	Assert-Equal (Test-Signed) 'accepted' 'Detection.ps1 at the top with a signature of another signer is not checked either'
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey (Join-Path $signedPackage 'Detection.ps1')))
	Add-Content -LiteralPath (Join-Path $signedPackage 'Detection.ps1') -Value '# changed after the catalog was signed'
	$answer = Test-Signed
	Assert-Equal ($answer -match 'SelfX\.Code\.cat.*FilesDiffer \(changed: detection\.ps1\)') $true "unsigned Detection.ps1 changed after the catalog: refused by SelfX.Code.cat ($answer)"
	foreach ($name in 'App\Detection.ps1', 'Bin\Detection.ps1', 'Detection2.ps1', 'XDetection.ps1', 'Detection.ps1.ps1', 'App\Scripts_to_run\Detection.ps1') {
		New-SignedPackage
		[IO.File]::WriteAllText((Join-Path $signedPackage $name), "# unsigned`r`n")
		$answer = Test-Signed
		Assert-Equal ($answer -match ([regex]::Escape($name) + ' \(NotSigned\)')) $true "an unsigned $name (not the file at the top) is refused ($answer)"
	}

	# 6. Negative cases of the catalog of the configuration.
	New-SignedPackage
	Remove-Item -LiteralPath $configCatalog -Force
	$answer = Test-Signed
	Assert-Equal ($answer -match 'Config\\SelfX\.Config\.cat is not a valid signed catalog.*FileMissing') $true "configuration catalog missing: refused ($answer)"
	New-SignedPackage
	Set-FakeSignature $configCatalog $signerB
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*CatalogSignature:SignerNotAllowed') $true 'configuration catalog of another signer: refused'
	New-SignedPackage
	$script:fakeSignatures.Remove((Get-FakeKey $configCatalog))
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*CatalogSignature:NotSigned') $true 'unsigned configuration catalog: refused'
	New-SignedPackage
	Add-Content -LiteralPath $configCatalog -Value ' '
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*CatalogSignature:HashMismatch') $true 'configuration catalog changed after signing: refused'
	New-SignedPackage
	Add-Content -LiteralPath (Join-Path $signedPackage 'Config\Tool_Config.xml') -Value '<!-- changed -->'
	$answer = Test-Signed
	Assert-Equal ($answer -match 'SelfX\.Config\.cat.*FilesDiffer \(changed: tool_config\.xml\)') $true "changed XML: a configuration file changed after the catalog was signed stops ($answer)"
	New-SignedPackage
	New-Item -ItemType Directory -Path (Join-Path $signedPackage 'Config\Branding') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $signedPackage 'Config\Branding\added.png'), 'png')
	$answer = Test-Signed
	Assert-Equal ($answer -match 'SelfX\.Config\.cat.*not in the catalog: branding\\added\.png') $true "added file: a file in Config that the catalog does not list stops ($answer)"
	New-SignedPackage
	Remove-Item -LiteralPath (Join-Path $signedPackage 'Config\Health_Config.xml') -Force
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*missing: health_config\.xml') $true 'missing file: a configuration file of the catalog that is not in the package stops'
	New-SignedPackage
	New-FakeCatalog (Join-Path $signedPackage 'Config') $configCatalog $signerA -HashName 'SHA1'
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*HashAlgorithm') $true 'a catalog that does not use SHA256 is refused'
	New-SignedPackage
	New-FakeCatalog (Join-Path $signedPackage 'Config') $configCatalog $signerA -Empty
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*NoDetails') $true 'an empty catalog is refused'
	New-SignedPackage
	$script:fakeCatalogError = $true
	Assert-Equal ((Test-Signed) -match 'SelfX\.Config\.cat.*: Error\.') $true 'an error of the catalog check is a refusal (fail closed)'

	# 7. Negative cases of the catalog of the code: everything outside Config, also files that cannot carry a signature.
	New-SignedPackage
	Remove-Item -LiteralPath $codeCatalog -Force
	$answer = Test-Signed
	Assert-Equal ($answer -match '^Trust mode Signature: SelfX\.Code\.cat is not a valid signed catalog.*FileMissing') $true "code catalog missing: refused ($answer)"
	New-SignedPackage
	Set-FakeSignature $codeCatalog $signerB
	Assert-Equal ((Test-Signed) -match 'SelfX\.Code\.cat.*CatalogSignature:SignerNotAllowed') $true 'code catalog of another signer: refused'
	foreach ($name in 'App\SelfX.Code.json', 'App\Languages\de.xml', 'App\logo.png', 'Bin\SelfX.Binaries.json', 'Service\SelfXService\SelfXService.cs') {
		New-SignedPackage
		Add-Content -LiteralPath (Join-Path $signedPackage $name) -Value ' '
		$answer = Test-Signed
		Assert-Equal ($answer -match ('SelfX\.Code\.cat.*FilesDiffer \(changed: ' + [regex]::Escape($name.ToLowerInvariant()) + '\)')) $true "code catalog: a changed $name stops ($answer)"
	}
	New-SignedPackage
	[IO.File]::WriteAllText((Join-Path $signedPackage 'readme.txt'), 'added')
	Assert-Equal ((Test-Signed) -match 'SelfX\.Code\.cat.*not in the catalog: readme\.txt') $true 'code catalog: an added file at the top of the package stops'
	New-SignedPackage
	Remove-Item -LiteralPath (Join-Path $signedPackage 'App\Languages\fr.xml') -Force
	Assert-Equal ((Test-Signed) -match 'SelfX\.Code\.cat.*missing: app\\languages\\fr\.xml') $true 'code catalog: a missing language file stops'
	New-SignedPackage
	New-FakeCatalog $signedPackage $codeCatalog $signerA
	Assert-Equal ((Test-Signed) -match 'SelfX\.Code\.cat.*missing: config\\') $true 'code catalog: a catalog that also lists the files of Config is refused (the two catalogs are separate)'
	New-SignedPackage
	Remove-Item -LiteralPath (Join-Path $signedPackage 'App\SelfX.Code.json') -Force
	New-FakeCatalog $signedPackage $codeCatalog $signerA -Skip @('Config')
	Assert-Equal ((Test-Signed) -match 'SelfX\.Code\.json is missing') $true 'a signed package without SelfX.Code.json is refused'

	# 8. A link in the package.
	New-SignedPackage
	$linkTarget = Join-Path $root 'signed\target'
	New-Item -ItemType Directory -Path $linkTarget -Force | Out-Null
	$link = Join-Path $signedPackage 'App\Linked'
	$null = & cmd.exe /c mklink /J "`"$link`"" "`"$linkTarget`"" 2>&1
	if ($LASTEXITCODE -eq 0) {
		try { Assert-Equal ((Test-Signed) -match 'contains a link \(App\\Linked\)') $true 'a junction in the package stops the check' }
		finally { $null = & cmd.exe /c rmdir "`"$link`"" 2>&1 }
	}
	else { Write-Output 'Skipped: the junction for the link test could not be created.' }

	# 9. The same answers as Test-SelfXSignature of tools\SelfXSigning.ps1 (two copies of one rule).
	New-SignedPackage
	$probe = Join-Path $signedPackage 'Uninstall.ps1'
	$probes = @(
		@{ Status = 'Valid'; Thumbprint = $signerA }, @{ Status = 'Valid'; Thumbprint = $signerB }, @{ Status = 'Valid'; Thumbprint = '' },
		@{ Status = 'NotSigned'; Thumbprint = '' }, @{ Status = 'HashMismatch'; Thumbprint = $signerA }, @{ Status = 'NotSupportedFileFormat'; Thumbprint = '' },
		@{ Status = 'NotTrusted'; Thumbprint = $signerA }, @{ Status = 'UnknownError'; Thumbprint = $signerA }, @{ Status = 'Incompatible'; Thumbprint = $signerA }
	)
	foreach ($case in $probes) {
		Set-FakeSignature $probe $case.Thumbprint $case.Status
		$fromLibrary = (Test-SelfXSignature -Path $probe -AllowedThumbprint $signerA).Reason
		Assert-Equal (Test-SelfXFileSignature -Path $probe -AllowedThumbprint @($signerA)) $fromLibrary "same answer as the signing library: status $($case.Status), signer '$($case.Thumbprint)' ($fromLibrary)"
	}
	$missingProbe = Join-Path $signedPackage 'NoSuchFile.ps1'
	Assert-Equal (Test-SelfXFileSignature -Path $missingProbe -AllowedThumbprint @($signerA)) (Test-SelfXSignature -Path $missingProbe -AllowedThumbprint $signerA).Reason 'same answer as the signing library: missing file'

	# 10. The lists and the copy step with a signed package: the catalog of Config is accepted only in the mode Signature; both
	#     catalogs are installed next to their lists (the service reads them); the installed lists and catalogs are the checked ones.
	#     In the mode Hash no catalog is installed.
	New-SignedPackage -Full
	$verified = Test-SelfXPackageSignatures -PackageFolder $signedPackage -AllowedThumbprint $signerA
	Assert-Equal (Get-Refusal { Test-SelfXFileManifest -PackageFolder $signedPackage -SignedPackage }) 'accepted' 'mode Signature: the lists accept Config\SelfX.Config.cat'
	Assert-Equal (Test-SelfXFileManifest -PackageFolder $signedPackage -SignedPackage) $packageCount 'mode Signature: the catalog is not counted as a file of the lists'
	$answer = Get-Refusal { Test-SelfXFileManifest -PackageFolder $signedPackage }
	Assert-Equal ($answer -match 'package is signed' -and $answer -match '-TrustedSigner') $true "mode Hash: a signed package without -TrustedSigner is refused with a hint ($answer)"
	Assert-Equal (Get-Refusal { Test-SelfXFileManifest -PackageFolder $signedPackage -SignedPackage:$false }) $answer 'mode Hash: -SignedPackage:$false is the same as no switch'
	if (Test-Path -LiteralPath $device) { Remove-Item -LiteralPath $device -Recurse -Force }
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $signedPackage -InstallFolder $device
	Assert-Equal @(Get-ChildItem -LiteralPath $device -Recurse -File -Force -Filter '*.cat').Count 0 'mode Hash: the copy step installs no catalog'
	if (Test-Path -LiteralPath $device) { Remove-Item -LiteralPath $device -Recurse -Force }
	Clear-TestDevice
	Copy-SelfXPayload -PackageFolder $signedPackage -InstallFolder $device -SignedPackage
	Assert-Equal (Get-TopEntries) 'App,Config,System' 'signed package: the install folder holds only App, Config and System'
	Assert-Equal ((@(Get-ChildItem -LiteralPath $device -Recurse -File -Force -Filter '*.cat' | ForEach-Object { $_.FullName.Substring($device.Length + 1) }) | Sort-Object) -join ',') 'App\SelfX.Code.cat,Config\SelfX.Config.cat,System\App\SelfX.Code.cat,System\Config\SelfX.Config.cat' 'signed package: both catalogs are installed next to their lists (and in the private copy), nowhere else'
	Assert-Equal ((Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'System\App\SelfX.Code.cat')) -eq (Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'App\SelfX.Code.cat'))) $true 'signed package: the private copy has the same code catalog'
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $device 'System') -TrustedSids $privateSids) '' 'signed package: the private copy is private'
	Assert-Equal (Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'App\SelfX.Code.cat')) $verified.CodeCatalogHash 'signed package: the installed code catalog is the checked one'
	Assert-Equal (Get-SelfXFileSha256 -LiteralPath (Join-Path $device 'Config\SelfX.Config.cat')) $verified.ConfigCatalogHash 'signed package: the installed configuration catalog is the checked one'
	try { $installedCount = Test-SelfXInstalledFiles -InstallFolder $device -SignedPackage } catch { $installedCount = "refused: $($_.Exception.Message)" }
	Assert-Equal $installedCount $packageCount 'signed package: the installed folders match both lists (the catalogs are not counted)'
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledFiles -InstallFolder $device }) -match 'SelfX\.Code\.cat is not listed') $true 'mode Hash: an installed catalog is refused like every unlisted file'
	Assert-Equal (Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified $verified }) 'accepted' 'signed package: the installed lists and catalogs are the checked ones'
	Add-Content -LiteralPath (Join-Path $device 'App\SelfX.Code.cat') -Value ' '
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified $verified }) -match 'App\\SelfX\.Code\.cat.*changed between check and copy') $true 'a code catalog changed between check and copy is found'
	Copy-Item -LiteralPath (Join-Path $signedPackage 'SelfX.Code.cat') -Destination (Join-Path $device 'App\SelfX.Code.cat') -Force
	Remove-Item -LiteralPath (Join-Path $device 'Config\SelfX.Config.cat') -Force
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledFiles -InstallFolder $device -SignedPackage }) -match 'Config\\SelfX\.Config\.cat is missing') $true 'signed package: a missing installed catalog is refused'
	Copy-Item -LiteralPath (Join-Path $signedPackage 'Config\SelfX.Config.cat') -Destination (Join-Path $device 'Config\SelfX.Config.cat') -Force
	Add-Content -LiteralPath (Join-Path $device 'App\SelfX.Code.json') -Value ' '
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified $verified }) -match 'App\\SelfX\.Code\.json.*changed between check and copy') $true 'a code list changed between check and copy is found'
	Copy-Item -LiteralPath (Join-Path $signedPackage 'App\SelfX.Code.json') -Destination (Join-Path $device 'App\SelfX.Code.json') -Force
	Add-Content -LiteralPath (Join-Path $device 'Config\SelfX.Config.json') -Value ' '
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified $verified }) -match 'Config\\SelfX\.Config\.json.*changed between check and copy') $true 'a configuration list changed between check and copy is found'
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified ([pscustomobject]@{ CodeListHash = ''; ConfigListHash = '' }) }) -match 'checked SHA256.*is missing') $true 'installed lists without checked hashes are refused'
	Copy-Item -LiteralPath (Join-Path $signedPackage 'Config\SelfX.Config.json') -Destination (Join-Path $device 'Config\SelfX.Config.json') -Force
	Assert-Equal ((Get-Refusal { Test-SelfXInstalledLists -InstallFolder $device -Verified ([pscustomobject]@{ CodeListHash = $verified.CodeListHash; ConfigListHash = $verified.ConfigListHash }) }) -match 'checked SHA256 of App\\SelfX\.Code\.cat is missing') $true 'installed catalogs without checked hashes are refused'

	# 11. The trust anchor, in a test key of the current user (Install.ps1 uses HKLM\SOFTWARE\SelfX\Trust). The current user gets full
	#     control here so that the test can run without administrator rights and can remove the key again.
	$trustTestRoot = 'Software\SelfXInstallTest_' + [guid]::NewGuid().ToString('N')
	$trustKey = $trustTestRoot + '\Trust'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$place = @{ Hive = 'CurrentUser'; SubKey = $trustKey }
	$write = @{ Hive = 'CurrentUser'; SubKey = $trustKey; OwnerSid = $me; FullControlSids = @('S-1-5-18', 'S-1-5-32-544', $me) }
	$trusted = @('S-1-5-18', 'S-1-5-32-544', $me)
	Assert-Equal ($null -eq (Get-SelfXTrustAnchor @place)) $true 'anchor: no key gives no anchor'
	Set-SelfXTrustAnchor -Mode Signature -Signers @($signerC, $signerA) @write
	$anchor = Get-SelfXTrustAnchor @place
	Assert-Equal $anchor.Mode 'Signature' 'anchor: the mode Signature is written'
	Assert-Equal (@($anchor.Signers) -join '|') "$($signerC.ToUpperInvariant())|$signerA" 'anchor: the signers are written in upper case, in the given order'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($trustKey, $false)
	try {
		Assert-Equal $rawKey.GetValueKind('Mode') 'String' 'anchor: Mode is REG_SZ'
		Assert-Equal $rawKey.GetValueKind('Signers') 'MultiString' 'anchor: Signers is REG_MULTI_SZ'
		$acl = $rawKey.GetAccessControl([Security.AccessControl.AccessControlSections]'Access, Owner')
		Assert-Equal $acl.AreAccessRulesProtected $true 'anchor: the rights are not inherited'
		Assert-Equal $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value $me 'anchor: the owner is set (Install.ps1: Administrators, S-1-5-32-544)'
		$rules = @($acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
		Assert-Equal ((@($rules | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)) -join ',') ((@('S-1-5-18', 'S-1-5-32-544', 'S-1-5-32-545', $me) | Sort-Object -Unique) -join ',') 'anchor: rules only for SYSTEM, Administrators, Users (and the test user), all by SID'
		$userRule = @($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' })
		Assert-Equal $userRule.Count 1 'anchor: one rule for Users'
		Assert-Equal ([int]$userRule[0].RegistryRights) ([int][Security.AccessControl.RegistryRights]::ReadKey) 'anchor: Users can only read'
		foreach ($sid in 'S-1-5-18', 'S-1-5-32-544') { Assert-Equal ([int](@($rules | Where-Object { $_.IdentityReference.Value -eq $sid })[0].RegistryRights)) ([int][Security.AccessControl.RegistryRights]::FullControl) "anchor: full control for $sid" }
	} finally { $rawKey.Dispose() }
	Assert-Equal ($null -eq (Test-SelfXTrustAnchorState -Mode Signature -Signers @($signerC.ToUpperInvariant(), $signerA) -TrustedSids $trusted @place)) $true 'anchor: the state check accepts what was written'
	Assert-Equal ((Test-SelfXTrustAnchorState -Mode Signature -Signers @($signerC.ToUpperInvariant(), $signerA) @place) -match "can be changed by $me") $true 'anchor: an identity other than SYSTEM and Administrators with write rights is found'
	Assert-Equal (Test-SelfXTrustAnchorState -Mode Hash -TrustedSids $trusted @place) 'the mode is Signature' 'anchor: another mode than expected is found'
	Assert-Equal (Test-SelfXTrustAnchorState -Mode Signature -Signers @($signerA) -TrustedSids $trusted @place) 'the signers differ' 'anchor: other signers than expected are found'
	# Downgrade with the anchor of the registry: Signature -> Hash only with the switch.
	$answer = Get-Refusal { Resolve-SelfXTrustMode -InstalledMode (Get-SelfXTrustAnchor @place).Mode -SignatureRequested $false -AllowHashMode $false }
	Assert-Equal ($answer -match '-AllowHashMode') $true 'downgrade: an update without -TrustedSigner on a device with the anchor Signature stops'
	Assert-Equal (Get-SelfXTrustAnchor @place).Mode 'Signature' 'downgrade: the refused update leaves the anchor unchanged'
	Assert-Equal (Resolve-SelfXTrustMode -InstalledMode (Get-SelfXTrustAnchor @place).Mode -SignatureRequested $false -AllowHashMode $true) 'Hash' 'downgrade: with -AllowHashMode the mode is Hash'
	# A renewal: a second signer is added, the mode stays.
	Set-SelfXTrustAnchor -Mode Signature -Signers @("$signerA,$signerB") @write
	Assert-Equal (@((Get-SelfXTrustAnchor @place).Signers) -join '|') "$signerA|$signerB" 'anchor: a new list of signers replaces the old one'
	Assert-Equal ((Get-Refusal { Set-SelfXTrustAnchor -Mode Signature -Signers @('xyz') @write }) -match '^-TrustedSigner') $true 'anchor: the mode Signature is not written with an invalid list'
	Assert-Equal ((Get-Refusal { Set-SelfXTrustAnchor -Mode Signature @write }) -match '^-TrustedSigner') $true 'anchor: the mode Signature is not written without signers'
	Assert-Equal (@((Get-SelfXTrustAnchor @place).Signers) -join '|') "$signerA|$signerB" 'anchor: a refused write leaves the anchor unchanged'
	# Mode Hash: Signers is removed, also every other value and sub key.
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($trustKey, $true)
	try { $rawKey.SetValue('Other', 'x'); $rawKey.CreateSubKey('Sub').Dispose() } finally { $rawKey.Dispose() }
	Set-SelfXTrustAnchor -Mode Hash -Signers @($signerA) @write
	$anchor = Get-SelfXTrustAnchor @place
	Assert-Equal $anchor.Mode 'Hash' 'anchor: the mode Hash is written'
	Assert-Equal @($anchor.Signers).Count 0 'anchor: the mode Hash has no signers'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($trustKey, $true)
	try {
		Assert-Equal ((@($rawKey.GetValueNames()) | Sort-Object) -join ',') 'Mode' 'anchor: only the value Mode is left in the mode Hash'
		Assert-Equal @($rawKey.GetSubKeyNames()).Count 0 'anchor: a sub key is removed'
		# Content that Install.ps1 does not write counts as Invalid (and is treated like Signature by the downgrade check).
		$rawKey.SetValue('Mode', 'hash', [Microsoft.Win32.RegistryValueKind]::String)
		Assert-Equal (Get-SelfXTrustAnchor @place).Mode 'Invalid' 'anchor: another text than Hash or Signature is Invalid'
		$rawKey.SetValue('Mode', 1, [Microsoft.Win32.RegistryValueKind]::DWord)
		Assert-Equal (Get-SelfXTrustAnchor @place).Mode 'Invalid' 'anchor: a number as Mode is Invalid'
		$rawKey.DeleteValue('Mode')
		Assert-Equal (Get-SelfXTrustAnchor @place).Mode 'Invalid' 'anchor: a key without Mode is Invalid'
		$rawKey.SetValue('Mode', 'Signature', [Microsoft.Win32.RegistryValueKind]::String)
		$rawKey.SetValue('Signers', $signerA, [Microsoft.Win32.RegistryValueKind]::String)
		Assert-Equal (Get-SelfXTrustAnchor @place).Mode 'Invalid' 'anchor: Signers of another type than REG_MULTI_SZ is Invalid'
	} finally { $rawKey.Dispose() }
	Assert-Equal ((Get-Refusal { Resolve-SelfXTrustMode -InstalledMode (Get-SelfXTrustAnchor @place).Mode -SignatureRequested $false -AllowHashMode $false }) -match '-AllowHashMode') $true 'downgrade: an anchor that cannot be understood counts as Signature (fail closed)'

	# 11b. R1-R: the key of the debug mode HKLM\SOFTWARE\SelfX\Diagnostics, in a test key of the current user. The current user gets full
	#      control (and is the owner) here so that the test runs without administrator rights; Install.ps1 uses Administrators.
	$diagKey = $trustTestRoot + '\Diagnostics'
	$diagPlace = @{ Hive = 'CurrentUser'; SubKey = $diagKey }
	$diagWrite = @{ Hive = 'CurrentUser'; SubKey = $diagKey; OwnerSid = $me; FullControlSids = @('S-1-5-18', 'S-1-5-32-544', $me) }
	function Set-DiagRules([hashtable]$Extra = @{}, [bool]$Protect = $true) {
		$security = New-Object System.Security.AccessControl.RegistrySecurity
		$security.SetAccessRuleProtection($Protect, $false)
		foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $me) { $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow'))) }
		foreach ($sid in $Extra.Keys) { $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid][0], 'ContainerInherit', $Extra[$sid][1], 'Allow'))) }
		$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
		try { $key.SetAccessControl($security) } finally { $key.Dispose() }
	}
	Assert-Equal (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace) 'the key is missing' 'diagnostics: a missing key is found'
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'created' 'diagnostics: the installation creates the key'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $false)
	try {
		$acl = $rawKey.GetAccessControl([Security.AccessControl.AccessControlSections]'Access, Owner')
		Assert-Equal $acl.AreAccessRulesProtected $true 'diagnostics: the rights are not inherited'
		Assert-Equal $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value $me 'diagnostics: the owner is set (Install.ps1: Administrators, S-1-5-32-544)'
		$rules = @($acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
		Assert-Equal ((@($rules | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)) -join ',') ((@('S-1-5-18', 'S-1-5-32-544', 'S-1-5-32-545', $me) | Sort-Object -Unique) -join ',') 'diagnostics: rules only for SYSTEM, Administrators, Users (and the test user), all by SID'
		$userRule = @($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' })
		Assert-Equal ($userRule.Count -eq 1 -and [int]$userRule[0].RegistryRights -eq [int][Security.AccessControl.RegistryRights]::ReadKey) $true 'diagnostics: Users can only read'
		Assert-Equal (@($rawKey.GetValueNames()).Count + @($rawKey.GetSubKeyNames()).Count) 0 'diagnostics: a new key holds no value and no sub key'
	} finally { $rawKey.Dispose() }
	Assert-Equal ($null -eq (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace)) $true 'diagnostics: the state check accepts what was written'
	Assert-Equal ((Test-SelfXDiagnosticsKeyState @diagPlace) -match "is owned by $me|can be changed by $me") $true 'diagnostics: an owner or a writer other than SYSTEM and Administrators is found'
	# Update with a value DebugUntilUtc and nothing else: the key is not touched (no new last write time for the 72 hours).
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $true)
	try { $rawKey.SetValue('DebugUntilUtc', '2026-12-05T16:00:00Z', [Microsoft.Win32.RegistryValueKind]::String) } finally { $rawKey.Dispose() }
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'unchanged' 'diagnostics: an update leaves a clean key with DebugUntilUtc untouched'
	# Foreign values and sub keys go, DebugUntilUtc stays.
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $true)
	try { $rawKey.SetValue('Other', 'x'); $rawKey.CreateSubKey('Sub').Dispose() } finally { $rawKey.Dispose() }
	Assert-Equal (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace) 'the key has a sub key' 'diagnostics: a sub key is found'
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' 'diagnostics: a key with a foreign value and a sub key is repaired'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $false)
	try {
		Assert-Equal ((@($rawKey.GetValueNames()) | Sort-Object) -join ',') 'DebugUntilUtc' 'diagnostics: only DebugUntilUtc is left'
		Assert-Equal ([string]$rawKey.GetValue('DebugUntilUtc')) '2026-12-05T16:00:00Z' 'diagnostics: the value DebugUntilUtc stays as it was'
		Assert-Equal @($rawKey.GetSubKeyNames()).Count 0 'diagnostics: the sub key is removed'
	} finally { $rawKey.Dispose() }
	# Unsafe rights are found and repaired: Users with SetValue, CREATOR OWNER (only inherited further, as below HKLM\SOFTWARE), inherited rights.
	Set-DiagRules -Extra @{ 'S-1-5-32-545' = @('SetValue', 'None') }
	Assert-Equal (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace) 'the key can be changed by S-1-5-32-545' 'diagnostics: Users with SetValue is found'
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' 'diagnostics: Users with SetValue is repaired'
	# A value that a user could have written while the rights were unsafe must not count after the repair (the repair sets a new last
	# write time, from which the service counts the 72 hours): it is deleted.
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $false)
	try { Assert-Equal @($rawKey.GetValueNames()).Count 0 'diagnostics: a repair of unsafe rights deletes DebugUntilUtc' } finally { $rawKey.Dispose() }
	foreach ($unsafe in @(@{ Extra = @{ 'S-1-3-0' = @('FullControl', 'InheritOnly') }; Protect = $true; Name = 'the rule of CREATOR OWNER' }, @{ Extra = @{}; Protect = $false; Name = 'inherited rights' })) {
		Set-DiagRules -Extra $unsafe.Extra -Protect $unsafe.Protect
		$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $true)
		try { $rawKey.SetValue('DebugUntilUtc', '2026-12-05T16:00:00Z', [Microsoft.Win32.RegistryValueKind]::String) } finally { $rawKey.Dispose() }
		Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' "diagnostics: $($unsafe.Name) with a value is repaired"
		$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($diagKey, $false)
		try { Assert-Equal @($rawKey.GetValueNames()).Count 0 "diagnostics: a repair of $($unsafe.Name) deletes DebugUntilUtc" } finally { $rawKey.Dispose() }
	}
	Set-DiagRules -Extra @{ 'S-1-3-0' = @('FullControl', 'InheritOnly') }
	Assert-Equal (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace) 'the key can be changed by S-1-3-0' 'diagnostics: the inherit-only rule of CREATOR OWNER counts (as in the service)'
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' 'diagnostics: the rule of CREATOR OWNER is removed'
	Set-DiagRules -Protect $false
	Assert-Equal (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace) 'the rights are inherited' 'diagnostics: inherited rights are found'
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' 'diagnostics: inherited rights are repaired'
	Assert-Equal ($null -eq (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace)) $true 'diagnostics: after the repairs the key is as expected'
	# A key that is still wrong after writing stops the installation (the check after writing is replaced for this case only).
	$diagCheck = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXDiagnosticsKeyState' }, $true)
	Set-DiagRules -Extra @{ 'S-1-5-32-545' = @('SetValue', 'None') }
	function Test-SelfXDiagnosticsKeyState { param($Hive, $SubKey, $TrustedSids) return 'the key can be changed by S-1-5-32-545' }
	Assert-Equal ((Get-Refusal { Set-SelfXDiagnosticsKey @diagWrite }) -match '^The diagnostics key was written but is not as expected: the key can be changed by S-1-5-32-545') $true 'diagnostics: a key that is still unsafe after writing stops the installation'
	. ([scriptblock]::Create($diagCheck.Extent.Text))
	# The stop came after the rights were written, so the key is as expected again; make it unsafe once more.
	Assert-Equal ($null -eq (Test-SelfXDiagnosticsKeyState -TrustedSids $trusted @diagPlace)) $true 'diagnostics: the rights were written before the stop'
	Set-DiagRules -Extra @{ 'S-1-5-32-545' = @('SetValue', 'None') }
	Assert-Equal (Set-SelfXDiagnosticsKey @diagWrite) 'repaired' 'diagnostics: the real check is back'
	# Called once, right after the trust anchor and before the service is registered; never in the path -ConfigOnly.
	$callAt = $installText.IndexOf('(Set-SelfXDiagnosticsKey)')
	Assert-Equal (([regex]::Matches($installText, 'Set-SelfXDiagnosticsKey\)')).Count -eq 1 -and $callAt -gt $installText.IndexOf('Set-SelfXTrustAnchor -Mode $TrustMode -Signers $AllowedSigners') -and $callAt -lt $installText.IndexOf('	Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe $ServiceExe')) $true 'diagnostics: Install.ps1 creates the key once, after the anchor and before the service is registered'
	$configOnlyFunction = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-SelfXConfigOnly' }, $true)
	Assert-Equal ($null -ne $configOnlyFunction -and -not $configOnlyFunction.Extent.Text.Contains('Diagnostics')) $true 'diagnostics: the path -ConfigOnly does not touch the key'

	# 11c. F9: the service key HKLM\SOFTWARE\SelfX\Service (the service publishes the name of its pipe in PipeName), in a test key of the
	#      current user with the rights of the trust anchor; the current user is the owner and a writer here (Install.ps1: Administrators).
	$svcKey = $trustTestRoot + '\Service'
	$svcPlace = @{ Hive = 'CurrentUser'; SubKey = $svcKey }
	$svcWrite = @{ Hive = 'CurrentUser'; SubKey = $svcKey; OwnerSid = $me; FullControlSids = @('S-1-5-18', 'S-1-5-32-544', $me) }
	function Set-SvcRules([hashtable]$Extra = @{}, [bool]$Protect = $true) {
		$security = New-Object System.Security.AccessControl.RegistrySecurity
		$security.SetAccessRuleProtection($Protect, $false)
		foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $me) { $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow'))) }
		foreach ($sid in $Extra.Keys) { $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid][0], 'ContainerInherit', $Extra[$sid][1], 'Allow'))) }
		$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
		try { $key.SetAccessControl($security) } finally { $key.Dispose() }
	}
	function Get-SvcValueNames { $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $false); try { return ((@($key.GetValueNames()) | Sort-Object) -join ',') } finally { $key.Dispose() } }
	function Set-SvcValue([string]$Name, [string]$Value) { $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $true); try { $key.SetValue($Name, $Value, [Microsoft.Win32.RegistryValueKind]::String) } finally { $key.Dispose() } }
	Assert-Equal (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace) 'the key is missing' 'service key: a missing key is found'
	Assert-Equal (Set-SelfXServiceKey @svcWrite) 'created' 'service key: the installation creates the key'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $false)
	try {
		$acl = $rawKey.GetAccessControl([Security.AccessControl.AccessControlSections]'Access, Owner')
		Assert-Equal $acl.AreAccessRulesProtected $true 'service key: the rights are not inherited'
		Assert-Equal $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value $me 'service key: the owner is set when the key is created (Install.ps1: Administrators, S-1-5-32-544)'
		$rules = @($acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
		Assert-Equal ((@($rules | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)) -join ',') ((@('S-1-5-18', 'S-1-5-32-544', 'S-1-5-32-545', $me) | Sort-Object -Unique) -join ',') 'service key: rules only for SYSTEM, Administrators, Users (and the test user), all by SID'
		$userRule = @($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' })
		Assert-Equal ($userRule.Count -eq 1 -and [int]$userRule[0].RegistryRights -eq [int][Security.AccessControl.RegistryRights]::ReadKey) $true 'service key: Users can only read'
		Assert-Equal (@($rawKey.GetValueNames()).Count + @($rawKey.GetSubKeyNames()).Count) 0 'service key: a new key holds no value and no sub key'
	} finally { $rawKey.Dispose() }
	Assert-Equal ($null -eq (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace)) $true 'service key: the state check accepts what was written'
	Assert-Equal ((Test-SelfXServiceKeyState @svcPlace) -match "is owned by $me|can be changed by $me") $true 'service key: an owner or a writer other than SYSTEM and Administrators is found'
	# The value of the service stays on an update of a clean key; anything else in the key is not expected.
	Set-SvcValue 'PipeName' 'SelfX.Service'
	Assert-Equal (Set-SelfXServiceKey @svcWrite) 'unchanged' 'service key: an update leaves a clean key with PipeName untouched'
	Assert-Equal (Get-SvcValueNames) 'PipeName' 'service key: PipeName stays on an update of a clean key'
	Set-SvcValue 'Other' 'x'
	Assert-Equal (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace) "the key holds the value 'Other'" 'service key: a foreign value is found'
	Assert-Equal (Set-SelfXServiceKey @svcWrite) 'repaired' 'service key: a key with a foreign value is repaired'
	Assert-Equal (Get-SvcValueNames) '' 'service key: a repair removes every value (the service publishes its name again at its start)'
	# F34: the value DataFolder belongs to the key like PipeName; Publish-SelfXDataFolder writes only a fallback name of the fixed form and
	# removes the value for the fixed name.
	$f34Name = 'SelfXService.' + ('ab' * 16)
	Assert-Equal (Publish-SelfXDataFolder -DataFolder (Join-Path $root $f34Name) @svcWrite) 'fallback, published' 'F34: a fallback data folder is published'
	$f34Key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $false)
	try { Assert-Equal "$($f34Key.GetValue('DataFolder'))" $f34Name 'F34: the value DataFolder holds the name of the folder only' } finally { $f34Key.Dispose() }
	Assert-Equal ($null -eq (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace)) $true 'F34: a key with DataFolder is as expected'
	Assert-Equal (Set-SelfXServiceKey @svcWrite) 'unchanged' 'F34: an update leaves a clean key with DataFolder untouched'
	Assert-Equal (Publish-SelfXDataFolder -DataFolder (Join-Path $root 'SelfXService') @svcWrite) 'fixed name' 'F34: the fixed name removes the value'
	Assert-Equal ((Get-SvcValueNames) -split ',' -contains 'DataFolder') $false 'F34: no DataFolder after the fixed name'
	foreach ($f34Bad in @('SelfXService.ABABABABABABABABABABABABABABABAB', 'SelfXService.abab', 'Other', 'SelfXService.' + ('ab' * 16) + 'x')) {
		$f34Threw = $false
		try { $null = Publish-SelfXDataFolder -DataFolder (Join-Path $root $f34Bad) @svcWrite } catch { $f34Threw = $true }
		Assert-Equal $f34Threw $true "F34: '$f34Bad' is not published"
	}
	$f34Names = @(1..3 | ForEach-Object { New-SelfXFallbackDataName })
	Assert-Equal (@($f34Names | Where-Object { $_ -cmatch '\ASelfXService\.[0-9a-f]{32}\z' }).Count) 3 'F34: a new fallback name has the fixed form'
	Assert-Equal (@($f34Names | Sort-Object -Unique).Count) 3 'F34: every fallback name is new'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $true)
	try { $rawKey.CreateSubKey('Sub').Dispose() } finally { $rawKey.Dispose() }
	Assert-Equal (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace) 'the key has a sub key' 'service key: a sub key is found'
	Assert-Equal (Set-SelfXServiceKey @svcWrite) 'repaired' 'service key: a key with a sub key is repaired'
	$rawKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($svcKey, $false)
	try { Assert-Equal @($rawKey.GetSubKeyNames()).Count 0 'service key: the sub key is removed' } finally { $rawKey.Dispose() }
	# Unsafe rights: Users with SetValue, CREATOR OWNER (only inherited further, as below HKLM\SOFTWARE), inherited rights. The key is deleted
	# with a value another account could have written and created again with its owner and rights in one step.
	foreach ($unsafe in @(
			@{ Extra = @{ 'S-1-5-32-545' = @('SetValue', 'None') }; Protect = $true; Name = 'Users with SetValue'; Problem = 'the key can be changed by S-1-5-32-545' },
			@{ Extra = @{ 'S-1-3-0' = @('FullControl', 'InheritOnly') }; Protect = $true; Name = 'the rule of CREATOR OWNER'; Problem = 'the key can be changed by S-1-3-0' },
			@{ Extra = @{}; Protect = $false; Name = 'inherited rights'; Problem = 'the rights are inherited' })) {
		Set-SvcRules -Extra $unsafe.Extra -Protect $unsafe.Protect
		Set-SvcValue 'PipeName' 'SelfX.Service.0123456789abcdef0123456789abcdef'
		Assert-Equal (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace) $unsafe.Problem "service key: $($unsafe.Name) is found"
		Assert-Equal (Set-SelfXServiceKey @svcWrite) 'repaired' "service key: $($unsafe.Name) is repaired"
		Assert-Equal "$(Get-SvcValueNames)|$($null -eq (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace))" '|True' "service key: after the repair of $($unsafe.Name) the key is as expected and PipeName is gone"
	}
	# A key that is still wrong after writing stops the installation (the check after writing is replaced for this case only).
	$svcCheck = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXServiceKeyState' }, $true)
	Set-SvcRules -Extra @{ 'S-1-5-32-545' = @('SetValue', 'None') }
	function Test-SelfXServiceKeyState { param($Hive, $SubKey, $TrustedSids) return 'the key can be changed by S-1-5-32-545' }
	Assert-Equal ((Get-Refusal { Set-SelfXServiceKey @svcWrite }) -match '^The service key was written but is not as expected: the key can be changed by S-1-5-32-545') $true 'service key: a key that is still unsafe after writing stops the installation'
	. ([scriptblock]::Create($svcCheck.Extent.Text))
	Assert-Equal ($null -eq (Test-SelfXServiceKeyState -TrustedSids $trusted @svcPlace)) $true 'service key: the key was created again before the stop'
	# Called once, after the diagnostics key and before the service is registered (the service writes the key at its start); never in -ConfigOnly.
	$svcCallAt = $installText.IndexOf('(Set-SelfXServiceKey)')
	Assert-Equal (([regex]::Matches($installText, 'Set-SelfXServiceKey\)')).Count -eq 1 -and $svcCallAt -gt $installText.IndexOf('(Set-SelfXDiagnosticsKey)') -and $svcCallAt -lt $installText.IndexOf('	Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe $ServiceExe')) $true 'service key: Install.ps1 creates the key once, after the diagnostics key and before the service is registered'
	Assert-Equal ($null -ne $configOnlyFunction -and -not $configOnlyFunction.Extent.Text.Contains('SelfXServiceKey') -and -not $configOnlyFunction.Extent.Text.Contains('SelfX\Service')) $true 'service key: the path -ConfigOnly does not touch the key'
	$svcSetText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Set-SelfXServiceKey' }, $true).Extent.Text
	Assert-Equal ($svcSetText.Contains('$Base.CreateSubKey($SubKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, $Security)') -and $svcSetText.IndexOf('$Base.DeleteSubKeyTree($SubKey, $false)') -lt $svcSetText.IndexOf('$Base.CreateSubKey(') -and -not $svcSetText.Contains('SetAccessControl')) $true 'service key: a key that is not as expected is deleted and created with its rights in one step (no change of the rights of an existing key)'

	# 12. The main part of Install.ps1: order of the steps and the parameters.
	$parameters = @{}
	foreach ($parameter in $ast.ParamBlock.Parameters) { $parameters[$parameter.Name.VariablePath.UserPath] = $parameter.StaticType.Name }
	Assert-Equal $parameters['TrustedSigner'] 'String[]' 'Install.ps1 has the parameter -TrustedSigner (string[])'
	Assert-Equal $parameters['AllowHashMode'] 'SwitchParameter' 'Install.ps1 has the switch -AllowHashMode'
	Assert-Equal $installText.Contains('[CmdletBinding(PositionalBinding = $false)]') $true 'Install.ps1 binds parameters by name only'
	$order = @(
		'$InterruptedTrust = Get-SelfXInterruptedTrustMode -InstallFolder $InstallFolder',
		'$TrustMode = Resolve-SelfXTrustMode',
		'$VerifiedSignatures = Test-SelfXPackageSignatures -PackageFolder $PackageFolder',
		'$VerifiedBinaryHashes = Test-SelfXPrebuiltBinaries',
		'$CheckedFiles = Test-SelfXFileManifest -PackageFolder $PackageFolder',
		'$ToolVersion = Get-SelfXPackageToolVersion -PackageFolder $PackageFolder',
		'$ToolConfig = Read-SelfXXmlFile -Path $ToolConfigFile',
		'$PowerShell7 = Test-SelfXPowerShell7',
		'Initialize-SelfXDataFolder -Path $DataFolder',
		'Start-Transcript',
		'Restore-SelfXInterruptedUpdate -InstallFolder $InstallFolder -SafeDeleteExe $PackageDeleteHelper',
		'Invoke-SelfXPayloadExchange -PackageFolder $PackageFolder -InstallFolder $InstallFolder -SafeDeleteExe $PackageDeleteHelper -Steps $Steps -Saved $Saved -SignedPackage:($TrustMode -eq ''Signature'') -Verified $VerifiedSignatures'
	)
	# R3-R8: nothing is changed below %ProgramData% before every check that needs no change has passed: a package without SelfX.Code.json stops
	# before Initialize-SelfXDataFolder (above: order), and the check itself returns nothing for such a package (here, in the temporary folder).
	$noListPackage = Join-Path $root 'nolist'
	New-Item -ItemType Directory -Path (Join-Path $noListPackage 'App'), (Join-Path $noListPackage 'Config') -Force | Out-Null
	$noList = try { Test-SelfXFileManifest -PackageFolder $noListPackage } catch { 'refused' }
	Assert-Equal "$($null -eq $noList -or $noList -eq 'refused')|$(Test-Path -LiteralPath (Join-Path $noListPackage 'ProgramData'))" 'True|False' 'R3-R8: a package without SelfX.Code.json is refused by the check before the data folder; nothing is created'
	# Inside Install-SelfXRegistration: event log and anchor before the service (the service reads the anchor when it starts).
	$applyText = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Install-SelfXRegistration' }, $true).Extent.Text
	$position = -1
	foreach ($step in @('"Windows event log: " + (Initialize-SelfXEventLog)', 'Set-SelfXTrustAnchor -Mode $TrustMode -Signers $AllowedSigners', '(Set-SelfXDiagnosticsKey)', '(Set-SelfXServiceKey)', 'Set-SelfXServiceRegistration -Name $ServiceName', 'Set-SelfXTrayRunEntry -LauncherExe $LauncherExe')) {
		$found = $applyText.IndexOf($step, [StringComparison]::Ordinal)
		Assert-Equal ($found -gt $position) $true "Install-SelfXRegistration: '$step' comes after the step before it"
		if ($found -gt $position) { $position = $found }
	}
	# The mode -ConfigOnly has its own branch before the full installation (Test-InstallConfigOnly.ps1 checks it): the order is that of the full flow.
	$fullFlowText = $installText.Substring($installText.IndexOf('exit $ConfigOnlyExit', [StringComparison]::Ordinal))
	$position = -1
	foreach ($step in $order) {
		$found = $fullFlowText.IndexOf($step, [StringComparison]::Ordinal)
		Assert-Equal ($found -gt $position) $true "Install.ps1: '$step' comes after the step before it (mode and signatures before any change, anchor before the service)"
		if ($found -gt $position) { $position = $found }
	}
	# R3-N3: the run that finishes an interrupted update ends SelfX processes; it stands inside the Try whose Finally starts the status icon again.
	$restoreCalls = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Restore-SelfXInterruptedUpdate' }, $true))
	$insideTray = $false
	foreach ($call in $restoreCalls) {
		for ($parent = $call.Parent; $null -ne $parent; $parent = $parent.Parent) {
			if (($parent -is [Management.Automation.Language.TryStatementAst]) -and $parent.Finally -and $parent.Finally.Extent.Text.Contains('Start-SelfXTrayInSession') -and ($call.Extent.StartOffset -ge $parent.Body.Extent.StartOffset) -and ($call.Extent.EndOffset -le $parent.Body.Extent.EndOffset)) { $insideTray = $true }
		}
	}
	Assert-Equal "$($restoreCalls.Count)|$insideTray" '1|True' 'R3-N3: Restore-SelfXInterruptedUpdate is called once, inside the Try whose Finally starts the status icon again'
	Assert-Equal $installText.Contains('$SignatureRequested = $PSBoundParameters.ContainsKey(''TrustedSigner'')') $true 'Install.ps1: a given but empty -TrustedSigner is not the mode Hash'
	Assert-Equal $installText.Contains('Test-SelfXFileManifest -PackageFolder $PackageFolder -SignedPackage:($TrustMode -eq ''Signature'')') $true 'Install.ps1: the lists are checked in both modes'
	Assert-Equal ($installText -match '(?i)BUILTIN\\|NT AUTHORITY|Administratoren|''Everyone''|''Jeder''') $false 'Install.ps1 names accounts by SID only'

	# 13. Part 2: real signatures and real catalogs (test certificates of the current user). This part shows that the names of
	#     Test-FileCatalog, the hash algorithm and the status values are the ones the functions expect.
	Remove-Item -LiteralPath Function:\Get-AuthenticodeSignature, Function:\Test-FileCatalog
	# The test certificates must be trusted roots. With administrator rights they are added to Cert:\LocalMachine\Root (Windows asks
	# nothing there); without, to Cert:\CurrentUser\Root, where Windows shows a question that somebody has to answer. So the part runs
	# in CI only with administrator rights (a question would wait for ever) and elsewhere only when it is asked for.
	$rootLocation = $(if ($isAdminTest) { 'LocalMachine' } else { 'CurrentUser' })
	$canTrust = (($env:GITHUB_ACTIONS -eq 'true') -and $isAdminTest) -or ($env:SELFX_TEST_ALLOW_ROOT_IMPORT -eq '1')
	if (-not $canTrust) {
		Write-Output 'Skipped: real signatures and catalogs need a trusted test root; set SELFX_TEST_ALLOW_ROOT_IMPORT=1 (adds two test certificates to the trusted roots until the end of the test: Cert:\LocalMachine\Root with administrator rights, otherwise Cert:\CurrentUser\Root with a question of Windows) or run in CI.'
	}
	else {
		$testCertificates = New-Object System.Collections.Generic.List[string]
		$testRoots = New-Object System.Collections.Generic.List[string]
		function New-TestSigner([string]$Name) {
			$created = New-SelfSignedCertificate -Subject "CN=SelfX Install Test $Name $([guid]::NewGuid().ToString('N'))" -CertStoreLocation 'Cert:\CurrentUser\My' -Type CodeSigningCert -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -KeyUsage DigitalSignature
			$testCertificates.Add($created.Thumbprint)
			return (Get-Item -LiteralPath "Cert:\CurrentUser\My\$($created.Thumbprint)")
		}
		function Add-TestRoot($Certificate) {
			$store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', $rootLocation)
			$store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
			try { $store.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, $Certificate.RawData))) } finally { $store.Close() }
			$testRoots.Add($Certificate.Thumbprint)
		}
		try {
			$certA = New-TestSigner 'A'
			$certB = New-TestSigner 'B'
			# A third certificate that is never added to the trusted roots.
			$certC = New-TestSigner 'C'
			Add-TestRoot $certA
			Add-TestRoot $certB
			$real = Join-Path $root 'real\package'
			$realCatalogs = Join-Path $root 'real\catalogs'
			function New-RealPackage($Certificate) {
				foreach ($folder in $real, $realCatalogs) { if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force } }
				New-Item -ItemType Directory -Path (Join-Path $real 'App\Languages'), (Join-Path $real 'App\Scripts_to_run'), (Join-Path $real 'Bin'), (Join-Path $real 'Service\SelfXService'), $realCatalogs -Force | Out-Null
				$scripts = @('Install.ps1', 'Uninstall.ps1', 'App\Self_X.ps1', 'App\Scripts_to_run\SelfX_Device_Restart.ps1') | ForEach-Object { Join-Path $real $_ }
				foreach ($scriptFile in $scripts) { [IO.File]::WriteAllText($scriptFile, "Write-Output 'SelfX install test'`r`n", (New-Object System.Text.UTF8Encoding($false))) }
				[IO.File]::WriteAllText((Join-Path $real 'App\SelfX.Code.json'), '{ "ManifestVersion": 1, "ToolVersion": "3.1.0", "Files": {} }')
				[IO.File]::WriteAllText((Join-Path $real 'App\Languages\de.xml'), '<Language />')
				[IO.File]::WriteAllText((Join-Path $real 'Bin\SelfX.Binaries.json'), '{}')
				[IO.File]::WriteAllText((Join-Path $real 'Service\SelfXService\SelfXService.cs'), '// source')
				$null = Set-SelfXCodeSignature -Path $scripts -Certificate $Certificate
				# Detection.ps1 at the top stays unsigned (the one exception); the catalog of the code covers it.
				[IO.File]::WriteAllText((Join-Path $real 'Detection.ps1'), "Write-Output 'detection'`r`n", (New-Object System.Text.UTF8Encoding($false)))
				# The catalog of the code is written before the folder Config exists, so it lists everything outside Config.
				$null = New-SelfXSignedCatalog -Path $real -CatalogFilePath (Join-Path $realCatalogs 'SelfX.Code.cat') -Certificate $Certificate
				New-Item -ItemType Directory -Path (Join-Path $real 'Config\Branding') -Force | Out-Null
				[IO.File]::WriteAllText((Join-Path $real 'Config\Tool_Config.xml'), '<GUI_Config />')
				[IO.File]::WriteAllText((Join-Path $real 'Config\Branding\logo.png'), 'png')
				[IO.File]::WriteAllText((Join-Path $real 'Config\SelfX.Config.json'), '{ "ManifestVersion": 1, "Files": {} }')
				$null = New-SelfXSignedCatalog -Path (Join-Path $real 'Config') -CatalogFilePath (Join-Path $realCatalogs 'SelfX.Config.cat') -Certificate $Certificate
				Move-Item -LiteralPath (Join-Path $realCatalogs 'SelfX.Config.cat') -Destination (Join-Path $real 'Config\SelfX.Config.cat')
				Move-Item -LiteralPath (Join-Path $realCatalogs 'SelfX.Code.cat') -Destination (Join-Path $real 'SelfX.Code.cat')
			}
			function Test-Real([string[]]$Allowed) { return (Get-Refusal { Test-SelfXPackageSignatures -PackageFolder $real -AllowedThumbprint $Allowed }) }
			New-RealPackage $certA
			$watch = [Diagnostics.Stopwatch]::StartNew()
			$answer = Test-Real @($certA.Thumbprint)
			$watch.Stop()
			Assert-Equal $answer 'accepted' 'real signatures: a signed package with both catalogs and an unsigned Detection.ps1 at the top is accepted'
			Write-Output "Real signatures: the check of the small test package took $($watch.ElapsedMilliseconds) ms."
			Assert-Equal (Test-SelfXSignedCatalog -CatalogFilePath (Join-Path $real 'Config\SelfX.Config.cat') -Path (Join-Path $real 'Config') -AllowedThumbprint $certA.Thumbprint).Reason 'Ok' 'real signatures: the signing library accepts the same configuration catalog'
			Assert-Equal ((Test-Real @($certB.Thumbprint)) -match 'SignerNotAllowed') $true 'real signatures: another allowed signer than the one that signed is refused'
			Add-Content -LiteralPath (Join-Path $real 'App\Self_X.ps1') -Value '# added after the signature block'
			$answer = Test-Real @($certA.Thumbprint)
			Assert-Equal ($answer -ne 'accepted') $true "real signatures: a script with text added after the signature block is refused ($answer)"
			Write-Output "Real signatures: text added after the signature block is refused with: $answer"
			New-RealPackage $certA
			$changedScript = Join-Path $real 'App\Self_X.ps1'
			[IO.File]::WriteAllText($changedScript, "Write-Output 'changed'`r`n" + [IO.File]::ReadAllText($changedScript), (New-Object System.Text.UTF8Encoding($false)))
			$answer = Test-Real @($certA.Thumbprint)
			Assert-Equal ($answer -match 'App\\Self_X\.ps1 \(HashMismatch\)') $true "real signatures: a script changed before the signature block is refused ($answer)"
			New-RealPackage $certA
			[IO.File]::WriteAllText((Join-Path $real 'App\Scripts_to_run\Added.ps1'), "Write-Output 'unsigned'`r`n")
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'Added\.ps1 \(NotSigned\)') $true 'real signatures: an added unsigned script is refused'
			New-RealPackage $certA
			[IO.File]::WriteAllText((Join-Path $real 'App\Detection.ps1'), "Write-Output 'unsigned'`r`n")
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'App\\Detection\.ps1 \(NotSigned\)') $true 'real signatures: an unsigned Detection.ps1 in App is refused (only the file at the top is the exception)'
			New-RealPackage $certA
			Add-Content -LiteralPath (Join-Path $real 'Detection.ps1') -Value '# changed'
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'SelfX\.Code\.cat.*FilesDiffer \(changed: detection\.ps1\)') $true 'real catalog: a changed unsigned Detection.ps1 at the top is refused'
			New-RealPackage $certA
			Add-Content -LiteralPath (Join-Path $real 'Config\Tool_Config.xml') -Value '<!-- changed -->'
			$answer = Test-Real @($certA.Thumbprint)
			Assert-Equal ($answer -match 'SelfX\.Config\.cat.*FilesDiffer \(changed: tool_config\.xml\)') $true "real catalog: a changed XML is refused ($answer)"
			New-RealPackage $certA
			[IO.File]::WriteAllText((Join-Path $real 'Config\Branding\added.png'), 'png')
			$answer = Test-Real @($certA.Thumbprint)
			Assert-Equal ($answer -match 'SelfX\.Config\.cat.*not in the catalog: branding\\added\.png') $true "real catalog: an added file in Config is refused ($answer)"
			New-RealPackage $certA
			Add-Content -LiteralPath (Join-Path $real 'App\Languages\de.xml') -Value '<!-- changed -->'
			$answer = Test-Real @($certA.Thumbprint)
			Assert-Equal ($answer -match 'SelfX\.Code\.cat.*FilesDiffer \(changed: app\\languages\\de\.xml\)') $true "real catalog: a changed language file is refused ($answer)"
			New-RealPackage $certA
			Add-Content -LiteralPath (Join-Path $real 'App\SelfX.Code.json') -Value ' '
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'SelfX\.Code\.cat.*changed: app\\selfx\.code\.json') $true 'real catalog: a changed SelfX.Code.json is refused'
			New-RealPackage $certA
			$bytes = [IO.File]::ReadAllBytes((Join-Path $real 'SelfX.Code.cat'))
			$bytes[[int]($bytes.Length / 2)] = $bytes[[int]($bytes.Length / 2)] -bxor 0xFF
			[IO.File]::WriteAllBytes((Join-Path $real 'SelfX.Code.cat'), $bytes)
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'SelfX\.Code\.cat is not a valid signed catalog.*(CatalogSignature|Error)') $true 'real catalog: a damaged catalog is refused'
			New-RealPackage $certB
			Assert-Equal ((Test-Real @($certA.Thumbprint)) -match 'SignerNotAllowed') $true 'real signatures: a package signed by another trusted certificate is refused'
			Assert-Equal (Test-Real @($certA.Thumbprint, $certB.Thumbprint)) 'accepted' 'real signatures: the same package is accepted when its signer is in the list'
			# A script signed by a certificate whose root the device does not trust: the status is not Valid, also when the thumbprint is allowed.
			New-RealPackage $certA
			$null = Set-AuthenticodeSignature -LiteralPath (Join-Path $real 'App\Self_X.ps1') -Certificate $certC -HashAlgorithm SHA256
			$answer = Test-Real @($certA.Thumbprint, $certC.Thumbprint)
			Assert-Equal ($answer -match 'App\\Self_X\.ps1 \(NotTrusted\)') $true "real signatures: a signer whose root the device does not trust is refused ($answer)"
		}
		finally {
			foreach ($thumbprint in $testRoots) {
				$store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', $rootLocation)
				$store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
				try { foreach ($entry in @($store.Certificates | Where-Object { $_.Thumbprint -eq $thumbprint })) { $store.Remove($entry) } } finally { $store.Close() }
			}
			foreach ($thumbprint in $testCertificates) { Remove-Item -LiteralPath "Cert:\CurrentUser\My\$thumbprint" -DeleteKey -Force -ErrorAction SilentlyContinue }
			Assert-Equal @(Get-ChildItem "Cert:\$rootLocation\Root" | Where-Object { $testRoots -contains $_.Thumbprint }).Count 0 'no test certificate is left in the trusted roots'
			Assert-Equal @(Get-ChildItem Cert:\CurrentUser\My | Where-Object { $testCertificates -contains $_.Thumbprint }).Count 0 'no test certificate is left in Cert:\CurrentUser\My'
		}
	}
}
finally {
	if ($trustTestRoot) { try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($trustTestRoot, $false) } catch { Write-Output "The test key HKCU\$trustTestRoot could not be removed: $($_.Exception.Message)" } }
	Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

# The status icon started by Install.ps1 (SYSTEM) gets empty standard handles. SelfX.exe is a console program: without
# STARTF_USESTDHANDLES Windows copies the output file or pipe of the installer into it and its PowerShell, and an Intune or
# SCCM wrapper that waits for the end of that output waits as long as the status icon runs.
$starterSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXSessionStarter.cs'))
$starterStart = $starterSource.Substring($starterSource.IndexOf('static string StartInSession('))
$starterStart = $starterStart.Substring(0, $starterStart.IndexOf('CreateProcessAsUser('))
Assert-Equal ($starterSource -match 'const int STARTF_USESTDHANDLES = 0x00000100;') $true 'status icon start: STARTF_USESTDHANDLES has its Windows value'
Assert-Equal ($starterStart -match 'startup\.dwFlags = STARTF_USESHOWWINDOW \| STARTF_USESTDHANDLES;') $true 'status icon start: the standard handles of the installer are not passed on'
foreach ($name in 'hStdInput', 'hStdOutput', 'hStdError') {
	Assert-Equal ($starterStart -match "startup\.$name = IntPtr\.Zero;") $true "status icon start: $name is empty"
}
Assert-Equal ($starterSource -match 'CreateProcessAsUser\(token, applicationPath, commandLine, IntPtr\.Zero, IntPtr\.Zero, false,') $true 'status icon start: no handle is inherited'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
