<#
.SYNOPSIS
    Run isolated health-check regression tests without querying or changing this computer.
.DESCRIPTION
    All system data and external process calls are mocked. No service is installed, no task
    is registered and no extension script is executed. Module autoloading is disabled.
.NOTES
    Version: 3.2.4
    History:
        3.1.0  2026-11-27  fubu2k          Repairs with two parts (UserScript / UserRemediation): collection, client check, service whitelist,
                                           "Free up space" in SelfX (user part, then SYSTEM part, result text, never in "Fix all problems").
        3.1.0  2026-11-27  fubu2k          Environment_Mode: repairs not classified Show are not returned with TerminalServer (also with a
                                           missing or unreadable Tool_Config.xml); SelfXEnvironment.ps1; classification in the service whitelist.
        3.1.0  2026-11-28  fubu2k          TerminalServer_Health and the view of a user; system information without rows of the class Server
                                           and without the kinds of connection; answer UNAVAILABLE TerminalServer in the client.
        3.1.0  2026-11-28  fubu2k          The mode comes from the product type of Windows (mocked: the CI runs on Windows Server); an old
                                           Environment_Mode in Tool_Config.xml and an unreadable file do not change it.
        3.1.0  2026-11-28  fubu2k          Row "Company apps": known error codes get an explanation in the language of the user
                                           (Add-SelfXAppErrorText); unknown codes, other rows and texts without a code stay unchanged.
        3.1.0  2026-11-28  fubu2k          Row "Company apps": a download without progress for StalledMinutes (limits, default, invalid values,
                                           installed, failed and not applicable apps), the reader of the download folder, the app list (at most
                                           20, check in the client), APPRETRY in the client and the note in the language of the user.
        3.1.0  2026-11-28  fubu2k          Apps carry the error code of a failed app; inventory file of the service (line with fixed schema,
                                           no names or detail texts, off by default, DTD, rotation, terminal server Off, no link followed).
        3.1.0  2026-11-28  fubu2k          Pipe server check: RUN and APPRETRY require a confirmed server (undetermined, failed and foreign refused).
        3.1.0  2026-11-28  fubu2k          The check of the pipe server is made by SelfXNative.dll (static check of the client).
        3.1.0  2026-11-28  fubu2k          A finished catalogue action through the service writes the history line (Write-SelfXActionRecord).
        3.1.0  2026-11-29  fubu2k          Row SearchIndex and field FixBlocked: order of the blocks, Fix all, checks of the client (Reason, FixBlocked, FixBlockedUntil).
        3.1.0  2026-11-29  fubu2k          On-premises AI interface removed: a finished action writes no history line (DiagnosticPayload.ps1 is gone).
        3.1.0  2026-11-29  fubu2k          Row Updates: Remediation Settings (page windowsupdate-action of the Settings app) returned as
                                           SettingsPage, never a script; invalid pages and Settings with Script rejected; client check.
        3.1.0  2026-11-29  fubu2k          Windows Update orchestrator removed: updates that wait for the restart come from the Windows Update
                                           Agent (Get-SelfXWuaRebootTitles, IUpdate.RebootRequired); the real readers run against mocked COM
                                           objects (criteria, offline search, result codes, BrowseOnly, RebootRequired).
        3.1.0  2026-11-29  fubu2k          Row SearchIndex: Pending (IndexBusy) while the catalog is busy after a rebuild by SelfX (valid LastResetUtc
                                           inside the cooldown, only states 2 and 3), OK without it; shipped repair SelfX_Search_ResetIndex.ps1 is active (attributes).
        3.1.0    2026-11-30  fubu2k               Guided run (26c-3): "Free up space" reports busy and a missing user script as results of the flow; with a flow the result
                                              with free space before and now goes into the card
        3.1.0    2026-11-30  fubu2k               Review 26c-3: a missing user script ends the flow with NotStarted; after the part of the user BUSY and
                                              "not needed" are Partial (real Complete-SelfXFlow), never "I changed nothing"
        3.1.1    2026-12-01  fubu2k               Empty catch blocks of HealthStatus.ps1 log one fixed line: a failing Windows Update Agent leaves the exception type, never its text
        3.1.1    2026-12-02  fubu2k               Error text of the status job: ConvertTo-SelfXStatusMessage (paths, control characters, length) and the
                                              message of Get-SelfXStatusData
        3.1.1    2026-12-02  fubu2k               Window: the catch of the status timer (EndInvoke) uses ConvertTo-SelfXStatusMessage (static check)
    3.1.1    2026-12-03  fubu2k               B44: "Fix all problems" takes its list from Get-SelfXFixAllConfirm (SelfXFlow.ps1); the static check reads
                                              the exclusions there
    3.1.2    2026-12-03  fubu2k               B22: plain texts of the device status (ConvertTo-SelfXHealthPlainText), the drive named once, the cache schema; B22-R: company text and own
                                              messages, one app, the old detail of the cache, number formats of other cultures, texts, the choice of the text on the card and in the tray
    3.1.3    2026-12-03  fubu2k               B54: switches IME, Defender and BitLocker (on, off, missing, invalid with a warning, single recheck), no
                                              repair for a check that is off, status icon OK and Warning with test data, full check after a single
                                              recheck without a row (static)
    3.1.4    2026-12-03  fubu2k               B54 review: two elements of a switch (both orders) keep the check on; Get-SelfXSingleCheckFollowUp of the
                                              window with data; the delay of the full check is longer than HealthCooldownSeconds; text check of the window code gone
    3.1.5    2026-12-03  fubu2k               B22-S: the service marks the text of a health script (DetailSource); the client checks the mark; the window shows company text only with it
    3.1.6    2026-12-03  fubu2k               B23: the repair of the compliance row only for a cause of its area (Causes, SELFX-CAUSES line, Advice); review: no advice with the status Error, the three cause id lists are compared from the files, button text 'Update virus signatures'
    3.1.7    2026-12-03  fubu2k               B62: row Applications with When="NotOK": the app retry only for a failed or stalled app (Error), none on Unknown (no IME cache, installation running); When="Always" unchanged
    3.1.8    2026-12-03  fubu2k               C13: status message test for the C1 control characters (U+0080 to U+009F) and plain ASCII check of SystemInfo.ps1
    3.1.9    2026-12-04  fubu2k               R2-F: the row Applications names no app of a user account (Scope of the reader, label, retry list, exclusion by name and ID);
                                              a key that is not an app and a malformed cache give a fixed text, no key path and no user object ID
    3.1.10   2026-12-04  fubu2k               R5b-R: an unexpected, empty or missing mode follows the terminal server rule in
                                              Test-SelfXShownInEnvironment, Test-SelfXRemediationOffered and ConvertTo-SelfXHealthAccess
    3.1.11   2026-12-05  fubu2k               V1: row "VLAN ID" of the System information (adapters that are up, sorted, no row without a tag or when the
                                              adapters cannot be read, terminal server only with the rows of the class Server)
    3.1.12   2026-12-05  fubu2k               R7: the service is the folder Service\SelfXService (partial files): built from there, the pause of
                                              the service is read from all its files
    3.1.13   2026-12-06  fubu2k               F14: CheckedAt of a row is UTC; a single check of another row keeps the own time of an old not-OK row, so
                                              the rule of the service for When="NotOK" (AnyHealthRowNotOk) does not count it; a single check of the
                                              row itself gives it a new time (still not OK counts, OK again does not)
    3.1.14   2026-12-06  fubu2k               F11: the pipe server check refuses every request (also PING, STATUS, HEALTH) when the server is undetermined,
                                              the check fails or the state is unexpected; STATUS, HEALTH, a single check and PING then show "not available"
                                              and the answer is not read
    3.1.15   2026-12-06  fubu2k               F9: the published pipe name (test key below HKCU): only from a protected key, only REG_SZ in the exact
                                              form of a fallback name; the choice of the name with mocks (published name first, the fixed name once
                                              when nothing was sent, no repeat after a request was sent, another pipe name as given)
    3.1.16   2026-12-06  fubu2k               F8: rejected requests are in SelfXService.Requests.log (not in SelfXService.log); LimitKey takes the SID only
                                              and has no key for a caller without SID
    3.1.17   2026-12-06  fubu2k               F10: the limit key is the SID only (no fallback by user name); with -WaitForTurn the client sends
                                              HEALTH, RUN and APPRETRY again while the answer is BUSY (interval, maximum time, WaitState, only BUSY
                                              is sent again, an error of the connection ends the wait); without it one request as before;
                                              Get-SelfXHealthCheckInfo and Get-SelfXStatusData pass -WaitForTurn and -WaitState only when given;
                                              the window waits with System actions, app retries and checks (not the cached status), the status
                                              icon with its full check and says so with Tray_Waiting_Text (the text of the window without the
                                              sentence about the window, checked in every language file)
    3.1.18   2026-12-06  fubu2k               B63: log line of a row (Format-SelfXHealthLogLine): drive and service name in brackets, no "C::",
                                              row without name, a name with a closing bracket or a line break, the detail stays unchanged
    3.1.19   2026-12-07  fubu2k               F5: network path and check of the network drives in the collector (default, setting, terminal server)
    3.1.20   2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.21   2026-12-09  fubu2k               A waiting request survives a short restart of the service (mock with RequestSent)
    3.1.22   2026-12-09  fubu2k               Window: the banner of a status that cannot be read shows no error text; a failed cached read is logged once per text
    3.1.23   2026-12-09  fubu2k               Window: Format-SelfXTime -WithDate for the saved system information and the end of the pause of the search rebuild
    3.1.24   2026-12-13  fubu2k               F26: row SearchIndex with the real reader of the memory: only the SearchIndexer.exe of WSearch counts (process ID
                                              of the service, name, session 0), a SearchIndexer.exe of a user never; an unreadable service is unreadable
    3.1.25   2026-12-13  fubu2k               The stand-in of Start-SelfXHiddenPowerShell accepts -UserAction (user part of a repair, F38)
    3.1.26   2026-12-25  fubu2k               Proxy passwords with special characters, formulas after a separator in a value of the CSV export, names with
                                              line breaks in the log line, Read-SelfXTextLimited
    3.2.0    2026-12-28  fubu2k               "Fix all problems": the results are attempts for the ticket
    3.2.1    2026-12-28  fubu2k               Row Updates: updates that failed repeatedly (rule, reader of the history with a mocked Windows Update Agent,
                                              format and length of the detail, sentence for the user)
    3.2.2    2026-12-28  fubu2k               Row SecureBoot (Secure Boot certificates): states, no row without Secure Boot, texts, switch, client, inventory
    3.2.3    2026-12-28  fubu2k               Fields for the events 4024 and 4025: FailedUpdates (also empty, missing when nothing is known) and Certificates
    3.2.4    2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
#>
$ErrorActionPreference = 'Stop'
Import-Module Microsoft.PowerShell.Utility
Import-Module Microsoft.PowerShell.Management
$PSModuleAutoLoadingPreference = 'None'
$sources = Join-Path $PSScriptRoot 'Sources'
. "$sources\HealthStatus.ps1"
# The mode comes from the product type of Windows (SelfXEnvironment.ps1). The tests set it: a developer PC runs Windows 11, the CI
# Windows Server. The real registry read is checked once below.
$script:productType = 'WinNT'
$script:realProductType = Get-SelfXWindowsProductType
function Get-SelfXWindowsProductType { $script:productType }
. "$sources\SelfXServiceClient.ps1"
. "$sources\SelfXNetwork.ps1"
. "$sources\SystemInfo.ps1"
. "$sources\Localization.ps1"
# Logger functions without Initialize-SelfXLog: they write nothing during the tests.
. "$sources\SelfXLog.ps1"
$appReader = (Get-Command Get-SelfXAppReports).ScriptBlock
$rebootReader = (Get-Command Get-SelfXPendingRebootMarkers).ScriptBlock
$updateSearchReader = (Get-Command Get-SelfXUpdateSearchResult).ScriptBlock
$updateHistoryReader = (Get-Command Get-SelfXUpdateHistory).ScriptBlock
$wuaRebootTitlesReader = (Get-Command Get-SelfXWuaRebootTitles).ScriptBlock
$downloadReader = (Get-Command Get-SelfXAppDownloads).ScriptBlock
$searchMemoryReader = (Get-Command Get-SelfXSearchIndexerMemory).ScriptBlock

# Makes the service type available: loads the program built from the real project file (same compiler settings and
# packages as the release build). Runs in PowerShell 7 and needs the .NET SDK 10.
function Add-SelfXServiceType {
	param([string]$Path)
	$project = Join-Path (Split-Path -Parent $Path) 'Projects\SelfXService\SelfXService.csproj'
	$output = Join-Path ([IO.Path]::GetTempPath()) ('SelfXServiceBuild_' + [guid]::NewGuid().ToString('N'))
	# global.json in the repository root selects the SDK.
	Push-Location (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $Path)))
	try { $log = @(& dotnet build $project -c Release -o $output --nologo -v q 2>&1); $code = $LASTEXITCODE } finally { Pop-Location }
	if ($code -ne 0) { throw ("dotnet build of the service failed:`n" + (($log | Select-Object -Last 15) -join "`n")) }
	[void][Reflection.Assembly]::LoadFrom((Join-Path $output 'SelfXService.dll'))
}

$script:assertions = 0
function Assert-Equal($Actual, $Expected, $Message) {
    $script:assertions++
    # CI sets SELFX_TEST_TRACE, so the output of a test that hangs shows where it stopped.
    if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
    if ($Actual -ne $Expected) { throw "$Message : expected '$Expected', got '$Actual'." }
}
function Assert-Throws([scriptblock]$Action, $Message) {
    $threw = $false
    try { & $Action | Out-Null } catch { $threw = $true }
    Assert-Equal $threw $true $Message
}

# Each involved command resolves to a function mock, never to an autoloaded system module.
function Get-Service { param($Name, $ErrorAction) if ($script:serviceMissing) { throw 'Mock service missing' }; [pscustomobject]@{ Status = $script:serviceState } }
function Get-CimInstance { param($ClassName, $Filter, $ErrorAction) $script:disks }
function Get-SelfXDefenderStatus { if ($script:defenderMissing) { throw 'Mock access denied' }; $script:defender }
function Get-SelfXBitLockerVolumes { $script:volumes }
$script:secureBoot = 'On'
$script:secureBootState = [pscustomobject]@{ Status = 'Updated'; Error = 0; ErrorEvent = 0 }
function Get-SelfXSecureBootEnabled { switch ($script:secureBoot) { 'Legacy' { throw [System.PlatformNotSupportedException]::new('Mock legacy BIOS') } 'Denied' { throw 'Mock registry denied' } default { return ($script:secureBoot -eq 'On') } } }
function Get-SelfXSecureBootCertificateState { $script:secureBootState }
# Like the real reader, every report has a Scope: Device (key of the device, user ID all zeros) or User (key of a user account). Older mocks without it are device apps.
function Get-SelfXAppReports { foreach ($report in @($script:reports)) { if ($report -and -not $report.PSObject.Properties['Scope']) { $report | Add-Member -NotePropertyName Scope -NotePropertyValue 'Device' }; $report } }
$script:downloads = @{}
function Get-SelfXAppDownloads { $script:downloads }
function Get-SelfXPendingRebootMarkers { if ($script:rebootFails) { throw 'Mock registry denied' }; $script:rebootMarkers }
function Get-SelfXUpdateSearchResult { if ($script:updateFails) { throw 'Mock WUA unavailable' }; $script:updateSearch }
function Get-SelfXUpdateHistory { if ($script:updateHistoryFails) { throw 'Mock history denied' }; $script:updateHistory }
function Get-SelfXWuaRebootRequired { if ($script:wuaRebootFails) { throw 'Mock WUA denied' }; [bool]$script:wuaReboot }
function Get-SelfXWuaRebootTitles { if ($script:wuaTitlesFail) { throw 'Mock WUA search denied' }; @($script:wuaRebootTitles) }
function Get-SelfXRestartTimes { if ($script:restartTimesFail) { throw 'Mock times denied' }; [pscustomobject]@{ LastBoot = $script:restartBoot; LastInstall = $script:restartInstall } }
function Invoke-SelfXHealthScript { param($Path, $TimeoutSeconds) if ($script:timeout) { throw 'Mock timeout' }; [pscustomobject]@{ ExitCode = $script:exitCode; Output = $script:checkOutput } }
function Start-Process { throw 'Forbidden in tests' }
function Invoke-CimMethod { throw 'Forbidden in tests' }
function Register-ScheduledTask { throw 'Forbidden in tests' }
function New-ScheduledTask { throw 'Forbidden in tests' }
function New-ScheduledTaskAction { throw 'Forbidden in tests' }
function New-ScheduledTaskTrigger { throw 'Forbidden in tests' }
function New-ScheduledTaskPrincipal { throw 'Forbidden in tests' }
function New-ScheduledTaskSettingsSet { throw 'Forbidden in tests' }
foreach ($name in @('Get-Service','Get-CimInstance','Get-SelfXDefenderStatus','Get-SelfXBitLockerVolumes','Get-SelfXSecureBootEnabled','Get-SelfXSecureBootCertificateState',
    'Get-SelfXAppReports','Get-SelfXAppDownloads','Get-SelfXPendingRebootMarkers','Get-SelfXUpdateSearchResult','Get-SelfXUpdateHistory','Get-SelfXWuaRebootRequired','Get-SelfXWuaRebootTitles','Get-SelfXRestartTimes',
    'Invoke-SelfXHealthScript','Start-Process','Invoke-CimMethod',
    'Register-ScheduledTask','New-ScheduledTask','New-ScheduledTaskAction','New-ScheduledTaskTrigger',
    'New-ScheduledTaskPrincipal','New-ScheduledTaskSettingsSet')) {
    Assert-Equal (Get-Command $name).CommandType Function "Mock resolution: $name"
}
$originalRoot = $env:SystemRoot
$env:SystemRoot = 'Z:\SelfX-Nonexistent-Test-Windows'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXHealthTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
# Mode Client (product type WinNT): the repairs are offered.
[IO.File]::WriteAllText((Join-Path $temp 'Tool_Config.xml'), '<GUI_Config />')
try {
    $script:serviceState = 'Running'
    Assert-Equal (Get-SelfXServiceHealth IME).Status OK 'Running service'
    $script:serviceState = 'Stopped'
    Assert-Equal (Get-SelfXServiceHealth IME).Status Error 'Stopped service'
    Assert-Equal (Get-SelfXServiceHealth IME Stopped).Status OK 'Expected stopped'
    $script:serviceMissing = $true
    Assert-Equal (Get-SelfXServiceHealth IME).Status Error 'Missing service'
    $script:serviceMissing = $false

    foreach ($case in @(@(1000,100,'Error'), @(1000,101,'OK'), @(100,19.999,'Error'), @(100,20,'OK'), @(100,21,'OK'))) {
        $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=$case[0]*1GB; FreeSpace=$case[1]*1GB })
        Assert-Equal (Get-SelfXDiskHealth 90 20).Status $case[2] "Disk boundary $($case[0])/$($case[1])"
    }
    $script:disks = @()
    Assert-Equal (Get-SelfXDiskHealth 90 20).Status Unknown 'No disks'
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=0; FreeSpace=0 })
    Assert-Equal (Get-SelfXDiskHealth 90 20).Status Unknown 'Invalid disk size'
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })

    $script:defender = [pscustomobject]@{ AMServiceEnabled=$true; AntivirusEnabled=$true; RealTimeProtectionEnabled=$true; DefenderSignaturesOutOfDate=$false; AntivirusSignatureAge=1; AMRunningMode='Normal'
        AntivirusSignatureVersion='1.419.123.0';         AntivirusSignatureLastUpdated=[datetime]::SpecifyKind([datetime]'2026-10-28 07:15', 'Utc').ToLocalTime(); AMProductVersion='4.18.25090.1'; AMEngineVersion='1.1.25090.3' }
    Assert-Equal (Get-SelfXDefenderHealth).Status OK 'Defender healthy'
    $defenderDetail = (Get-SelfXDefenderHealth).Detail
            Assert-Equal $defenderDetail.StartsWith('Signature version 1.419.123.0; last update {utc:2026-10-28T07:15:00Z}') $true 'Defender last update written as UTC marker'
            # The GUI converts the marker into the time zone of the user.
            $userDetail = Format-SelfXUserTimeText $defenderDetail
            $expectedLocal = [datetime]::SpecifyKind([datetime]'2026-10-28 07:15', 'Utc').ToLocalTime().ToString('g')
            Assert-Equal $userDetail.StartsWith("Signature version 1.419.123.0; last update $expectedLocal") $true 'Defender last update shown in user time zone'
            Assert-Equal (ConvertTo-SelfXUserTime ([datetime]::SpecifyKind([datetime]'2026-11-04 10:15', 'Unspecified'))).ToString('yyyy-MM-dd HH:mm') ([datetime]::SpecifyKind([datetime]'2026-11-04 10:15', 'Utc').ToLocalTime().ToString('yyyy-MM-dd HH:mm')) 'Unspecified time treated as UTC'
            Assert-Equal (Format-SelfXUserTimeText 'no time here') 'no time here' 'Text without marker unchanged'
    Assert-Equal $defenderDetail.Contains('Product=4.18.25090.1') $true 'Defender product version shown'
    $script:defender.RealTimeProtectionEnabled = $false
    Assert-Equal (Get-SelfXDefenderHealth).Status Error 'Defender realtime disabled'
    $script:defender.RealTimeProtectionEnabled = $true
    $script:defender.AntivirusSignatureAge = 8
    Assert-Equal (Get-SelfXDefenderHealth).Status Error 'Defender stale signatures'
    $script:defender.AntivirusSignatureAge = 1
    $script:defenderMissing = $true
    Assert-Equal (Get-SelfXDefenderHealth).Status Unknown 'Defender access denied'
    $script:defenderMissing = $false

    $script:volumes = @([pscustomobject]@{ VolumeType='OperatingSystem'; MountPoint='C:'; ProtectionStatus='On'; VolumeStatus='FullyEncrypted' })
    Assert-Equal (Get-SelfXBitLockerHealth).Status OK 'BitLocker protected'
    $script:volumes[0].ProtectionStatus = 'Off'
    Assert-Equal (Get-SelfXBitLockerHealth).Status Error 'BitLocker suspended'
    $script:volumes[0].ProtectionStatus = 'On'
    $script:volumes[0].VolumeStatus = 'EncryptionInProgress'
    Assert-Equal (Get-SelfXBitLockerHealth).Status Error 'BitLocker not fully encrypted'
    $script:volumes = @()
    Assert-Equal (Get-SelfXBitLockerHealth).Status Unknown 'BitLocker unavailable'

    # Row SecureBoot: state of the Secure Boot certificates of 2023, read only.
    foreach ($case in @(
        @('Updated', 0, 0, 'OK', 'Secure Boot certificates 2023: Status=Updated'),
        @('NotStarted', 0, 0, 'Pending', 'Secure Boot certificates 2023: Status=NotStarted'),
        @('InProgress', 0, 0, 'Pending', 'Secure Boot certificates 2023: Status=InProgress'),
        @('InProgress', [uint32]2147942402, 1795, 'Pending', 'Secure Boot certificates 2023: Status=InProgress; Error=0x80070002; ErrorEvent=1795'),
        @('', 0, 0, 'Unknown', 'Secure Boot certificates 2023: Windows reports no known state (UEFICA2023Status).'))) {
        $script:secureBootState = [pscustomobject]@{ Status = $case[0]; Error = $case[1]; ErrorEvent = $case[2] }
        $row = @(Get-SelfXSecureBootHealth)
        Assert-Equal "$($row.Count)/$($row[0].Id)/$($row[0].Status)/$($row[0].Detail)" "1/SecureBoot/$($case[3])/$($case[4])" "Secure Boot certificates: '$($case[0])' with error $($case[1])"
        $certificates = $(if ($row[0].PSObject.Properties['Certificates']) { ConvertTo-Json -InputObject $row[0].Certificates -Compress } else { 'missing' })
        $expected = $(if ($case[0]) { '{"Status":"' + $case[0] + '","Code":"0x' + ('{0:X8}' -f $case[1]) + '","ErrorEvent":' + $case[2] + '}' } else { 'missing' })
        Assert-Equal $certificates $expected "Secure Boot certificates: field for event 4025, '$($case[0])' with error $($case[1])"
    }
    $script:secureBootState = [pscustomobject]@{ Status = 'NotStarted'; Error = 0; ErrorEvent = 0 }
    foreach ($mode in 'Off', 'Legacy') { $script:secureBoot = $mode; Assert-Equal @(Get-SelfXSecureBootHealth).Count 0 "Secure Boot certificates: no row with Secure Boot '$mode' (the row Compliance names it)" }
    $script:secureBoot = 'Denied'
    Assert-Equal (Get-SelfXSecureBootHealth).Status Unknown 'Secure Boot certificates: unreadable Secure Boot state is Unknown, not OK'
    $script:secureBoot = 'On'

    $script:rebootMarkers = @()
    Assert-Equal (Get-SelfXPendingRebootHealth).Status OK 'No pending reboot'
    $script:rebootMarkers = @('Windows Update')
    $reboot = Get-SelfXPendingRebootHealth
    Assert-Equal "$($reboot.Id)/$($reboot.Status)" 'PendingReboot/Error' 'Pending reboot is Error'
    Assert-Equal $reboot.Detail.Contains('Windows Update') $true 'Pending reboot source in detail'
    # Times: the detail names the last restart and the installation only when it is newer than the restart.
    $script:restartBoot = [datetime]::SpecifyKind([datetime]'2026-11-20T08:00:00', [DateTimeKind]::Utc)
    $script:restartInstall = [datetime]'2026-11-21T07:38:45'
    Assert-Equal (Get-SelfXPendingRebootHealth).Detail 'Restart required: Windows Update. Last restart {utc:2026-11-20T08:00:00Z}; last update installed {utc:2026-11-21T07:38:45Z}.' 'Pending restart detail names restart and installation'
    $script:restartInstall = [datetime]'2026-11-19T07:38:45'
    Assert-Equal (Get-SelfXPendingRebootHealth).Detail 'Restart required: Windows Update. Last restart {utc:2026-11-20T08:00:00Z}.' 'An installation older than the restart is not named'
    $script:restartInstall = $null
    Assert-Equal (Get-SelfXPendingRebootHealth).Detail 'Restart required: Windows Update. Last restart {utc:2026-11-20T08:00:00Z}.' 'Missing installation time is left out'
    $script:restartBoot = $null
    Assert-Equal (Get-SelfXPendingRebootHealth).Detail 'Restart required: Windows Update.' 'Missing times leave only the markers'
    $script:restartTimesFail = $true
    Assert-Equal (Get-SelfXPendingRebootHealth).Detail 'Restart required: Windows Update.' 'Failing time sources do not fail the check'
    $script:restartTimesFail = $false
    $script:rebootFails = $true
    Assert-Equal (Get-SelfXPendingRebootHealth).Status Unknown 'Unreadable reboot markers are Unknown'
    $script:rebootFails = $false
    $script:rebootMarkers = @()
    & {
        # Registry reader with mocked registry access only.
        function Test-Path { param($LiteralPath) $script:regKeys -contains (Split-Path $LiteralPath -Leaf) }
        function Get-ItemProperty { param($LiteralPath, $Name, $ErrorAction)
            if ($LiteralPath -like '*ActiveComputerName') { [pscustomobject]@{ ComputerName = 'PC1' } }
            else { [pscustomobject]@{ ComputerName = $script:newName } }
        }
        function Get-SelfXPendingRebootMarkers { & $rebootReader }
        foreach ($command in @('Test-Path','Get-ItemProperty')) {
            Assert-Equal (Get-Command $command).CommandType Function "Reboot registry mock: $command"
        }
        $script:regKeys = @(); $script:newName = 'PC1'
        Assert-Equal @(Get-SelfXPendingRebootMarkers).Count 0 'No reboot markers'
        $script:regKeys = @('RebootPending','RebootRequired')
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Component Based Servicing,Windows Update' 'CBS and WU markers'
        $script:regKeys = @(); $script:newName = 'PC2'
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Computer rename' 'Rename marker'
        # Windows 11 24H2+: an installed update does not always set the registry key (Settings shows "Restart now").
        $script:newName = 'PC1'
        $script:wuaReboot = $true
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Windows Update' 'Windows Update Agent RebootRequired without registry key'
        $script:wuaReboot = $false
        $script:wuaRebootTitles = @('2026-11 Security Update (KB5132061) (26200.9974)')
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Windows Update (2026-11 Security Update (KB5132061) (26200.9974))' 'Windows Update Agent RebootRequired names the update'
        $script:wuaRebootTitles = @('2026-11 Security Update (KB5132061)', '2026-11 Security Update (KB5132061)')
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Windows Update (2026-11 Security Update (KB5132061))' 'An update reported twice (installed and not installed) is named once'
        $script:wuaRebootTitles = @('2026-11 Security Update (KB5132061) (26200.9974)')
        $script:regKeys = @('RebootRequired'); $script:wuaReboot = $true
        Assert-Equal @(Get-SelfXPendingRebootMarkers).Count 1 'Windows Update named once when several sources report it'
        $script:regKeys = @(); $script:wuaReboot = $false; $script:wuaRebootTitles = @()
        $script:wuaRebootFails = $true
        Assert-Equal @(Get-SelfXPendingRebootMarkers).Count 0 'A failing Windows Update Agent does not make the check fail'
        $script:wuaRebootFails = $false
        # The failing agent leaves one fixed log line with the type of the exception and never its text (step "Reste", empty catch blocks).
        $script:logLines = New-Object System.Collections.Generic.List[string]
        $realWriteLog = ${function:Write-SelfXLog}
        function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $script:logLines.Add("$Level|$Message") }
        try {
            $script:wuaRebootFails = $true
            [void]@(Get-SelfXPendingRebootMarkers)
            $script:wuaRebootFails = $false
        } finally { Set-Item -Path Function:\Write-SelfXLog -Value $realWriteLog }
        Assert-Equal @($script:logLines | Where-Object { $_ -ceq 'Info|Restart check: the reboot flag of the Windows Update Agent could not be read (RuntimeException).' }).Count 1 'A failing Windows Update Agent: one fixed log line with the exception type'
        Assert-Equal @($script:logLines | Where-Object { $_ -match 'Mock WUA denied' }).Count 0 'A failing Windows Update Agent: no exception text in the log'
        $script:wuaTitlesFail = $true; $script:regKeys = @('RebootRequired')
        Assert-Equal (@(Get-SelfXPendingRebootMarkers) -join ',') 'Windows Update' 'A failing search of the waiting updates does not hide the registry marker'
        $script:wuaTitlesFail = $false; $script:regKeys = @()
        $script:newName = ''
        Assert-Equal (Get-SelfXPendingRebootHealth).Status Unknown 'Missing computer name is Unknown'
    }

    $script:updateSearch = [pscustomobject]@{ Titles = @(); LastSearch = [datetime]::Now.AddDays(-1) }
    Assert-Equal (Get-SelfXUpdateHealth).Status OK 'No updates with recent scan'
    $script:updateSearch.Titles = @('2026-10 Cumulative Update', 'Definition Update')
    $update = Get-SelfXUpdateHealth
    Assert-Equal "$($update.Id)/$($update.Status)" 'Updates/Pending' 'Updates to install are Pending (warning)'
    Assert-Equal $update.Detail.StartsWith('2 update(s) to install') $true 'Update count in detail'
    $script:updateSearch.LastSearch = $null
    Assert-Equal (Get-SelfXUpdateHealth).Status Pending 'Pending updates without scan date stay Pending'
    $script:updateSearch.Titles = @()
    Assert-Equal (Get-SelfXUpdateHealth).Status Unknown 'Empty cache without scan date is Unknown'
    $script:updateSearch.LastSearch = [datetime]::Now.AddDays(-20)
    Assert-Equal (Get-SelfXUpdateHealth).Status Unknown 'Empty stale cache is Unknown'
    Assert-Equal (Get-SelfXUpdateHealth -MaxSearchAgeDays 30).Status OK 'Configured scan age accepted'
    $script:updateFails = $true
    Assert-Equal (Get-SelfXUpdateHealth).Status Unknown 'Update search failure is Unknown'
    $script:updateFails = $false
    # An installed update that only waits for the restart is not "to install".
    $script:updateSearch = [pscustomobject]@{ Titles = @('2026-11 Security Update (KB5132061)', 'Audio driver'); LastSearch = [datetime]::Now.AddDays(-1) }
    $script:wuaRebootTitles = @('2026-11 Security Update (KB5132061)')
    $updatesWaiting = Get-SelfXUpdateHealth
    Assert-Equal "$($updatesWaiting.Status)|$($updatesWaiting.Detail -like '1 update(s) to install*: Audio driver 1 installed update(s) wait for the restart.')" 'Pending|True' 'Update waiting for the restart is not listed to install'
    $script:updateSearch = [pscustomobject]@{ Titles = @('2026-11 Security Update (KB5132061)'); LastSearch = [datetime]::Now.AddDays(-30) }
    Assert-Equal (Get-SelfXUpdateHealth).Status OK 'Only updates waiting for the restart: nothing to install'
    $script:wuaTitlesFail = $true
    Assert-Equal (Get-SelfXUpdateHealth).Status Pending 'A failing search of the waiting updates does not fail the row (the update counts as to install)'
    $script:wuaTitlesFail = $false
    $script:wuaRebootTitles = @()

    # Open updates whose installation failed repeatedly (update history, compared by UpdateID).
    $entryOf = { param($UpdateId, $HoursAgo, $ResultCode, $HResult = 0) [pscustomobject]@{ UpdateId = $UpdateId; Date = [datetime]::UtcNow.AddHours(-$HoursAgo); ResultCode = $ResultCode; HResult = $HResult } }
    $searchOf = { param($Updates) [pscustomobject]@{ Titles = @($Updates | ForEach-Object { $_.Title }); Updates = @($Updates); LastSearch = [datetime]::Now.AddDays(-1) } }
    $missing = -2146498529 # 0x800F081F
    $openUpdates = @([pscustomobject]@{ UpdateId = 'id-kb'; Title = '2026-12 Security Update (KB5143579) (26200.10251)' }, [pscustomobject]@{ UpdateId = 'id-driver'; Title = 'Audio driver' })
    $script:updateSearch = & $searchOf $openUpdates
    $script:updateHistory = @((& $entryOf 'id-kb' 50 4 -2146498270), (& $entryOf 'id-kb' 2 4 $missing), (& $entryOf 'id-kb' 26 4 $missing))
    $failedRow = Get-SelfXUpdateHealth
    $lastFailure = Format-SelfXHealthTime ([datetime]::SpecifyKind($script:updateHistory[1].Date, [DateTimeKind]::Utc))
    Assert-Equal $failedRow.Status Pending 'Failed updates: the status stays Pending'
    Assert-Equal $failedRow.Detail.StartsWith("1 update(s) failed repeatedly: KB5143579 0x800F081F (3 times, last $lastFailure). 2 update(s) to install (last scan ") $true "Failed updates: KB number, code of the newest attempt, number and time ($($failedRow.Detail))"
    # Field for event 4024: as JSON, because the service reads it there. Empty = no update failed repeatedly, missing = nothing is known.
    $fieldOf = { param($Row) $(if ($Row.PSObject.Properties['FailedUpdates']) { ConvertTo-Json -InputObject $Row.FailedUpdates -Compress } else { 'missing' }) }
    Assert-Equal (& $fieldOf $failedRow) '[{"Id":"id-kb","Kb":"KB5143579","Code":"0x800F081F","Failures":3}]' 'Failed updates: field for event 4024'
    Assert-Equal (ConvertFrom-SelfXHealthJson -Json (ConvertTo-Json -InputObject @($failedRow) -Depth 4 -Compress))[0].Id 'Updates' 'Failed updates: the client accepts the row with the field'
    $keepHistory = $script:updateHistory
    $script:updateHistory = @((& $entryOf 'id-driver' 1 4 $missing), (& $entryOf 'id-driver' 2 4 $missing))
    Assert-Equal (& $fieldOf (Get-SelfXUpdateHealth)) '[{"Id":"id-driver","Kb":"","Code":"0x800F081F","Failures":2}]' 'Failed updates: no title in the field'
    $script:updateHistory = @()
    Assert-Equal (& $fieldOf (Get-SelfXUpdateHealth)) '[]' 'Failed updates: an empty field when no update failed'
    $script:updateHistoryFails = $true
    Assert-Equal (& $fieldOf (Get-SelfXUpdateHealth)) 'missing' 'Failed updates: no field when the history cannot be read'
    $script:updateHistoryFails = $false
    $script:updateHistory = $keepHistory
    $historyCases = @(
        @(@((& $entryOf 'id-kb' 2 4 $missing)), 0, 'a single failure is not named'),
        @(@((& $entryOf 'id-kb' 1 2), (& $entryOf 'id-kb' 2 4 $missing), (& $entryOf 'id-kb' 3 4 $missing)), 0, 'failures before the last success do not count'),
        @(@((& $entryOf 'id-kb' 1 3), (& $entryOf 'id-kb' 2 4 $missing), (& $entryOf 'id-kb' 3 4 $missing)), 0, 'success with errors ends the count'),
        @(@((& $entryOf 'id-kb' 1 4 $missing), (& $entryOf 'id-kb' 2 2), (& $entryOf 'id-kb' 3 4 $missing)), 0, 'one failure after a success is not named'),
        @(@((& $entryOf 'id-kb' 1 5), (& $entryOf 'id-kb' 2 4 $missing), (& $entryOf 'id-kb' 3 4 $missing)), 1, 'an aborted attempt neither counts nor ends the count'),
        @(@((& $entryOf 'id-kb' 1 5), (& $entryOf 'id-kb' 2 4 $missing)), 0, 'an aborted attempt is not a failure'),
        @(@((& $entryOf 'id-kb' 2 4 $missing), (& $entryOf 'id-kb' 745 4 $missing)), 0, 'an attempt older than 30 days does not count'),
        @(@((& $entryOf 'id-old' 1 4 $missing), (& $entryOf 'id-old' 2 4 $missing)), 0, 'an update that is no longer open is not named'),
        @(@((& $entryOf 'id-driver' 1 4 $missing), (& $entryOf 'id-driver' 2 4 $missing)), 1, 'an update without KB number'),
        @(@(), 0, 'an empty history'))
    foreach ($case in $historyCases) { Assert-Equal @(Get-SelfXFailedUpdates -OpenUpdates $openUpdates -History $case[0]).Count $case[1] "Failed updates: $($case[2])" }
    # One KB number, several updates: a new version of the Defender signatures does not inherit the failures of the version before it, and
    # the success of one package does not hide the failures of the other one.
    $sameKb = @([pscustomobject]@{ UpdateId = 'id-v2'; Title = 'Security Intelligence Update - KB2267602 (Version 1.469.4.0)' })
    Assert-Equal @(Get-SelfXFailedUpdates -OpenUpdates $sameKb -History @((& $entryOf 'id-v1' 1 4 $missing), (& $entryOf 'id-v1' 2 4 $missing))).Count 0 'Failed updates: a new version with the same KB number starts without failures'
    Assert-Equal @(Get-SelfXFailedUpdates -OpenUpdates $sameKb -History @((& $entryOf 'id-v1' 1 2), (& $entryOf 'id-v2' 2 4 $missing), (& $entryOf 'id-v2' 3 4 $missing))).Count 1 'Failed updates: the success of another package with the same KB number does not end the count'
    $script:updateHistoryFails = $true
    Assert-Equal ((Get-SelfXUpdateHealth).Detail -like '2 update(s) to install*') $true 'Failed updates: an unreadable history leaves the row as it was'
    $script:updateHistoryFails = $false
    # Long titles and many failed updates: at most three are named, the count and the restart text stay inside the 600 characters.
    $longUpdates = @(1..8 | ForEach-Object { [pscustomobject]@{ UpdateId = "id-$_"; Title = "Driver $_;`t" + ('x' * 120) } })
    $script:updateSearch = & $searchOf $longUpdates
    $script:updateHistory = @(foreach ($update in $longUpdates) { & $entryOf $update.UpdateId 1 4 $missing; & $entryOf $update.UpdateId 2 4 $missing })
    $script:wuaRebootTitles = @('Installed update')
    $longDetail = (Get-SelfXUpdateHealth).Detail
    Assert-Equal "$($longDetail.Length -le 600)|$([regex]::Matches($longDetail, '0x800F081F').Count)|$($longDetail -match '8 update\(s\) to install')|$($longDetail.EndsWith(' 1 installed update(s) wait for the restart.'))" 'True|3|True|True' 'Failed updates: long titles cut neither the number of open updates nor the restart text'
    $script:updateHistory = @(foreach ($number in 1..12) { $id = '{0:x8}-dddd-4ddd-8ddd-dddddddddddd' -f $number; & $entryOf $id 1 4 $missing; & $entryOf $id 2 4 $missing })
    $script:updateSearch = & $searchOf @(1..12 | ForEach-Object { [pscustomobject]@{ UpdateId = ('{0:x8}-dddd-4ddd-8ddd-dddddddddddd' -f $_); Title = "Driver $_" } })
    $manyField = & $fieldOf (Get-SelfXUpdateHealth)
    Assert-Equal "$([regex]::Matches($manyField, 'dddd-4ddd').Count)|$($manyField.Length -le 1200)" '10|True' 'Failed updates: the field stays short (the answer of the service is limited)'
    $script:wuaRebootTitles = @()
    $script:updateHistory = @()

    # The real readers of the Windows Update Agent against mocked COM objects: offline search, criteria, result codes, BrowseOnly and
    # RebootRequired. Nothing on this computer is asked.
    & {
        $script:wuaCriteria = New-Object System.Collections.Generic.List[string]
        $script:wuaOnline = New-Object System.Collections.Generic.List[object]
        function New-Object {
            param([string]$ComObject, [Parameter(Position = 0)][string]$TypeName)
            if ($ComObject -eq 'Microsoft.Update.AutoUpdate') { return [pscustomobject]@{ Results = [pscustomobject]@{ LastSearchSuccessDate = [datetime]::UtcNow.AddDays(-1) } } }
            if ($ComObject -ne 'Microsoft.Update.Session') { throw "Unexpected New-Object $ComObject$TypeName" }
            $searcher = [pscustomobject]@{ Online = $true }
            $searcher | Add-Member -MemberType ScriptMethod -Name Search -Value {
                param($Criteria)
                $script:wuaCriteria.Add($Criteria); $script:wuaOnline.Add($this.Online)
                [pscustomobject]@{ ResultCode = $script:wuaResultCode; Updates = @($script:wuaUpdates) }
            }
            $searcher | Add-Member -MemberType ScriptMethod -Name GetTotalHistoryCount -Value { @($script:wuaHistory).Count }
            $searcher | Add-Member -MemberType ScriptMethod -Name QueryHistory -Value {
                param($Start, $Count)
                if ($Count -le 0) { throw 'WU_E_INVALIDINDEX' }
                @($script:wuaHistory | Select-Object -Skip $Start -First $Count)
            }
            $session = [pscustomobject]@{ Searcher = $searcher }
            $session | Add-Member -MemberType ScriptMethod -Name CreateUpdateSearcher -Value { $this.Searcher }
            $session
        }
        Assert-Equal (Get-Command New-Object).CommandType Function 'WUA mock: New-Object'
        function Get-SelfXUpdateSearchResult { & $updateSearchReader }
        function Get-SelfXWuaRebootTitles { & $wuaRebootTitlesReader }
        $script:wuaResultCode = 2
        $script:wuaUpdates = @(
            [pscustomobject]@{ Identity = [pscustomobject]@{ UpdateID = 'id-cu' }; Title = 'Cumulative Update'; BrowseOnly = $false; RebootRequired = $false },
            [pscustomobject]@{ Title = 'Optional driver'; BrowseOnly = $true; RebootRequired = $false },
            [pscustomobject]@{ Title = 'Waits for restart'; BrowseOnly = $false; RebootRequired = $true })
        $search = Get-SelfXUpdateSearchResult
        Assert-Equal ($search.Titles -join '|') 'Cumulative Update' 'WUA reader: optional updates and updates that wait for the restart are not "to install"'
        Assert-Equal "$($search.Updates[0].UpdateId)|$($search.Updates[0].Title)" 'id-cu|Cumulative Update' 'WUA reader: the open update carries its UpdateID'
        Assert-Equal $script:wuaCriteria[-1] 'IsInstalled=0 and IsHidden=0' 'WUA reader: criteria of the updates to install'
        Assert-Equal $script:wuaOnline[-1] $false 'WUA reader: the search is offline (local cache only)'
        $script:wuaUpdates = @([pscustomobject]@{ Title = 'Waits for restart' }, [pscustomobject]@{ Title = 'Installed, waits' })
        Assert-Equal ((Get-SelfXWuaRebootTitles) -join '|') 'Waits for restart|Installed, waits' 'WUA reboot reader: returns the titles of the result'
        Assert-Equal $script:wuaCriteria[-1] 'IsInstalled=1 and RebootRequired=1 or IsInstalled=0 and IsHidden=0 and RebootRequired=1' 'WUA reboot reader: installed and not yet installed updates that wait for the restart'
        Assert-Equal $script:wuaOnline[-1] $false 'WUA reboot reader: the search is offline (local cache only)'
        $script:wuaResultCode = 3
        Assert-Equal @(Get-SelfXWuaRebootTitles).Count 2 'WUA reboot reader: SucceededWithErrors is accepted'
        foreach ($code in 0, 1, 4, 5) {
            $script:wuaResultCode = $code
            Assert-Throws { Get-SelfXWuaRebootTitles } "WUA reboot reader: result code $code throws"
            Assert-Throws { Get-SelfXUpdateSearchResult } "WUA reader: result code $code throws"
        }
        $script:wuaHistory = @()
        Assert-Equal @(& $updateHistoryReader).Count 0 'WUA history reader: an empty history is not queried'
        $script:wuaHistory = @(
            [pscustomobject]@{ Operation = 1; UpdateIdentity = [pscustomobject]@{ UpdateID = 'A' }; Date = [datetime]'2026-12-08T19:50:32'; ResultCode = 4; HResult = -2147023728 },
            [pscustomobject]@{ Operation = 2; UpdateIdentity = [pscustomobject]@{ UpdateID = 'B' }; Date = [datetime]'2026-12-07T19:50:32'; ResultCode = 4; HResult = 0 },
            [pscustomobject]@{ Operation = 1; UpdateIdentity = [pscustomobject]@{ UpdateID = 'C' }; Date = [datetime]'2026-12-06T19:50:32'; ResultCode = 2; HResult = 0 })
        Assert-Equal (@(& $updateHistoryReader | ForEach-Object { "$($_.UpdateId)$($_.ResultCode)" }) -join ',') 'A4,C2' 'WUA history reader: only installations'
        Assert-Equal @(& $updateHistoryReader -MaxEntries 1).Count 1 'WUA history reader: the number of entries is limited'
        $script:wuaUpdates = @(); $script:wuaResultCode = 2
        Assert-Equal @(Get-SelfXWuaRebootTitles).Count 0 'WUA reboot reader: an empty result is an empty list'
    }
    $script:updateSearch = [pscustomobject]@{ Titles = @(); LastSearch = [datetime]::Now.AddDays(-1) }

    [xml]$apps = '<Applications><Exclude Name="Ignored*"/><Application Id="id-2" Name="Ignored broken app"/></Applications>'
    $script:reports = @([pscustomobject]@{ Id='id-1'; Name='Good app'; State=1000 }, [pscustomobject]@{ Id='id-2'; Name=''; State=5000 })
    Assert-Equal (Get-SelfXApplicationHealth $apps.DocumentElement).Status OK 'Exclude by mapped name'
    $apps.DocumentElement.RemoveChild($apps.Applications.Exclude) | Out-Null
    Assert-Equal (Get-SelfXApplicationHealth $apps.DocumentElement).Status Error 'Failed app included'
    $script:reports[1].State = 2000
    Assert-Equal (Get-SelfXApplicationHealth $apps.DocumentElement).Status Unknown 'Pending app is not OK'
    $script:reports = @()
    Assert-Equal (Get-SelfXApplicationHealth $apps.DocumentElement).Status Unknown 'No cache is not OK'
    # Download without progress: an app that is not installed yet and whose content file has not changed for StalledMinutes.
    $stallId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee'
    $failId = 'bbbbbbbb-cccc-4ddd-8eee-ffffffffffff'
    [xml]$stallConfig = '<Applications StalledMinutes="120"/>'
    $script:reports = @([pscustomobject]@{ Id=$stallId.ToUpperInvariant(); Name='Slow app'; State=2000 }, [pscustomobject]@{ Id=$failId; Name="Bad`tapp"; State=5000; ErrorCode=-2147023293 })
    $script:downloads = @{ $stallId = [datetime]::UtcNow.AddMinutes(-121) }
    $row = Get-SelfXApplicationHealth $stallConfig.DocumentElement
    Assert-Equal $row.Status Error 'Stalled: a download without progress for longer than StalledMinutes is an error'
    Assert-Equal ($row.Detail -match 'app\(s\) stalled in the download: Slow app \(download stalled since \{utc:\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\}\)\.') $true "Stalled: the detail names the app and the time as a UTC marker ($($row.Detail))"
    Assert-Equal ($row.Detail -match '1 of 2 app\(s\) could not be installed: Bad\tapp \(error 0x80070643\)\.') $true 'Stalled: a failed app is still listed as not installed'
    Assert-Equal (@($row.Apps).Count) 2 'Stalled: failed and stalled apps are listed for the retry of one app'
    Assert-Equal "$($row.Apps[0].Id)|$($row.Apps[0].Name)|$($row.Apps[0].Problem)" "$stallId|Slow app|Stalled" 'Stalled: ID in lower case, name, problem Stalled'
    Assert-Equal "$($row.Apps[1].Id)|$($row.Apps[1].Name)|$($row.Apps[1].Problem)" "$failId|Badapp|Failed" 'Stalled: the name of the list has no control characters; problem Failed'
    Assert-Equal "$($row.Apps[0].Code)|$($row.Apps[1].Code)" '|0x80070643' 'Apps: a failed app carries its error code, a stalled app none'
    $script:downloads = @{ $stallId = [datetime]::UtcNow.AddMinutes(-119) }
    $row = Get-SelfXApplicationHealth $stallConfig.DocumentElement
    Assert-Equal "$($row.Status)|$(@($row.Apps).Count)|$($row.Apps[0].Problem)" 'Error|1|Failed' 'Stalled: a download younger than StalledMinutes is not stalled'
    Assert-Equal ($row.Detail -match 'not installed yet or status unknown: Slow app \(state 2000\)') $true 'Stalled: the young download stays "not installed yet"'
    $script:reports = @([pscustomobject]@{ Id=$stallId; Name='Slow app'; State=2000 })
    $row = Get-SelfXApplicationHealth $stallConfig.DocumentElement
    Assert-Equal "$($row.Status)|$($null -eq $row.PSObject.Properties['Apps'])" 'Unknown|True' 'Stalled: without a failed or stalled app there is no list'
    foreach ($case in @(@('30', 31, 'Error'), @('30', 29, 'Unknown'), @('1440', 1441, 'Error'), @('1440', 1439, 'Unknown'))) {
        [xml]$limitConfig = "<Applications StalledMinutes=`"$($case[0])`"/>"
        $script:downloads = @{ $stallId = [datetime]::UtcNow.AddMinutes(-$case[1]) }
        Assert-Equal (Get-SelfXApplicationHealth $limitConfig.DocumentElement).Status $case[2] "Stalled: StalledMinutes $($case[0]), $($case[1]) minutes old = $($case[2])"
    }
    [xml]$noLimit = '<Applications/>'
    $script:downloads = @{ $stallId = [datetime]::UtcNow.AddMinutes(-121) }
    Assert-Equal (Get-SelfXApplicationHealth $noLimit.DocumentElement).Status Error 'Stalled: without StalledMinutes the default is 120 minutes'
    $script:downloads = @{ $stallId = [datetime]::UtcNow.AddMinutes(-119) }
    Assert-Equal (Get-SelfXApplicationHealth $noLimit.DocumentElement).Status Unknown 'Stalled: default 120 minutes, 119 minutes old is not stalled'
    foreach ($bad in @('29', '1441', '0', '-5', 'abc', '', '120.5', '1e3')) {
        [xml]$badConfig = "<Applications StalledMinutes=`"$bad`"/>"
        $row = Get-SelfXApplicationHealth $badConfig.DocumentElement
        Assert-Equal "$($row.Status)|$($row.Detail)" 'Unknown|StalledMinutes must be between 30 and 1440.' "Stalled: StalledMinutes '$bad' is refused (row Unknown)"
    }
    # Installed, failed and not applicable apps are never "stalled", also with an old download file.
    $script:downloads = @{ $stallId = [datetime]::UtcNow.AddDays(-3) }
    foreach ($case in @(@(1000, 'OK', 0), @(5000, 'Error', 1), @(3000, 'Unknown', 0))) {
        $script:reports = @([pscustomobject]@{ Id=$stallId; Name='Some app'; State=$case[0] })
        $row = Get-SelfXApplicationHealth $stallConfig.DocumentElement
        Assert-Equal "$($row.Status)|$(@($row.Apps | Where-Object { $_ -and $_.Problem -eq 'Stalled' }).Count)|$(@($row.Apps | Where-Object { $_ }).Count)" "$($case[1])|0|$($case[2])" "Stalled: state $($case[0]) with an old download file is not stalled"
    }
    # At most 20 apps in the list; the list survives the JSON of the service and the check of the client.
    $script:downloads = @{}
    $script:reports = @(1..25 | ForEach-Object { [pscustomobject]@{ Id=('{0:x8}-aaaa-4aaa-8aaa-aaaaaaaaaaaa' -f $_); Name="App $_"; State=5000 } })
    $row = Get-SelfXApplicationHealth $stallConfig.DocumentElement
    Assert-Equal (@($row.Apps).Count) 20 'Stalled: at most 20 apps in the list'
    $roundTrip = @(ConvertFrom-SelfXHealthJson -Json (ConvertTo-Json -InputObject @($row) -Depth 4 -Compress))
    Assert-Equal "$(@($roundTrip[0].Apps).Count)|$($roundTrip[0].Apps[0].Id)" "20|00000001-aaaa-4aaa-8aaa-aaaaaaaaaaaa" 'Stalled: the list passes the JSON of the service and the check of the client'
    $script:reports = @()

    # R2-F: apps from the keys of user accounts are never named in the row (the row reaches every user, and the keys of other users are in the same
    # cache). Device apps are named; an app that an administrator names in Health_Config.xml (Application Id/Name) is named; the exclusion still
    # works by name and by ID. The retry list of the window holds only apps that the row names.
    $scopeDevice = 'cccccccc-0000-4000-8000-000000000001'; $scopeUser = 'dddddddd-0000-4000-8000-000000000002'; $scopeMapped = 'eeeeeeee-0000-4000-8000-000000000003'
    $script:downloads = @{}
    $script:reports = @(
        [pscustomobject]@{ Id = $scopeDevice; Name = 'SecretDeviceApp'; State = 5000; ErrorCode = -2016345060; Scope = 'Device' },
        [pscustomobject]@{ Id = $scopeUser; Name = 'SecretUserApp'; State = 5000; ErrorCode = -2016345060; Scope = 'User' },
        [pscustomobject]@{ Id = $scopeMapped; Name = 'SecretMappedApp'; State = 5000; ErrorCode = -2016345060; Scope = 'User' })
    [xml]$scopeConfig = "<Applications><Application Id=`"$scopeMapped`" Name=`"Company tool`"/></Applications>"
    $row = Get-SelfXApplicationHealth $scopeConfig.DocumentElement
    Assert-Equal "$($row.Status)|$($row.Detail -match 'SecretDeviceApp')" 'Error|True' "Apps: a device app is named ($($row.Detail))"
    Assert-Equal ($row.Detail -notmatch 'Secret(User|Mapped)App') $true "Apps: no name from a key of a user account in the row ($($row.Detail))"
    Assert-Equal ($row.Detail -match 'Company tool') $true "Apps: an app that Health_Config.xml names keeps that name ($($row.Detail))"
    Assert-Equal ($row.Detail -match '3 of 3 app\(s\) could not be installed: .*App of a user account') $true "Apps: an app of a user account is counted with a fixed label ($($row.Detail))"
    Assert-Equal (@($row.Apps | ForEach-Object { $_.Id }) -join ',') "$scopeDevice,$scopeMapped" "Apps: the retry list holds only apps that the row names ($(@($row.Apps | ForEach-Object { $_.Id }) -join ','))"
    Assert-Equal ((ConvertTo-Json -InputObject @($row) -Depth 4 -Compress) -notmatch 'SecretUserApp|dddddddd') $true 'Apps: the row (JSON of the service) holds no name and no ID of an app of a user account'
    [xml]$scopeExclude = '<Applications><Exclude Name="SecretUser*"/></Applications>'
    $row = Get-SelfXApplicationHealth $scopeExclude.DocumentElement
    Assert-Equal ($row.Detail -match '2 of 2 app\(s\)') $true "Apps: the exclusion by name still works for an app of a user account ($($row.Detail))"
    [xml]$scopeExcludeId = "<Applications><Exclude Name=`"$scopeUser`"/></Applications>"
    $row = Get-SelfXApplicationHealth $scopeExcludeId.DocumentElement
    Assert-Equal ($row.Detail -match '2 of 2 app\(s\)') $true "Apps: the exclusion by ID still works ($($row.Detail))"
    $script:reports = @([pscustomobject]@{ Id = $scopeUser; Name = 'SecretUserApp'; State = 2000; Scope = 'User' })
    $row = Get-SelfXApplicationHealth $scopeConfig.DocumentElement
    Assert-Equal ($row.Detail -notmatch 'SecretUserApp') $true "Apps: an app of a user account that is not installed yet is not named ($($row.Detail))"
    $script:reports = @()

    # The reader of the download folder: only <app id>_<revision>.bin, the newest write time per app, no other files.
    $downloadFolder = Join-Path $temp 'Incoming'
    [void][IO.Directory]::CreateDirectory($downloadFolder)
    $old = [datetime]::UtcNow.AddHours(-5)
    $new = [datetime]::UtcNow.AddHours(-1)
    foreach ($file in @(@("$($stallId)_1.bin", $old), @("$($stallId.ToUpperInvariant())_2.bin", $new), @("$($failId).bin", $old), @("$($failId)_1.txt", $old), @('notes_1.bin', $old), @("x$($failId)_1.bin", $old))) {
        $path = Join-Path $downloadFolder $file[0]
        [IO.File]::WriteAllText($path, 'x')
        [IO.File]::SetLastWriteTimeUtc($path, $file[1])
    }
    $found = & $downloadReader -Folder $downloadFolder
    Assert-Equal "$($found.Count)|$($found.ContainsKey($stallId))" '1|True' 'Downloads: only names <app id>_<revision>.bin count'
    Assert-Equal ([math]::Abs(($found[$stallId] - $new).TotalSeconds) -lt 2) $true 'Downloads: the newest write time of an app counts (case of the ID does not matter)'
    Assert-Equal (& $downloadReader -Folder (Join-Path $temp 'NoSuchFolder')).Count 0 'Downloads: a missing folder gives nothing'
    Assert-Equal ($downloadReader.ToString() -match 'ReparsePoint' -and $downloadReader.ToString() -notmatch 'Remove-Item|Set-|New-Item|Move-Item') $true 'Downloads: links are ignored and the reader changes nothing'
    & {
        function Test-Path { param($LiteralPath) $true }
        function Get-ChildItem { param($LiteralPath, [switch]$Recurse, $ErrorAction)
            [pscustomobject]@{
                PSPath='MockRegistry'
                Name = $(if ($script:imeKeyName) { $script:imeKeyName } else { 'HKLM\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\user\11111111-1111-1111-1111-111111111111\Reporting' })
            }
        }
        function Get-ItemProperty { param($LiteralPath, $ErrorAction)
            [pscustomobject]@{ EnforcementStateMessage=$script:cacheMessage; DisplayName='Test application' }
        }
        function Get-SelfXAppReports { & $appReader }
        foreach ($command in @('Test-Path','Get-ChildItem','Get-ItemProperty')) {
            Assert-Equal (Get-Command $command).CommandType Function "Registry mock: $command"
        }
        $script:cacheMessage = '{"EnforcementState":1000}'
        $read = @(Get-SelfXAppReports)
        Assert-Equal $read[0].State 1000 'IME cache parser state'
        Assert-Equal $read[0].Id '11111111-1111-1111-1111-111111111111' 'IME cache parser ID'
        Assert-Equal $read[0].Name 'Test application' 'IME cache parser name'
        $script:cacheMessage = 'invalid JSON'
        Assert-Equal (Get-SelfXApplicationHealth $apps.DocumentElement).Status Unknown 'Malformed IME cache is explicit unknown'
        # R2-F: the scope of a report comes from the key of the user ID: all zeros = device, any other = user account (also an unusual form).
        $script:cacheMessage = '{"EnforcementState":5000}'
        $imeBase = 'HKLM\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps'
        foreach ($case in @(@("$imeBase\00000000-0000-0000-0000-000000000000\11111111-1111-1111-1111-111111111111_1", 'Device'),
                @("$imeBase\57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd\11111111-1111-1111-1111-111111111111_1", 'User'),
                @("$imeBase\user\11111111-1111-1111-1111-111111111111\Reporting", 'User'),
                @("$imeBase\11111111-1111-1111-1111-111111111111_1", 'User'))) {
            $script:imeKeyName = $case[0]
            Assert-Equal "$(@(Get-SelfXAppReports)[0].Scope)" $case[1] "IME cache parser scope: $($case[0] -replace '^.*Win32Apps\\', '') = $($case[1])"
        }
        # A key that is not an app result: the row says so in a fixed text, without the key path and without the user ID.
        $script:imeKeyName = "$imeBase\{57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd}\NotAnApp"
        $row = Get-SelfXApplicationHealth $apps.DocumentElement
        Assert-Equal "$($row.Status)" 'Unknown' 'Unknown cache key: the row is Unknown'
        Assert-Equal ($row.Detail -notmatch 'HKLM|HKEY_|Win32Apps|NotAnApp|57f4b2f0') $true "Unknown cache key: no key path and no user ID in the row ($($row.Detail))"
        $script:imeKeyName = $null
        $script:cacheMessage = 'invalid JSON'
        $row = Get-SelfXApplicationHealth $apps.DocumentElement
        Assert-Equal ($row.Detail -notmatch 'JSON|invalid|Unexpected') $true "Malformed IME cache: the row holds no text of the parser ($($row.Detail))"
    }

    # The shipped configuration uses the packaged local compliance criteria check.
    [xml]$shipped = [IO.File]::ReadAllText("$sources\Health_Config.xml")
    Assert-Equal $shipped.HealthConfig.Compliance.Script 'Check-Compliance.ps1' 'Shipped compliance check configured'
    Assert-Equal ([IO.File]::Exists("$sources\HealthChecks\Check-Compliance.ps1")) $true 'Shipped compliance check packaged'
    # Without a compliance check, no cloud compliance is fabricated.
    [void]$shipped.HealthConfig.RemoveChild($shipped.HealthConfig.SelectSingleNode('Compliance'))
    $shipped.Save("$temp\Health_Config.xml")
    $all = @(Get-SelfXHealth -Root $temp)
    Assert-Equal (@($all | Where-Object Id -eq Compliance)[0].Status) Unknown 'No fabricated cloud compliance'
    Assert-Equal (@($all | Where-Object Id -eq IME).Count) 1 'Built-in IME wired'
    Assert-Equal (@($all | Where-Object Id -eq Applications).Count) 1 'Application aggregation wired'
    Assert-Equal (@($all | Where-Object Id -eq Collection).Count) 0 'Default configuration accepted'
    Assert-Equal (@($all | Where-Object Id -eq PendingReboot).Count) 1 'Built-in pending reboot wired'
    Assert-Equal (@($all | Where-Object Id -eq Updates).Count) 1 'Built-in updates wired'
    $secureBootRow = @($all | Where-Object Id -eq SecureBoot)
    Assert-Equal "$($secureBootRow.Count)/$($secureBootRow[0].Status)/[$($secureBootRow[0].Remediation)$($secureBootRow[0].UserRemediation)$($secureBootRow[0].SettingsPage)]" '1/Pending/[]' 'Secure Boot certificates wired, without a repair'
    Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json (ConvertTo-Json -InputObject $secureBootRow -Depth 4 -Compress))[0].Id) 'SecureBoot' 'Client accepts the row SecureBoot'
    $only = @(Get-SelfXHealth -Root $temp -OnlyId Updates)
    Assert-Equal "$($only.Count)/$($only[0].Id)" '1/Updates' 'Single updates recheck'
    $only = @(Get-SelfXHealth -Root $temp -OnlyId PendingReboot)
    Assert-Equal "$($only.Count)/$($only[0].Id)" '1/PendingReboot' 'Single pending reboot recheck'
    $only = @(Get-SelfXHealth -Root $temp -OnlyId IME)
    Assert-Equal $only.Count 1 'Single check returns only the requested check'
    Assert-Equal $only[0].Id IME 'Single check Id'
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB }, [pscustomobject]@{ DeviceID='D:'; Size=500GB; FreeSpace=1GB })
    $only = @(Get-SelfXHealth -Root $temp -OnlyId Disk -OnlyName 'D:')
    Assert-Equal $only.Count 1 'Single disk recheck narrowed to the drive'
    Assert-Equal "$($only[0].Name)/$($only[0].Status)" 'D:/Error' 'Single disk recheck result'
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })
    Assert-Equal @(Get-SelfXHealth -Root $temp -OnlyId Service -OnlyName 'NotConfigured').Count 0 'Unconfigured service is never probed'
    Assert-Equal @(Get-SelfXHealth -Root $temp -OnlyId Custom -OnlyName 'NotConfigured').Count 0 'Unconfigured custom check is never run'

    # B54: the checks IME, Defender and BitLocker can be switched off in Health_Config.xml (<IME Enabled="false" /> and so on).
    # Off = no row (like SearchIndex): not in the device status, not counted by the tray, no repair, "" in the inventory.
    # A missing element or attribute = on; an invalid value = on with a warning in the log (check rather than hide).
    $keptVolumes = $script:volumes
    $keptDefender = $script:defender
    $script:serviceMissing = $true
    $script:volumes = @([pscustomobject]@{ MountPoint='C:'; VolumeType='OperatingSystem'; ProtectionStatus='Off'; VolumeStatus='FullyDecrypted' })
    $script:defender = [pscustomobject]@{ AMServiceEnabled=$true; AntivirusEnabled=$false; RealTimeProtectionEnabled=$false; AntivirusSignatureAge=1; DefenderSignaturesOutOfDate=$false; AMRunningMode='Passive' }
    $switchLog = New-Object System.Collections.Generic.List[string]
    $realLogger = (Get-Command Write-SelfXLog).ScriptBlock
    function Write-SelfXLog { param($Message, $Level = 'Info') $switchLog.Add("$Level|$Message") }
    function Save-SwitchConfig([string]$Elements) {
        [xml]$cfg = [IO.File]::ReadAllText("$sources\Health_Config.xml")
        foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') { $node = $cfg.HealthConfig.SelectSingleNode($id); if ($node) { [void]$cfg.HealthConfig.RemoveChild($node) } }
        if ($Elements) {
            [xml]$add = "<x>$Elements</x>"
            foreach ($node in @($add.x.ChildNodes)) { [void]$cfg.HealthConfig.AppendChild($cfg.ImportNode($node, $true)) }
        }
        $cfg.Save("$temp\Health_Config.xml")
    }
    try {
        # Before: the shipped rows are Error on a device without IME, BitLocker and active Defender (the finding B54).
        Save-SwitchConfig ''
        $rows = @(Get-SelfXHealth -Root $temp)
        foreach ($id in 'IME', 'Defender', 'BitLocker') {
            Assert-Equal "$(@($rows | Where-Object Id -eq $id)[0].Status)" 'Error' "B54: missing element = check runs ($id)"
        }
        # Off: no row, no repair, also not for a single recheck of the window.
        Save-SwitchConfig '<IME Enabled="false" /><Defender Enabled="false" /><BitLocker Enabled="false" /><SecureBoot Enabled="false" />'
        $switchLog.Clear()
        $rows = @(Get-SelfXHealth -Root $temp)
        Assert-Equal (@($rows | Where-Object Id -eq Collection).Count) 0 'B54: Enabled="false" is a valid configuration'
        foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') {
            Assert-Equal (@($rows | Where-Object Id -eq $id).Count) 0 "B54: Enabled=false = no row ($id)"
            Assert-Equal @(Get-SelfXHealth -Root $temp -OnlyId $id).Count 0 "B54: Enabled=false = no row in a single recheck ($id)"
        }
        Assert-Equal (@($rows | Where-Object { $_.Remediation -eq 'SelfX_Defender_UpdateSignature.ps1' -and $_.Id -eq 'Defender' }).Count) 0 'B54: no repair for a check that is off'
        Assert-Equal (@($rows | Where-Object Id -eq Disk).Count) 1 'B54: the other checks stay'
        Assert-Equal (@($switchLog | Where-Object { $_ -like 'Warning|*' }).Count) 0 'B54: a valid switch writes no warning'
        # Explicitly on: the check runs.
        Save-SwitchConfig '<IME Enabled="true" /><Defender Enabled="true" /><BitLocker Enabled="true" /><SecureBoot Enabled="true" />'
        $rows = @(Get-SelfXHealth -Root $temp)
        foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') { Assert-Equal (@($rows | Where-Object Id -eq $id).Count) 1 "B54: Enabled=true = row ($id)" }
        # Element without the attribute: on.
        Save-SwitchConfig '<IME /><Defender /><BitLocker /><SecureBoot />'
        $rows = @(Get-SelfXHealth -Root $temp)
        foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') { Assert-Equal (@($rows | Where-Object Id -eq $id).Count) 1 "B54: element without Enabled = row ($id)" }
        # Invalid values: on, one warning per check, the value itself is not written to the log.
        foreach ($bad in 'False', 'FALSE', '0', 'no', '', ' true', 'off<x>') {
            $escaped = [Security.SecurityElement]::Escape($bad)
            Save-SwitchConfig "<IME Enabled=`"$escaped`" /><Defender Enabled=`"$escaped`" /><BitLocker Enabled=`"$escaped`" /><SecureBoot Enabled=`"$escaped`" />"
            $switchLog.Clear()
            $rows = @(Get-SelfXHealth -Root $temp)
            Assert-Equal (@($rows | Where-Object Id -eq Collection).Count) 0 "B54: invalid Enabled '$bad' does not stop the collection"
            foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') {
                Assert-Equal (@($rows | Where-Object Id -eq $id).Count) 1 "B54: invalid Enabled '$bad' = check runs ($id)"
                Assert-Equal (@($switchLog | Where-Object { $_ -like "Warning|*$id*" }).Count) 1 "B54: invalid Enabled '$bad' = one warning ($id)"
            }
            # The warning is a fixed text: the value of the file is never part of it.
            $fixed = @('IME', 'Defender', 'BitLocker', 'SecureBoot' | ForEach-Object { "Warning|Health_Config.xml: Enabled of the element $_ is not valid (only true or false); the check runs." })
            Assert-Equal (@($switchLog | Where-Object { $_ -like 'Warning|*' -and $fixed -cnotcontains $_ }).Count) 0 "B54: the warning for '$bad' is the fixed text, without the value"
        }
        # A single recheck of a check that is switched on is not affected by the others being off.
        Save-SwitchConfig '<IME Enabled="false" /><Defender Enabled="true" /><BitLocker Enabled="false" />'
        $only = @(Get-SelfXHealth -Root $temp -OnlyId Defender)
        Assert-Equal "$($only.Count)/$($only[0].Id)" '1/Defender' 'B54: single recheck of a check that is on'
        # B54 review: more than one element of a switch keeps the check on, in both orders, with one fixed warning (no values).
        foreach ($order in @('<{0} Enabled="false" /><{0} Enabled="true" />', '<{0} Enabled="true" /><{0} Enabled="false" />', '<{0} Enabled="false" /><{0} Enabled="false" />')) {
            foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') {
                Save-SwitchConfig ($order -f $id)
                $switchLog.Clear()
                $rows = @(Get-SelfXHealth -Root $temp -OnlyId $id)
                Assert-Equal "$(@($rows | Where-Object Id -eq $id).Count)" '1' "B54 review: two elements $id ($($order -f $id)) = the check runs"
                Assert-Equal (@($switchLog | Where-Object { $_ -ceq "Warning|Health_Config.xml: the element $id is there more than once; the check runs." }).Count) 1 "B54 review: two elements $id = one fixed warning"
            }
        }
    } finally {
        Set-Item -Path Function:\Write-SelfXLog -Value $realLogger
        $script:serviceMissing = $false
        $script:volumes = $keptVolumes
        $script:defender = $keptDefender
        $shippedAgain = [IO.File]::ReadAllText("$sources\Health_Config.xml")
        [IO.File]::WriteAllText("$temp\Health_Config.xml", $shippedAgain)
    }

    # B54: state of the status icon with test data as HealthStatus.ps1 delivers it when IME, Defender and BitLocker are off: the rows go
    # through the check of the client (ConvertFrom-SelfXHealthJson), the conversion of the window and the tray (ConvertTo-SelfXHealthInfo)
    # and the real Update-TrayStatus of SelfX_Tray.ps1. Nothing is drawn and no notification is shown.
    $trayStates = New-Object System.Collections.Generic.List[string]
    & {
        $trayAst = [Management.Automation.Language.Parser]::ParseFile("$sources\SelfX_Tray.ps1", [ref]$null, [ref]$null)
        $trayUpdate = $trayAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Update-TrayStatus' }, $true)
        Assert-Equal ($null -ne $trayUpdate) $true 'B54: SelfX_Tray.ps1 defines Update-TrayStatus'
        . ([scriptblock]::Create($trayUpdate.Extent.Text))
        function New-TrayIcon { param([string]$State) $trayStates.Add($State); return $null }
        function Set-TrayIconImage { param($Icon) }
        function Set-TrayText { param([string]$Text) }
        function Get-SelfXString { param([string]$Key, [Parameter(ValueFromRemainingArguments)]$Arguments) return $Key }
        function Write-SelfXLog { param($Message, $Level = 'Info') }
        $Global:Tray_Status_Item = [pscustomobject]@{ Text = '' }
        $Global:Tray_Show_Result = $false
        $Global:Tray_Notify = $false
        $base = '{"Id":"Compliance","Name":"","Status":"OK","Detail":"x"},{"Id":"Applications","Name":"","Status":"OK","Detail":"x"},' +
            '{"Id":"Disk","Name":"C:","Status":"OK","Detail":"x"},{"Id":"PendingReboot","Name":"","Status":"OK","Detail":"x"}'
        $cases = @(
            @('OK', "[$base,{`"Id`":`"Updates`",`"Name`":`"`",`"Status`":`"OK`",`"Detail`":`"x`"}]", 'B54: IME, Defender and BitLocker off, all other rows OK = status icon OK'),
            @('Warning', "[$base,{`"Id`":`"Updates`",`"Name`":`"`",`"Status`":`"Pending`",`"Detail`":`"x`"}]", 'B54: off, one warning (updates to install) = status icon Warning'),
            @('Error', "[$base,{`"Id`":`"Updates`",`"Name`":`"`",`"Status`":`"OK`",`"Detail`":`"x`"},{`"Id`":`"IME`",`"Name`":`"IntuneManagementExtension`",`"Status`":`"Error`",`"Detail`":`"x`"}]", 'B54: control: the IME row switched on and missing = status icon Error (the finding)')
        )
        foreach ($case in $cases) {
            $Global:Tray_LastState = ''
            $trayStates.Clear()
            $items = @(ConvertTo-SelfXHealthInfo -Results @(ConvertFrom-SelfXHealthJson -Json $case[1]))
            Update-TrayStatus ([pscustomobject]@{ Ok = $true; Message = ''; Items = $items })
            Assert-Equal ($trayStates -join ',') $case[0] $case[2]
        }
    }

    # B54 review: what the window does after a single recheck (Get-SelfXSingleCheckFollowUp of Self_X.ps1, a pure function): a row of the
    # check is merged; only the placeholder Collection (the check is no longer configured, or the collection failed) or nothing means a
    # full check later. A row Unknown with the Id of the check (service not reachable) is merged as before.
    & {
        $windowAst = [Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1", [ref]$null, [ref]$null)
        $followUp = $windowAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-SelfXSingleCheckFollowUp' }, $true)
        Assert-Equal ($null -ne $followUp) $true 'B54 review: Self_X.ps1 defines Get-SelfXSingleCheckFollowUp'
        if ($followUp) {
            . ([scriptblock]::Create($followUp.Extent.Text))
            $cases = @(
                @('Merge', @([pscustomobject]@{ HealthId = 'IME'; HealthName = 'IntuneManagementExtension'; Status = 'Error' }), 'a row of the check'),
                @('FullLater', @([pscustomobject]@{ HealthId = 'Collection'; HealthName = ''; Status = 'Unknown' }), 'only the placeholder Unknown'),
                @('FullLater', @([pscustomobject]@{ HealthId = 'Collection'; HealthName = ''; Status = 'Error' }), 'only the placeholder Error'),
                @('FullLater', @(), 'an empty list'),
                @('Merge', @([pscustomobject]@{ HealthId = 'IME'; HealthName = ''; Status = 'Unknown' }), 'a row Unknown with the Id of the check (service not reachable)'))
            foreach ($case in $cases) { Assert-Equal (Get-SelfXSingleCheckFollowUp -Items $case[1]) $case[0] "B54 review: single recheck with $($case[2]) = $($case[0])" }
        }
        # The full check after a single check waits longer than the pause of the service per user (HealthCooldownSeconds).
        $windowText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
        # R7: the service is one partial class in all .cs files of Service\SelfXService.
        $serviceText = (@(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | Sort-Object Name | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
        $delayMatch = [regex]::Match($windowText, '(?m)^\$Global:SelfX_HealthRetryDelayMs = (\d+)\b')
        $pauseMatch = [regex]::Match($serviceText, 'const int HealthCooldownSeconds = (\d+);')
        Assert-Equal ($delayMatch.Success -and $pauseMatch.Success) $true 'B54 review: delay of the window and pause of the service are found'
        if ($delayMatch.Success -and $pauseMatch.Success) {
            Assert-Equal ([int]$delayMatch.Groups[1].Value -gt ([int]$pauseMatch.Groups[1].Value * 1000)) $true "B54 review: the delay ($($delayMatch.Groups[1].Value) ms) is longer than the pause of the service ($($pauseMatch.Groups[1].Value) s)"
        }
        Assert-Equal ($windowText.Contains('$Health_Full_Timer.Interval = [TimeSpan]::FromMilliseconds($Global:SelfX_HealthRetryDelayMs)')) $true 'B54 review: the timer of the full check uses the delay'
        Assert-Equal ($windowText.Contains('$Health_Full_Timer.Stop()')) $true 'B54 review: closing the window stops the timer of the full check'
        # Times in texts: only the time for today, date and time otherwise; with -WithDate always date and time (texts whose words fit only a
        # date: the saved system information, the end of the pause of the search rebuild).
        $timeNode = $windowAst.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Format-SelfXTime' }, $true)
        Assert-Equal ($null -ne $timeNode) $true 'Times: Self_X.ps1 defines Format-SelfXTime'
        if ($timeNode) {
            . ([scriptblock]::Create($timeNode.Extent.Text))
            $nowUtc = [datetime]::UtcNow
            $local = ConvertTo-SelfXUserTime $nowUtc
            Assert-Equal (Format-SelfXTime $nowUtc) $local.ToString('t') 'Times: today only the time'
            Assert-Equal (Format-SelfXTime -WithDate $nowUtc) $local.ToString('g') 'Times: with -WithDate also today date and time'
            Assert-Equal (Format-SelfXTime $nowUtc.AddDays(3)) (ConvertTo-SelfXUserTime $nowUtc.AddDays(3)).ToString('g') 'Times: another day date and time'
        }
        Assert-Equal ($windowText.Contains("Get-SelfXString 'SystemInfo_Cached_Text' (Format-SelfXTime -WithDate `$Global:SysInfo_CachedAt)")) $true 'Times: the saved system information names the date'
        Assert-Equal ($windowText -match '\$Blocked_Until = Format-SelfXTime -WithDate \(') $true 'Times: the end of the pause of the search rebuild names the date'
    }
    [xml]$remConfig = [IO.File]::ReadAllText("$sources\Health_Config.xml")
    $repair = $remConfig.CreateElement('Remediation')
    $repair.SetAttribute('Id','IME')
    $repair.SetAttribute('Script','Repair-IME.ps1')
    [void]$remConfig.HealthConfig.Remediations.AppendChild($repair)
    $remConfig.Save("$temp\Health_Config.xml")
    $withRepair = @(Get-SelfXHealth -Root $temp)
    Assert-Equal (@($withRepair | Where-Object Id -eq IME)[0].Remediation) 'Repair-IME.ps1' 'Configured remediation returned'
    Assert-Equal (@($withRepair | Where-Object Id -eq Disk)[0].Remediation) '' 'No remediation for unconfigured row'
    Assert-Equal (@($withRepair | Where-Object Id -eq Defender)[0].Status) OK 'Default Defender is OK'
    Assert-Equal (@($withRepair | Where-Object Id -eq Defender)[0].Remediation) '' 'Default Defender signature update hidden while OK'
    Assert-Equal ((@($withRepair | Where-Object Id -eq Compliance)[0].Status) -ne 'OK') $true 'Compliance without a readable check is not OK'
    Assert-Equal (@($withRepair | Where-Object Id -eq Compliance)[0].Remediation) '' 'B23: no signature update on the compliance row without a reported cause of its area'
    Assert-Equal (@($withRepair | Where-Object Id -eq Updates)[0].SettingsPage) '' 'Settings page hidden while no updates are pending'
    $script:updateSearch.Titles = @('2026-10 Cumulative Update')
    $updatesRow = @(Get-SelfXHealth -Root $temp -OnlyId Updates)[0]
    Assert-Equal $updatesRow.SettingsPage 'windowsupdate-action' 'Settings page "Check for updates" offered while updates are pending'
    Assert-Equal "$($updatesRow.Remediation)/$($updatesRow.UserRemediation)" '/' 'Row Updates has no script for the service'
    # Settings: only a page of the fixed list, never together with a script (the collection fails closed).
    $updatesNode = $remConfig.SelectSingleNode("/HealthConfig/Remediations/Remediation[@Id='Updates']")
    foreach ($badPage in @('windowsupdate', 'WindowsUpdate-Action', 'ms-settings:windowsupdate-action', 'https://example.com', '')) {
        $updatesNode.SetAttribute('Settings', $badPage)
        $remConfig.Save("$temp\Health_Config.xml")
        Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Updates)[0].Id) 'Collection' "Settings page '$badPage' is rejected"
    }
    $updatesNode.SetAttribute('Settings', 'windowsupdate-action')
    $updatesNode.SetAttribute('Script', 'SelfX_Defender_UpdateSignature.ps1')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Updates)[0].Id) 'Collection' 'Settings together with Script is rejected'
    $updatesNode.RemoveAttribute('Script')
    $remConfig.Save("$temp\Health_Config.xml")
    $script:updateSearch.Titles = @()
    Assert-Equal ([IO.File]::Exists("$sources\Scripts_to_run\SelfX_Updates_Install.ps1")) $false 'No update install script is delivered'
    foreach ($node in $remConfig.SelectNodes('/HealthConfig/Remediations/Remediation[not(@Settings)]')) {
        Assert-Equal ([IO.File]::Exists((Join-Path "$sources\Scripts_to_run" $node.GetAttribute('Script'))) -or $node.GetAttribute('Script') -eq 'Repair-IME.ps1') $true "Default remediation script shipped: $($node.GetAttribute('Script'))"
    }
    # When="NotOK": the remediation disappears as soon as the status is OK.
    $script:defender.RealTimeProtectionEnabled = $false
    $notOk = $remConfig.SelectSingleNode("/HealthConfig/Remediations/Remediation[@Id='Defender']")
    $notOk.SetAttribute('When','NotOK')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Defender)[0].Remediation) 'SelfX_Defender_UpdateSignature.ps1' 'NotOK remediation offered on Error'
    $script:defender.RealTimeProtectionEnabled = $true
    Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Defender)[0].Remediation) '' 'NotOK remediation hidden on OK'
    $notOk.SetAttribute('When','Sometimes')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('When')) $true 'Invalid When value rejected'
    $notOk.RemoveAttribute('When')
    # B62: the app retry of the row Applications with When="NotOK" only for a failed or stalled app (status Error). Unknown (no
    # IME cache yet, or installations still running) offers no repair; other rows and When="Always" are unchanged.
    $savedReports = $script:reports
    $savedDownloads = $script:downloads
    $script:downloads = @{}
    $appsNode = $remConfig.SelectSingleNode("/HealthConfig/Remediations/Remediation[@Id='Applications']")
    Assert-Equal "$($appsNode.GetAttribute('Script'))|$($appsNode.GetAttribute('When'))" 'SelfX_Apps_RetryInstall.ps1|NotOK' 'Shipped app retry: SelfX_Apps_RetryInstall.ps1 with When="NotOK"'
    $remConfig.Save("$temp\Health_Config.xml")
    $appsCases = @(
        @{ Reports = @(); Status = 'Unknown'; Fix = ''; Name = 'no IME cache' },
        @{ Reports = @([pscustomobject]@{ Id = '0675cabb-3d3d-4c3f-abfd-349fb022d5cc'; Name = 'Slow app'; State = 2000 }); Status = 'Unknown'; Fix = ''; Name = 'installation still running' },
        @{ Reports = @([pscustomobject]@{ Id = '046f98d8-667e-4463-b776-d69d48a632d3'; Name = 'Good app'; State = 1000 }); Status = 'OK'; Fix = ''; Name = 'all apps installed' },
        @{ Reports = @([pscustomobject]@{ Id = '046f98d8-667e-4463-b776-d69d48a632d3'; Name = 'Bad app'; State = 5000 }); Status = 'Error'; Fix = 'SelfX_Apps_RetryInstall.ps1'; Name = 'failed app' })
    foreach ($case in $appsCases) {
        $script:reports = $case.Reports
        $appsRow = @(Get-SelfXHealth -Root $temp -OnlyId Applications)[0]
        Assert-Equal "$($appsRow.Status)|$($appsRow.Remediation)|$($appsRow.UserRemediation)" "$($case.Status)|$($case.Fix)|" "App retry with When=NotOK: $($case.Name)"
    }
    $script:reports = @()
    $script:downloads = @{ '0675cabb-3d3d-4c3f-abfd-349fb022d5cc' = [datetime]::UtcNow.AddHours(-5) }
    $script:reports = @([pscustomobject]@{ Id = '0675cabb-3d3d-4c3f-abfd-349fb022d5cc'; Name = 'Slow app'; State = 2000 })
    $appsRow = @(Get-SelfXHealth -Root $temp -OnlyId Applications)[0]
    Assert-Equal "$($appsRow.Status)|$($appsRow.Remediation)" 'Error|SelfX_Apps_RetryInstall.ps1' 'App retry with When=NotOK: download stalled'
    $script:downloads = @{}
    $script:reports = @()
    $appsNode.SetAttribute('When', 'Always')
    $remConfig.Save("$temp\Health_Config.xml")
    $appsRow = @(Get-SelfXHealth -Root $temp -OnlyId Applications)[0]
    Assert-Equal "$($appsRow.Status)|$($appsRow.Remediation)" 'Unknown|SelfX_Apps_RetryInstall.ps1' 'App retry with When=Always: offered also on Unknown'
    $appsNode.SetAttribute('When', 'NotOK')
    $remConfig.Save("$temp\Health_Config.xml")
    $script:reports = $savedReports
    $script:downloads = $savedDownloads
    $repair.SetAttribute('Name','Another service')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) '' 'Remediation exact name matching'
    $repair.RemoveAttribute('Name')
    # Two parts: UserScript is returned as UserRemediation (plain file name, never the SYSTEM script itself).
    $repair.SetAttribute('UserScript','Repair-IME-User.ps1')
    $remConfig.Save("$temp\Health_Config.xml")
    $twoParts = @(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0]
    Assert-Equal "$($twoParts.Remediation)/$($twoParts.UserRemediation)" 'Repair-IME.ps1/Repair-IME-User.ps1' 'UserScript returned as UserRemediation'
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq Defender)[0].UserRemediation) '' 'No UserRemediation without UserScript'
    foreach ($bad in @('..\user.ps1', 'C:\user.ps1', 'user.ps1;calc', 'user.cmd', 'Repair-IME.ps1')) {
        $repair.SetAttribute('UserScript', $bad)
        $remConfig.Save("$temp\Health_Config.xml")
        Assert-Equal "$(@(Get-SelfXHealth -Root $temp)[0].Status)/$(@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('UserScript'))" 'Error/True' "Reject UserScript '$bad'"
    }
    $repair.RemoveAttribute('UserScript')
    # The delivered "Free up space" repair: both parts on the row of drive C: while it is not OK, nothing while it is OK.
    $remConfig.Save("$temp\Health_Config.xml")
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=5GB }, [pscustomobject]@{ DeviceID='D:'; Size=500GB; FreeSpace=1GB })
    $diskRows = @(Get-SelfXHealth -Root $temp -OnlyId Disk)
    Assert-Equal (($diskRows | ForEach-Object { "$($_.Name)=$($_.Remediation)+$($_.UserRemediation)" }) -join ';') 'C:=SelfX_Device_FreeSpace.ps1+SelfX_Device_FreeSpaceUser.ps1;D:=+' 'Free up space offered on the full system drive only'
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })
    Assert-Equal "$(@(Get-SelfXHealth -Root $temp -OnlyId Disk)[0].Remediation)/$(@(Get-SelfXHealth -Root $temp -OnlyId Disk)[0].UserRemediation)" '/' 'Free up space hidden while the disk is OK'
    # Mode TerminalServer (Windows Server): a repair is offered only when it is classified TerminalServer="Show"; Hide and a missing or
    # other value offer nothing (also no part of the user). Client (Windows 11) offers every repair. The mode comes from the product type.
    foreach ($case in @(@('WinNT','Client',$true), @(' winnt ','Client',$true), @('ServerNT','TerminalServer',$true), @('LanmanNT','TerminalServer',$true), @('','TerminalServer',$false), @($null,'TerminalServer',$false), @('Client','TerminalServer',$false), @('Other','TerminalServer',$false))) {
        $mode = ConvertTo-SelfXEnvironmentMode $case[0]
        Assert-Equal "$($mode.Mode)/$($mode.Valid)" "$($case[1])/$($case[2])" "Mode from the product type '$($case[0])' (unknown or empty = TerminalServer, fail closed)"
    }
    Assert-Equal (@('WinNT', 'ServerNT', 'LanmanNT') -contains $script:realProductType) $true "Mode: the product type of this Windows is read from the registry ($script:realProductType)"
    Assert-Equal (Get-Command Get-SelfXEnvironmentMode).Parameters.Count 0 'Mode: Get-SelfXEnvironmentMode takes no parameter (no path, no value)'
    Assert-Equal "$(Test-SelfXShownInEnvironment 'Client' 'Hide')/$(Test-SelfXShownInEnvironment 'Client' '')" 'True/True' 'Environment_Mode Client: every entry is shown'
    Assert-Equal "$(Test-SelfXShownInEnvironment 'TerminalServer' 'Show')/$(Test-SelfXShownInEnvironment 'TerminalServer' 'Hide')/$(Test-SelfXShownInEnvironment 'TerminalServer' '')/$(Test-SelfXShownInEnvironment 'TerminalServer' $null)/$(Test-SelfXShownInEnvironment 'TerminalServer' 'show')" 'True/False/False/False/False' 'Environment_Mode TerminalServer: only exactly Show is shown'
    [IO.File]::WriteAllText("$temp\Classify.xml", '<HealthConfig><Remediations><Remediation Id="Defender" Script="A.ps1" TerminalServer="Show"/><Remediation Id="Compliance" Script="A.ps1" TerminalServer="Hide"/><Remediation Id="Disk" Script="B.ps1" TerminalServer="Show"/></Remediations></HealthConfig>')
    $classes = Get-SelfXRemediationClassification -HealthConfigPath "$temp\Classify.xml"
    Assert-Equal "$($classes['a.ps1'])/$($classes['b.ps1'])" 'False/True' 'Repair classification: a script with one Hide entry is Hide'
    Assert-Equal "$(Test-SelfXRemediationOffered -Mode TerminalServer -Script 'B.PS1' -Classification $classes)/$(Test-SelfXRemediationOffered -Mode TerminalServer -Script 'C.ps1' -Classification $classes)/$(Test-SelfXRemediationOffered -Mode Client -Script 'A.ps1' -Classification @{})" 'True/False/True' 'Repair offered: Show (any case of the name), unknown script, Client'
    Assert-Equal @((Get-SelfXRemediationClassification -HealthConfigPath "$temp\Missing.xml").Keys).Count 0 'Repair classification: an unreadable file gives an empty table'
    # R5b-R (R4): only the exact mode Client gets the client rule; any other mode text, empty or no mode is treated as TerminalServer (fail closed).
    Assert-Equal "$(Test-SelfXShownInEnvironment 'client' 'Hide')/$(Test-SelfXShownInEnvironment '' 'Hide')/$(Test-SelfXShownInEnvironment $null 'Hide')/$(Test-SelfXShownInEnvironment 'Unknown' 'Show')" 'False/False/False/True' 'Environment_Mode: an unknown, empty or missing mode shows only Show (fail closed)'
    Assert-Equal "$(Test-SelfXRemediationOffered -Mode 'client' -Script 'A.ps1' -Classification @{})/$(Test-SelfXRemediationOffered -Mode '' -Script 'A.ps1' -Classification @{})/$(Test-SelfXRemediationOffered -Mode 'Unknown' -Script 'B.ps1' -Classification $classes)" 'False/False/True' 'Repair offered: an unknown or empty mode follows the terminal server rule (fail closed)'
    Assert-Equal "$(ConvertTo-SelfXHealthAccess 'client' 'Off')/$(ConvertTo-SelfXHealthAccess '' '')/$(ConvertTo-SelfXHealthAccess $null 'AdminOnly')" 'Off/Off/AdminOnly' 'TerminalServer_Health: an unknown, empty or missing mode follows the terminal server rule (fail closed)'
    # TerminalServer_Health and the view of a user (19c): the same rule as the service.
    foreach ($case in @(@('Client','Off','Everyone'), @('TerminalServer','','Off'), @('TerminalServer','AdminOnly','AdminOnly'), @('TerminalServer',' adminonly ','AdminOnly'), @('TerminalServer','Everyone','Off'), @('TerminalServer',$null,'Off'))) {
        Assert-Equal (ConvertTo-SelfXHealthAccess $case[0] $case[1]) $case[2] "TerminalServer_Health: mode $($case[0]), value '$($case[1])' = $($case[2])"
    }
    foreach ($case in @(
        @('Client','Everyone',$false,'False/True/True'),
        @('TerminalServer','Off',$false,'True/False/False'),
        @('TerminalServer','Off',$true,'True/True/False'),
        @('TerminalServer','AdminOnly',$false,'True/False/False'),
        @('TerminalServer','AdminOnly',$true,'True/True/True'))) {
        $view = Get-SelfXViewScope -Mode $case[0] -HealthAccess $case[1] -IsAdmin $case[2]
        Assert-Equal "$($view.TerminalServer)/$($view.ServerRows)/$($view.Health)" $case[3] "View: $($case[0]), $($case[1]), administrator $($case[2]) (terminal server/server rows/device status)"
    }
    Assert-Equal ((Test-SelfXElevatedAdministrator) -is [bool]) $true 'View: the check for an elevated administrator returns a truth value'
    & {
        function Invoke-SelfXServiceRequest { param($Request, $PipeName, $ConnectTimeoutMs) 'UNAVAILABLE TerminalServer' }
        $cached = Get-SelfXServiceStatusCache
        Assert-Equal "$($cached.State)/$(@($cached.Results).Count)/$($null -eq $cached.CollectedAt)" 'Unavailable/0/True' 'Client: STATUS answered UNAVAILABLE TerminalServer gives no rows'
        Assert-Throws { Get-SelfXServiceHealthReport } 'Client: HEALTH answered UNAVAILABLE TerminalServer is an error'
        $data = Get-SelfXStatusData -Mode Cached
        Assert-Equal "$($data.Ok)/$(@($data.Items).Count)" 'True/0' 'Status data: no rows while the device status is not available'
    }
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=5GB })
    $script:productType = 'ServerNT'
    # An old Environment_Mode Client (earlier build) does not switch the mode.
    [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config><Environment_Mode>Client</Environment_Mode></GUI_Config>')
    $tsDisk = @(Get-SelfXHealth -Root $temp -OnlyId Disk)[0]
    Assert-Equal "$($tsDisk.Status -ne 'OK')/$($tsDisk.Remediation)/$($tsDisk.UserRemediation)" 'True//' 'TerminalServer: the delivered Free up space (Hide) is not offered, also not its part of the user'
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) '' 'TerminalServer: a repair without classification is not offered'
    $repair.SetAttribute('TerminalServer','Show')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) 'Repair-IME.ps1' 'TerminalServer: a repair classified Show is offered'
    [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config><Environment_Mode>Client')
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) 'Repair-IME.ps1' 'TerminalServer: with an unreadable Tool_Config.xml a repair classified Show is still offered'
    $repair.SetAttribute('TerminalServer','Hide')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) '' 'TerminalServer: with an unreadable Tool_Config.xml a repair classified Hide is not offered'
    $script:productType = ''
    [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config />')
    Assert-Equal (@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation) '' 'A product type that cannot be read offers no repair classified Hide (fail closed)'
    $script:productType = 'WinNT'
    # Windows 11 with an old Environment_Mode TerminalServer: still Client.
    [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config><Environment_Mode>TerminalServer</Environment_Mode></GUI_Config>')
    $clientDisk = @(Get-SelfXHealth -Root $temp -OnlyId Disk)[0]
    Assert-Equal "$(@(Get-SelfXHealth -Root $temp | Where-Object Id -eq IME)[0].Remediation)/$($clientDisk.Remediation)/$($clientDisk.UserRemediation)" 'Repair-IME.ps1/SelfX_Device_FreeSpace.ps1/SelfX_Device_FreeSpaceUser.ps1' 'Client: repairs classified Hide are offered'
    $repair.RemoveAttribute('TerminalServer')
    $remConfig.Save("$temp\Health_Config.xml")
    $repair.SetAttribute('Script','..\outside.ps1')
    $remConfig.Save("$temp\Health_Config.xml")
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Status) Error 'Reject remediation traversal'
    [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Disk UsedPercentError="NaN" MinimumFreeGB="20"/><Applications/></HealthConfig>')
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('UsedPercentError')) $true 'Reject NaN threshold'
    [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Disk UsedPercentError="90" MinimumFreeGB="-1"/><Applications/></HealthConfig>')
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('MinimumFreeGB')) $true 'Reject negative free space'
    [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Disk UsedPercentError="90" MinimumFreeGB="20"/><Applications/><Updates MaxSearchAgeDays="0"/></HealthConfig>')
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('MaxSearchAgeDays')) $true 'Reject invalid update scan age'
    [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Disk UsedPercentError="90" MinimumFreeGB="20"/><Applications/><Updates MaxSearchAgeDays="30"/></HealthConfig>')
    Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Updates)[0].Status) OK 'Valid update scan age accepted'
    $many = '<HealthConfig><Disk UsedPercentError="90" MinimumFreeGB="20"/><Applications/><CustomChecks>' +
        ('<Check Name="Mock" Script="Check-Mock.ps1"/>' * 6) + '</CustomChecks></HealthConfig>'
    [IO.File]::WriteAllText("$temp\Health_Config.xml", $many)
    Assert-Equal (@(Get-SelfXHealth -Root $temp)[0].Detail.Contains('At most 5')) $true 'Bound total extension count'

    # No real files or process calls are allowed along the extension-check path.
    function Test-Path { param($LiteralPath, $PathType) -not $script:checkMissing }
    function Get-Item { param($LiteralPath, [switch]$Force)
        $attributes = if ($script:reparse) { [IO.FileAttributes]::ReparsePoint } else { [IO.FileAttributes]::Normal }
        [pscustomobject]@{ Attributes=$attributes }
    }
    Assert-Equal (Get-Command Test-Path).CommandType Function 'Path mock'
    Assert-Equal (Get-Command Get-Item).CommandType Function 'Item mock'
    [xml]$custom = '<Check Name="Mock check" Script="Check-Mock.ps1" TimeoutSeconds="1"/>'
    $script:exitCode = 0
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status OK 'Custom exit 0'
    $script:exitCode = 1
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status Error 'Custom exit 1'
    $script:exitCode = 2
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status Error 'Unexpected exit is error'
    $script:exitCode = 1
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp Compliance -FailStatus Pending).Status Pending 'Non-compliant is Pending (warning)'
    $script:exitCode = 0
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp Compliance -FailStatus Pending).Status OK 'Compliant is OK'
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Detail 'Exit code: 0' 'Without output the exit code is the detail'
    $script:checkOutput = "Progress`r`n`r`nNot met: BitLocker (C: protection Off)" + [char]7 + "  `r`n"
    $script:exitCode = 1
    $result = Get-SelfXCustomHealth $custom.DocumentElement $temp Compliance -FailStatus Pending
    Assert-Equal $result.Status Pending 'Output does not change the status'
    Assert-Equal $result.Detail 'Not met: BitLocker (C: protection Off)' 'Last output line is the detail'
    $script:checkOutput = 'x' * 900
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Detail.Length 400 'Output detail is bounded'
    $script:checkOutput = ''
    $script:exitCode = 2
    $script:timeout = $true
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status Error 'Custom timeout'
    $script:timeout = $false
    [xml]$appProbe = '<Applications><Application Name="Business client" Script="Check-Mock.ps1"/></Applications>'
    $script:exitCode = 0
    Assert-Equal (Get-SelfXApplicationHealth $appProbe.DocumentElement $temp).Status OK 'Configured app probe passes'
    $script:exitCode = 1
    Assert-Equal (Get-SelfXApplicationHealth $appProbe.DocumentElement $temp).Status Error 'Configured app probe fails'
    $exclude = $appProbe.CreateElement('Exclude')
    $exclude.SetAttribute('Name', 'Business*')
    [void]$appProbe.DocumentElement.AppendChild($exclude)
    Assert-Equal (Get-SelfXApplicationHealth $appProbe.DocumentElement $temp).Status Unknown 'Excluded probe does not run or imply success'
    $custom.Check.Script = '..\outside.ps1'
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status Error 'Reject traversal'
    $custom.Check.Script = 'Check-Mock.ps1'
    $custom.Check.TimeoutSeconds = '31'
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Status Error 'Reject excessive timeout'
    $custom.Check.TimeoutSeconds = '1'
    $script:checkMissing = $true
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Detail.StartsWith('Health script not found') $true 'Missing script reported'
    $script:checkMissing = $false
    $script:reparse = $true
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp).Detail.Contains('reparse') $true 'Reject script links'
    $script:reparse = $false

    function Invoke-SelfXServiceRequest { param($Request) $script:lastRequest = $Request; $script:response }
    $script:response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"IME","Name":"","Status":"OK","Detail":"Running"}]'))
    Assert-Equal (@(Get-SelfXServiceHealthReport)[0].Status) OK 'Protocol roundtrip'
    Assert-Equal $script:lastRequest HEALTH 'Full HEALTH request'
    [void](Get-SelfXServiceHealthReport -Id IME)
    Assert-Equal $script:lastRequest 'HEALTH IME' 'Single-check request without name'
    [void](Get-SelfXServiceHealthReport -Id Disk -Name 'C:')
    Assert-Equal $script:lastRequest 'HEALTH Disk Qzo=' 'Single-check name is base64 encoded'
    [void](Get-SelfXServiceHealthReport -Id PendingReboot)
    Assert-Equal $script:lastRequest 'HEALTH PendingReboot' 'Pending reboot recheck request'
    [void](Get-SelfXServiceHealthReport -Id Updates)
    Assert-Equal $script:lastRequest 'HEALTH Updates' 'Updates recheck request'
    $script:response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"Updates","Name":"","Status":"Error","Detail":"1 update(s)"}]'))
    Assert-Equal (@(Get-SelfXServiceHealthReport)[0].Id) Updates 'Updates result accepted by the client'
    $script:response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"Updates","Name":"","Status":"Pending","Detail":"1 update(s)"}]'))
    Assert-Equal (@(Get-SelfXServiceHealthReport)[0].Status) Pending 'Pending status accepted by the client'
    Assert-Throws { Get-SelfXServiceHealthReport -Id Collection } 'Collection is not re-checkable'
    Assert-Throws { Get-SelfXServiceHealthReport -Id 'IME; calc' } 'Unknown check Id rejected'
    Assert-Throws { Get-SelfXServiceHealthReport -Id Service -Name ('ä' * 150) } 'Overlong check name rejected'
    $script:response = 'BUSY'
    Assert-Throws { Get-SelfXServiceHealthReport } 'Busy is explicit'
    # F10: the service keeps a user's place in the queue of its slot only while the user asks again. With -WaitForTurn the client sends
    # HEALTH, RUN and APPRETRY again while the answer is exactly BUSY, every SelfXTurnRetryMs and at most SelfXTurnMaxWaitSeconds; WaitState
    # gets the time of the last BUSY (the window shows a waiting text with it). The times are made short here.
    Assert-Equal "$Script:SelfXTurnRetryMs/$Script:SelfXTurnMaxWaitSeconds" '5000/7800' 'F10: the client asks again every 5 s for at most 130 minutes'
    & {
        $savedRetryMs = $Script:SelfXTurnRetryMs
        $savedMaxWait = $Script:SelfXTurnMaxWaitSeconds
        $Script:SelfXTurnRetryMs = 20
        try {
            function Invoke-SelfXServiceRequest { param($Request, $PipeName, [ref]$RequestSent) $script:turnRequests.Add("$Request"); if ($script:turnAnswers.Count -gt 0) { $script:turnAnswers.Dequeue() } else { 'BUSY' } }
            function New-TurnAnswers([string[]]$Answers) { $script:turnRequests = [System.Collections.Generic.List[string]]::new(); $script:turnAnswers = [System.Collections.Generic.Queue[string]]::new([string[]]@($Answers)) }
            $turnOk = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"IME","Name":"","Status":"OK","Detail":"Running"}]'))
            $waitState = [hashtable]::Synchronized(@{})
            New-TurnAnswers @('BUSY', 'BUSY', $turnOk)
            Assert-Equal (@(Get-SelfXServiceHealthReport -Id IME -WaitForTurn -WaitState $waitState)[0].Status) OK 'F10: HEALTH with WaitForTurn returns the answer of its turn'
            Assert-Equal ($script:turnRequests -join '|') 'HEALTH IME|HEALTH IME|HEALTH IME' 'F10: HEALTH with WaitForTurn is sent again while the answer is BUSY'
            Assert-Equal ($waitState['LastBusyUtc'] -is [datetime]) $true 'F10: WaitState gets the time of the last BUSY'
            Assert-Equal (Test-SelfXServiceTurnWaiting -WaitState $waitState) $true 'F10: the window sees that the request waits for its turn'
            $waitState['LastBusyUtc'] = [datetime]::UtcNow.AddMinutes(-1)
            Assert-Equal (Test-SelfXServiceTurnWaiting -WaitState $waitState) $false 'F10: an old BUSY does not count as waiting'
            Assert-Equal (Test-SelfXServiceTurnWaiting -WaitState $null) $false 'F10: without WaitState nothing waits'
            New-TurnAnswers @('BUSY', $turnOk)
            Assert-Throws { Get-SelfXServiceHealthReport -Id IME } 'F10: without WaitForTurn BUSY is explicit'
            Assert-Equal $script:turnRequests.Count 1 'F10: without WaitForTurn the request is sent once'
            New-TurnAnswers @('BUSY', 'BUSY', 'DONE 0')
            $turnResult = Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn -WaitState $waitState
            Assert-Equal "$($turnResult.Status)|$($script:turnRequests -join '|')" 'Success|RUN X_Fix.ps1|RUN X_Fix.ps1|RUN X_Fix.ps1' 'F10: RUN with WaitForTurn is sent again while BUSY and returns DONE'
            New-TurnAnswers @('BUSY', 'DONE 0')
            Assert-Equal "$((Invoke-SelfXSystemAction -Script 'X_Fix.ps1').Status)|$($script:turnRequests.Count)" 'Busy|1' 'F10: RUN without WaitForTurn: one request, BUSY as before'
            New-TurnAnswers @('BUSY', 'ERROR Unknown app')
            $turnResult = Invoke-SelfXAppRetry -AppId '11111111-2222-3333-4444-555555555555' -WaitForTurn
            Assert-Equal "$($turnResult.Status)|$($script:turnRequests -join '|')" 'AppGone|APPRETRY 11111111-2222-3333-4444-555555555555|APPRETRY 11111111-2222-3333-4444-555555555555' 'F10: APPRETRY with WaitForTurn is sent again while BUSY'
            # Only exactly BUSY is sent again: every other answer ends the wait at once.
            foreach ($other in @('ERROR OtherSessions', 'ERROR Action is not allowed', 'BUSY now', 'TIMEOUT')) {
                New-TurnAnswers @($other, 'DONE 0')
                [void](Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn)
                Assert-Equal $script:turnRequests.Count 1 "F10: the answer '$other' is not sent again"
            }
            # After the maximum time the last BUSY is the answer (the window shows its busy message).
            $Script:SelfXTurnMaxWaitSeconds = 0
            New-TurnAnswers @('BUSY', 'BUSY', 'DONE 0')
            Assert-Equal "$((Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn).Status)|$($script:turnRequests.Count)" 'Busy|1' 'F10: after the maximum time the client stops asking and reports BUSY'
            $Script:SelfXTurnMaxWaitSeconds = $savedMaxWait
            # The status job of the window (Get-SelfXStatusData Full and Single) asks again while BUSY when it is given -WaitForTurn.
            New-TurnAnswers @('BUSY', $turnOk)
            $turnData = Get-SelfXStatusData -Mode Full -WaitForTurn -WaitState $waitState
            Assert-Equal "$($turnData.Ok)|$($script:turnRequests -join '|')" 'True|HEALTH|HEALTH' 'F10: the full status of the window waits for its turn'
            New-TurnAnswers @('BUSY', $turnOk)
            $turnData = Get-SelfXStatusData -Mode Single -Id IME -WaitForTurn -WaitState $waitState
            Assert-Equal "$($turnData.Ok)|$(@($turnData.Items)[0].Status)|$($script:turnRequests -join '|')" 'True|OK|HEALTH IME|HEALTH IME' 'F10: the single check of the window waits for its turn'
            New-TurnAnswers @('BUSY', $turnOk)
            $turnData = Get-SelfXStatusData -Mode Full
            Assert-Equal "$($turnData.Ok)|$($script:turnRequests.Count)" 'False|1' 'F10: without WaitForTurn the status job asks once, as before'
            # An error of the connection ends the wait: the action reports the service as unavailable, as before.
            function Invoke-SelfXServiceRequest { param($Request, $PipeName, [ref]$RequestSent) $script:turnRequests.Add("$Request"); throw [System.TimeoutException]::new('no pipe') }
            New-TurnAnswers @()
            Assert-Equal "$((Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn).Status)|$($script:turnRequests.Count)" 'Unavailable|1' 'F10: an error of the connection ends the wait'
            # A restart of the service (after an update of .NET): after a BUSY a request that was not sent is tried again, a sent one never.
            function Start-Sleep { param([int]$Milliseconds) $null = $Milliseconds }
            $savedRestartWait = $Script:SelfXServiceRestartWaitMs
            Assert-Equal $savedRestartWait 90000 'Restart: a waiting request survives a pause of 90 s'
            function Invoke-SelfXServiceRequest {
                param($Request, $PipeName, [ref]$RequestSent)
                $script:turnRequests.Add("$Request")
                $answer = $script:turnAnswers.Dequeue()
                if ($answer -eq 'NOPIPE') { throw [System.TimeoutException]::new('no pipe') }
                if ($answer -eq 'SENT') { $RequestSent.Value = $true; throw [System.IO.IOException]::new('broken') }
                $answer
            }
            New-TurnAnswers @('BUSY', 'NOPIPE', 'NOPIPE', 'BUSY', 'DONE 0')
            Assert-Equal "$((Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn).Status)|$($script:turnRequests.Count)" 'Success|5' 'Restart: a waiting request is sent again when the service is back'
            New-TurnAnswers @('BUSY', 'SENT', 'DONE 0')
            [void](Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn)
            Assert-Equal $script:turnRequests.Count 2 'Restart: a request that was sent is never repeated'
            $Script:SelfXServiceRestartWaitMs = -1
            try {
                New-TurnAnswers @('BUSY', 'NOPIPE', 'DONE 0')
                Assert-Equal "$((Invoke-SelfXSystemAction -Script 'X_Fix.ps1' -WaitForTurn).Status)|$($script:turnRequests.Count)" 'Unavailable|2' 'Restart: after the time limit the service counts as unavailable'
            }
            finally { $Script:SelfXServiceRestartWaitMs = $savedRestartWait }
            # Older mocks and callers know only Id and Name: without -WaitForTurn nothing else is passed.
            function Get-SelfXServiceHealthReport { param($Id, $Name) [pscustomobject]@{ Id = $Id; Name = $Name; Status = 'OK'; Detail = 'x'; Remediation = '' } }
            Assert-Equal (@(Get-SelfXHealthCheckInfo -Id Disk -Name 'C:')[0].Status) OK 'F10: without WaitForTurn Get-SelfXHealthCheckInfo passes only Id and Name'
        }
        finally {
            $Script:SelfXTurnRetryMs = $savedRetryMs
            $Script:SelfXTurnMaxWaitSeconds = $savedMaxWait
        }
    }
    # F10: the window waits for its turn with every System action, app retry and check (Full, Single), not with the cached status (STATUS);
    # the status icon waits with its full check ("Check now") only.
    $windowTurnSource = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal $windowTurnSource.Contains("'Invoke-SelfXSystemAction -Script `$SelfXRunScript -WaitForTurn -WaitState `$SelfXWaitState'") $true 'F10: the window waits for the turn of a System action'
    Assert-Equal $windowTurnSource.Contains("'Invoke-SelfXAppRetry -AppId `$SelfXRetryAppId -WaitForTurn -WaitState `$SelfXWaitState'") $true 'F10: the window waits for the turn of an app retry'
    Assert-Equal $windowTurnSource.Contains("If(`$Mode -ne 'Cached') { [void]`$Global:Health_PS.AddParameter('WaitForTurn', `$True).AddParameter('WaitState', `$Global:Health_WaitState) }") $true 'F10: the checks of the window wait for their turn, the cached status does not'
    $trayTurnSource = [IO.File]::ReadAllText("$sources\SelfX_Tray.ps1")
    Assert-Equal $trayTurnSource.Contains("If(`$Mode -eq 'Full') { [void]`$Global:Tray_PS.AddParameter('WaitForTurn', `$true).AddParameter('WaitState', `$Global:Tray_WaitState) }") $true 'F10: the full check of the status icon waits for its turn, the cached status does not'
    Assert-Equal $trayTurnSource.Contains("Show-TrayBalloon 5000 `$Global:Tray_Tool_Name (Get-SelfXString 'Tray_Waiting_Text')") $true 'F10: the status icon says once that its check waits'
    Assert-Equal $trayTurnSource.Contains("Get-SelfXString 'Service_Waiting_Text'") $false 'F10: the status icon does not use the text of the window (it asks to keep a window open)'
    # The text of the status icon is the text of the window without its last sentence ("Please keep this window open."), in every language.
    $trayTextProblems = @(foreach ($languageFile in @(Get-ChildItem -LiteralPath "$sources\Languages" -Filter '*.xml' -File)) {
        $languageXml = New-Object System.Xml.XmlDocument
        $languageXml.XmlResolver = $null
        $languageXml.Load($languageFile.FullName)
        $windowText = [string]$languageXml.SelectSingleNode('/SelfX_Language/UI/Service_Waiting_Text').InnerText
        $trayText = [string]$languageXml.SelectSingleNode('/SelfX_Language/UI/Tray_Waiting_Text').InnerText
        if (-not $trayText -or -not $windowText -or $trayText.Length -ge $windowText.Length -or -not $windowText.StartsWith($trayText, [StringComparison]::Ordinal)) { $languageFile.Name }
    })
    Assert-Equal ($trayTextProblems -join ', ') '' 'F10: Tray_Waiting_Text is the text of the window without the sentence about the window, in every language file'
    $script:response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"IME","Status":"Green","Detail":""}]'))
    Assert-Throws { Get-SelfXServiceHealthReport } 'Invalid status rejected'
    $script:response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('not json'))
    Assert-Throws { Get-SelfXServiceHealthReport } 'Invalid JSON rejected'
    # UserRemediation: same name rule as Remediation and only together with a Remediation.
    $twoPartJson = '[{"Id":"Disk","Name":"C:","Status":"Error","Detail":"x","Remediation":"A.ps1","UserRemediation":"B.ps1"}]'
    Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json $twoPartJson)[0].UserRemediation) 'B.ps1' 'Client accepts UserRemediation'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Disk","Name":"C:","Status":"Error","Detail":"x","Remediation":"","UserRemediation":"B.ps1"}]' } 'Client rejects UserRemediation without Remediation'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Disk","Name":"C:","Status":"Error","Detail":"x","Remediation":"A.ps1","UserRemediation":"..\\\\B.ps1"}]' } 'Client rejects a path as UserRemediation'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Disk","Name":"C:","Status":"Error","Detail":"x","Remediation":"A.ps1","UserRemediation":"B.ps1 -x"}]' } 'Client rejects arguments in UserRemediation'
    # SettingsPage: a plain page name, never together with a script or a block reason.
    Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json '[{"Id":"Updates","Name":"","Status":"Pending","Detail":"x","Remediation":"","SettingsPage":"windowsupdate-action"}]')[0].SettingsPage) 'windowsupdate-action' 'Client accepts SettingsPage'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Updates","Name":"","Status":"Pending","Detail":"x","Remediation":"A.ps1","SettingsPage":"windowsupdate-action"}]' } 'Client rejects SettingsPage with a Remediation'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Updates","Name":"","Status":"Pending","Detail":"x","Remediation":"","SettingsPage":"ms-settings:windowsupdate-action"}]' } 'Client rejects a full address as SettingsPage'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json '[{"Id":"Updates","Name":"","Status":"Pending","Detail":"x","Remediation":"","SettingsPage":"windowsupdate-action calc"}]' } 'Client rejects arguments in SettingsPage'
    # Apps of the row "Company apps" (retry of one app): checked by the client before the window shows them.
    $appsRow = '[{"Id":"Applications","Name":"","Status":"Error","Detail":"x","Remediation":"SelfX_Apps_RetryInstall.ps1","Apps":[{"Id":"046f98d8-667e-4463-b776-d69d48a632d3","Name":"Teams","Problem":"Failed"}]}]'
    Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json $appsRow)[0].Apps[0].Name) 'Teams' 'Client accepts the app list of the row Applications'
    foreach ($bad in @(
        @('"Id":"Disk"', 'on another row'), @('"Id":"..\\\\x"', 'an ID that is a path'), @('"Id":"046F98D8-667E-4463-B776-D69D48A632D3"', 'an ID in upper case'),
        @('"Problem":"Other"', 'an unknown problem'), @('"Name":"Te\u0007ams"', 'a name with a control character'), @('"Name":5', 'a name that is no text'),
        @(('"Name":"' + ('x' * 101) + '"'), 'a name longer than 100 characters'))) {
        $json = $appsRow
        if ($bad[0] -like '"Id":"Disk"') { $json = $json.Replace('"Id":"Applications"', '"Id":"Disk"') }
        elseif ($bad[0] -like '"Id":*') { $json = $json.Replace('"Id":"046f98d8-667e-4463-b776-d69d48a632d3"', $bad[0]) }
        elseif ($bad[0] -like '"Problem":*') { $json = $json.Replace('"Problem":"Failed"', $bad[0]) }
        else { $json = $json.Replace('"Name":"Teams"', $bad[0]) }
        Assert-Throws { ConvertFrom-SelfXHealthJson -Json $json } "Client rejects an app list with $($bad[1])"
    }
    # Row SearchIndex and FixBlocked: fixed lists, the block only with a repair, the end only for Cooldown.
    $searchRow = '[{"Id":"SearchIndex","Name":"","Status":"Error","Detail":"x","Reason":"High","MemoryGB":6.5,"Remediation":"A.ps1","FixBlocked":"Cooldown","FixBlockedUntil":"2026-12-01T10:00:00Z"}]'
    $accepted = @(ConvertFrom-SelfXHealthJson -Json $searchRow)[0]
    Assert-Equal "$($accepted.Reason)/$($accepted.FixBlocked)/$($accepted.FixBlockedUntil)" 'High/Cooldown/2026-12-01T10:00:00Z' 'Client (ConvertFrom-Json of PowerShell 7 makes a date of the text; it is written back as text) accepts Reason, FixBlocked and the end of the cooldown'
    foreach ($reason in 'Normal', 'Busy', 'High', 'NotRunning', 'Unreadable', 'Invalid') {
        Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json $searchRow.Replace('"Reason":"High"', '"Reason":"' + $reason + '"'))[0].Reason) $reason "Client accepts the reason $reason"
    }
    foreach ($block in 'IndexBusy', 'OnBattery', 'LowDisk', 'Unavailable') {
        $json = $searchRow.Replace('"FixBlocked":"Cooldown"', '"FixBlocked":"' + $block + '"').Replace(',"FixBlockedUntil":"2026-12-01T10:00:00Z"', '')
        Assert-Equal (@(ConvertFrom-SelfXHealthJson -Json $json)[0].FixBlocked) $block "Client accepts the block reason $block"
    }
    foreach ($bad in @(
        @('"Reason":"High"', '"Reason":"high"', 'a reason in other case'),
        @('"Reason":"High"', '"Reason":"Other"', 'an unknown reason'),
        @('"Reason":"High"', '"Reason":"..\\\\x"', 'a reason that is a path'),
        @('"Id":"SearchIndex"', '"Id":"Disk"', 'a reason on another row'),
        @('"MemoryGB":6.5', '"MemoryGB":-1', 'a negative memory'),
        @('"MemoryGB":6.5', '"MemoryGB":"6"', 'a memory that is a text'),
        @('"MemoryGB":6.5', '"MemoryGB":200000', 'a memory above the limit'),
        @('"FixBlocked":"Cooldown"', '"FixBlocked":"cooldown"', 'a block reason in other case'),
        @('"FixBlocked":"Cooldown"', '"FixBlocked":"Other"', 'an unknown block reason'),
        @('"Remediation":"A.ps1"', '"Remediation":""', 'a block without a repair'),
        @('"FixBlockedUntil":"2026-12-01T10:00:00Z"', '"FixBlockedUntil":"tomorrow"', 'an end that is no time'),
        @('"FixBlockedUntil":"2026-12-01T10:00:00Z"', '"FixBlockedUntil":"01.12.2026 10:00"', 'an end in another format'),
        @('"FixBlocked":"Cooldown"', '"FixBlocked":"OnBattery"', 'an end for another block'))) {
        $json = $searchRow.Replace($bad[0], $bad[1])
        Assert-Throws { ConvertFrom-SelfXHealthJson -Json $json } "Client rejects $($bad[2])"
    }
    $manyApps = '[{"Id":"Applications","Name":"","Status":"Error","Detail":"x","Apps":[' + ((1..21 | ForEach-Object { '{"Id":"' + ('{0:x8}-aaaa-4aaa-8aaa-aaaaaaaaaaaa' -f $_) + '","Name":"A","Problem":"Failed"}' }) -join ',') + ']}]'
    Assert-Throws { ConvertFrom-SelfXHealthJson -Json $manyApps } 'Client rejects more than 20 apps'
    # APPRETRY: only a GUID is sent, in lower case; the answers are mapped like RUN, ERROR Unknown app = AppGone.
    & {
        $script:sent = @()
        function Invoke-SelfXServiceRequest { param($Request, $PipeName, $ConnectTimeoutMs) $script:sent += $Request; $script:answer }
        $script:answer = 'DONE 0'
        $result = Invoke-SelfXAppRetry -AppId '046F98D8-667E-4463-B776-D69D48A632D3'
        Assert-Equal "$($script:sent[-1])|$($result.Status)" 'APPRETRY 046f98d8-667e-4463-b776-d69d48a632d3|Success' 'App retry: the request is APPRETRY and the ID in lower case'
        foreach ($case in @(@('DONE 4', 'Failed', 4), @('ERROR Unknown app', 'AppGone', $null), @('ERROR TerminalServer', 'TerminalServer', $null), @('ERROR OtherSessions', 'OtherSessions', $null), @('BUSY', 'Busy', $null), @('ERROR Invalid app', 'Error', $null))) {
            $script:answer = $case[0]
            $result = Invoke-SelfXAppRetry -AppId '046f98d8-667e-4463-b776-d69d48a632d3'
            Assert-Equal "$($result.Status)|$($result.ExitCode)" "$($case[1])|$($case[2])" "App retry: answer '$($case[0])' = $($case[1])"
        }
        $count = $script:sent.Count
        foreach ($bad in @('..\x', '046f98d8-667e-4463-b776-d69d48a632d3 RUN x.ps1', '{046f98d8-667e-4463-b776-d69d48a632d3}', '', "046f98d8-667e-4463-b776-d69d48a632d3`n")) {
            Assert-Throws { Invoke-SelfXAppRetry -AppId $bad } "App retry: '$($bad.Trim())' is not sent"
        }
        Assert-Equal $script:sent.Count $count 'App retry: nothing was sent for an invalid ID'
    }

    $language = Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language de-CH
    $script:SelfXInfoText = Get-SelfXSystemInfoTexts
    $info = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Disk'; Name='C:'; Status='Error'; Detail='90%'; Remediation='Repair-Disk.ps1'}))
    Assert-Equal $info[0].Remediation 'Repair-Disk.ps1' 'Remediation preserved for UI binding'
    Assert-Equal "$($info[0].HealthId)/$($info[0].HealthName)" 'Disk/C:' 'Check identity preserved for recheck'
    # Row "Company apps": known codes get a short explanation in the language of the user (here German), once per code, at the end.
    $appDetail = '2 of 3 app(s) could not be installed: Teams (error 0x80070643); Word (error 0x80070643).'
    $appRow = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Applications'; Name=''; Status='Error'; Detail=$appDetail; Remediation=''}))[0]
    $germanText = Get-SelfXInfoText 'AppError_80070643'
    Assert-Equal ($germanText -ne $Script:SelfXInfoDefaultText['AppError_80070643'] -and $germanText.Length -gt 20) $true 'App error: the explanation comes from the language of the user'
    Assert-Equal $appRow.Detail ($appDetail + ' 0x80070643: ' + $germanText) 'App error: a known code is explained once, at the end'
    Assert-Equal (Add-SelfXAppErrorText 'Teams (error 0x80070643); Edge (error 0x87D1041C).') ('Teams (error 0x80070643); Edge (error 0x87D1041C). 0x80070643: ' + $germanText + ' 0x87D1041C: ' + (Get-SelfXInfoText 'AppError_87D1041C')) 'App error: two codes, two explanations in the order of the text'
    Assert-Equal (Add-SelfXAppErrorText 'Teams (error 0x00000643).') ('Teams (error 0x00000643). 0x80070643: ' + $germanText) 'App error: an exit code of the installer (1603) is looked up as 0x80070643'
    Assert-Equal (Add-SelfXAppErrorText 'Teams (error 0x87d1041c).') ('Teams (error 0x87d1041c). 0x87D1041C: ' + (Get-SelfXInfoText 'AppError_87D1041C')) 'App error: the case of the hex digits does not matter'
    foreach ($same in @('Teams (error 0x80041234).', 'Teams (state 2000).', '', 'All 3 app(s) installed.', 'Teams (error 0x8007064)', 'error 0xZZZZZZZZ')) {
        Assert-Equal (Add-SelfXAppErrorText $same) $same "App error: '$same' stays unchanged (unknown code or no code)"
    }
    $diskRow = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Disk'; Name='C:'; Status='Error'; Detail='error 0x80070070'; Remediation=''}))[0]
    Assert-Equal $diskRow.Detail 'error 0x80070070' 'App error: only the row "Company apps" gets explanations'
    $codeKeys = @($Script:SelfXInfoDefaultText.Keys | Where-Object { $_ -like 'AppError_*' })
    Assert-Equal (($codeKeys.Count -ge 10 -and $codeKeys.Count -le 20) -and -not @($codeKeys | Where-Object { $_ -notmatch '^AppError_[0-9A-F]{8}$' }).Count) $true "App error: 10 to 20 codes, each AppError_ and eight upper-case hex digits ($($codeKeys.Count))"
    $englishLanguage = [xml][IO.File]::ReadAllText("$sources\Languages\en.xml")
    Assert-Equal @($codeKeys | Where-Object { $englishLanguage.SelfX_Language.SystemInfo.$_ -ne $Script:SelfXInfoDefaultText[$_] }).Count 0 'App error: the English defaults are the texts of en.xml'
    # Row "Company apps": a stalled download gets one note in the language of the user; the app list reaches the window.
    $stalledNote = Get-SelfXInfoText 'AppStalled_Note'
    Assert-Equal ($stalledNote -ne $Script:SelfXInfoDefaultText['AppStalled_Note'] -and $stalledNote.Length -gt 20) $true 'Stalled: the note comes from the language of the user'
    Assert-Equal (Add-SelfXAppErrorText '1 app(s) stalled in the download: Slow (download stalled since x).') ('1 app(s) stalled in the download: Slow (download stalled since x). ' + $stalledNote) 'Stalled: the note is added once'
    Assert-Equal (Add-SelfXAppErrorText 'A (download stalled since x). B (error 0x80070643).') ('A (download stalled since x). B (error 0x80070643). ' + $stalledNote + ' 0x80070643: ' + $germanText) 'Stalled: note and code explanation together'
    $appsInfo = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Applications'; Name=''; Status='Error'; Detail='x'; Remediation='SelfX_Apps_RetryInstall.ps1'; Apps=@([pscustomobject]@{ Id='046f98d8-667e-4463-b776-d69d48a632d3'; Name='Teams'; Problem='Failed' })}))[0]
    Assert-Equal "$(@($appsInfo.Apps).Count)|$($appsInfo.Apps[0].Name)" '1|Teams' 'Stalled: the app list is passed to the window'
    $diskApps = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Disk'; Name='C:'; Status='Error'; Detail='x'; Remediation=''; Apps=@([pscustomobject]@{ Id='046f98d8-667e-4463-b776-d69d48a632d3'; Name='Teams'; Problem='Failed' })}))[0]
    Assert-Equal @($diskApps.Apps).Count 0 'Stalled: another row never carries an app list'
    Assert-Equal ($englishLanguage.SelfX_Language.SystemInfo.AppStalled_Note -ceq $Script:SelfXInfoDefaultText['AppStalled_Note']) $true 'Stalled: the English default is the text of en.xml'
    $infoSource = [IO.File]::ReadAllText("$sources\SystemInfo.ps1")
    $addStart = $infoSource.IndexOf('function Add-SelfXAppErrorText')
    $addBody = $infoSource.Substring($addStart, $infoSource.IndexOf('function ConvertTo-SelfXHealthInfo') - $addStart)
    Assert-Equal ($addBody -notmatch 'Start-Process|Invoke-|Get-Item|Set-|Remove-|New-Item|Write-SelfXLog|Out-File') $true 'App error: the explanation starts nothing, reads nothing and writes nothing'
    & {
        function Get-SelfXServiceHealthReport { param($Id, $Name)
            if ($script:recheckFails) { throw 'Mock busy' }
            [pscustomobject]@{ Id=$Id; Name=$Name; Status='OK'; Detail='Fixed'; Remediation='' }
        }
        $recheck = @(Get-SelfXHealthCheckInfo -Id Disk -Name 'C:' -Text $script:SelfXInfoText)
        Assert-Equal "$($recheck.Count)/$($recheck[0].Status)/$($recheck[0].HealthName)" '1/OK/C:' 'Single recheck row'
        $script:recheckFails = $true
        $recheck = @(Get-SelfXHealthCheckInfo -Id Disk -Name 'C:' -Text $script:SelfXInfoText)
        Assert-Equal "$($recheck[0].Status)/$($recheck[0].HealthId)/$($recheck[0].HealthName)" 'Unknown/Disk/C:' 'Failed recheck keeps identity'
        $script:recheckFails = $false
    }
    Assert-Equal $info[0].Status Error 'Status preserved for row styling'
    $short = Get-SelfXUptimeInfo -Uptime ([timespan]::FromDays(6.9))
    $long = Get-SelfXUptimeInfo -Uptime ([timespan]::FromDays(7))
    $shortHasHint = $short.Value.Contains($script:SelfXInfoText.Uptime_Restart_Hint)
    $longHasHint = $long.Value.Contains($script:SelfXInfoText.Uptime_Restart_Hint)
    Assert-Equal "$($short.Status)|$shortHasHint" '|False' 'Uptime below 7 days: no status, no hint'
    Assert-Equal "$($long.Status)|$longHasHint" 'Pending|True' 'Uptime of 7 days: warning with restart hint'
    Assert-Equal (Get-SelfXUptimeInfo -Uptime ([timespan]::FromDays(3)) -WarnDays 2).Status 'Pending' 'Uptime warning limit can be set'
    $manualScript = [pscustomobject]@{ ProxyEnable = 1; ProxyServer = 'proxy.internal.example:8080'; AutoConfigURL = 'http://wpad.internal.example/proxy.pac' }
    $proxyText = ConvertTo-SelfXProxyText $manualScript
    $hasManual = $proxyText.Contains($script:SelfXInfoText.Proxy_Manual)
    $hasScript = $proxyText.Contains($script:SelfXInfoText.Proxy_Script)
    $hasServer = $proxyText.Contains('proxy.internal.example:8080')
    $hasPac = $proxyText.Contains('http://wpad.internal.example/proxy.pac')
    Assert-Equal "$hasManual/$hasScript" 'True/True' 'Proxy: manual proxy and configuration script are named'
    Assert-Equal "$hasServer/$hasPac" 'True/True' 'Proxy: server with port and script address are shown'
    $secret = ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = 'user1:Secret123@proxy.internal.example:8080'; AutoConfigURL = 'http://svc:Pw456@wpad.internal.example/p.pac' })
    $leaksSecret = $secret.Contains('Secret123') -or $secret.Contains('Pw456') -or $secret.Contains('user1') -or $secret.Contains('svc:')
    $keepsHost = $secret.Contains('proxy.internal.example:8080') -and $secret.Contains('wpad.internal.example/p.pac')
    Assert-Equal "$leaksSecret/$keepsHost" 'False/True' 'Proxy: credentials in addresses are masked, host stays visible'
    $perProtocol = ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = 'http=p1:80;https=p1:443'; AutoConfigURL = '' })
    Assert-Equal $perProtocol.Contains('http=p1:80;https=p1:443') $true 'Proxy: per-protocol list is not mistaken for credentials'
    foreach ($password in 'Se@cret9', 'Se/cret9', 'Se;cret9', 'Se=cret9', 'Se cret9', 'Se:cret9') {
        $masked = ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = "user1:$password@proxy.internal.example:8080"; AutoConfigURL = "http://svc:$password@wpad.internal.example/p.pac" })
        Assert-Equal "$($masked -cmatch 'user1|svc|cret9')/$($masked.Contains('proxy.internal.example:8080'))/$($masked.Contains('http://***@wpad.internal.example/p.pac'))" 'False/True/True' "Proxy: a password with a special character is hidden completely ($($password[2]))"
    }
    $longText = ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = ('a' * 500); AutoConfigURL = '' })
    Assert-Equal ($longText.Length -lt 260) $true 'Proxy: very long value is cut'
    Assert-Equal (ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 0; ProxyServer = 'x:1'; AutoConfigURL = '' })) $script:SelfXInfoText.Proxy_None 'Proxy: switched off server means no proxy'
    Assert-Equal (ConvertTo-SelfXProxyText ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = ''; AutoConfigURL = '' })) $script:SelfXInfoText.Proxy_None 'Proxy: enabled without server means no proxy'
    Assert-Equal (ConvertTo-SelfXProxyText $null) '' 'Proxy: unreadable setting stays empty (shown as n/a)'
    Assert-Equal (Get-SelfXNetworkDriveText @('Z:', 'H:')) 'H:, Z:' 'Network drives: sorted letters only'
    Assert-Equal (Get-SelfXNetworkDriveText @()) $script:SelfXInfoText.Network_Drives_None 'Network drives: none'
    Assert-Equal (Get-SelfXNetworkDriveText $null) $script:SelfXInfoText.Network_Drives_None 'Network drives: unreadable list shows none'
    Assert-Equal $info[0].Category $script:SelfXInfoText.Category_Health 'Localized health category'
    Assert-Equal $info[0].Value.StartsWith($script:SelfXInfoText.Health_Error) $true 'Localized error text'
    Assert-Equal (ConvertTo-SelfXSystemInfoText $info).Contains('90%') $true 'Text export includes health'
    Export-SelfXSystemInfo -Items $info -Path "$temp\report.json"
    $exported = ConvertFrom-Json ([IO.File]::ReadAllText("$temp\report.json"))
    Assert-Equal $exported.Status Error 'JSON export preserves state'
    # N7: CSV export must not hand formulas to Excel (the Wi-Fi SSID comes from outside).
    foreach ($start in '=', '+', '-', '@', "`t", "`r", "`n") {
        Assert-Equal (ConvertTo-SelfXCsvSafeValue ($start + 'HYPERLINK("http://x.example","a")')) ("'" + $start + 'HYPERLINK("http://x.example","a")') "CSV safe: value starting with '$([int][char]$start)' gets an apostrophe"
    }
    Assert-Equal (ConvertTo-SelfXCsvSafeValue 'Office-WLAN') 'Office-WLAN' 'CSV safe: normal text unchanged (dash inside is fine)'
    Assert-Equal (ConvertTo-SelfXCsvSafeValue 'x;=1+1;') "x;'=1+1;" 'CSV safe: a formula after a separator inside the value is plain text too'
    Assert-Equal (ConvertTo-SelfXCsvSafeValue 'x, "@SUM(1)') "x, `"'@SUM(1)" 'CSV safe: spaces and quotation marks after the separator count'
    Assert-Equal (ConvertTo-SelfXCsvSafeValue "'=1+1") "'=1+1" 'CSV safe: value that already starts with an apostrophe is not doubled'
    Assert-Equal (ConvertTo-SelfXCsvSafeValue '') '' 'CSV safe: empty text unchanged'
    Assert-Equal ($null -eq (ConvertTo-SelfXCsvSafeValue $null)) $true 'CSV safe: null stays null'
    Assert-Equal (ConvertTo-SelfXCsvSafeValue 42) 42 'CSV safe: non-text values are not touched'
    $csvItems = @(
        [pscustomobject]@{ Category = '=cmd|calc'; Property = (Get-SelfXInfoText 'WiFi_SSID'); Value = '=HYPERLINK("http://x.example","Click")'; Status = '' },
        [pscustomobject]@{ Category = 'Network'; Property = 'Gateway'; Value = '192.168.0.1'; Status = 'OK' }
    )
    Export-SelfXSystemInfo -Items $csvItems -Path "$temp\report.csv"
    $csvRows = @(Import-Csv -Path "$temp\report.csv" -Encoding UTF8)
    Assert-Equal $csvRows.Count 2 'CSV export: row count'
    Assert-Equal $csvRows[0].Value "'=HYPERLINK(`"http://x.example`",`"Click`")" 'CSV export: formula in value is neutralized'
    Assert-Equal $csvRows[0].Category "'=cmd|calc" 'CSV export: formula in category is neutralized'
    Assert-Equal $csvRows[1].Value '192.168.0.1' 'CSV export: normal value unchanged'
    # A file name with wildcard characters (save dialog: "SystemInfo [PC].csv") is written literally and no other file matches.
    $bracketFile = Join-Path $temp 'info [PC] 1.csv'
    $otherFile = Join-Path $temp 'info P 1.csv'
    Set-Content -LiteralPath $otherFile -Value 'other file stays'
    Export-SelfXSystemInfo -Items $csvItems -Path $bracketFile
    Assert-Equal (Test-Path -LiteralPath $bracketFile) $true 'Export: file name with [ ] is written'
    Assert-Equal ([IO.File]::ReadAllText($otherFile).Trim()) 'other file stays' 'Export: a file name with [ ] does not touch another file'
    Assert-Equal $csvItems[0].Value '=HYPERLINK("http://x.example","Click")' 'CSV export: original items are not modified'
    Assert-Equal ((Get-Content -Raw -Path "$temp\report.csv") -match '(?m)^"?[=+@-]') $false 'CSV export: no line starts with a formula character'
    & {
        function Invoke-SelfXSafe { param([scriptblock]$ScriptBlock) $null }
        function Get-SelfXDsregStatus { @{} }
        function Get-SelfXMdmEnrollmentUpn { $null }
        function Get-SelfXIntuneLastSync { 'Mock sync' }
        function Get-SelfXWifiSsid { $null }
        function Test-SelfXVpnConnection { $false }
        function Test-SelfXTcpConnection { param($HostName, $Port) $false }
        function Get-SelfXServiceHealthReport {
            if ($script:healthUnavailable) { throw 'Mock service unavailable' }
            [pscustomobject]@{ Id='IME'; Name=''; Status='OK'; Detail='Running' }
        }
        $labels = Get-SelfXSystemInfoTexts
        $baseline = @(Get-SelfXSystemInfo -Text $labels)
        $combined = @(Get-SelfXSystemInfo -Text $labels -IncludeHealth)
        Assert-Equal $combined.Count ($baseline.Count + 1) 'Health appended without losing existing rows'
        foreach ($key in @('Category_Device','Category_Windows','Category_User','Category_Network','Category_Report')) {
            Assert-Equal (@($combined | Where-Object Category -eq $labels[$key]).Count -gt 0) $true "Existing section retained: $key"
        }
        for ($i = 0; $i -lt $baseline.Count; $i++) {
            Assert-Equal $combined[$i].Category $baseline[$i].Category "Existing category order $i"
            Assert-Equal $combined[$i].Property $baseline[$i].Property "Existing property order $i"
        }
        Assert-Equal $combined[-1].Category $labels.Category_Health 'Health section is last'
        $script:healthUnavailable = $true
        $unavailable = @(Get-SelfXSystemInfo -Text $labels -IncludeHealth)
        Assert-Equal $unavailable.Count ($baseline.Count + 1) 'Service failure preserves existing information'
        Assert-Equal $unavailable[0].Category $labels.Category_Device 'Device still first on service failure'
        Assert-Equal $unavailable[-1].Status Unknown 'Unavailable health appended as Unknown'
        # Environment_Mode TerminalServer (19c): a normal user sees only rows of the class User; the kinds of connection are left out for
        # everyone; what is not shown is not read.
        $script:dsregCalls = 0
        $script:tcpCalls = 0
        function Get-SelfXDsregStatus { $script:dsregCalls++; @{} }
        function Test-SelfXTcpConnection { param($HostName, $Port) $script:tcpCalls++; $false }
        # With these mocks there is no UPN and no Citrix Workspace; both are of the class User as well.
        $expected = @(@('Current_User', 'Time_Zone', 'Proxy', 'Network_Drives', 'Collected_At') | ForEach-Object { Get-SelfXInfoText $_ })
        $userRows = @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $false)
        $unexpected = @($userRows | Where-Object { $_.Property -notin $expected })
        Assert-Equal "$($userRows.Count)/$($unexpected.Count)" "$($expected.Count)/0" "TerminalServer, normal user: only the rows of the class User (found $(@($userRows | ForEach-Object { $_.Property }) -join ', '))"
        Assert-Equal "$script:dsregCalls/$script:tcpCalls" '0/0' 'TerminalServer, normal user: no dsregcmd and no internet test'
        $connectionRows = @(@('LAN_Connected', 'WiFi_Connected', 'WWAN_Connected', 'WiFi_SSID', 'VPN_Connected') | ForEach-Object { Get-SelfXInfoText $_ })
        $adminRows = @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $true)
        Assert-Equal @($adminRows | Where-Object { $_.Property -in $connectionRows }).Count 0 'TerminalServer, administrator: no rows of LAN, Wi-Fi, mobile and VPN'
        Assert-Equal $adminRows.Count ($baseline.Count - $connectionRows.Count) 'TerminalServer, administrator: every other row stays'
        Assert-Equal @($baseline | Where-Object { $_.Property -in $connectionRows }).Count $connectionRows.Count 'Client: the kinds of connection stay'
        # F5: network path and check of the network drives: off by default, the paths and the check are of the class Server, the letters are not.
        & {
            function Invoke-SelfXSafe { param([scriptblock]$ScriptBlock) if ("$ScriptBlock" -match 'Drive|NetworkTestConfig|NetworkMeasure') { try { & $ScriptBlock } catch { $null } } else { $null } }
            function Get-SelfXDriveList { @([pscustomobject]@{ Letter = 'C:'; Network = $false }, [pscustomobject]@{ Letter = 'H:'; Network = $true }) }
            function Get-SelfXRememberedDrives { @() }
            $script:driveChecks = 0
            $script:driveState = 1
            function Test-SelfXDriveStateHidden { $false }
            function Get-SelfXDriveRemoteName { param([string]$Letter) [pscustomobject]@{ State = $script:driveState; Path = '\\fs01\home' } }
            function Get-SelfXDriveMeasure { param($Category, $Drives, $TimeoutMs, $Deadline, $ShowHosts) $script:driveChecks++; [pscustomobject]@{ Reached = 1; Failed = 0; Checked = 1; Items = @() } }
            $driveFile = Join-Path $temp 'drives-network.xml'
            [IO.File]::WriteAllText($driveFile, '<Network_Test_Config><Settings Enabled="True" Gateway="False" Microsoft="False" Drives="True" /></Network_Test_Config>')
            $driveRow = { param($Rows) @($Rows | Where-Object { $_.Property -eq (Get-SelfXInfoText 'Network_Drives') }) }
            $rows = @(Get-SelfXSystemInfo -Text $labels)
            Assert-Equal "$((& $driveRow $rows)[0].Value)/$((& $driveRow $rows)[0].TicketValue)/$($script:driveChecks)" 'H://0' 'Network drives: by default only the letter, no path, nothing is checked'
            $script:driveState = 2
            Assert-Equal (& $driveRow @(Get-SelfXSystemInfo -Text $labels))[0].Value (Get-SelfXInfoText 'Network_Drives_Disconnected' 'H:') 'Network drives: a drive that is not connected is marked'
            $script:driveState = 1
            $rows = @(Get-SelfXSystemInfo -Text $labels -DrivePaths $true)
            Assert-Equal "$((& $driveRow $rows)[0].Value)|$((& $driveRow $rows)[0].TicketValue)|$($script:driveChecks)" 'H: \\fs01\home|H: \\<server 1>\home|0' 'Network drives: with the setting letter and path, the placeholder for the ticket, no check'
            $rows = @(Get-SelfXSystemInfo -Text $labels -NetworkTestConfigPath $driveFile)
            Assert-Equal "$((& $driveRow $rows)[0].Value)/$($script:driveChecks)/$(@($rows | Where-Object { $_.Property -eq (Get-SelfXInfoText 'Check_Drives') }).Count)" 'H:/1/1' 'Network drives: the check alone shows the stage and still only the letter'
            $script:driveChecks = 0
            $rows = @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $false -DrivePaths $true -NetworkTestConfigPath $driveFile)
            Assert-Equal "$((& $driveRow $rows)[0].Value)/$(@($rows | Where-Object { "$($_.Value) $($_.TicketValue)" -match 'fs01|server 1' }).Count)/$($script:driveChecks)" 'H:/0/0' 'TerminalServer, normal user: only the letter, no path, nothing is checked'
            $rows = @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $true -DrivePaths $true -NetworkTestConfigPath $driveFile)
            Assert-Equal "$((& $driveRow $rows)[0].Value)/$($script:driveChecks)" 'H: \\fs01\home/1' 'TerminalServer, administrator: path and check like the other network rows'
        }
        # V1: row "VLAN ID" in the Network group: only a tag of an adapter that is up counts; a row of the class Server (like the addresses).
        & {
            # Only the reading of the adapters runs for real (a failure is caught as in the product); every other read stays a mock.
            function Invoke-SelfXSafe { param([scriptblock]$ScriptBlock) if ("$ScriptBlock" -match 'Get-SelfXNetAdapters') { try { & $ScriptBlock } catch { $null } } else { $null } }
            function New-VlanTestAdapter($Index, $Status, $Vlan) {
                [pscustomobject]@{ ifIndex = $Index; InterfaceDescription = "Test NIC $Index"; Status = $Status; MediaType = '802.3'; PhysicalMediaType = '802.3'
                    NdisPhysicalMedium = 14; HardwareInterface = $true; ConnectorPresent = $true; VlanID = $Vlan }
            }
            $script:vlanMode = 'tagged'
            function Get-SelfXNetAdapters {
                if ($script:vlanMode -eq 'unreadable') { throw 'Mock: CIM class cannot be read' }
                if ($script:vlanMode -eq 'none') { return @((New-VlanTestAdapter 1 'Up' $null), (New-VlanTestAdapter 2 'Up' $null)) }
                @((New-VlanTestAdapter 1 'Up' 20), (New-VlanTestAdapter 2 'Up' 10), (New-VlanTestAdapter 3 'Disconnected' 30), (New-VlanTestAdapter 4 'Up' 20))
            }
            $vlanLabel = { Get-SelfXInfoText 'VLAN_ID' }
            $vlanRows = { param($Rows) @($Rows | Where-Object { $_.Property -eq (& $vlanLabel) }) }
            $script:vlanMode = 'tagged'
            $rows = @(Get-SelfXSystemInfo -Text $labels)
            $found = & $vlanRows $rows
            Assert-Equal "$($found.Count)/$($found[0].Category)/$($found[0].Value)" "1/$($labels.Category_Network)/10, 20" 'VLAN: one row in the Network group, sorted, without duplicates, adapters that are not up left out'
            Assert-Equal ((ConvertTo-SelfXSystemInfoText $rows) -match ('(?m)^' + [regex]::Escape((& $vlanLabel)) + '\s+: 10, 20\r?$')) $true 'VLAN: the row is its own line of the device information (ticket)'
            $script:vlanMode = 'none'
            Assert-Equal (& $vlanRows @(Get-SelfXSystemInfo -Text $labels)).Count 0 'VLAN: no tag, no row'
            $script:vlanMode = 'unreadable'
            $unreadableRows = @(Get-SelfXSystemInfo -Text $labels)
            Assert-Equal (& $vlanRows $unreadableRows).Count 0 'VLAN: adapters that cannot be read give no row (and no error)'
            Assert-Equal @($unreadableRows | Where-Object { $_.Property -eq (Get-SelfXInfoText 'MAC') }).Count 1 'VLAN: the other network rows stay when the adapters cannot be read'
            $script:vlanMode = 'tagged'
            Assert-Equal (& $vlanRows @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $false)).Count 0 'VLAN: terminal server, normal user: no row'
            Assert-Equal (& $vlanRows @(Get-SelfXSystemInfo -Text $labels -TerminalServer -ServerRows $true)).Count 1 'VLAN: terminal server, administrator: the row is shown'
            Assert-Equal (& $vlanRows @(Get-SelfXSystemInfo -Text $labels -ServerRows $false)).Count 0 'VLAN: without the rows of the class Server there is no row'
        }
    }
    & {
        # Execute only the completion callback with fake runspaces/timers, never the action launcher.
        $tokens=$null; $parseErrors=$null
        $ast = [Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1",[ref]$tokens,[ref]$parseErrors)
        $tick = $ast.Find({
            param($node)
            $node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and
            $node.Expression.Extent.Text -eq '$SvcAction_Timer' -and $node.Member.Value -eq 'Add_Tick'
        }, $true)
        if (-not $tick) { throw 'Repair completion callback not found.' }
        $callback = $tick.Arguments[0].ScriptBlock.GetScriptBlock()
        $SvcAction_Timer = New-Object PSObject
        $SvcAction_Timer | Add-Member ScriptMethod Stop {}
        $Form = [pscustomobject]@{Cursor=$null}
        $msgbar = New-Object PSObject
        foreach ($method in @('Clear','SetSuccessAlert','SetDangerAlert','SetWarningAlert')) {
            $msgbar | Add-Member ScriptMethod $method {}
        }
        function Update-SelfXServiceStatus {}
        function Update-SelfXFixAllButton {}
        function Update-SelfXStatusView {}
        function Set-SelfXActionRunning { param($Row, $Running) if ($Row) { $Row.Running = $Running } }
        $Global:FixAll_Active = $false
        function Start-SysInfoHealthCheck { param($Id, $Name) $script:refreshCalls++; $script:refreshTarget = "$Id/$Name" }
        $Global:SvcAction_Handle = [pscustomobject]@{IsCompleted=$true}
        $Global:SvcAction_PS = New-Object PSObject
        $Global:SvcAction_PS | Add-Member ScriptMethod EndInvoke { $script:repairResult }
        $Global:SvcAction_PS | Add-Member ScriptMethod Dispose {}
        foreach ($state in @('Success','Failed','Timeout','Unavailable','Busy')) {
            $script:repairResult = [pscustomobject]@{Status=$state;ExitCode=1;Message='Mock repair'}
            $Global:SvcAction_RefreshHealth = $true
            $Global:SvcAction_HealthId = 'Disk'
            $Global:SvcAction_HealthName = 'C:'
            $Global:SvcAction_Running = $true
            $script:refreshCalls = 0
            & $callback
            Assert-Equal $script:refreshCalls 1 "Recheck after repair: $state"
            Assert-Equal $script:refreshTarget 'Disk/C:' "Recheck targets the repaired row: $state"
            Assert-Equal $Global:SvcAction_Running $false "Repair lock released: $state"
            Assert-Equal $Global:SvcAction_RefreshHealth $false "Refresh flag cleared: $state"
        }
        $Global:SvcAction_RefreshHealth = $false
        $script:refreshCalls = 0
        & $callback
        Assert-Equal $script:refreshCalls 0 'Ordinary troubleshooting action does not force health refresh'
        # The start button of the finished action is no longer shown as running.
        $runningRow = [pscustomobject]@{ Running = $true; Id = 'D_Device_Test' }
        $Global:SvcAction_Row = $runningRow
        $Global:SvcAction_Running = $true
        $script:repairResult = [pscustomobject]@{ Status = 'Failed'; ExitCode = 3; Message = 'Mock action' }
        & $callback
        Assert-Equal "$($runningRow.Running)/$($null -eq $Global:SvcAction_Row)" 'False/True' 'Finished action: running state cleared'
        $runningRow.Running = $true
        $Global:SvcAction_Row = $runningRow
        $Global:SvcAction_Running = $true
        $script:repairResult = [pscustomobject]@{ Status = 'OtherSessions'; ExitCode = $null; Message = 'Mock action' }
        & $callback
        Assert-Equal "$($runningRow.Running)/$($null -eq $Global:SvcAction_Row)" 'False/True' 'Action refused by the service: running state cleared'

        # "Fix all problems": repairs run one after another, results are counted, then a full recheck.
        . (Join-Path $sources 'SelfXFlow.ps1')
        $savedAttempts = $Global:SelfX_Attempts
        $Global:SelfX_Attempts = @()
        foreach ($fn in 'Start-SelfXNextFixAll', 'Update-SelfXFixAllButton', 'Test-SelfXCheckRunning') {
            $def = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fn }, $true)
            if (-not $def) { throw "$fn not found." }
            . ([scriptblock]::Create($def.Extent.Text))
        }
        $Btn_FixAll = [pscustomobject]@{ Visibility = 'Collapsed'; IsEnabled = $true }
        $script:fixAlerts = @()
        foreach ($method in @('SetSuccessAlert','SetWarningAlert')) {
            $msgbar | Add-Member -Force ScriptMethod $method ([scriptblock]::Create("param(`$t) `$script:fixAlerts += '$method'"))
        }
        function Get-SelfXString { param($Key) "$Key|$($args -join '|')" }
        function Start-SelfXSystemAction { param($Script, $ActionName) $script:started += ,"$Script/$ActionName"; $Global:SvcAction_Running = $true }
        $Global:Health_Busy = $false; $Global:SvcAction_Running = $false
        $Global:Health_FixAll_Cards = @([pscustomobject]@{Property='Disk C:';Remediation='A.ps1'}, [pscustomobject]@{Property='Defender';Remediation='B.ps1'})
        Update-SelfXFixAllButton
        Assert-Equal "$($Btn_FixAll.Visibility)/$($Btn_FixAll.IsEnabled)" 'Visible/True' 'Fix all shown when problems can be fixed'
        $Global:FixAll_Queue = New-Object System.Collections.Queue
        foreach ($card in $Global:Health_FixAll_Cards) { $Global:FixAll_Queue.Enqueue($card) }
        $Global:FixAll_Total = 2; $Global:FixAll_Success = 0
        $Global:FixAll_Failed = New-Object System.Collections.Generic.List[string]
        $Global:FixAll_Active = $true
        $script:started = @(); $script:refreshCalls = 0
        Start-SelfXNextFixAll
        Assert-Equal ($script:started -join ',') 'A.ps1/Disk C: (1/2)' 'First repair started'
        $script:repairResult = [pscustomobject]@{Status='Success';ExitCode=0;Message=''}
        & $callback
        Assert-Equal ($script:started -join ',') 'A.ps1/Disk C: (1/2),B.ps1/Defender (2/2)' 'Second repair started after the first'
        Assert-Equal $script:refreshCalls 0 'No recheck between the repairs'
        Assert-Equal $Btn_FixAll.IsEnabled $false 'Fix all disabled while running'
        $script:repairResult = [pscustomobject]@{Status='Failed';ExitCode=1;Message='';RunId='K7M2QX4P'}
        & $callback
        Assert-Equal (($Global:SelfX_Attempts | ForEach-Object { "$($_.Name)=$($_.Kind)=$($_.RunId)" }) -join ',') 'Disk C:=Success=,Defender=Failed=K7M2QX4P' 'Fix all: the results are attempts for the ticket, with the run ID'
        $Global:SelfX_Attempts = $savedAttempts
        Assert-Equal "$Global:FixAll_Active/$Global:FixAll_Success/$($Global:FixAll_Failed -join ',')" 'False/1/Defender' 'Fix all result counted'
        Assert-Equal $script:refreshTarget '/' 'Full recheck after fix all'
        Assert-Equal $script:fixAlerts[-1] 'SetWarningAlert' 'Failed repairs reported as warning at the end'
        # Service unavailable: the remaining repairs are not started.
        foreach ($card in $Global:Health_FixAll_Cards) { $Global:FixAll_Queue.Enqueue($card) }
        $Global:FixAll_Success = 0; $Global:FixAll_Failed.Clear(); $Global:FixAll_Active = $true; $script:started = @()
        Start-SelfXNextFixAll
        $script:repairResult = [pscustomobject]@{Status='Unavailable';ExitCode=1;Message=''}
        & $callback
        Assert-Equal "$(@($script:started).Count)/$($Global:FixAll_Failed -join ',')/$Global:FixAll_Active" '1/Disk C:,Defender/False' 'Fix all stops when the service is unavailable'
        $Global:Health_FixAll_Cards = @()
        Update-SelfXFixAllButton
        Assert-Equal $Btn_FixAll.Visibility 'Collapsed' 'Fix all hidden without fixable problems'
        $Global:SvcAction_Running = $false
        $Global:SelfX_Attempts = $savedAttempts
        # Row merge: only the rechecked row is replaced, order and all other rows are kept.
        $merge = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Merge-SysInfoHealthItems' }, $true)
        if (-not $merge) { throw 'Merge-SysInfoHealthItems not found.' }
        . ([scriptblock]::Create($merge.Extent.Text))
        $rows = @(
            [pscustomobject]@{ Property='Device'; Status=''; HealthId=''; HealthName='' }
            [pscustomobject]@{ Property='Disk C'; Status='Error'; HealthId='Disk'; HealthName='C:' }
            [pscustomobject]@{ Property='Disk D'; Status='OK'; HealthId='Disk'; HealthName='D:' }
        )
        $new = [pscustomobject]@{ Property='Disk C'; Status='OK'; HealthId='Disk'; HealthName='C:' }
        $merged = @(Merge-SysInfoHealthItems -Items $rows -Id Disk -Name 'C:' -Results @($new))
        Assert-Equal ($merged.Property -join ',') 'Device,Disk C,Disk D' 'Merge keeps order and other rows'
        Assert-Equal $merged[1].Status OK 'Merge updates the rechecked row'
        Assert-Equal $merged[2].Status OK 'Merge leaves other checks untouched'
        $kept = @(Merge-SysInfoHealthItems -Items $rows -Id Disk -Name 'C:' -Results @([pscustomobject]@{ Property='Error' }))
        Assert-Equal $kept[1].Status Error 'Invalid recheck result does not remove the row'
    }
    & {
        # "Free up space" in SelfX: one confirmation, the part of the user, then the SYSTEM part; the result shows the free space.
        # Only the callbacks and functions are run, with fake processes and a fake service action.
        $tokens=$null; $parseErrors=$null
        $ast = [Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1",[ref]$tokens,[ref]$parseErrors)
        $findTick = { param($timer) $ast.Find({ param($node) $node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $node.Expression.Extent.Text -eq $timer -and $node.Member.Value -eq 'Add_Tick' }.GetNewClosure(), $true) }
        $freeTick = & $findTick '$FreeSpace_Timer'
        $svcTick = & $findTick '$SvcAction_Timer'
        if (-not $freeTick -or -not $svcTick) { throw 'Free up space callbacks not found.' }
        foreach ($fn in 'Start-SelfXTwoPartRepair', 'Get-SelfXFreeSpaceResultText', 'Get-SelfXDriveFreeGB', 'Get-SelfXDriveSizeGB') {
            $def = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fn }, $true)
            if (-not $def) { throw "$fn not found." }
            . ([scriptblock]::Create($def.Extent.Text))
        }
        $Global:SelfX_FreeSpaceScript = 'SelfX_Device_FreeSpace.ps1'
        $script:alerts = New-Object System.Collections.Generic.List[string]
        $msgbar = New-Object PSObject
        $msgbar | Add-Member ScriptMethod Clear {}
        foreach ($method in @('SetSuccessAlert','SetDangerAlert','SetWarningAlert','SetInformationAlert')) {
            $msgbar | Add-Member ScriptMethod $method ([scriptblock]::Create("param(`$t) `$script:alerts.Add('$method=' + `$t)"))
        }
        function Get-SelfXString { param($Key) "$Key|$($args -join '|')" }
        function Write-SelfXLog { param($Message, $Level) }
        function Update-SelfXFixAllButton {}
        function Update-SelfXStatusView {}
        function Update-SelfXServiceStatus {}
        function Set-SelfXActionRunning { param($Row, $Running) }
        function Test-SelfXCheckRunning { $false }
        function Start-SysInfoHealthCheck { param($Id, $Name) $script:recheck = "$Id/$Name" }
        # Guided run (26c-3): the result of a repair with a flow goes into the card, not into the message bar.
        $Global:SelfX_Flows = @{}
        $script:completed = New-Object System.Collections.Generic.List[string]
        function Complete-SelfXFlow { param($Key, $Status, $ExitCode, $RunId, $Text, $Report) $script:completed.Add("$Key/$Status/$Text") }
        function Get-SelfXReportMailText { param($Report) }
        function Resolve-SelfXScriptPath { param($Folder, $FileName, $CodeRoot) if ($FileName -eq 'SelfX_Device_FreeSpaceUser.ps1') { "C:\SelfX\App\Scripts_to_run\$FileName" } }
        function Start-SelfXHiddenPowerShell { param($Path, $WorkingDirectory, [switch]$PassThru, [switch]$UserAction) $script:userStarted = $Path; $script:fakeUser }
        function Start-SelfXSystemAction { param($Script, $ActionName, [switch]$RefreshHealth, $HealthId, $HealthName) $script:systemStarted = "$Script/$HealthId/$HealthName"; $Global:SvcAction_Running = $true; $Global:SvcAction_Script = $Script }
        $FreeSpace_Timer = New-Object PSObject
        $FreeSpace_Timer | Add-Member ScriptMethod Start { $script:timerStarted = $true }
        $FreeSpace_Timer | Add-Member ScriptMethod Stop {}
        $SvcAction_Timer = New-Object PSObject
        $SvcAction_Timer | Add-Member ScriptMethod Stop {}
        $Form = [pscustomobject]@{Cursor=$null}
        $Service_Busy_Text = 'busy'
        $Current_Folder = 'C:\SelfX\App'
        $Global:FixAll_Active = $false; $Global:SvcAction_Running = $false; $Global:FreeSpace_Active = $false; $Global:FreeSpace_Pending = $false
        $card = [pscustomobject]@{ Property='Disk (C:)'; Remediation='SelfX_Device_FreeSpace.ps1'; UserRemediation='SelfX_Device_FreeSpaceUser.ps1'; HealthId='Disk'; HealthName='C:' }
        $script:fakeUser = [pscustomobject]@{ Id = 4711; HasExited = $false; ExitCode = 2 }
        $script:fakeUser | Add-Member ScriptMethod Dispose {}
        $script:systemStarted = ''
        Start-SelfXTwoPartRepair $card
        Assert-Equal "$script:userStarted/$Global:FreeSpace_Active/$script:timerStarted/$script:systemStarted" 'C:\SelfX\App\Scripts_to_run\SelfX_Device_FreeSpaceUser.ps1/True/True/' 'Free up space: the part of the user starts first, nothing as SYSTEM yet'
        Assert-Equal ($null -ne $Global:FreeSpace_Before) $true 'Free up space: free space before is measured'
        # A second start while the part of the user runs is refused: result "Something else is running", nothing started.
        $script:completed.Clear()
        Start-SelfXTwoPartRepair $card -FlowKey 'H:Disk|C:'
        Assert-Equal ($script:completed -join ';') 'H:Disk|C:/Busy/' 'Free up space: no second start while the part of the user runs (result Busy)'
        & $freeTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal "$script:systemStarted/$Global:FreeSpace_Active/$Global:FreeSpace_Pending" '/True/False' 'Free up space: still waiting for the part of the user'
        $script:fakeUser.HasExited = $true
        & $freeTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal "$script:systemStarted/$Global:FreeSpace_Active/$Global:FreeSpace_Pending/$Global:FreeSpace_TeamsSkipped" 'SelfX_Device_FreeSpace.ps1/Disk/C:/False/True/True' 'Free up space: then the SYSTEM part through the service; Teams kept is noted (exit 2)'
        # Result of the SYSTEM part: free space before and now, the Teams hint; the flag is cleared.
        $Global:SvcAction_Handle = [pscustomobject]@{IsCompleted=$true}
        $Global:SvcAction_PS = New-Object PSObject
        $Global:SvcAction_PS | Add-Member ScriptMethod EndInvoke { [pscustomobject]@{Status='Success';ExitCode=0;Message=''} }
        $Global:SvcAction_PS | Add-Member ScriptMethod Dispose {}
        $Global:SvcAction_RefreshHealth = $true; $Global:SvcAction_HealthId = 'Disk'; $Global:SvcAction_HealthName = 'C:'
        $script:alerts.Clear()
        & $svcTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal (($script:alerts -join ';') -match '^SetSuccessAlert=Health_FreeSpace_Done\|C:\|[0-9.,?]+\|[0-9.,?]+ Health_FreeSpace_TeamsSkipped\|$') $true "Free up space: result with free space before and now and the Teams hint ($($script:alerts -join ';'))"
        Assert-Equal "$Global:FreeSpace_Pending/$script:recheck" 'False/Disk/C:' 'Free up space: flag cleared, disk row checked again'
        # A failed SYSTEM part is a warning with the same numbers; the next ordinary action shows its own text again.
        $Global:FreeSpace_Pending = $true; $Global:FreeSpace_TeamsSkipped = $false
        $Global:SvcAction_PS | Add-Member -Force ScriptMethod EndInvoke { [pscustomobject]@{Status='Failed';ExitCode=1;Message=''} }
        $Global:SvcAction_RefreshHealth = $false
        $script:alerts.Clear()
        & $svcTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal (($script:alerts -join ';') -like 'SetWarningAlert=Health_FreeSpace_Partial|C:|*') $true 'Free up space: failed step reported as warning with the numbers'
        $script:alerts.Clear()
        & $svcTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal (($script:alerts -join ';') -like 'SetDangerAlert=Action_Failed_ExitCode_Text*') $true 'Free up space: the next action is not reported as free up space'
        # The script of the part of the user must be resolvable; otherwise nothing starts.
        $Global:SvcAction_Running = $false; $script:userStarted = ''
        $script:completed.Clear()
        Start-SelfXTwoPartRepair ([pscustomobject]@{ Property='X'; Remediation='A.ps1'; UserRemediation='Missing.ps1'; HealthId='Disk'; HealthName='C:' }) -FlowKey 'H:Disk|C:'
        Assert-Equal "$script:userStarted/$Global:FreeSpace_Active/$($script:completed -join ';')" '/False/H:Disk|C:/NotStarted/' 'Two parts: an unknown user script is not started (result NotStarted: nothing ran, no check)'
        # With a guided run: free space before and now are kept in the flow, the result goes into the card (Complete-SelfXFlow).
        $flow = [pscustomobject]@{ Key = 'H:Disk|C:'; Special = 'FreeSpace'; FreeBefore = $null; FreeAfter = $null; FreeTotal = $null; UserPartRan = $false }
        $Global:SelfX_Flows = @{ 'H:Disk|C:' = $flow }
        $script:fakeUser = [pscustomobject]@{ Id = 4712; HasExited = $true; ExitCode = 0 }
        $script:fakeUser | Add-Member ScriptMethod Dispose {}
        Start-SelfXTwoPartRepair $card -FlowKey 'H:Disk|C:'
        Assert-Equal "$($null -ne $flow.FreeBefore)/$($null -ne $flow.FreeTotal)/$Global:FreeSpace_FlowKey" 'True/True/H:Disk|C:' 'Guided run: free space before and size of the drive kept'
        & $freeTick.Arguments[0].ScriptBlock.GetScriptBlock()
        $Global:SvcAction_FlowKey = 'H:Disk|C:'
        $Global:SvcAction_PS | Add-Member -Force ScriptMethod EndInvoke { [pscustomobject]@{Status='Success';ExitCode=0;Message='DONE 0';RunId=''} }
        $script:alerts.Clear(); $script:completed.Clear()
        & $svcTick.Arguments[0].ScriptBlock.GetScriptBlock()
        Assert-Equal "$($script:alerts.Count)/$(($script:completed -join ';') -ceq 'H:Disk|C:/Success/')/$($null -ne $flow.FreeAfter)/$($flow.UserPartRan)" '0/True/True/True' "Guided run: result in the card (the sentence with the numbers from Get-SelfXFlowText), nothing in the message bar ($($script:completed -join ';'))"
        # After the part of the user, BUSY and "not needed" of the SYSTEM part are Partial with the real Complete-SelfXFlow: the part of the
        # user deleted files, so "I changed nothing" would not be true.
        . (Join-Path $sources 'SelfXFlow.ps1')
        foreach ($fn in 'Complete-SelfXFlow', 'Get-SelfXFlowText', 'New-SelfXFlowRecord') {
            $def = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fn }, $true)
            . ([scriptblock]::Create($def.Extent.Text))
        }
        function Update-SelfXFlowView { param($Key, $Focus, [switch]$Announce) }
        $Flow_Timer = New-Object PSObject
        $Flow_Timer | Add-Member ScriptMethod Start {}
        foreach ($status in 'Busy', 'NotNeeded', 'OtherSessions') {
            $Global:SvcAction_Running = $false; $Global:FreeSpace_Active = $false
            $flow = New-SelfXFlowRecord -Key 'H:Disk|C:' -Page 'Status' -Name 'Disk (C:)' -Group '' -Start 'TwoPart' -Card $card
            $flow.Special = 'FreeSpace'
            $flow.State = New-SelfXFlowState -Phase Running -Checks $true
            $Global:SelfX_Flows = @{ 'H:Disk|C:' = $flow }
            $script:fakeUser = [pscustomobject]@{ Id = 4713; HasExited = $true; ExitCode = 0 }
            $script:fakeUser | Add-Member ScriptMethod Dispose {}
            Start-SelfXTwoPartRepair $card -FlowKey 'H:Disk|C:'
            & $freeTick.Arguments[0].ScriptBlock.GetScriptBlock()
            Assert-Equal $flow.UserPartRan $true "Free up space ($status): the flow knows that the part of the user ran"
            $Global:SvcAction_FlowKey = 'H:Disk|C:'
            $script:answer = $status
            $Global:SvcAction_PS | Add-Member -Force ScriptMethod EndInvoke { [pscustomobject]@{ Status = $script:answer; ExitCode = $null; Message = 'BUSY'; RunId = '' } }
            $Global:SvcAction_RefreshHealth = $false
            & $svcTick.Arguments[0].ScriptBlock.GetScriptBlock()
            Assert-Equal "$($flow.Result.Kind)/$($flow.Result.NoChange)/$($flow.State.NoChange)/$($null -ne $flow.FreeAfter)" 'Partial/False/False/True' "Free up space after the part of the user, $status`: Partial, not 'I changed nothing'"
            Assert-Equal ($flow.ResultText -like 'Health_FreeSpace_Partial|C:|*') $true "Free up space after the part of the user, $status`: sentence with the numbers ($($flow.ResultText))"
        }
        $Global:SelfX_Flows = @{}
        # "Fix all problems" never contains a repair with a part of the user.
        $selfx = [IO.File]::ReadAllText("$sources\Self_X.ps1")
        $flowText = [IO.File]::ReadAllText("$sources\SelfXFlow.ps1")
        Assert-Equal ($flowText.Contains('$_.Remediation -ne $RestartScript -and -not $_.UserRemediation -and $_.HealthId -ne ''SearchIndex'' -and $_.Remediation -ne $SearchIndexScript') -and $flowText.Contains('Where-Object { -not $_.FixBlocked }')) $true 'Fix all excludes repairs with a part of the user, blocked repairs and the rebuild of the Windows search'
        Assert-Equal $selfx.Contains('Get-SelfXFixAllConfirm -Cards $Cards -Plain @{} -RestartScript $Global:SelfX_RestartScript -SearchIndexScript $Global:SelfX_SearchIndexScript') $true 'The window takes the list of "Fix all problems" from Get-SelfXFixAllConfirm (also its confirmation)'
        $Global:SvcAction_Running = $false; $Global:FreeSpace_Active = $false; $Global:FreeSpace_Pending = $false
    }
    & {
        # Compile and call only the read-only whitelist lookup, never ProcessRequest/RunScript.
        $env:SystemRoot = $originalRoot
        Add-SelfXServiceType -Path (Join-Path $PSScriptRoot 'Service\SelfXService')
        $type = [SelfX.SelfXService]
        $instance = New-Object SelfX.SelfXService('SelfX.Test.NotStarted', $temp)
        try {
            $flags = [Reflection.BindingFlags]'Instance,NonPublic'
            $type.GetField('installRoot',$flags).SetValue($instance,$temp)
            # Flat layout of the test: the configuration (Health_Config.xml) is in the same folder.
            $type.GetField('configRoot',$flags).SetValue($instance,$temp)
            $type.GetField('catalogPath',$flags).SetValue($instance,"$temp\Issues_List.xml")
            [IO.File]::WriteAllText("$temp\Issues_List.xml", '<Actions><Detailed_Solution><Action><Script>Catalog.ps1</Script><Context>System</Context></Action></Detailed_Solution></Actions>')
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Remediations><Remediation Id="IME" Script="Repair-IME.ps1"/></Remediations></HealthConfig>')
            $method = $type.GetMethod('TryGetSystemAction',$flags)
            foreach ($case in @(@('Repair-IME.ps1',$true), @('Catalog.ps1',$true), @('NotAllowed.ps1',$false))) {
                $arguments = [object[]]@($case[0],0,$false,$false)
                $allowed = $method.Invoke($instance,$arguments)
                Assert-Equal $allowed $case[1] "Service whitelist: $($case[0])"
                if ($case[1]) { Assert-Equal $arguments[1] 900 "Service default timeout: $($case[0])" }
            }
            # Classification for Environment_Mode TerminalServer: only an explicit Show is not hidden (missing = Hide, fail closed).
            [IO.File]::WriteAllText("$temp\Issues_List.xml", '<Actions><Detailed_Solution><Action><Script>Show.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action><Action><Script>Catalog.ps1</Script><Context>System</Context></Action></Detailed_Solution></Actions>')
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Remediations><Remediation Id="IME" Script="Repair-IME.ps1"/><Remediation Id="Disk" Script="RemShow.ps1" TerminalServer="Show"/><Remediation Id="Updates" Script="RemHide.ps1" TerminalServer="Hide"/></Remediations></HealthConfig>')
            foreach ($case in @(@('Show.ps1',$false), @('Catalog.ps1',$true), @('Repair-IME.ps1',$true), @('RemShow.ps1',$false), @('RemHide.ps1',$true))) {
                $arguments = [object[]]@($case[0],0,$false,$false)
                Assert-Equal $method.Invoke($instance,$arguments) $true "Service whitelist with classification: $($case[0]) allowed"
                Assert-Equal $arguments[3] $case[1] "Service whitelist: $($case[0]) hidden in Environment_Mode TerminalServer = $($case[1])"
            }
            [IO.File]::WriteAllText("$temp\Issues_List.xml", '<Actions><Detailed_Solution><Action><Script>Catalog.ps1</Script><Context>System</Context></Action></Detailed_Solution></Actions>')
            # The part of the user of a two-part repair is never a SYSTEM action of the service.
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Remediations><Remediation Id="Disk" Script="Free.ps1" UserScript="FreeUser.ps1"/></Remediations></HealthConfig>')
            Assert-Equal $method.Invoke($instance,[object[]]@('FreeUser.ps1',0,$false,$false)) $false 'Service whitelist: UserScript is not a SYSTEM action'
            Assert-Equal $method.Invoke($instance,[object[]]@('Free.ps1',0,$false,$false)) $true 'Service whitelist: Script of a two-part repair is a SYSTEM action'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Remediations><Remediation Id="IME" Script="Repair-IME.ps1"/></Remediations></HealthConfig>')
            foreach ($case in @(@('3600',3600), @('99999',7200), @('0',900), @('abc',900))) {
                [IO.File]::WriteAllText("$temp\Health_Config.xml", "<HealthConfig><Remediations><Remediation Id=`"Updates`" Script=`"Upd.ps1`" TimeoutSeconds=`"$($case[0])`"/></Remediations></HealthConfig>")
                $arguments = [object[]]@('Upd.ps1',0,$false,$false)
                Assert-Equal $method.Invoke($instance,$arguments) $true "Service remediation with TimeoutSeconds=$($case[0]) allowed"
                Assert-Equal $arguments[1] $case[1] "Service remediation timeout TimeoutSeconds=$($case[0])"
            }
            $pattern = $type.GetField('HealthRequestPattern',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
            foreach ($case in @(@('HEALTH',$true), @('HEALTH IME',$true), @('HEALTH Disk Qzo=',$true), @('HEALTH Custom TXkgY2hlY2s=',$true), @('HEALTH PendingReboot',$true), @('HEALTH Updates',$true),
                @('HEALTH Collection',$false), @('HEALTH IME "x" -Command y',$false), @('HEALTH Disk C:\x',$false), @('HEALTH  IME',$false),
                @('HEALTH Disk Qzo= extra',$false), @('HEALTHX',$false))) {
                Assert-Equal $pattern.IsMatch($case[0]) $case[1] "Service HEALTH request validation: $($case[0])"
            }
            # Anchors: '$' would also match before a trailing line feed, '\z' does not.
            Assert-Equal $pattern.IsMatch("HEALTH IME`n") $false 'Service HEALTH request: trailing line feed is rejected'
            $namePattern = $type.GetField('ScriptNamePattern',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
            foreach ($case in @(@('Repair-IME.ps1',$true), @('A_b-1.PS1',$true), @("Repair-IME.ps1`n",$false), @('a.ps1 ',$false), @('..\a.ps1',$false), @('a.ps1.txt',$false))) {
                Assert-Equal $namePattern.IsMatch($case[0]) $case[1] "Service script name validation: $($case[0] -replace "`n",'<LF>')"
            }
            # Log hardening (F7): control characters and line separators are replaced, long text is shortened.
            $clean = $type.GetMethod('CleanLogText',[Reflection.BindingFlags]'Static,NonPublic')
            $dirty = "a`r`nFAKE ENTRY`tb$([char]0x2028)c$([char]0x0085)d$([char]0)e"
            Assert-Equal $clean.Invoke($null,@($dirty)) 'a??FAKE ENTRY?b?c?d?e' 'Log text: control characters and line separators replaced'
            Assert-Equal $clean.Invoke($null,@($null)) '' 'Log text: null becomes empty'
            $long = [string]$clean.Invoke($null,@('x' * 5000))
            Assert-Equal "$($long.Length)/$($long.EndsWith('...'))" '603/True' 'Log text: long text shortened'
            # Rejected requests are rate limited: 100 rejected requests write at most 20 lines, none with a line break inside.
            # F8: in the request log of the service, not in the audit log SelfXService.log.
            $logFile = Join-Path $temp 'SelfXService.Requests.log'
            if (Test-Path -LiteralPath $logFile) { [IO.File]::Delete($logFile) }
            $logRejected = $type.GetMethod('LogRejected',$flags)
            foreach ($i in 1..100) { [void]$logRejected.Invoke($instance,@("Rejected invalid request from TEST: 'x$i`r`nINJECTED'.", 4002, $null)) }
            $lines = @([IO.File]::ReadAllLines($logFile))
            Assert-Equal $lines.Count 20 'Rejected requests: only 20 log lines per minute'
            Assert-Equal @($lines | Where-Object { $_ -notmatch '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d  Rejected invalid request from TEST' }).Count 0 'Rejected requests: no injected log lines'
            $auditFile = Join-Path $temp 'SelfXService.log'
            $auditText = if ([IO.File]::Exists($auditFile)) { [IO.File]::ReadAllText($auditFile) } else { '' }
            Assert-Equal $auditText.Contains('Rejected invalid request') $false 'Rejected requests: nothing in the audit log SelfXService.log (F8)'
            # Pipe limits (F3): per-user connection limit, pause after an action, key of the limits.
            $static = [Reflection.BindingFlags]'Static,NonPublic'
            $enter = $type.GetMethod('EnterUser',$flags); $leave = $type.GetMethod('LeaveUser',$flags)
            $inCooldown = $type.GetMethod('InCooldown',$flags); $startCooldown = $type.GetMethod('StartCooldown',$flags)
            $granted = 0
            foreach ($i in 1..12) { if ($enter.Invoke($instance,@('S-1-5-21-1-1-1-1001'))) { $granted++ } }
            Assert-Equal $granted 8 'Pipe limits: at most 8 open connections per user'
            Assert-Equal $enter.Invoke($instance,@('S-1-5-21-1-1-1-1002')) $true 'Pipe limits: another user is not affected'
            [void]$leave.Invoke($instance,@('S-1-5-21-1-1-1-1001'))
            Assert-Equal $enter.Invoke($instance,@('S-1-5-21-1-1-1-1001')) $true 'Pipe limits: a closed connection frees a slot'
            Assert-Equal $inCooldown.Invoke($instance,@('RUN|unknown')) $false 'Pause: unknown key is not paused'
            [void]$startCooldown.Invoke($instance,@('RUN|a',60))
            Assert-Equal $inCooldown.Invoke($instance,@('RUN|a')) $true 'Pause: the same action of the same user is paused'
            Assert-Equal $inCooldown.Invoke($instance,@('RUN|b')) $false 'Pause: another user or action is not paused'
            [void]$startCooldown.Invoke($instance,@('RUN|c',-1))
            Assert-Equal $inCooldown.Invoke($instance,@('RUN|c')) $false 'Pause: an expired pause ends'
            $limitKey = $type.GetMethod('LimitKey',$static)
            Assert-Equal $limitKey.Invoke($null,[object[]]@('S-1-5-21-1-1-1-1001')) 'S-1-5-21-1-1-1-1001' 'Limit key: SID of the client token'
            # F10: no fallback by name (AGENTS.md 3.6); a caller without a SID is refused before any limit (R36), a null SID here fails closed.
            Assert-Throws { $limitKey.Invoke($null,[object[]]@($null)) } 'Limit key: no key without a SID (no fallback by name)'
            # Pipe deadlines (A4) are tested with the real listener in Test-ServicePipe.ps1.
        } finally { $instance.Dispose() }
    }
    & {
        # Static checks for the Fix/Ok/Error button labels; nothing is executed.
        foreach ($file in Get-ChildItem (Join-Path $PSScriptRoot 'Sources\Languages') -Filter *.xml) {
            [xml]$lang = [IO.File]::ReadAllText($file.FullName)
            foreach ($key in 'Health_Fix','Health_Check_Button','Health_Error_Button','Health_Pending_Button','Health_Pending','Health_PendingReboot','Health_Updates') {
                $node = $lang.DocumentElement.SelectSingleNode("//*[local-name()='$key']")
                Assert-Equal ([bool]($node -and $node.InnerText.Trim())) $true "$($file.Name) has $key"
            }
        }
        $ui = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Self_X.ps1'))
        Assert-Equal $ui.Contains('Str_Health_Error') $true 'UI defines the Error status text'
        Assert-Equal $ui.Contains('Str_Health_Pending') $true 'UI defines the Pending status text'
        Assert-Equal $ui.Contains('<DataTrigger Binding="{Binding HasFix}" Value="True">') $true 'UI shows Fix only with a remediation'
        Assert-Equal $ui.Contains('Tag="Check"') $true 'UI offers a recheck button on every status card'
        Assert-Equal $ui.Contains('Binding="{Binding Status}" Value="Pending"') $true 'UI colors Pending rows as warning'
        $info = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{Id='Updates'; Name=''; Status='Pending'; Detail='1 update(s)'; Remediation=''}))
        Assert-Equal "$($info[0].Status)/$($info[0].Value.StartsWith($script:SelfXInfoText.Health_Pending))" 'Pending/True' 'Pending row label localized'
        Assert-Equal $info[0].Detail '1 update(s)' 'Status row keeps the detail for the cards'
    }
    & {
        # Status cache of the background checks (HealthStatus.ps1 -CacheFile); only files in the temp folder are written.
        function Test-Path { param($LiteralPath, $PathType = 'Any') Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath -PathType $PathType }
        $cache = Join-Path $temp 'Health.json'
        function Read-TestCache([string]$Path) { $parsed = ConvertFrom-Json ([IO.File]::ReadAllText($Path)); return @($parsed) }
        $full = @(
            [pscustomobject]@{ Id='IME'; Name=''; Status='OK'; Detail='a'; Remediation='' }
            [pscustomobject]@{ Id='Disk'; Name='C:'; Status='Error'; Detail='b'; Remediation='' }
            [pscustomobject]@{ Id='Disk'; Name='D:'; Status='OK'; Detail='c'; Remediation='' }
            [pscustomobject]@{ Id='Updates'; Name=''; Status='Pending'; Detail='d'; Remediation='' }
        )
        Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Disk'; Name='C:'; Status='OK'; Detail='x'; Remediation='' }) -OnlyId Disk -OnlyName 'C:'
        Assert-Equal (Test-Path $cache) $false 'A single check without a full cache writes nothing'
        Update-SelfXHealthCache -Path $cache -Results $full
        Assert-Equal (Test-Path "$cache.tmp") $false 'Cache is written through a temporary file'
        Assert-Equal ((Read-TestCache $cache).Count) 4 'Full collection replaces the cache'
        Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Disk'; Name='C:'; Status='OK'; Detail='fixed'; Remediation='' }) -OnlyId Disk -OnlyName 'C:'
        $after = (Read-TestCache $cache)
        Assert-Equal (($after | ForEach-Object { "$($_.Id)$($_.Name)" }) -join ',') 'IME,DiskC:,DiskD:,Updates' 'Single check keeps the order'
        Assert-Equal "$($after[1].Status)/$($after[1].Detail)" 'OK/fixed' 'Single check replaces its row'
        Assert-Equal $after[2].Detail 'c' 'Other drive untouched'
        Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Disk'; Name='C:'; Status='OK'; Detail='e'; Remediation='' }) -OnlyId Disk
        Assert-Equal ((Read-TestCache $cache).Count) 3 'Check without name replaces all rows of that check'
        Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Service'; Name='Spooler'; Status='OK'; Detail='f'; Remediation='' }) -OnlyId Service -OnlyName Spooler
        Assert-Equal ((Read-TestCache $cache).Count) 3 'A single check that is not in the cache is not appended'
        # Every signed-in user can request a single check with any name (HEALTH <Id> <name>): the shared cache must not grow.
        $before = [IO.File]::ReadAllText($cache)
        foreach ($i in 1..200) {
            Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Collection'; Name="x$i"; Status='Unknown'; Detail='The requested check is no longer configured or returned no result.'; Remediation='' }) -OnlyId Disk -OnlyName "x$i"
            Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Service'; Name="x$i"; Status='OK'; Detail='y'; Remediation='' }) -OnlyId Service -OnlyName "x$i"
        }
        Assert-Equal ([IO.File]::ReadAllText($cache)) $before 'Unknown names (200 requests) leave the cache byte for byte unchanged'
        Assert-Equal (Test-Path "$cache.tmp") $false 'No temporary file is left behind'
        # The placeholder for "no result" is never stored, not even by a full collection.
        Update-SelfXHealthCache -Path $cache -Results @([pscustomobject]@{ Id='Collection'; Name=''; Status='Unknown'; Detail='none'; Remediation='' })
        Assert-Equal ([IO.File]::ReadAllText($cache)) $before 'Collection placeholder is not stored'
        [IO.File]::Delete($cache)

        # F14: every row keeps its own time (CheckedAt). A single check of another row rewrites the whole file but not the time of the
        # old rows, so the rule of the service for When="NotOK" (AnyHealthRowNotOk) does not count an old not-OK row as fresh.
        $rowRule = [SelfX.SelfXService].GetMethod('AnyHealthRowNotOk', [Reflection.BindingFlags]'NonPublic,Static')
        Assert-Equal ($null -ne $rowRule) $true 'F14: the service has the rule for the status rows'
        function Test-RowRule([string]$Name, [int]$MaxAgeMinutes = 60) {
            return [bool]$rowRule.Invoke($null, [object[]]@([IO.File]::ReadAllText($cache), [string[]]@('Disk'), [string[]]@($Name), [datetime]::UtcNow, [TimeSpan]::FromMinutes($MaxAgeMinutes)))
        }
        $oldDisk = New-SelfXHealthResult Disk Error 'full' 'C:'
        Assert-Equal ([datetime]::Parse($oldDisk.CheckedAt, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).Kind) ([DateTimeKind]::Utc) 'F14: New-SelfXHealthResult writes CheckedAt as a UTC time'
        # The last full collection was 90 minutes ago.
        $oldDisk.CheckedAt = [datetime]::UtcNow.AddMinutes(-90).ToString('o')
        Update-SelfXHealthCache -Path $cache -Results @((New-SelfXHealthResult IME OK 'a'), $oldDisk)
        Assert-Equal (Test-RowRule 'C:') $false 'F14: a not-OK row of a full collection 90 minutes ago does not count'
        Update-SelfXHealthCache -Path $cache -Results @(New-SelfXHealthResult IME OK 'again') -OnlyId IME
        Assert-Equal (Test-RowRule 'C:') $false 'F14: a single check of another row does not make the old not-OK row count'
        Assert-Equal (Test-RowRule 'C:' 120) $true 'F14: the old row keeps its own time through the single check of another row'
        Update-SelfXHealthCache -Path $cache -Results @(New-SelfXHealthResult Disk Error 'still full' 'C:') -OnlyId Disk -OnlyName 'C:'
        Assert-Equal (Test-RowRule 'C:') $true 'F14: a single check of the row itself that is still not OK gives it a new time'
        Update-SelfXHealthCache -Path $cache -Results @(New-SelfXHealthResult Disk OK 'free' 'C:') -OnlyId Disk -OnlyName 'C:'
        Assert-Equal (Test-RowRule 'C:') $false 'F14: a single check of the row itself that is OK again ends the repair'
        [IO.File]::Delete($cache)

        # Pipe server check (F4, F11): only a server confirmed as the running service gets a request; every other state is refused
        # before anything is sent, for every request (PING, STATUS, HEALTH, RUN, APPRETRY).
        function Get-SelfXPipeServerState { param($Pipe, $ServiceName) if ($script:pipeStateFails) { throw 'Mock failure' }; $script:pipeState }
        $script:pipeStateFails = $false
        $script:pipeState = 1
        $accepted = $true
        try { Test-SelfXPipeServer -Pipe 'pipe' } catch { $accepted = $false }
        Assert-Equal $accepted $true 'Pipe server check: a confirmed server is accepted'
        Assert-Throws { $script:pipeState = 0; Test-SelfXPipeServer -Pipe 'pipe' } 'Pipe server check: a process that is not the service is refused'
        # F11: an undetermined state (SelfXNative.dll not loaded, the service cannot be queried) and a failed check refuse the request (fail closed).
        Assert-Throws { $script:pipeState = -1; Test-SelfXPipeServer -Pipe 'pipe' } 'F11: pipe server check: an undetermined server is refused'
        Assert-Throws { $script:pipeState = 1; $script:pipeStateFails = $true; Test-SelfXPipeServer -Pipe 'pipe' } 'F11: pipe server check: a failed check is refused'
        $script:pipeStateFails = $false
        Assert-Throws { $script:pipeState = 2; Test-SelfXPipeServer -Pipe 'pipe' } 'F11: pipe server check: an unexpected state is refused'
        $refusal = ''
        try { $script:pipeState = -1; Test-SelfXPipeServer -Pipe 'pipe' } catch { $refusal = $_.Exception.Message }
        Assert-Equal $refusal 'The pipe server could not be confirmed as the running SelfX service.' 'F11: pipe server check: an undetermined server gives the refusal "could not be confirmed"'
        $clientText = [IO.File]::ReadAllText("$sources\SelfXServiceClient.ps1")
        Assert-Equal ($clientText.IndexOf('Test-SelfXPipeServer -Pipe $pipe') -gt 0 -and $clientText.IndexOf('Test-SelfXPipeServer -Pipe $pipe') -lt $clientText.IndexOf('$writer.WriteLine($Request)')) $true 'Pipe server check runs before the request is written'
        Assert-Equal ($clientText.Contains('[SelfX.SelfXNative]::GetPipeServerState($Pipe.SafePipeHandle, $ServiceName)')) $true 'Pipe server check compares the pipe server and service process IDs (SelfXNative.dll)'
        Assert-Equal ($clientText.Contains('if ($Published -or $PipeName -eq $Script:SelfXDefaultPipeName) { Test-SelfXPipeServer -Pipe $pipe }')) $true 'F11: pipe server check: every request on the pipe of the service (the default or the published name, F9) needs a confirmed server'
        Assert-Equal ((-not $clientText.Contains('RequireConfirmed')) -and $clientText.Contains('if ($state -ne 1) { throw ')) $true 'F11: pipe server check: no exception for reading requests'
        # F11: what the window and the status icon show when the server is not confirmed. The request stops at the check (as in
        # Invoke-SelfXServiceRequest), so the answer of a process that took over the pipe name is never read; the status is "not available".
        $script:answerRead = $false
        $script:pipeAnswer = 'STATUS 2026-11-04T10:15:00Z 15 Active ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"Custom","Name":"Forged","Status":"OK","Detail":"FORGED-TEXT","DetailSource":"Script"}]'))
        function Invoke-SelfXServiceRequest { param($Request, $PipeName, $ConnectTimeoutMs) Test-SelfXPipeServer -Pipe 'pipe'; $script:answerRead = $true; $script:pipeAnswer }
        $script:pipeState = -1
        $data = Get-SelfXStatusData -Mode Cached -Text @{}
        Assert-Equal "$($data.Ok)/$(@($data.Items).Count)/$($script:answerRead)" 'False/0/False' 'F11: STATUS with an undetermined server: no rows, the answer is not read'
        Assert-Equal $data.Message 'The pipe server could not be confirmed as the running SelfX service.' 'F11: STATUS with an undetermined server: the status job names the refusal'
        $data = Get-SelfXStatusData -Mode Full -Text @{}
        Assert-Equal "$($data.Ok)/$(@($data.Items).Count)/$($script:answerRead)" 'False/0/False' 'F11: HEALTH with an undetermined server: no rows, the answer is not read'
        $single = @(Get-SelfXHealthCheckInfo -Id Custom -Name 'Forged' -Text @{})
        Assert-Equal "$($single.Count)/$($single[0].Status)/$("$($single[0].Detail)".Contains('FORGED-TEXT'))/$($script:answerRead)" '1/Unknown/False/False' 'F11: a single check with an undetermined server: one Unknown row, the answer is not read'
        Assert-Equal "$(Test-SelfXService)/$($script:answerRead)" 'False/False' 'F11: PING with an undetermined server: the service is shown as not available'
        $script:pipeState = 1
        $data = Get-SelfXStatusData -Mode Cached -Text @{}
        Assert-Equal "$($data.Ok)/$(@($data.Items).Count)/$($script:answerRead)" 'True/1/True' 'F11: STATUS with a confirmed server is read'
        Remove-Item Function:\Get-SelfXPipeServerState

        # STATUS client: validated cache answer of the service, no request reaches a real pipe.
        $json = ConvertTo-Json -InputObject @($full) -Compress
        $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
        function Invoke-SelfXServiceRequest { param($Request, $PipeName, $ConnectTimeoutMs) $script:statusRequest = $Request; $script:statusResponse }
        # HEALTH with several results: the JSON array must be unrolled (Windows PowerShell 5.1).
        $script:statusResponse = "HEALTH $b64"
        $report = @(Get-SelfXServiceHealthReport)
        Assert-Equal $script:statusRequest 'HEALTH' 'Client sends HEALTH'
        Assert-Equal $report.Count 4 'HEALTH answer with several results is accepted'
        Assert-Equal $report[1].Name 'C:' 'HEALTH results keep their fields'
        $script:statusResponse = "STATUS 2026-11-04T10:15:00Z 15 Active $b64"
        $status = Get-SelfXServiceStatusCache
        Assert-Equal $script:statusRequest 'STATUS' 'Client sends STATUS'
        Assert-Equal $status.Results.Count 4 'Cached results returned'
        Assert-Equal "$($status.IntervalMinutes)/$($status.State)" '15/Active' 'Interval and state returned'
        Assert-Equal $status.CollectedAt.ToUniversalTime().ToString('yyyy-MM-dd HH:mm') '2026-11-04 10:15' 'Cache time returned as UTC'
        Assert-Equal $status.CollectedAt.Kind ([DateTimeKind]::Utc) 'Cache time kind is UTC (converted in the GUI)'
        $script:statusResponse = 'STATUS NONE 15 Battery -'
        $status = Get-SelfXServiceStatusCache
        Assert-Equal "$($status.CollectedAt)/$($status.Results.Count)/$($status.State)" '/0/Battery' 'No cache yet'
        foreach ($bad in @('STATUS', 'BUSY', 'STATUS 2026-11-04T10:15:00Z 15 Unknown x', "STATUS NONE 15 Active $b64 extra", 'ERROR Status cache not readable')) {
            $script:statusResponse = $bad
            Assert-Throws { Get-SelfXServiceStatusCache } "Invalid STATUS answer rejected: $bad"
        }
        $script:statusResponse = 'STATUS 2026-11-04T10:15:00Z 15 Active ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('[{"Id":"Evil","Status":"OK","Detail":"x"}]'))
        Assert-Equal (Get-SelfXStatusData -Mode Cached -Text @{}).Ok $false 'Unknown check id in the cache is rejected'
        $script:statusResponse = "STATUS 2026-11-04T10:15:00Z 30 Active $b64"
        $data = Get-SelfXStatusData -Mode Cached -Text @{}
        Assert-Equal "$($data.Ok)/$(@($data.Items).Count)/$($data.IntervalMinutes)/$($data.Items[1].HealthName)" 'True/4/30/C:' 'Status data for GUI and tray from the cache'
        # Error text of the status job: readable, but without paths, control characters and excess length.
        Assert-Equal (ConvertTo-SelfXStatusMessage 'Status request failed: ERROR Status cache not readable') 'Status request failed: ERROR Status cache not readable' 'Status message: a plain text stays as it is'
        Assert-Equal (ConvertTo-SelfXStatusMessage 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).') 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).' 'Status message: an environment variable form is not a real path and stays'
        Assert-Equal (ConvertTo-SelfXStatusMessage 'Cannot read C:\Users\Max Mustermann\AppData\Local\x.json') 'Cannot read <path>' 'Status message: drive path with a space is replaced'
        Assert-Equal (ConvertTo-SelfXStatusMessage "Access to '\\server\share\dir\file.txt' denied") "Access to '<path>' denied" 'Status message: UNC path is replaced'
        Assert-Equal (ConvertTo-SelfXStatusMessage "a`r`nb`e[31mc`u{2028}d") 'a b [31mc d' 'Status message: control characters and line breaks become a space'
        Assert-Equal (ConvertTo-SelfXStatusMessage $null) '' 'Status message: null gives an empty text'
        Assert-Equal (ConvertTo-SelfXStatusMessage ('x' * 500)).Length 200 'Status message: shortened to 200 characters'
        Assert-Equal (ConvertTo-SelfXStatusMessage 'Version 1.2:3 and a:b') 'Version 1.2:3 and a:b' 'Status message: colons that are no drive path stay'
        # C13: every C1 control character (U+0080 to U+009F) becomes a space, like the other control characters.
        Assert-Equal (ConvertTo-SelfXStatusMessage ("a" + [char]0x80 + "b")) 'a b' 'C13: status message: U+0080 becomes a space'
        Assert-Equal (ConvertTo-SelfXStatusMessage ("a" + [char]0x9B + "b")) 'a b' 'C13: status message: U+009B (CSI) becomes a space'
        Assert-Equal (ConvertTo-SelfXStatusMessage ("a" + [char]0x9F + "b")) 'a b' 'C13: status message: U+009F becomes a space'
        Assert-Equal @([IO.File]::ReadAllBytes("$sources\SystemInfo.ps1") | Where-Object { $_ -gt 127 }).Count 0 'C13: SystemInfo.ps1 is plain ASCII'
        $script:statusResponse = 'ERROR Cannot read C:\Users\Max Mustermann\AppData\Local\x.json'
        $data = Get-SelfXStatusData -Mode Cached -Text @{}
        Assert-Equal "$($data.Ok)/$($data.Message.Contains('Max'))/$($data.Message.Contains('<path>'))" 'False/False/True' 'Status job: the error text keeps its sentence and loses the path'
        # The window's own catch (status job breaks off) must not put the raw exception text into log and banner.
        $windowText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
        Assert-Equal $windowText.Contains('Message = (ConvertTo-SelfXStatusMessage $_.Exception.Message); Items = @() }') $true 'Window: the EndInvoke catch of the status job cleans the error text'
        Assert-Equal $windowText.Contains("`$Service_Unavailable_Text, `$Global:Health_Message)") $false 'Window: the banner of a status that cannot be read does not show the technical error text'
        Assert-Equal $windowText.Contains("0xEA39, `$Service_Unavailable_Text, '') }") $true 'Window: the banner of a status that cannot be read shows the fixed text only'
        Assert-Equal ($windowText -match 'ElseIf\(-not \$Data\.Ok -and "\$\(\$Data\.Message\)" -ne "\$Global:Health_LoggedMessage"\)\s*\{\s*Write-SelfXLog "Status check \(Cached\) failed: \$\(\$Data\.Message\)" Warning') $true 'Window: a failed read of the cached status is logged once per text'
        Assert-Equal ($windowText -match '\$Global:Health_Unavailable = \$False\s*\r?\n\s*\$Global:Health_LoggedMessage = ''''') $true 'Window: a status read without error lets the next failure be logged again'
        Assert-Equal $windowText.Contains('Ok = $False; Message = $_.Exception.Message') $false 'Window: no raw exception text in the status data'
    }
    & {
        # F9: the pipe name that the service published (HKLM\SOFTWARE\SelfX\Service, value PipeName). Tested in a key below HKCU with the
        # rule of the client: the key must be protected, the value must have exactly the form of a fallback name of SelfX.Service.
        . "$sources\SelfXServiceClient.ps1"
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $writers = [string[]]@('S-1-5-18', 'S-1-5-32-544', $me)
        $root = 'Software\SelfXHealthTest_' + [guid]::NewGuid().ToString('N')
        $keyPath = "$root\Service"
        $hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
        function Set-TestServiceKey([hashtable]$Extra = @{}, $Value = $null, [Microsoft.Win32.RegistryValueKind]$Kind = [Microsoft.Win32.RegistryValueKind]::String) {
            try { $hkcu.DeleteSubKeyTree($keyPath, $false) } catch { Write-Verbose "F9: no key to remove ($($_.Exception.GetType().Name))." }
            $key = $hkcu.CreateSubKey($keyPath)
            try { if ($null -ne $Value) { $key.SetValue('PipeName', $Value, $Kind) } } finally { $key.Dispose() }
            $security = New-Object System.Security.AccessControl.RegistrySecurity
            $security.SetAccessRuleProtection($true, $false)
            foreach ($sid in $writers) {
                $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
            }
            $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
            foreach ($sid in $Extra.Keys) {
                $security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'ContainerInherit', 'None', 'Allow')))
            }
            $key = $hkcu.OpenSubKey($keyPath, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
            try { $key.SetAccessControl($security) } finally { $key.Dispose() }
        }
        function Read-TestPipeName([string[]]$WriterSids = $writers) { Get-SelfXPublishedPipeName -Hive CurrentUser -KeyPath $keyPath -WriterSids $WriterSids }
        $valid = 'SelfX.Service.0123456789abcdef0123456789abcdef'
        try {
            Assert-Equal $Script:SelfXFallbackPipeNamePattern '^SelfX\.Service\.[0-9a-f]{32}\z' 'F9 client: the form of a fallback name is fixed'
            Assert-Equal "$($Script:SelfXServiceKeyPath)|$($Script:SelfXPipeNameValueName)|$($Script:SelfXServiceKeyWriterSids -join ',')" 'SOFTWARE\SelfX\Service|PipeName|S-1-5-18,S-1-5-32-544' 'F9 client: the key, the value and the writers of the trust anchor are fixed'
            Assert-Equal ($null -eq (Read-TestPipeName)) $true 'F9 client: a missing key gives no name (the fixed name is used)'
            Set-TestServiceKey -Value $valid
            Assert-Equal (Read-TestPipeName) $valid 'F9 client: a protected key with a fallback name gives that name'
            Assert-Equal ($null -eq (Read-TestPipeName -WriterSids ([string[]]@('S-1-5-18', 'S-1-5-32-544')))) $true 'F9 client: a key owned by a normal account gives no name'
            foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'), @('S-1-5-32-545', 'TakeOwnership'))) {
                Set-TestServiceKey -Extra @{ $unsafe[0] = $unsafe[1] } -Value $valid
                Assert-Equal ($null -eq (Read-TestPipeName)) $true "F9 client: $($unsafe[0]) with $($unsafe[1]) makes the key unsafe, no name"
            }
            $badValues = [ordered]@{
                'the fixed name'                 = 'SelfX.Service'
                'upper-case hexadecimal'         = 'SelfX.Service.0123456789ABCDEF0123456789ABCDEF'
                '31 characters'                  = 'SelfX.Service.0123456789abcdef0123456789abcde'
                '33 characters'                  = 'SelfX.Service.0123456789abcdef0123456789abcdef0'
                'a suffix'                       = ($valid + '.x')
                'a line end'                     = ($valid + "`n")
                'a path'                         = ('\\server\pipe\' + $valid)
                'a backslash'                    = ('SelfX.Service.0123456789abcdef0123456789abcd\x')
                'another prefix'                 = 'SelfX.Other.0123456789abcdef0123456789abcdef'
                'a prefix in another case'       = 'selfx.service.0123456789abcdef0123456789abcdef'
                'not hexadecimal'                = 'SelfX.Service.0123456789abcdef0123456789abcdeg'
                'an empty text'                  = ''
            }
            foreach ($case in $badValues.Keys) {
                Set-TestServiceKey -Value $badValues[$case]
                Assert-Equal ($null -eq (Read-TestPipeName)) $true "F9 client: $case is not used"
            }
            Set-TestServiceKey -Value $valid -Kind ExpandString
            Assert-Equal ($null -eq (Read-TestPipeName)) $true 'F9 client: an expandable text (REG_EXPAND_SZ) is not used'
            Set-TestServiceKey -Value ([string[]]@($valid)) -Kind MultiString
            Assert-Equal ($null -eq (Read-TestPipeName)) $true 'F9 client: a list (REG_MULTI_SZ) is not used'
            Set-TestServiceKey -Value 1 -Kind DWord
            Assert-Equal ($null -eq (Read-TestPipeName)) $true 'F9 client: a number (REG_DWORD) is not used'
            Set-TestServiceKey
            Assert-Equal ($null -eq (Read-TestPipeName)) $true 'F9 client: a protected key without the value gives no name'
        }
        finally {
            try { $hkcu.DeleteSubKeyTree($root, $false) } catch { Write-Verbose "F9: test key not removed ($($_.Exception.GetType().Name))." }
            $hkcu.Dispose()
        }

        # Choice of the name (Invoke-SelfXServiceRequest) with mocks: no pipe is opened.
        $script:published = $null
        $script:pipeCalls = New-Object System.Collections.Generic.List[string]
        $script:pipeFail = @{}
        function Get-SelfXPublishedPipeName { $script:publishedReads++; $script:published }
        function Invoke-SelfXPipeRequest {
            param([string]$Request, [string]$PipeName, [int]$ConnectTimeoutMs, [switch]$Published, [ref]$Sent)
            $script:pipeCalls.Add("$PipeName|$([bool]$Published)|$ConnectTimeoutMs")
            $mode = $script:pipeFail[$PipeName]
            if ($mode -eq 'before') { throw 'Mock: the server is not the service.' }
            if ($mode -eq 'after') { $Sent.Value = $true; throw 'Mock: the answer was lost.' }
            return "PONG 1.3.0 via $PipeName"
        }
        $script:publishedReads = 0
        Assert-Equal (Invoke-SelfXServiceRequest -Request 'PING' -ConnectTimeoutMs 1000) 'PONG 1.3.0 via SelfX.Service' 'F9 client: without a published name the fixed name is used'
        Assert-Equal (($script:pipeCalls -join ';') + "|$script:publishedReads") 'SelfX.Service|False|1000|1' 'F9 client: one request on the fixed name, the key is read once'
        $script:pipeCalls.Clear(); $script:published = $valid
        Assert-Equal (Invoke-SelfXServiceRequest -Request 'STATUS') "PONG 1.3.0 via $valid" 'F9 client: a published name is used'
        Assert-Equal ($script:pipeCalls -join ';') "$valid|True|3000" 'F9 client: the published name is used with the confirmed server check (-Published), once'
        $script:pipeCalls.Clear(); $script:pipeFail = @{ $valid = 'before' }
        Assert-Equal (Invoke-SelfXServiceRequest -Request 'RUN SelfX_Device_SyncTime.ps1') 'PONG 1.3.0 via SelfX.Service' 'F9 client: when nothing was sent on the published name, the fixed name is tried once'
        Assert-Equal ($script:pipeCalls -join ';') "$valid|True|3000;SelfX.Service|False|3000" 'F9 client: the published name first, then the fixed name with its own check'
        $script:pipeCalls.Clear(); $script:pipeFail = @{ $valid = 'after' }
        Assert-Throws { Invoke-SelfXServiceRequest -Request 'RUN SelfX_Device_SyncTime.ps1' } 'F9 client: a failure after the request was sent is not repeated on the fixed name'
        Assert-Equal ($script:pipeCalls -join ';') "$valid|True|3000" 'F9 client: no second request after a request was sent'
        $script:pipeCalls.Clear(); $script:pipeFail = @{ $valid = 'before'; 'SelfX.Service' = 'before' }
        Assert-Throws { Invoke-SelfXServiceRequest -Request 'PING' } 'F9 client: both names failing is an error'
        Assert-Equal $script:pipeCalls.Count 2 'F9 client: at most one try on the fixed name'
        $script:pipeCalls.Clear(); $script:pipeFail = @{}; $script:publishedReads = 0
        Assert-Equal (Invoke-SelfXServiceRequest -Request 'PING' -PipeName 'SelfX.Test.1') 'PONG 1.3.0 via SelfX.Test.1' 'F9 client: another pipe name is used as given'
        Assert-Equal (($script:pipeCalls -join ';') + "|$script:publishedReads") 'SelfX.Test.1|False|3000|0' 'F9 client: another pipe name reads no key'

        # Source text: on a published name the server must be confirmed for every request; the flag "sent" is set after the check, just
        # before the request is written.
        $clientText = [IO.File]::ReadAllText("$sources\SelfXServiceClient.ps1")
        $check = $clientText.IndexOf('if ($Published -or $PipeName -eq $Script:SelfXDefaultPipeName) { Test-SelfXPipeServer -Pipe $pipe }')
        $sentAt = $clientText.IndexOf('if ($null -ne $Sent) { $Sent.Value = $true }')
        $writeAt = $clientText.IndexOf('$writer.WriteLine($Request)')
        Assert-Equal ($check -gt 0 -and $sentAt -gt $check -and $writeAt -gt $sentAt -and $clientText.Substring($sentAt, $writeAt - $sentAt) -notmatch 'Test-SelfXPipeServer|Connect') $true 'F9 client: published name = confirmed server for every request; "sent" is set after the check, right before the request'
        Assert-Equal ($clientText.Contains('$key = $base.OpenSubKey($KeyPath, $false)') -and $clientText.Contains('Get-SelfXServiceKeyProblem -Key $key -WriterSids $WriterSids')) $true 'F9 client: the key is opened read-only once; its rights are read from that handle'
    }
    & {
        # Background settings and STATUS answer of the service: reflection only, the service is never started.
        $env:SystemRoot = $originalRoot
        $type = [SelfX.SelfXService]
        $instance = New-Object SelfX.SelfXService('SelfX.Test.NotStarted', (Join-Path $temp 'Logs'))
        try {
            $flags = [Reflection.BindingFlags]'Instance,NonPublic'
            $type.GetField('installRoot', $flags).SetValue($instance, $temp)
            # Flat layout of the test: Health_Config.xml is in the same folder.
            $type.GetField('configRoot', $flags).SetValue($instance, $temp)
            # Mode Client for these checks (the mode comes from Windows; the CI runs on Windows Server, where STATUS is off by default).
            $type.GetField('terminalServerForTest', $flags).SetValue($instance, [Nullable[bool]]$false)
            Assert-Equal $type.GetField('cacheFile', $flags).GetValue($instance) (Join-Path $temp 'Cache\Health.json') 'Cache file is next to the log folder'
            $read = $type.GetMethod('ReadBackgroundSettings', $flags)
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig/>')
            $settings = $read.Invoke($instance, @())
            Assert-Equal "$($settings.Enabled)/$($settings.IntervalMinutes)/$($settings.PauseOnBattery)/$($settings.MaxCpuPercent)/$($settings.StartDelaySeconds)" 'True/15/True/75/120' 'Background defaults'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Background Enabled="false" IntervalMinutes="30" PauseOnBattery="false" MaxCpuPercent="50" StartDelaySeconds="0"/></HealthConfig>')
            $settings = $read.Invoke($instance, @())
            Assert-Equal "$($settings.Enabled)/$($settings.IntervalMinutes)/$($settings.PauseOnBattery)/$($settings.MaxCpuPercent)/$($settings.StartDelaySeconds)" 'False/30/False/50/0' 'Background settings read'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Background IntervalMinutes="1" MaxCpuPercent="500" StartDelaySeconds="-5"/></HealthConfig>')
            $settings = $read.Invoke($instance, @())
            Assert-Equal "$($settings.IntervalMinutes)/$($settings.MaxCpuPercent)/$($settings.StartDelaySeconds)" '15/75/120' 'Out-of-range background values use the defaults'
            $statusMethod = $type.GetMethod('GetStatusResponse', $flags)
            $cacheFile = $type.GetField('cacheFile', $flags).GetValue($instance)
            Assert-Equal $statusMethod.Invoke($instance, @()) 'STATUS NONE 15 Active -' 'STATUS without cache'
            [void][IO.Directory]::CreateDirectory((Split-Path $cacheFile))
            [IO.File]::WriteAllText($cacheFile, '[{"Id":"IME","Name":"","Status":"OK","Detail":"a","Remediation":""}]')
            [IO.File]::SetLastWriteTimeUtc($cacheFile, [datetime]::new(2026, 11, 4, 9, 30, 5, [DateTimeKind]::Utc))
            $answer = $statusMethod.Invoke($instance, @())
            Assert-Equal ($answer -match '^STATUS 2026-11-04T09:30:05Z 15 Active ([A-Za-z0-9+/=]+)$') $true 'STATUS with cache time and data'
            Assert-Equal ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1])).Contains('"IME"')) $true 'STATUS carries the cache content'
            Assert-Equal ($type.GetMethod('ProcessRequest', $flags).Invoke($instance, @('STATUS', 'test', $null, $false, [long]0)) -like 'STATUS 2026-11-04T09:30:05Z*') $true 'STATUS request is answered without running a script'
            [IO.Directory]::Delete((Split-Path $cacheFile), $true)

            # Inventory file (Health_Config.xml Inventory): the line of a health answer and the file of the service, only in the temp folder.
            $build = $type.GetMethod('BuildInventoryLine', [Reflection.BindingFlags]'Static,NonPublic')
            $when = [datetime]::new(2026, 11, 28, 8, 0, 0, [DateTimeKind]::Utc)
            $appA = '0a1b2c3d-0000-4000-8000-00000000000a'
            $answer = ConvertTo-Json -Compress -Depth 5 -InputObject @(
                [ordered]@{ Id = 'IME'; Name = ''; Status = 'OK'; Detail = 'running' },
                [ordered]@{ Id = 'Disk'; Name = 'C:'; Status = 'OK'; Detail = 'C:\Users\jdoe' },
                [ordered]@{ Id = 'Disk'; Name = 'D:'; Status = 'Pending'; Detail = 'x' },
                [ordered]@{ Id = 'Custom'; Name = 'Check of jdoe'; Status = 'Evil'; Detail = 'jdoe@contoso.com' },
                [ordered]@{ Id = 'Other'; Name = ''; Status = 'Error'; Detail = 'x' },
                [ordered]@{ Id = 'Applications'; Name = ''; Status = 'Error'; Detail = 'App of jdoe'; Apps = @(
                        [ordered]@{ Id = $appA; Name = 'Tool of jdoe'; Problem = 'Failed'; Code = '0x87D1041C' },
                        [ordered]@{ Id = '0a1b2c3d-0000-4000-8000-00000000000b'; Name = 'B'; Problem = 'Stalled'; Code = '' },
                        [ordered]@{ Id = '0a1b2c3d-0000-4000-8000-00000000000c'; Name = 'C'; Problem = 'Failed'; Code = 'C:\Users\jdoe' },
                        [ordered]@{ Id = '..\..\x'; Name = 'D'; Problem = 'Failed'; Code = '0x80070643' },
                        [ordered]@{ Id = '0a1b2c3d-0000-4000-8000-00000000000e'; Name = 'E'; Problem = 'Other'; Code = '0x80070643' }) })
            $line = $build.Invoke($null, @([string]$answer, $false, $when))
            $expected = '{"SchemaVersion":1,"TimeGenerated":"2026-11-28T08:00:00Z","Mode":"Client","Overall":"Error","IME":"OK","Defender":"","Compliance":"","Applications":"Error","Disk":"Pending","BitLocker":"","SecureBoot":"","PendingReboot":"","Updates":"","SearchIndex":"","Service":"","Custom":"Unknown","FailedApps":"' + $appA + ':0x87D1041C;0a1b2c3d-0000-4000-8000-00000000000b:Stalled;0a1b2c3d-0000-4000-8000-00000000000c:-"}'
            Assert-Equal $line $expected 'Inventory: fixed schema, worst status per type, failed apps with code'
            Assert-Equal ($line -cmatch 'jdoe|contoso|Users|Tool|running') $false 'Inventory: no name, no detail text, no user name, no path'
            Assert-Equal ($line.Contains("`n")) $false 'Inventory: one line'
            # B54: with IME, Defender and BitLocker switched off their rows are missing: the fields stay "" (= not checked), the schema
            # and the order of the fields do not change, and the overall status comes from the other rows only.
            $offRows = ConvertTo-Json -Depth 4 -Compress -InputObject @(
                [ordered]@{ Id = 'Compliance'; Name = ''; Status = 'OK'; Detail = 'x' },
                [ordered]@{ Id = 'Disk'; Name = 'C:'; Status = 'OK'; Detail = 'x' },
                [ordered]@{ Id = 'Updates'; Name = ''; Status = 'Pending'; Detail = 'x' })
            $offLine = $build.Invoke($null, @([string]$offRows, $false, $when))
            Assert-Equal $offLine '{"SchemaVersion":1,"TimeGenerated":"2026-11-28T08:00:00Z","Mode":"Client","Overall":"Pending","IME":"","Defender":"","Compliance":"OK","Applications":"","Disk":"OK","BitLocker":"","SecureBoot":"","PendingReboot":"","Updates":"Pending","SearchIndex":"","Service":"","Custom":"","FailedApps":""}' 'B54: inventory with IME, Defender and BitLocker off: empty fields, schema unchanged'
            Assert-Equal ((@(($offLine | ConvertFrom-Json).PSObject.Properties.Name)) -join ',') ((@(($line | ConvertFrom-Json).PSObject.Properties.Name)) -join ',') 'B54: same fields in the same order with and without the switched-off checks'
            Assert-Equal (($build.Invoke($null, @('[{"Id":"IME","Status":"OK"}]', $true, $when)) | ConvertFrom-Json).Mode) 'TerminalServer' 'Inventory: mode TerminalServer'
            Assert-Equal (($build.Invoke($null, @('{"Id":"Collection","Status":"Unknown","Detail":"x"}', $false, $when)) | ConvertFrom-Json).Overall) 'Error' 'Inventory: a failed collection is Error (single row as object)'
            foreach ($bad in @('', 'not json', '[]', '"text"', '[1,2]')) {
                Assert-Equal $build.Invoke($null, @($bad, $false, $when)) $null "Inventory: no line for '$bad'"
            }
            $manyApps = '[{"Id":"Applications","Status":"Error","Apps":[' + ((1..50 | ForEach-Object { '{"Id":"' + ('0a1b2c3d-0000-4000-8000-{0:x12}' -f $_) + '","Problem":"Failed","Code":"0x80070643"}' }) -join ',') + ']}]'
            Assert-Equal (@((($build.Invoke($null, @([string]$manyApps, $false, $when)) | ConvertFrom-Json).FailedApps) -split ';').Count) 20 'Inventory: at most 20 apps'

            $write = $type.GetMethod('WriteInventory', $flags)
            $inventory = Join-Path $temp 'Inventory\SelfX.Inventory.json'
            Assert-Equal $type.GetField('inventoryFile', $flags).GetValue($instance) $inventory 'Inventory: the file is next to the cache'
            $valid = '[{"Id":"IME","Status":"OK"},{"Id":"Updates","Status":"Pending"}]'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig/>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: off without the element (default)'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Inventory Enabled="false"/></HealthConfig>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: Enabled="false" writes nothing'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Inventory Enabled="yes"/></HealthConfig>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: any other value than true writes nothing'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<?xml version="1.0"?><!DOCTYPE HealthConfig [<!ENTITY e "true">]><HealthConfig><Inventory Enabled="&e;"/></HealthConfig>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: Health_Config.xml with DTD writes nothing (fail closed)'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Inventory Enabled="true" MaxSizeKB="64"/></HealthConfig>')
            $write.Invoke($instance, @($valid))
            $write.Invoke($instance, @($valid))
            $lines = @([IO.File]::ReadAllLines($inventory))
            Assert-Equal $lines.Count 2 'Inventory: one line per run, appended'
            Assert-Equal "$(($lines[1] | ConvertFrom-Json).SchemaVersion)|$(($lines[1] | ConvertFrom-Json).Overall)|$(($lines[1] | ConvertFrom-Json).Updates)" '1|Pending|Pending' 'Inventory: the line of the run'
            $bytes = [IO.File]::ReadAllBytes($inventory)
            Assert-Equal ($bytes[0] -eq 0xEF) $false 'Inventory: UTF-8 without byte order mark'
            $write.Invoke($instance, @('not json'))
            Assert-Equal @([IO.File]::ReadAllLines($inventory)).Count 2 'Inventory: no line for an answer without rows'
            # Rotation at MaxSizeKB: the file is renamed to .old (a name outside the file pattern of a collector).
            [IO.File]::WriteAllText($inventory, ('x' * (64 * 1024 - 10)) + "`n")
            [IO.File]::WriteAllText("$inventory.old", 'older')
            $write.Invoke($instance, @($valid))
            Assert-Equal @([IO.File]::ReadAllLines($inventory)).Count 1 'Inventory: rotation starts a new file'
            Assert-Equal ([IO.File]::ReadAllText("$inventory.old").StartsWith('xxx')) $true 'Inventory: the full file becomes .old, the older .old is replaced'
            [IO.File]::WriteAllText("$temp\Health_Config.xml", '<HealthConfig><Inventory Enabled="true" MaxSizeKB="999999"/></HealthConfig>')
            Assert-Equal $type.GetMethod('ReadInventoryMaxBytes', $flags).Invoke($instance, @()) ([long](1024 * 1024)) 'Inventory: MaxSizeKB out of range uses 1024'
            # Mode TerminalServer: TerminalServer_Health Off (also a missing value) writes nothing; AdminOnly writes.
            [IO.File]::Delete($inventory)
            $type.GetField('terminalServerForTest', $flags).SetValue($instance, [Nullable[bool]]$true)
            [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config><TerminalServer_Health>Off</TerminalServer_Health></GUI_Config>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: terminal server with TerminalServer_Health Off writes nothing'
            [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config/>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ([IO.File]::Exists($inventory)) $false 'Inventory: terminal server without TerminalServer_Health writes nothing'
            [IO.File]::WriteAllText("$temp\Tool_Config.xml", '<GUI_Config><TerminalServer_Health>AdminOnly</TerminalServer_Health></GUI_Config>')
            $write.Invoke($instance, @($valid))
            Assert-Equal ((Get-Content -LiteralPath $inventory | ConvertFrom-Json).Mode) 'TerminalServer' 'Inventory: terminal server with AdminOnly writes, mode TerminalServer'
            $type.GetField('terminalServerForTest', $flags).SetValue($instance, [Nullable[bool]]$false)
            # A link instead of the file: nothing is written through it.
            [IO.File]::Delete($inventory)
            $linkTarget = Join-Path $temp 'linktarget.txt'
            [IO.File]::WriteAllText($linkTarget, 'target')
            $linked = $true
            try { New-Item -ItemType SymbolicLink -Path $inventory -Target $linkTarget -ErrorAction Stop | Out-Null } catch { $linked = $false }
            if ($linked) {
                $write.Invoke($instance, @($valid))
                Assert-Equal ([IO.File]::ReadAllText($linkTarget)) 'target' 'Inventory: a link instead of the file is not followed'
                [IO.File]::Delete($inventory)
            } else { Write-Output 'SKIP inventory link test (no right to create a symbolic link)' }
            [IO.File]::Delete($linkTarget)
            # A junction instead of the folder Inventory (needs no special right): nothing is written below its target.
            [IO.Directory]::Delete((Join-Path $temp 'Inventory'), $true)
            $junctionTarget = Join-Path $temp 'junctiontarget'
            [void][IO.Directory]::CreateDirectory($junctionTarget)
            New-Item -ItemType Junction -Path (Join-Path $temp 'Inventory') -Target $junctionTarget | Out-Null
            $write.Invoke($instance, @($valid))
            Assert-Equal @([IO.Directory]::GetFiles($junctionTarget)).Count 0 'Inventory: a junction instead of the folder is not followed'
            [IO.Directory]::Delete((Join-Path $temp 'Inventory'))
            [IO.Directory]::Delete($junctionTarget, $true)
            [IO.File]::Delete("$temp\Tool_Config.xml")
        } finally { $instance.Dispose() }
    }
    # --- F26: the memory of the row is that of the SearchIndexer.exe of the service WSearch only (process ID from the Service Control
    # Manager, name SearchIndexer, session 0). A program a user names SearchIndexer.exe never counts. Mocks only: nothing is read. ---
    & {
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 4321 })
        $script:f26Processes = @(
            [pscustomobject]@{ Id = 4321; ProcessName = 'SearchIndexer'; SessionId = 0; PrivateMemorySize64 = [long](300MB) },
            [pscustomobject]@{ Id = 9876; ProcessName = 'SearchIndexer'; SessionId = 2; PrivateMemorySize64 = [long](6GB) },
            [pscustomobject]@{ Id = 5555; ProcessName = 'notepad'; SessionId = 0; PrivateMemorySize64 = [long](6GB) })
        $script:f26ServiceFails = $false; $script:f26PerfFilter = ''
        function Get-CimInstance { param($ClassName, $Filter, $ErrorAction)
            if ($ClassName -eq 'Win32_Service') {
                if ($Filter -ne "Name='WSearch'") { throw 'Mock: unexpected service filter' }
                if ($script:f26ServiceFails) { throw 'Mock: WMI denied' }
                return $script:f26Services
            }
            if ($ClassName -eq 'Win32_PerfFormattedData_PerfProc_Process') { $script:f26PerfFilter = "$Filter"; return @() }
            throw "Mock: unexpected class $ClassName"
        }
        function Get-Process { param([int]$Id = 0, [string]$Name = '', $ErrorAction)
            if ($Name) { throw 'Mock: a process must never be found by its name' }
            $found = @($script:f26Processes | Where-Object { $_.Id -eq $Id })
            if (-not $found.Count) { throw 'Mock: no such process' }
            return $found[0]
        }
        Assert-Equal (& $searchMemoryReader) ([long](300MB)) 'F26 SearchIndex: only the SearchIndexer.exe of WSearch is measured, not a larger SearchIndexer.exe of a user'
        Assert-Equal $script:f26PerfFilter 'IDProcess=4321' 'F26 SearchIndex: the private working set in the log is read for the process of WSearch'
        Assert-Equal ([int](Get-SelfXSearchIndexerProcess).Id) 4321 'F26 SearchIndex: the process of the row is the one the Service Control Manager names for WSearch'
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 9876 })
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: a process ID of WSearch that is a process in a user session does not count (unreadable)'
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 5555 })
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: a process ID of WSearch that is not SearchIndexer does not count (unreadable)'
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 0 })
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: WSearch without a process = unreadable, also while a SearchIndexer.exe of a user runs'
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 7777 })
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: a process of WSearch that is gone = unreadable'
        $script:f26Services = @()
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: no entry for WSearch = unreadable'
        $script:f26Services = @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 4321 }); $script:f26ServiceFails = $true
        Assert-Equal (& $searchMemoryReader) ([long]-1) 'F26 SearchIndex: the service cannot be read = unreadable (fail closed)'
        Assert-Equal ($null -eq (Get-SelfXSearchIndexerProcess)) $true 'F26 SearchIndex: no process when the service cannot be read'
    }
    # --- Row SearchIndex (Windows search): read only; every probe is replaced by a mock, nothing is loaded or changed. ---
    $script:sBuild = 26200; $script:sService = [pscustomobject]@{ Status = 'Running'; StartType = 'Automatic' }; $script:sBytes = [long](6GB)
    $script:sCatalog = [pscustomobject]@{ Available = $true; Hresult = 0; Status = 0; PausedReason = -1; ItemCount = 1000 }
    $script:sBattery = $false; $script:sLast = [pscustomobject]@{ State = 'None'; Time = $null }; $script:sFree = [double]50
    function Get-SelfXWindowsBuildNumber { $script:sBuild }
    function Get-SelfXSearchService { $script:sService }
    function Get-SelfXSearchIndexerMemory { $script:sBytes }
    function Get-SelfXSearchCatalogInfo { param([string]$Root) $script:sCatalog }
    function Test-SelfXOnBattery { $script:sBattery }
    function Get-SelfXSearchLastReset { $script:sLast }
    function Get-SelfXSearchIndexFreeGB { $script:sFree }
    function Get-SearchRow([string]$Attributes = '') {
        [xml]$cfg = "<HealthConfig><SearchIndex $Attributes /></HealthConfig>"
        return @(Get-SelfXSearchIndexHealth -Configuration $cfg.SelectSingleNode('/HealthConfig/SearchIndex') -Root $temp)
    }
    $script:productType = 'WinNT'
    $row = Get-SearchRow
    Assert-Equal "$($row[0].Status)/$($row[0].Reason)/$($row[0].Id)" 'Error/High/SearchIndex' 'SearchIndex: idle catalog with a high memory is an error'
    Assert-Equal "$($row[0].MemoryGB)" '6' 'SearchIndex: the memory is rounded to one digit'
    Assert-Equal ($row[0].Detail -match '[A-Za-z]:\\|\\\\|@') $false 'SearchIndex: the detail holds no path, user or address'
    $block = Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings (Read-SelfXSearchIndexSettings -Node $null)
    Assert-Equal "[$($block.Reason)]" '[]' 'SearchIndex: nothing blocks the repair when all requirements are met'
    $script:sBytes = [long](2GB)
    Assert-Equal (Get-SearchRow)[0].Status OK 'SearchIndex: idle catalog with a normal memory is OK'
    $script:sBytes = [long](4GB)
    Assert-Equal (Get-SearchRow)[0].Status Error 'SearchIndex: the threshold itself counts as high'
    Assert-Equal (Get-SearchRow 'MemoryThresholdGB="5"')[0].Status OK 'SearchIndex: MemoryThresholdGB moves the limit'
    $script:sBytes = [long](6GB)
    foreach ($status in 1, 2, 3, 4, 5) {
        $script:sCatalog.Status = $status
        $row = (Get-SearchRow)[0]
        Assert-Equal "$($row.Status)/$($row.Reason)/$($row.FixBlockedHint)" 'Pending/Busy/IndexBusy' "SearchIndex: catalog status $status with a high memory is Pending, repair blocked (IndexBusy)"
    }
    $script:sBytes = [long](2GB); $script:sCatalog.Status = 3
    Assert-Equal (Get-SearchRow)[0].Status OK 'SearchIndex: a busy catalog with a normal memory is OK'
    # Right after a rebuild by SelfX (valid LastResetUtc inside the cooldown) a busy catalog is Pending (IndexBusy), also with low memory.
    $script:sLast = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddMinutes(-10) }
    $row = (Get-SearchRow)[0]
    Assert-Equal "$($row.Status)/$($row.Reason)/$($row.FixBlockedHint)" 'Pending/Busy/IndexBusy' 'SearchIndex: after a rebuild a busy catalog is Pending (IndexBusy)'
    $script:sCatalog.Status = 2
    Assert-Equal (Get-SearchRow)[0].Status Pending 'SearchIndex: after a rebuild a recovering catalog is Pending'
    foreach ($status in 0, 1, 4, 5) {
        $script:sCatalog.Status = $status
        Assert-Equal (Get-SearchRow)[0].Status OK "SearchIndex: after a rebuild catalog status $status with a normal memory is OK (only 2 and 3 count as rebuild)"
    }
    $script:sCatalog.Status = 3
    $script:sLast = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-73) }
    Assert-Equal (Get-SearchRow)[0].Status OK 'SearchIndex: a rebuild older than the cooldown makes no Pending'
    Assert-Equal (Get-SearchRow 'CooldownHours="96"')[0].Status Pending 'SearchIndex: CooldownHours decides how long a rebuild counts as recent'
    $script:sLast = [pscustomobject]@{ State = 'Invalid'; Time = $null }
    Assert-Equal (Get-SearchRow)[0].Status OK 'SearchIndex: an invalid LastResetUtc makes no Pending (only a valid time is a reason)'
    $script:sLast = [pscustomobject]@{ State = 'None'; Time = $null }
    $script:sBytes = [long](6GB)
    foreach ($status in 6, -1, 7) {
        $script:sCatalog.Status = $status
        Assert-Equal (Get-SearchRow)[0].Status Unknown "SearchIndex: catalog status $status is not a measurement (Unknown)"
    }
    $script:sCatalog.Status = 0; $script:sCatalog.Hresult = -2147467259
    Assert-Equal (Get-SearchRow)[0].Status Unknown 'SearchIndex: a failed COM call is Unknown'
    $script:sCatalog.Hresult = 0
    $script:sCatalog = [pscustomobject]@{ Available = $false; Hresult = 0; Status = -1; PausedReason = -1; ItemCount = -1 }
    $row = (Get-SearchRow)[0]
    Assert-Equal "$($row.Status)/$($row.FixBlockedHint)" 'Error/Unavailable' 'SearchIndex: without the library a high memory is an error whose repair is not available'
    $script:sBytes = [long](2GB)
    Assert-Equal (Get-SearchRow)[0].Status Unknown 'SearchIndex: without the library and with a normal memory the row is Unknown'
    $script:sBytes = [long](6GB); $script:sCatalog = [pscustomobject]@{ Available = $true; Hresult = 0; Status = 0; PausedReason = -1; ItemCount = 1000 }
    $script:sBytes = [long]-1
    Assert-Equal (Get-SearchRow)[0].Status Unknown 'SearchIndex: an unreadable memory is Unknown'
    $script:sBytes = [long](6GB)
    # F26: the row with the real reader of the memory. A SearchIndexer.exe of a user with 6 GB leaves the row OK; the indexer of WSearch decides.
    & {
        $script:f26Processes = @(
            [pscustomobject]@{ Id = 4321; ProcessName = 'SearchIndexer'; SessionId = 0; PrivateMemorySize64 = [long](300MB) },
            [pscustomobject]@{ Id = 9876; ProcessName = 'SearchIndexer'; SessionId = 2; PrivateMemorySize64 = [long](6GB) })
        function Get-SelfXSearchIndexerMemory { & $searchMemoryReader }
        function Get-CimInstance { param($ClassName, $Filter, $ErrorAction)
            if ($ClassName -eq 'Win32_Service') { return @([pscustomobject]@{ Name = 'WSearch'; ProcessId = 4321 }) }
            if ($ClassName -eq 'Win32_PerfFormattedData_PerfProc_Process') { return @() }
            throw "Mock: unexpected class $ClassName"
        }
        function Get-Process { param([int]$Id = 0, [string]$Name = '', $ErrorAction)
            if ($Name) { throw 'Mock: a process must never be found by its name' }
            $found = @($script:f26Processes | Where-Object { $_.Id -eq $Id })
            if (-not $found.Count) { throw 'Mock: no such process' }
            return $found[0]
        }
        $row = (Get-SearchRow)[0]
        Assert-Equal "$($row.Status)/$($row.Reason)" 'OK/Normal' 'F26 SearchIndex: a SearchIndexer.exe of a user with 6 GB does not make the row an error'
        $script:f26Processes[0].PrivateMemorySize64 = [long](6GB)
        $row = (Get-SearchRow)[0]
        Assert-Equal "$($row.Status)/$($row.Reason)/$($row.MemoryGB)" 'Error/High/6' 'F26 SearchIndex: a high memory of the indexer of WSearch is still an error'
    }
    # No row.
    $script:productType = 'Server'; Assert-Equal (Get-SearchRow).Count 0 'SearchIndex: no row on a server'
    $script:productType = 'WinNT'; $script:sBuild = 22631; Assert-Equal (Get-SearchRow).Count 0 'SearchIndex: no row before Windows 11 25H2 (build 26200)'
    $script:sBuild = 0; Assert-Equal (Get-SearchRow).Count 0 'SearchIndex: no row when the build cannot be read'
    $script:sBuild = 26200
    Assert-Equal (Get-SearchRow 'Enabled="false"').Count 0 'SearchIndex: Enabled="false" switches the row off'
    $script:sService = $null; Assert-Equal (Get-SearchRow).Count 0 'SearchIndex: no row without the service WSearch'
    $script:sService = [pscustomobject]@{ Status = 'Stopped'; StartType = 'Disabled' }; Assert-Equal (Get-SearchRow).Count 0 'SearchIndex: no row while WSearch is disabled'
    $script:sService = [pscustomobject]@{ Status = 'Stopped'; StartType = 'Manual' }
    $row = (Get-SearchRow)[0]
    Assert-Equal "$($row.Status)/$($row.Reason)" 'Unknown/NotRunning' 'SearchIndex: a stopped WSearch is Unknown (SelfX never starts it)'
    $script:sService = [pscustomobject]@{ Status = 'Running'; StartType = 'Automatic' }
    # Invalid settings: Unknown without a repair, also for a disabled value that is not true/false.
    foreach ($bad in 'Enabled="yes"', 'MemoryThresholdGB="0"', 'MemoryThresholdGB="65"', 'MemoryThresholdGB="abc"', 'CooldownHours="23"', 'CooldownHours="721"', 'MinimumFreeGB="0"', 'MinimumFreeGB="1e1"') {
        $row = (Get-SearchRow $bad)[0]
        Assert-Equal "$($row.Status)/$($row.Reason)" 'Unknown/Invalid' "SearchIndex: invalid setting $bad is Unknown"
    }
    Assert-Equal ((Get-SearchRow 'MemoryThresholdGB="64" CooldownHours="720" MinimumFreeGB="100"')[0].Reason) 'Normal' 'SearchIndex: the upper limits of the settings are accepted'
    # Order of the blocks: V10 (Unavailable), V5 (IndexBusy), V6 (OnBattery), V7 (Cooldown), V8 (LowDisk).
    $settings = Read-SelfXSearchIndexSettings -Node $null
    $script:sBattery = $true; $script:sFree = [double]0; $script:sLast = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-1) }
    Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $false -CatalogStatus 0 -Settings $settings).Reason Unavailable 'FixBlock order: Unavailable first'
    Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 2 -Settings $settings).Reason IndexBusy 'FixBlock order: IndexBusy before OnBattery'
    Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings).Reason OnBattery 'FixBlock order: OnBattery before Cooldown'
    $script:sBattery = $false
    $block = Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings
    Assert-Equal $block.Reason Cooldown 'FixBlock order: Cooldown before LowDisk'
    Assert-Equal ($block.Until -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$') $true 'FixBlock: the end of the cooldown is an ISO 8601 UTC time'
    $script:sLast = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-73) }
    Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings).Reason LowDisk 'FixBlock: after the cooldown the free space decides'
    $script:sFree = [double]2; Assert-Equal "[$((Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings).Reason)]" '[]' 'FixBlock: the minimum free space itself is enough'
    $script:sFree = [double]-1; Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings).Reason LowDisk 'FixBlock: unreadable free space blocks (fail closed)'
    $script:sFree = [double]50
    $script:sLast = [pscustomobject]@{ State = 'Invalid'; Time = $null }
    Assert-Equal (Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus 0 -Settings $settings).Reason Cooldown 'FixBlock: an invalid LastResetUtc means cooldown'
    $script:sLast = [pscustomobject]@{ State = 'None'; Time = $null }
    # Through Get-SelfXHealth: FixBlocked only with an assigned repair; the internal hints are removed; Cooldown carries its end.
    $script:sCatalog = [pscustomobject]@{ Available = $true; Hresult = 0; Status = 0; PausedReason = -1; ItemCount = 1000 }
    $script:sBytes = [long](6GB); $script:sBattery = $false; $script:sFree = [double]50; $script:sLast = [pscustomobject]@{ State = 'None'; Time = $null }
    $shippedText = [IO.File]::ReadAllText("$sources\Health_Config.xml")
    # The shipped configuration has the repair; the copy without it shows that no block is set without a repair.
    $withFix = $shippedText
    $withoutFix = [regex]::Replace($shippedText, '<Remediation Id="SearchIndex"[^>]*/>', '')
    [IO.File]::WriteAllText("$temp\Health_Config.xml", $withFix)
    $row = @(Get-SelfXHealth -Root $temp -OnlyId SearchIndex)
    Assert-Equal "$($row.Count)/$($row[0].Remediation)/[$($row[0].FixBlocked)]" '1/SelfX_Search_ResetIndex.ps1/[]' 'SearchIndex via Get-SelfXHealth: the repair is offered when nothing blocks it'
    Assert-Equal ($null -eq $row[0].PSObject.Properties['FixBlockedHint']) $true 'SearchIndex via Get-SelfXHealth: the internal hint is removed from the row'
    $script:sBattery = $true
    $row = @(Get-SelfXHealth -Root $temp -OnlyId SearchIndex)
    Assert-Equal "$($row[0].Remediation)/$($row[0].FixBlocked)" 'SelfX_Search_ResetIndex.ps1/OnBattery' 'SearchIndex via Get-SelfXHealth: on battery the button is blocked'
    $script:sBattery = $false; $script:sLast = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-2) }
    $row = @(Get-SelfXHealth -Root $temp -OnlyId SearchIndex)
    Assert-Equal $row[0].FixBlocked Cooldown 'SearchIndex via Get-SelfXHealth: cooldown blocks'
    Assert-Equal ($row[0].FixBlockedUntil -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$') $true 'SearchIndex via Get-SelfXHealth: the cooldown carries its end'
    $script:sLast = [pscustomobject]@{ State = 'None'; Time = $null }; $script:sFree = [double]0.5
    Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId SearchIndex))[0].FixBlocked LowDisk 'SearchIndex via Get-SelfXHealth: too little free space blocks'
    $script:sFree = [double]50; $script:sCatalog.Status = 2
    $row = @(Get-SelfXHealth -Root $temp -OnlyId SearchIndex)
    Assert-Equal "$($row[0].Status)/$($row[0].FixBlocked)" 'Pending/IndexBusy' 'SearchIndex via Get-SelfXHealth: a busy catalog blocks'
    $script:sCatalog.Status = 0
    # Without an assigned repair no FixBlocked value is set (a button that does not exist is not blocked).
    [IO.File]::WriteAllText("$temp\Health_Config.xml", $withoutFix)
    $script:sBattery = $true
    $row = @(Get-SelfXHealth -Root $temp -OnlyId SearchIndex)
    Assert-Equal "[$($row[0].Remediation)]/[$($row[0].FixBlocked)]/[$($row[0].FixBlockedUntil)]" '[]/[]/[]' 'SearchIndex via Get-SelfXHealth: without an assigned repair nothing is blocked'
    $script:sBattery = $false
    # Other rows never carry a block.
    [IO.File]::WriteAllText("$temp\Health_Config.xml", $withFix)
    $script:serviceState = 'Stopped'
    $row = @(Get-SelfXHealth -Root $temp -OnlyId IME)
    Assert-Equal "[$($row[0].FixBlocked)]" '[]' 'Other rows have an empty FixBlocked'
    $script:serviceState = 'Running'
    # The shipped configuration has exactly one active repair of the row, with the attributes of the plan and never Settings.
    [xml]$shippedSearch = [IO.File]::ReadAllText("$sources\Health_Config.xml")
    $shippedRepair = @($shippedSearch.SelectNodes('/HealthConfig/Remediations/Remediation[@Id="SearchIndex"]'))
    Assert-Equal $shippedRepair.Count 1 'Shipped Health_Config.xml: one active SearchIndex repair'
    Assert-Equal ('{0}|{1}|{2}|{3}|{4}|{5}|{6}' -f $shippedRepair[0].GetAttribute('Script'), $shippedRepair[0].GetAttribute('When'), $shippedRepair[0].GetAttribute('TimeoutSeconds'),
        $shippedRepair[0].GetAttribute('OtherSessions'), $shippedRepair[0].GetAttribute('TerminalServer'), $shippedRepair[0].HasAttribute('Settings'), $shippedRepair[0].HasAttribute('UserScript')) `
        'SelfX_Search_ResetIndex.ps1|NotOK|240|Block|Hide|False|False' 'Shipped Health_Config.xml: SearchIndex repair as SYSTEM script, 240 s, OtherSessions Block, TerminalServer Hide, no Settings'
    Assert-Equal @($shippedSearch.SelectNodes('/HealthConfig/SearchIndex')).Count 1 'Shipped Health_Config.xml: SearchIndex element present'
    # ---- B22: plain texts of the device status (window) and "C::" --------------------------------------------------------------------
    # The service keeps writing the technical English detail (cache, log, support page). The window shows a sentence in the language of the
    # user (DetailText) built from it. The rows come from the real check functions with mocked sources, so a change of a check text breaks here.
    Copy-Item -LiteralPath "$sources\Health_Config.xml" -Destination "$temp\Health_Config.xml" -Force
    $b22Culture = [Threading.Thread]::CurrentThread.CurrentCulture
    function Use-PlainLanguage([string]$Name, [string]$Culture) {
        [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::GetCultureInfo($Culture)
        if ($Name -eq 'en') { $script:SelfXInfoText = $Script:SelfXInfoDefaultText.Clone() }
        else { $null = Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language $Name; $script:SelfXInfoText = Get-SelfXSystemInfoTexts }
    }
    function Get-PlainText($Result) { return "$(@(ConvertTo-SelfXHealthInfo @($Result))[0].DetailText)" }
    $plainTechnical = 'Protection=|Encryption=|Product=|Engine=|SignatureAgeDays|0x[0-9A-Fa-f]{8}|\{utc:|expected Running|app\(s\)|update\(s\)|::|Mode='
    function Assert-PlainText([string]$Text, [string]$Message) {
        Assert-Equal ($Text.Length -gt 5) $true "$Message (text is not empty)"
        Assert-Equal ($Text -match $plainTechnical) $false "$Message (no technical raw value in the text: $Text)"
    }
    function T([string]$Key) { return (Get-SelfXInfoText $Key @args) }

    # b) The drive is named once: the colon belongs to the drive letter (DeviceID, MountPoint), not to the detail format.
    $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })
    $script:volumes = @([pscustomobject]@{ VolumeType='OperatingSystem'; MountPoint='C:'; ProtectionStatus='Off'; VolumeStatus='FullyDecrypted' })
    [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
    $diskResult = Get-SelfXDiskHealth 90 20
    Assert-Equal $diskResult.Detail 'C: 80.0% used; 100.0 GB free' 'B22: the disk detail names the drive once (no "C::")'
    Assert-Equal (Get-SelfXBitLockerHealth).Detail 'C: Protection=Off; Encryption=FullyDecrypted' 'B22: the BitLocker detail names the drive once (no "C::")'
    Assert-Equal (Get-SelfXDiskHealth 90 20).Name 'C:' 'B22: the name of the row is still the drive'

    # B63: the log line of a row (SYSTEM log) names the drive once, in brackets; the detail and the name of the row do not change.
    Assert-Equal (Format-SelfXHealthLogLine $diskResult) 'Disk (C:): OK - C: 80.0% used; 100.0 GB free' 'B63: log line of the disk row names the drive in brackets'
    Assert-Equal (Format-SelfXHealthLogLine (Get-SelfXBitLockerHealth)) 'BitLocker (C:): Error - C: Protection=Off; Encryption=FullyDecrypted' 'B63: log line of the BitLocker row names the drive in brackets'
    Assert-Equal ((Format-SelfXHealthLogLine $diskResult) -match '::') $false 'B63: no "C::" in the log line of the disk row'
    Assert-Equal ((Format-SelfXHealthLogLine (Get-SelfXBitLockerHealth)) -match '::') $false 'B63: no "C::" in the log line of the BitLocker row'
    Assert-Equal (Format-SelfXHealthLogLine (New-SelfXHealthResult PendingReboot OK 'No restart pending.')) 'PendingReboot: OK - No restart pending.' 'B63: a row without a name has no brackets'
    Assert-Equal (Format-SelfXHealthLogLine (New-SelfXHealthResult Service OK 'Spooler : Running (expected Running)' 'Spooler')) 'Service (Spooler): OK - Spooler : Running (expected Running)' 'B63: a service row names the service in brackets'
    Assert-Equal (Format-SelfXHealthLogLine (New-SelfXHealthResult Service Error 'x' 'a)b')) 'Service (a)b): Error - x' 'B63: a name with a closing bracket is written as it is (no parsing of the line)'
    Assert-Equal (Format-SelfXHealthLogLine (New-SelfXHealthResult Service Error 'x' "a`r`nb$([char]0x2028)c")) 'Service (a??b?c): Error - x' 'a line break in a name (it can come from a request) does not reach the log'
    Assert-Equal (Get-SelfXHealthLogName ('n' * 500)).Length 67 'a long name is cut before it is logged'
    # A log of the Intune agent that another program holds: the read ends at its time limit or with an error, never the whole check.
    $heldText = Join-Path $temp 'held.log'
    [IO.File]::WriteAllText($heldText, 'text of the log')
    Assert-Equal (Read-SelfXTextLimited -Path $heldText) 'text of the log' 'Read-SelfXTextLimited: text of a file'
    $heldLock = [IO.File]::Open($heldText, 'Open', 'Read', 'None')
    try { $heldResult = 'read'; try { $null = Read-SelfXTextLimited -Path $heldText -Seconds 10 } catch { $heldResult = 'error' } } finally { $heldLock.Dispose() }
    Assert-Equal $heldResult 'error' 'Read-SelfXTextLimited: a file held without sharing is an error'
    Assert-Equal $diskResult.Detail 'C: 80.0% used; 100.0 GB free' 'B63: the detail of the row is unchanged by the log line'

    # The cache schema does not change: the service delivers no sentence of the window and no new field.
    $cacheRows = @(Get-SelfXHealth -Root $temp)
    Assert-Equal @($cacheRows | Where-Object { $_.PSObject.Properties['DetailText'] }).Count 0 'B22: the service rows (cache, STATUS, HEALTH) carry no DetailText'
    Assert-Equal ((ConvertTo-Json -InputObject $cacheRows -Depth 4 -Compress) -match 'DetailText|HealthText_') $false 'B22: the JSON of the service rows carries no plain text'
    Assert-Equal (@($cacheRows | Where-Object Id -eq Disk)[0].Detail -match '^[A-Z]: \d') $true 'B22: the disk detail in the cache is still the technical English text'

    foreach ($language in @(@('en', 'en-US'), @('de', 'de-DE'))) {
        Use-PlainLanguage $language[0] $language[1]
        $tag = "B22 $($language[0])"
        $isGerman = ($language[0] -eq 'de')
        $gb = $(if ($isGerman) { '100,0' } else { '100.0' })

        # Disk
        $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })
        $text = Get-PlainText (Get-SelfXDiskHealth 90 20)
        Assert-Equal $text (T 'HealthText_Disk_Ok' 'C:' '80' $gb) "$tag disk OK"
        Assert-PlainText $text "$tag disk OK"
        if (-not $isGerman) { Assert-Equal $text 'Drive C: is 80 % full, 100.0 GB are free.' "$tag disk OK: wording" }
        $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=2000GB; FreeSpace=1234.5GB })
        $text = Get-PlainText (Get-SelfXDiskHealth 90 20)
        Assert-Equal $text (T 'HealthText_Disk_Ok' 'C:' '38' $(if ($isGerman) { '1.234,5' } else { '1,234.5' })) "$tag disk OK with a thousands separator"
        $script:disks = @([pscustomobject]@{ DeviceID='D:'; Size=500GB; FreeSpace=5GB })
        $text = Get-PlainText (Get-SelfXDiskHealth 90 20)
        Assert-Equal $text (T 'HealthText_Disk_Full' 'D:' '99' $(if ($isGerman) { '5,0' } else { '5.0' })) "$tag disk full"
        $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=0; FreeSpace=0 })
        $text = Get-PlainText (Get-SelfXDiskHealth 90 20)
        Assert-Equal $text (T 'HealthText_Disk_Unreadable' 'C:') "$tag disk unreadable"
        Assert-PlainText $text "$tag disk unreadable"
        $script:disks = @([pscustomobject]@{ DeviceID='C:'; Size=500GB; FreeSpace=100GB })

        # BitLocker
        foreach ($case in @(@('On','FullyEncrypted','HealthText_BitLocker_On'), @('Off','FullyDecrypted','HealthText_BitLocker_Off'),
            @('Off','FullyEncrypted','HealthText_BitLocker_Suspended'), @('On','EncryptionInProgress','HealthText_BitLocker_Busy'),
            @('Off','DecryptionInProgress','HealthText_BitLocker_Busy'))) {
            $script:volumes = @([pscustomobject]@{ VolumeType='OperatingSystem'; MountPoint='C:'; ProtectionStatus=$case[0]; VolumeStatus=$case[1] })
            $text = Get-PlainText (Get-SelfXBitLockerHealth)
            Assert-Equal $text (T $case[2] 'C:') "$tag BitLocker $($case[0])/$($case[1])"
            Assert-PlainText $text "$tag BitLocker $($case[0])/$($case[1])"
        }
        $script:volumes = @([pscustomobject]@{ VolumeType='OperatingSystem'; MountPoint='C:'; ProtectionStatus='Off'; VolumeStatus='FullyDecrypted' })
        if (-not $isGerman) { Assert-Equal (Get-PlainText (Get-SelfXBitLockerHealth)) 'Drive C: is not encrypted.' "$tag BitLocker: wording" }
        $script:volumes = @()
        Assert-Equal (Get-PlainText (Get-SelfXBitLockerHealth)) (T 'HealthText_Unknown') "$tag BitLocker unavailable: neutral text"

        # Secure Boot certificates
        foreach ($case in @(@('Updated', 0, 'Updated'), @('NotStarted', 0, 'NotStarted'), @('InProgress', 0, 'InProgress'), @('InProgress', [uint32]2147942402, 'Failed'), @('NotStarted', 5, 'Failed'))) {
            $script:secureBootState = [pscustomobject]@{ Status = $case[0]; Error = $case[1]; ErrorEvent = 1795 }
            $text = Get-PlainText (Get-SelfXSecureBootHealth)
            Assert-Equal $text (T "HealthText_SecureBoot_$($case[2])") "$tag Secure Boot certificates $($case[0]) with error $($case[1])"
            Assert-PlainText $text "$tag Secure Boot certificates $($case[0]) with error $($case[1])"
        }
        $script:secureBootState = [pscustomobject]@{ Status = ''; Error = 0; ErrorEvent = 0 }
        Assert-Equal (Get-PlainText (Get-SelfXSecureBootHealth)) (T 'HealthText_Unknown') "$tag Secure Boot certificates without a state: neutral text"

        # Pending restart
        $script:restartBoot = [datetime]::SpecifyKind([datetime]'2026-11-20T08:00:00', [DateTimeKind]::Utc)
        $script:restartInstall = [datetime]'2026-11-19T07:38:45'
        $bootText = (ConvertTo-SelfXUserTime $script:restartBoot).ToString('g')
        $script:rebootMarkers = @()
        $text = Get-PlainText (Get-SelfXPendingRebootHealth)
        Assert-Equal $text (T 'HealthText_Reboot_None') "$tag restart: none pending"
        if (-not $isGerman) { Assert-Equal $text 'No restart needed.' "$tag restart: none, wording" }
        $script:rebootMarkers = @('Windows Update')
        $text = Get-PlainText (Get-SelfXPendingRebootHealth)
        Assert-Equal $text ((T 'HealthText_Reboot_Updates') + ' ' + (T 'HealthText_Reboot_LastRestart' $bootText)) "$tag restart: updates and last restart"
        Assert-PlainText $text "$tag restart: updates"
        $script:rebootMarkers = @('Windows Update (Audio driver, Chipset)', 'Computer rename', 'Component Based Servicing')
        $text = Get-PlainText (Get-SelfXPendingRebootHealth)
        Assert-Equal $text ((T 'HealthText_Reboot_Updates') + ' ' + (T 'HealthText_Reboot_Rename') + ' ' + (T 'HealthText_Reboot_Servicing') + ' ' + (T 'HealthText_Reboot_LastRestart' $bootText)) "$tag restart: three reasons, no update titles"
        $script:restartTimesFail = $true
        $script:rebootMarkers = @('Computer rename')
        Assert-Equal (Get-PlainText (Get-SelfXPendingRebootHealth)) (T 'HealthText_Reboot_Rename') "$tag restart: without times only the reason"
        $script:restartTimesFail = $false
        $script:rebootMarkers = @()

        # Updates
        $last = [datetime]::UtcNow.AddHours(-2)
        $last = [datetime]::new($last.Year, $last.Month, $last.Day, $last.Hour, $last.Minute, $last.Second, [DateTimeKind]::Utc)
        $lastText = (ConvertTo-SelfXUserTime $last).ToString('g')
        $script:wuaRebootTitles = @()
        $script:updateSearch = [pscustomobject]@{ Titles = @('Update A', 'Update B'); LastSearch = $last }
        $text = Get-PlainText (Get-SelfXUpdateHealth)
        Assert-Equal $text (T 'HealthText_Updates_Pending' '2') "$tag updates: two to install"
        Assert-PlainText $text "$tag updates: two to install"
        $script:wuaRebootTitles = @('Driver X')
        $text = Get-PlainText (Get-SelfXUpdateHealth)
        Assert-Equal $text ((T 'HealthText_Updates_Pending' '2') + ' ' + (T 'HealthText_Updates_WaitRestart' '1')) "$tag updates: two to install, one waits for the restart"
        $script:updateSearch = [pscustomobject]@{ Titles = @('Security Update (KB5143579)', 'Update B'); Updates = @([pscustomobject]@{ UpdateId = 'id-kb'; Title = 'Security Update (KB5143579)' }, [pscustomobject]@{ UpdateId = 'id-b'; Title = 'Update B' }); LastSearch = $last }
        $script:updateHistory = @(1, 2 | ForEach-Object { [pscustomobject]@{ UpdateId = 'id-kb'; Date = $last.AddHours(1 - $_); ResultCode = 4; HResult = -2146498529 } })
        $text = Get-PlainText (Get-SelfXUpdateHealth)
        Assert-Equal $text ((T 'HealthText_Updates_Failed' 'KB5143579' '2' $lastText '0x800F081F') + ' ' + (T 'HealthText_Updates_FailedHint') + ' ' + (T 'HealthText_Updates_Pending' '2') + ' ' + (T 'HealthText_Updates_WaitRestart' '1')) "$tag updates: an update that failed twice is named first"
        if (-not $isGerman) { Assert-Equal $text.StartsWith('KB5143579 could not be installed 2 times (last attempt: ') $true "$tag updates: failed, wording" }
        $script:updateHistory = @()
        $script:wuaRebootTitles = @()
        $script:updateSearch = [pscustomobject]@{ Titles = @(); LastSearch = $last }
        $text = Get-PlainText (Get-SelfXUpdateHealth)
        Assert-Equal $text (T 'HealthText_Updates_None' $lastText) "$tag updates: none"
        $script:updateSearch = [pscustomobject]@{ Titles = @(); LastSearch = [datetime]::UtcNow.AddDays(-40) }
        Assert-Equal (Get-PlainText (Get-SelfXUpdateHealth)) (T 'HealthText_Updates_Unknown') "$tag updates: last search too old"
        $script:updateFails = $true
        Assert-Equal (Get-PlainText (Get-SelfXUpdateHealth)) (T 'HealthText_Unknown') "$tag updates: source not readable gives the neutral text"
        $script:updateFails = $false

        # Defender
        $script:defender = [pscustomobject]@{ AMServiceEnabled=$true; AntivirusEnabled=$true; RealTimeProtectionEnabled=$true; DefenderSignaturesOutOfDate=$false; AntivirusSignatureAge=1; AMRunningMode='Normal'
            AntivirusSignatureVersion='1.419.123.0'; AntivirusSignatureLastUpdated=[datetime]::SpecifyKind([datetime]'2026-10-28 07:15', 'Utc').ToLocalTime(); AMProductVersion='4.18.25090.1'; AMEngineVersion='1.1.25090.3' }
        $updatedText = (ConvertTo-SelfXUserTime ([datetime]::SpecifyKind([datetime]'2026-10-28 07:15', 'Utc'))).ToString('g')
        $text = Get-PlainText (Get-SelfXDefenderHealth)
        Assert-Equal $text (T 'HealthText_Defender_OK' $updatedText) "$tag Defender OK"
        Assert-PlainText $text "$tag Defender OK"
        $script:defender.RealTimeProtectionEnabled = $false
        Assert-Equal (Get-PlainText (Get-SelfXDefenderHealth)) (T 'HealthText_Defender_NoRealTime') "$tag Defender: real-time protection off"
        $script:defender.RealTimeProtectionEnabled = $true
        $script:defender.AntivirusSignatureAge = 8
        Assert-Equal (Get-PlainText (Get-SelfXDefenderHealth)) (T 'HealthText_Defender_Stale') "$tag Defender: old signatures"
        $script:defender.AntivirusSignatureAge = 1
        $script:defender.AntivirusEnabled = $false
        $script:defender.RealTimeProtectionEnabled = $false
        Assert-Equal (Get-PlainText (Get-SelfXDefenderHealth)) ((T 'HealthText_Defender_Off') + ' ' + (T 'HealthText_Defender_NoRealTime')) "$tag Defender: two problems"
        $script:defender.AntivirusEnabled = $true
        $script:defender.RealTimeProtectionEnabled = $true
        $script:defenderMissing = $true
        Assert-Equal (Get-PlainText (Get-SelfXDefenderHealth)) (T 'HealthText_Unknown') "$tag Defender not readable: neutral text"
        $script:defenderMissing = $false

        # Services (IME and own services)
        $script:serviceState = 'Running'; $script:serviceMissing = $false
        Assert-Equal (Get-PlainText (Get-SelfXServiceHealth -Name IntuneManagementExtension -Id IME)) (T 'HealthText_Service_Running') "$tag IME service running"
        $script:serviceState = 'Stopped'
        Assert-Equal (Get-PlainText (Get-SelfXServiceHealth -Name IntuneManagementExtension -Id IME)) (T 'HealthText_Service_Stopped') "$tag IME service stopped"
        Assert-Equal (Get-PlainText (Get-SelfXServiceHealth -Name Spooler)) (T 'HealthText_Service_Stopped') "$tag own service stopped"
        Assert-Equal (Get-PlainText (Get-SelfXServiceHealth -Name Spooler -Expected Stopped)) (T 'HealthText_OK') "$tag stopped as expected: neutral OK text (no sentence for this case)"
        Assert-Equal (Get-PlainText ([pscustomobject]@{ Id='IME'; Name='IntuneManagementExtension'; Status='Error'; Detail="Cannot find any service with service name 'IntuneManagementExtension'."; Remediation='' })) (T 'HealthText_Service_NotFound') "$tag IME service missing"
        $script:serviceState = 'Running'

        # Company rules (output of Check-Compliance.ps1)
        $row = { param($Status, $Detail) [pscustomobject]@{ Id='Compliance'; Name=''; Status=$Status; Detail=$Detail; Remediation=''; DetailSource='Script' } }
        # A message of SelfX (exit code, error text) has no mark (B22-S).
        $rowOwn = { param($Status, $Detail) [pscustomobject]@{ Id='Compliance'; Name=''; Status=$Status; Detail=$Detail; Remediation='' } }
        Assert-Equal (Get-PlainText (& $row OK 'Local compliance criteria met: Intune enrollment, BitLocker. Authoritative status: Company Portal.')) (T 'HealthText_Compliance_Met') "$tag compliance met"
        $notMet = Get-PlainText (& $row Pending 'Not met: Intune enrollment (not enrolled); BitLocker (C: protection Off); Secure Boot (off); TPM (not ready); Firewall (off: Domain, Private); Defender (off: service); Defender signatures (out of date, 9 day(s) old); OS version (10.0.19045 is lower than 10.0.22631). Status in Intune: see Company Portal.')
        $parts = (T 'HealthText_Compliance_Enrollment'), (T 'HealthText_Compliance_BitLocker'), (T 'HealthText_Compliance_SecureBoot'), (T 'HealthText_Compliance_Tpm'), (T 'HealthText_Compliance_Firewall'), (T 'HealthText_Compliance_Defender'), (T 'HealthText_Compliance_Defender'), (T 'HealthText_Compliance_OsVersion')
        Assert-Equal $notMet (T 'HealthText_Compliance_NotMet' (($parts | Select-Object -Unique) -join ' ')) "$tag compliance not met: every known criterion in plain words"
        Assert-PlainText $notMet "$tag compliance not met"
        Assert-Equal (Get-PlainText (& $row Pending 'Not met: BitLocker (not readable: Access denied). Status in Intune: see Company Portal.')) (T 'HealthText_Compliance_Unreadable') "$tag compliance: a criterion that could not be read"
        Assert-Equal (Get-PlainText (& $row Unknown 'Intune evaluates compliance in the cloud; Windows stores no local compliance state. See the Company Portal, or configure the Compliance check in Health_Config.xml.')) (T 'HealthText_Compliance_NoCheck') "$tag compliance: no local check"
        Assert-Equal (Get-PlainText (& $row Pending 'Not met: Own rule (x). Status in Intune: see Company Portal.')) (T 'HealthText_Compliance_Unreadable') "$tag compliance: only unknown criteria give the sentence without a list"
        Assert-Equal (Get-PlainText (& $rowOwn Error 'Exit code: 3')) (T 'HealthText_Error') "$tag compliance: exit code only gives the neutral text"
        Assert-Equal (Get-PlainText (& $rowOwn Error 'Health script not found or not listed in SelfX.Config.json: Check-Own.ps1')) (T 'HealthText_Error') "$tag compliance: own error message gives the neutral text"
        Assert-Equal (Get-PlainText (& $row OK 'Own text of the company script')) 'Own text of the company script' "$tag compliance: the text of a script of the company is shown as written"

        # Company apps
        $script:reports = @()
        $script:downloads = @{}
        $appRow = Get-SelfXApplicationHealth -Configuration ([xml]'<Applications/>').DocumentElement
        Assert-Equal (Get-PlainText $appRow) (T 'HealthText_Apps_None') "$tag apps: no results yet"
        if (-not $isGerman) { Assert-Equal (Get-PlainText $appRow) 'No Intune apps on this device yet.' "$tag apps: no results, wording" }
        else { Assert-Equal (Get-PlainText $appRow) ('Noch keine Intune-Apps auf diesem Ger' + [char]0xE4 + 't.') "$tag apps: no results, wording" }
        $appOk = [pscustomobject]@{ Id='046f98d8-667e-4463-b776-d69d48a632d3'; Name='Teams'; State=1000; ErrorCode=0 }
        $appBad = [pscustomobject]@{ Id='146f98d8-667e-4463-b776-d69d48a632d3'; Name='Word'; State=5000; ErrorCode=-2147023293 }
        $script:reports = @($appOk, [pscustomobject]@{ Id='246f98d8-667e-4463-b776-d69d48a632d3'; Name='Excel'; State=1000; ErrorCode=0 })
        Assert-Equal (Get-PlainText (Get-SelfXApplicationHealth -Configuration ([xml]'<Applications/>').DocumentElement)) (T 'HealthText_Apps_AllOk' '2') "$tag apps: all installed"
        $script:reports = @($appOk, $appBad)
        $text = Get-PlainText (Get-SelfXApplicationHealth -Configuration ([xml]'<Applications/>').DocumentElement)
        Assert-Equal $text ((T 'HealthText_Apps_Failed' '1' '2') + ' ' + (T 'HealthText_Apps_Names' 'Word') + ' ' + (T 'AppError_80070643')) "$tag apps: one failed, the name and the explanation without the code"
        Assert-PlainText $text "$tag apps: one failed"
        $text = Get-PlainText ([pscustomobject]@{ Id='Applications'; Name=''; Status='Error'; Remediation=''
            Detail = '1 app(s) stalled in the download: Slow app (download stalled since {utc:2026-12-01T08:00:00Z}). 2 app(s) not installed yet or status unknown: A (state 2000); B (state 0).'
            Apps = @([pscustomobject]@{ Id='046f98d8-667e-4463-b776-d69d48a632d3'; Name='Slow app'; Problem='Stalled'; Code='' }) })
        Assert-Equal $text ((T 'HealthText_Apps_Stalled' '1') + ' ' + (T 'HealthText_Apps_Waiting' '2') + ' ' + (T 'HealthText_Apps_Names' 'Slow app') + ' ' + (T 'AppStalled_Note')) "$tag apps: stalled and waiting"
        $script:reports = @()

        # Windows search keeps its own sentence (Reason)
        $search = [pscustomobject]@{ Id='SearchIndex'; Name=''; Status='Pending'; Detail='x'; Reason='Busy'; MemoryGB=0.5; Remediation='' }
        Assert-Equal (Get-PlainText $search) (T 'Health_SearchIndex_Busy') "$tag Windows search: the sentence of the Reason"

        # Unknown values: a neutral sentence for the status, never the raw text
        foreach ($id in @('IME', 'Defender', 'Applications', 'Disk', 'BitLocker', 'SecureBoot', 'PendingReboot', 'Updates', 'SearchIndex', 'Service', 'Collection')) {
            foreach ($status in @('OK', 'Pending', 'Error', 'Unknown')) {
                $unknown = [pscustomobject]@{ Id=$id; Name=''; Status=$status; Detail='Something unexpected happened 0x80041234 (code 7)'; Remediation='' }
                $text = Get-PlainText $unknown
                Assert-Equal $text (T "HealthText_$status") "$tag ${id}/${status}: unknown value gives the neutral text"
                Assert-Equal $text.Contains('unexpected') $false "$tag ${id}/${status}: the raw text is not shown"
            }
        }
        # A check of the company: its own text is shown (it is written for the user), the messages of SelfX are not.
        Assert-Equal (Get-PlainText ([pscustomobject]@{ Id='Custom'; Name='VPN'; Status='Error'; Detail='VPN is not connected'; Remediation=''; DetailSource='Script' })) 'VPN is not connected' "$tag custom check: the text of the company"
        Assert-Equal (Get-PlainText ([pscustomobject]@{ Id='Custom'; Name='VPN'; Status='Error'; Detail='Exit code: 2'; Remediation='' })) (T 'HealthText_Error') "$tag custom check: exit code only gives the neutral text"
        Assert-Equal (Get-PlainText ([pscustomobject]@{ Id='Custom'; Name='VPN'; Status='Error'; Detail='Health check exceeded 30 seconds.'; Remediation='' })) (T 'HealthText_Error') "$tag custom check: timeout message gives the neutral text"
        # A status that is not in the fixed list is Unknown; no status property, an empty detail, nothing breaks.
        Assert-Equal (Get-PlainText ([pscustomobject]@{ Id='Disk'; Name='C:'; Status='Weird'; Detail=''; Remediation='' })) (T 'HealthText_Unknown') "$tag unknown status gives the neutral Unknown text"
        # The technical detail and the support page stay as they were (Value, Detail); only DetailText is new.
        $rawRow = @(ConvertTo-SelfXHealthInfo @([pscustomobject]@{ Id='Disk'; Name='C:'; Status='OK'; Detail='C: 80.0% used; 100.0 GB free'; Remediation='' }))[0]
        Assert-Equal $rawRow.Detail 'C: 80.0% used; 100.0 GB free' "$tag Detail keeps the technical text"
        Assert-Equal $rawRow.Value ((Get-SelfXInfoText 'Health_OK') + ' - C: 80.0% used; 100.0 GB free') "$tag Value (support page, export) keeps the technical text"
    }
    [Threading.Thread]::CurrentThread.CurrentCulture = $b22Culture

    # ---- B22-R: review fixes (company text, one app, old detail format, number formats, texts, wiring) -------------------------------
    # A row of a company check carries the mark of the service (DetailSource = 'Script') unless -Marked is $false (a message of SelfX).
    $rowOf = { param($Id, $Status, $Detail, [bool]$Marked = $true)
        $made = [pscustomobject]@{ Id=$Id; Name=''; Status=$Status; Detail=$Detail; Remediation='' }
        if ($Marked -and $Id -in @('Custom', 'Compliance')) { $made | Add-Member -NotePropertyName DetailSource -NotePropertyValue 'Script' }
        $made }
    $ellipsis = [string][char]0x2026

    # 5) ConvertTo-SelfXHealthNumber reads exactly one decimal digit after the last separator and takes every other separator as a group separator.
    foreach ($case in @(
            @('0.5', 0.5), @('12.3', 12.3), @('1,234.5', 1234.5), @('1.234,5', 1234.5), @("1'234.5", 1234.5), @(("1{0}234.5" -f [char]0x2019), 1234.5),
            @(("1{0}234{1}5" -f [char]0x066C, [char]0x066B), 1234.5), @(("1{0}234,5" -f [char]0x00A0), 1234.5), @(("1{0}234,5" -f [char]0x202F), 1234.5), @('1 234,5', 1234.5))) {
        Assert-Equal (ConvertTo-SelfXHealthNumber $case[0]) $case[1] "B22-R number: '$($case[0])' is read"
    }
    foreach ($text in @('', ' ', 'abc', '1.23', '.', ',', '1234', ([string][char]0x066B), '1x2.3', "'1.5", '1.5.', '1,,5', '-', '1.5e3')) {
        Assert-Equal ($null -eq (ConvertTo-SelfXHealthNumber $text)) $true "B22-R number: '$text' is not a number"
    }

    foreach ($language in @(@('en', 'en-US'), @('de', 'de-DE'))) {
        Use-PlainLanguage $language[0] $language[1]
        $tag = "B22-R $($language[0])"
        $isGerman = ($language[0] -eq 'de')

        # 2) Company rules and company checks: never the raw text of SelfX, never a path.
        $criteria = 'Intune enrollment (not enrolled); BitLocker (C: protection Off); Secure Boot (off); TPM (not ready); Firewall (off: Domain, Private); Defender (not readable: ' + ('x' * 260) + '); OS version (10.0.19045 is lower than 10.0.22631)'
        $cut = Get-SelfXHealthScriptText ('Not met: ' + $criteria + '. Status in Intune: see Company Portal.')
        Assert-Equal $cut.Length 400 "$tag compliance: the service keeps 400 characters of the output of the script"
        Assert-Equal $cut.Contains('Status in Intune') $false "$tag compliance: the cut output has lost its end"
        $text = Get-PlainText (& $rowOf 'Compliance' 'Pending' $cut)
        $known = ((T 'HealthText_Compliance_Enrollment'), (T 'HealthText_Compliance_BitLocker'), (T 'HealthText_Compliance_SecureBoot'), (T 'HealthText_Compliance_Tpm'), (T 'HealthText_Compliance_Firewall')) -join ' '
        Assert-Equal $text ((T 'HealthText_Compliance_NotMet' $known) + ' ' + (T 'HealthText_Compliance_Unreadable')) "$tag compliance: output cut by the service names the readable criteria"
        Assert-Equal ($text -cmatch 'Not met:|x{4}|Company Portal\.$') $false "$tag compliance: the cut output is not shown as written"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'OK' 'Local compliance criteria met: Intune enrollment, BitLocker, Secure Bo')) (T 'HealthText_Compliance_Met') "$tag compliance: met, cut"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'Pending' 'Not met: Own rule (x). Status in Intune: see Company Portal.')) (T 'HealthText_Compliance_Unreadable') "$tag compliance: only unknown criteria give the sentence without a list"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'Pending' 'Not met: TPM (not ready); Own rule (x). Status in Intune: see Company Portal.')) (T 'HealthText_Compliance_NotMet' (T 'HealthText_Compliance_Tpm')) "$tag compliance: known criteria are named, unknown ones are left out"

        $own = @('Invalid health script filename.', 'Health script not found or not listed in SelfX.Config.json: Check-Own.ps1', 'Health script reparse points are not allowed.',
            'TimeoutSeconds must be between 1 and 30.', 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).',
            'Health check timeout; failed to terminate process 4711.', 'Health check exceeded 30 seconds.', 'Exit code: 3', 'The code folder of SelfX is not known.',
            "'x.xml' is outside the configuration folder.", "'x.ps1' is not a configuration file of SelfX.")
        foreach ($id in @('Custom', 'Compliance')) {
            foreach ($message in $own) {
                Assert-Equal (Get-PlainText (& $rowOf $id 'Error' $message $false)) (T 'HealthText_Error') "$tag ${id}: own message gives the neutral sentence ($message)"
            }
            foreach ($message in @("Access to the path 'C:\ProgramData\SelfXService\Config\HealthChecks\x.ps1' is denied.", '\\fileserver\share\log.txt could not be read', "Cannot find path 'D:\Tools\check.ps1' because it does not exist.")) {
                Assert-Equal (Get-PlainText (& $rowOf $id 'Error' $message)) (T 'HealthText_Error') "$tag ${id}: a text with a path gives the neutral sentence ($message)"
            }
            Assert-Equal (Get-PlainText (& $rowOf $id 'OK' 'Last backup: D:\Backup\2026-12-01')) (T 'HealthText_OK') "$tag ${id}: a text with a path gives the neutral sentence also when OK"
            Assert-Equal (Get-PlainText (& $rowOf $id 'Error' 'Cannot reach the file server')) 'Cannot reach the file server' "$tag ${id}: a text of the company that starts with Cannot is shown"
            Assert-Equal (Get-PlainText (& $rowOf $id 'Error' 'Health check of the company failed: VPN is down')) 'Health check of the company failed: VPN is down' "$tag ${id}: a text of the company that starts like a message of SelfX is shown"
        }

        # 7a) Company text: the time markers are replaced before the text is shortened; the cut ends with an ellipsis.
        $long = ('x' * 285) + ' {utc:2026-11-20T08:00:00Z} ' + ('y' * 220)
        $text = Get-PlainText (& $rowOf 'Custom' 'Error' $long)
        $timeText = (ConvertTo-SelfXUserTime ([datetime]::SpecifyKind([datetime]'2026-11-20T08:00:00', [DateTimeKind]::Utc))).ToString('g')
        Assert-Equal $text.Contains('{utc') $false "$tag company text: no cut time marker"
        Assert-Equal $text.Contains($timeText) $true "$tag company text: the time is in the language of the user"
        Assert-Equal $text.EndsWith($ellipsis) $true "$tag company text: a shortened text ends with an ellipsis"
        Assert-Equal $text.Length ($Script:SelfXCompanyTextLimit + 1) "$tag company text: the limit is the named constant"
        Assert-Equal $Script:SelfXCompanyTextLimit 400 "$tag company text: the limit is the one of the service"
        Assert-Equal (Get-PlainText (& $rowOf 'Custom' 'OK' ('z' * 400))).Length 400 "$tag company text: 400 characters are shown whole"

        # 3) One app: the text has no singular/plural problem.
        $one = Get-SelfXInfoText 'HealthText_Apps_AllOk' '1'
        $two = Get-SelfXInfoText 'HealthText_Apps_AllOk' '2'
        if ($isGerman) { Assert-Equal $one 'Installierte Apps: 1. Alle sind in Ordnung.' "$tag apps: one app"; Assert-Equal $two 'Installierte Apps: 2. Alle sind in Ordnung.' "$tag apps: two apps" }
        else { Assert-Equal $one 'Installed apps: 1. All are in order.' "$tag apps: one app"; Assert-Equal $two 'Installed apps: 2. All are in order.' "$tag apps: two apps" }
        $script:reports = @([pscustomobject]@{ Id='046f98d8-667e-4463-b776-d69d48a632d3'; Name='Teams'; State=1000; ErrorCode=0 })
        Assert-Equal (Get-PlainText (Get-SelfXApplicationHealth -Configuration ([xml]'<Applications/>').DocumentElement)) $one "$tag apps: the row with one installed app"
        $script:reports = @()

        # 7b) The list of names ends with an ellipsis when apps are missing in it (apps of a script have no ID and are not in Apps).
        $text = Get-PlainText ([pscustomobject]@{ Id='Applications'; Name=''; Status='Error'; Remediation=''
            Detail = '2 of 3 app(s) could not be installed: Word (error 0x80070643); Own app (Exit code: 1).'
            Apps = @([pscustomobject]@{ Id='146f98d8-667e-4463-b776-d69d48a632d3'; Name='Word'; Problem='Failed'; Code='0x80070643' }) })
        Assert-Equal $text ((T 'HealthText_Apps_Failed' '2' '3') + ' ' + (T 'HealthText_Apps_Names' ('Word, ' + $ellipsis)) + ' ' + (T 'AppError_80070643')) "$tag apps: a name that is missing in the list ends the list with an ellipsis"

        # 4) The old detail of the cache ("C::") gives the same sentence as the new one.
        foreach ($status in @('OK', 'Error')) {
            $old = Get-PlainText (& $rowOf 'Disk' $status 'C:: 43.6% used; 100.0 GB free')
            Assert-Equal $old (Get-PlainText (& $rowOf 'Disk' $status 'C: 43.6% used; 100.0 GB free')) "$tag old detail: disk $status"
            Assert-Equal $old.Contains('::') $false "$tag old detail: disk $status names the drive once"
        }
        foreach ($state in @(@('On', 'FullyEncrypted'), @('Off', 'FullyDecrypted'), @('Off', 'FullyEncrypted'), @('On', 'EncryptionInProgress'))) {
            $old = Get-PlainText (& $rowOf 'BitLocker' 'Error' "C:: Protection=$($state[0]); Encryption=$($state[1])")
            Assert-Equal $old (Get-PlainText (& $rowOf 'BitLocker' 'Error' "C: Protection=$($state[0]); Encryption=$($state[1])")) "$tag old detail: BitLocker $($state -join '/')"
            Assert-Equal $old.Contains('::') $false "$tag old detail: BitLocker $($state -join '/') names the drive once"
        }
        Assert-Equal (Get-PlainText (& $rowOf 'Disk' 'Unknown' 'Cannot read capacity: C:')) (T 'HealthText_Disk_Unreadable' 'C:') "$tag disk unreadable keeps its drive"

        # 5) The detail of the service in the culture of its system (SYSTEM): the same sentence in every culture.
        foreach ($name in @('en-US', 'de-DE', 'de-CH', 'de-LI', 'fa-IR', 'fr-FR', 'fr-CH', 'it-CH', 'ru-RU', 'hi-IN', 'ar-SA', 'pt-BR', 'sv-SE')) {
            try { $service = [Globalization.CultureInfo]::GetCultureInfo($name) } catch { continue }
            $detail = [string]::Format($service, '{0} {1:N1}% used; {2:N1} GB free', 'C:', 43.6, 1234.5)
            Assert-Equal (Get-PlainText (& $rowOf 'Disk' 'OK' $detail)) (T 'HealthText_Disk_Ok' 'C:' '44' (1234.5).ToString('N1')) "$tag service culture ${name}: disk '$detail'"
        }

        # 6) Texts.
        if ($isGerman) { Assert-Equal (T 'HealthText_Service_Stopped') ('Der Dienst l' + [char]0xE4 + 'uft nicht.') "$tag service stopped: wording" }
        else { Assert-Equal (T 'HealthText_Service_Stopped') 'The service is not running.' "$tag service stopped: wording" }
        foreach ($key in @('HealthText_Defender_OK', 'HealthText_Defender_Off', 'HealthText_Compliance_Defender')) {
            Assert-Equal ((T $key 'x') -like '*Microsoft Defender*') $true "$tag $key names Microsoft Defender"
            Assert-Equal ((T $key 'x') -like '*Windows Defender*') $false "$tag $key does not name Windows Defender"
        }

        # 8) The choice of the text on the card and in the tray notice (functions of SystemInfo.ps1).
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ DetailText='A'; Detail='B'; Value='C' })) 'A' "$tag card: DetailText first"
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ DetailText=''; Detail='B'; Value='C' })) 'B' "$tag card: Detail when there is no DetailText"
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ Detail='B'; Value='C' })) 'B' "$tag card: Detail when the property DetailText is missing"
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ DetailText=''; Detail=''; Value='C' })) 'C' "$tag card: Value last"
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ Status='OK' })) '' "$tag card: nothing gives an empty text"
        Assert-Equal (Get-SelfXTrayNoticeDetail ([pscustomobject]@{ DetailText='A'; Detail='B' })) 'A' "$tag tray: DetailText first"
        Assert-Equal (Get-SelfXTrayNoticeDetail ([pscustomobject]@{ Detail='B' })) 'B' "$tag tray: Detail when there is no DetailText"
        $trayLong = Get-SelfXTrayNoticeDetail ([pscustomobject]@{ DetailText = ('a' * 200); Detail='B' })
        Assert-Equal $trayLong (('a' * 177) + '...') "$tag tray: 180 characters at most"
        Assert-Equal (Get-SelfXTrayNoticeDetail ([pscustomobject]@{ DetailText = ('a' * 180) })).Length 180 "$tag tray: 180 characters stay whole"
        # Review B22-R: more paths, a cut inside "(not readable", a cap on every card text, no split of a surrogate pair.
        foreach ($message in @('//fileserver/share/x.log', '%ProgramData%\SelfXService\x.log', 'Backup copied to \\nas\backup')) {
            Assert-Equal (Get-PlainText (& $rowOf 'Custom' 'OK' $message)) (T 'HealthText_OK') "$tag path-like text gives the neutral sentence ($message)"
        }
        Assert-Equal (Get-PlainText (& $rowOf 'Custom' 'OK' 'Report: https://intranet.example/status')) 'Report: https://intranet.example/status' "$tag a web address is no path"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'Pending' 'Not met: BitLocker (not rea')) (T 'HealthText_Compliance_Unreadable') "$tag compliance: cut inside (not readable is unreadable, not not met"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'Pending' 'Not met: TPM (not ready); BitLocker (')) ((T 'HealthText_Compliance_NotMet' (T 'HealthText_Compliance_Tpm')) + ' ' + (T 'HealthText_Compliance_Unreadable')) "$tag compliance: cut right after the bracket is unreadable"
        Assert-Equal (Get-PlainText (& $rowOf 'Compliance' 'Pending' ('Not met: ' + ('Firewall (; ' * 30000)))).Length ((T 'HealthText_Compliance_NotMet' (T 'HealthText_Compliance_Firewall')).Length) "$tag compliance: a very long text is read only up to its first 1000 characters"
        Assert-Equal (Get-SelfXStatusCardDetail ([pscustomobject]@{ Detail = ('a' * 2000) })).Length 1000 "$tag card: the fallback to the raw detail is capped"
        Assert-Equal (Get-SelfXStatusCardDetail $null) '' "$tag card: no row gives an empty text"
        Assert-Equal (Get-SelfXTrayNoticeDetail $null) '' "$tag tray: no row gives an empty text"
        Assert-Equal (Get-SelfXTrayNoticeDetail ([pscustomobject]@{ Detail = 'abcdefgh' }) 2) 'a...' "$tag tray: a tiny limit does not throw"
        $emoji = [char]::ConvertFromUtf32(0x1F600)
        $pairText = Get-PlainText (& $rowOf 'Custom' 'Error' (('x' * 399) + $emoji + ('y' * 10)))
        Assert-Equal $pairText (('x' * 399) + $ellipsis) "$tag company text: a surrogate pair is not split"
        $trayPair = Get-SelfXTrayNoticeDetail ([pscustomobject]@{ DetailText = (('x' * 176) + $emoji + ('y' * 10)) })
        Assert-Equal $trayPair (('x' * 176) + '...') "$tag tray: a surrogate pair is not split"

        # B22-S: company text is shown only with the mark DetailSource = 'Script'; without it, or with another value, the sentence is neutral.
        foreach ($id in @('Custom', 'Compliance')) {
            Assert-Equal (Get-PlainText (& $rowOf $id 'Error' 'VPN is not connected' $false)) (T 'HealthText_Error') "$tag ${id}: a text without the mark is not shown"
            Assert-Equal (Get-PlainText (& $rowOf $id 'OK' 'All fine' $false)) (T 'HealthText_OK') "$tag ${id}: a text without the mark gives the neutral sentence also when OK"
            foreach ($value in @('script', 'SCRIPT', 'Script ', '', 'Selfx', $null, 1)) {
                $other = & $rowOf $id 'Error' 'VPN is not connected' $false
                $other | Add-Member -NotePropertyName DetailSource -NotePropertyValue $value
                Assert-Equal (Get-PlainText $other) (T 'HealthText_Error') "$tag ${id}: the value '$value' is not the mark"
            }
            Assert-Equal (Get-PlainText (& $rowOf $id 'Error' 'VPN is not connected')) 'VPN is not connected' "$tag ${id}: a text with the mark is shown"
        }
        # The mark on another row changes nothing: the detail of SelfX is read by its patterns and never shown as written.
        $markedDisk = & $rowOf 'Disk' 'Error' 'unexpected text'
        $markedDisk | Add-Member -NotePropertyName DetailSource -NotePropertyValue 'Script'
        Assert-Equal (Get-PlainText $markedDisk) (T 'HealthText_Error') "$tag a mark on another row shows no text as written"
    }
    [Threading.Thread]::CurrentThread.CurrentCulture = $b22Culture
    $windowSourceR = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal $windowSourceR.Contains('$Card_Detail = Get-SelfXStatusCardDetail $_') $true 'B22-R: the status cards take their text from Get-SelfXStatusCardDetail'
    Assert-Equal ([IO.File]::ReadAllText("$sources\SelfX_Tray.ps1")).Contains('$Detail = Get-SelfXTrayNoticeDetail $New[0]') $true 'B22-R: the tray notice takes its text from Get-SelfXTrayNoticeDetail'
    # The names of the products in the 24 language files: Microsoft Defender, as in the other texts.
    foreach ($file in (Get-ChildItem "$sources\Languages" -Filter '*.xml')) {
        $languageFile = [xml][IO.File]::ReadAllText($file.FullName)
        foreach ($key in @('HealthText_Defender_OK', 'HealthText_Defender_Off', 'HealthText_Compliance_Defender')) {
            Assert-Equal ("$($languageFile.SelfX_Language.SystemInfo.$key)" -like '*Windows Defender*') $false "B22-R $($file.BaseName): $key names Microsoft Defender"
        }
    }

    # B22-S: the service marks the text of a health script; the client checks the mark; the cache keeps it.
    $script:timeout = $false
    $script:exitCode = 0
    $script:checkOutput = 'Own text of the script'
    $marked = Get-SelfXCustomHealth $custom.DocumentElement $temp
    Assert-Equal $marked.DetailSource 'Script' 'B22-S: the line of a script is marked'
    Assert-Equal $marked.Detail 'Own text of the script' 'B22-S: the marked row keeps the text'
    $script:exitCode = 1
    Assert-Equal (Get-SelfXCustomHealth $custom.DocumentElement $temp Compliance -FailStatus Pending).DetailSource 'Script' 'B22-S: the line of a compliance script is marked'
    $script:checkOutput = ''
    foreach ($code in @(0, 1, 3)) {
        $script:exitCode = $code
        $plainRow = Get-SelfXCustomHealth $custom.DocumentElement $temp
        Assert-Equal $plainRow.Detail "Exit code: $code" "B22-S: without output the detail is the exit code ($code)"
        Assert-Equal ($null -eq $plainRow.PSObject.Properties['DetailSource']) $true "B22-S: the exit code text is not marked ($code)"
    }
    $script:exitCode = 0
    [xml]$badCheck = '<Check Name="Bad" Script="..\x.ps1" TimeoutSeconds="1"/>'
    $errorRow = Get-SelfXCustomHealth $badCheck.DocumentElement $temp
    Assert-Equal $errorRow.Status 'Error' 'B22-S: an invalid script name is an error'
    Assert-Equal ($null -eq $errorRow.PSObject.Properties['DetailSource']) $true 'B22-S: an error text of SelfX is not marked'
    $script:timeout = $true
    Assert-Equal ($null -eq (Get-SelfXCustomHealth $custom.DocumentElement $temp).PSObject.Properties['DetailSource']) $true 'B22-S: the text of a failed run is not marked'
    $script:timeout = $false
    foreach ($made in @((New-SelfXHealthResult Disk OK 'C: 10.0% used; 90.0 GB free' 'C:'), (New-SelfXHealthResult Custom OK 'x' 'n'))) {
        Assert-Equal ($null -eq $made.PSObject.Properties['DetailSource']) $true "B22-S: New-SelfXHealthResult marks nothing by itself ($($made.Id))"
    }
    $roundMarked = @(ConvertFrom-SelfXHealthJson -Json (ConvertTo-Json -InputObject @($marked) -Depth 4 -Compress))
    Assert-Equal $roundMarked[0].DetailSource 'Script' 'B22-S: the client accepts the mark on Custom'
    Assert-Equal @(ConvertFrom-SelfXHealthJson -Json '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"Not met: TPM (not ready)","DetailSource":"Script"}]')[0].DetailSource 'Script' 'B22-S: the client accepts the mark on Compliance'
    foreach ($bad in @(
            '[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"x","DetailSource":"Script"}]',
            '[{"Id":"Defender","Name":"","Status":"OK","Detail":"x","DetailSource":"Script"}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":"script"}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":"SCRIPT"}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":""}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":null}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":"Selfx"}]',
            '[{"Id":"Compliance","Name":"","Status":"OK","Detail":"x","DetailSource":1}]',
            '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","DetailSource":["Script"]}]')) {
        Assert-Throws { ConvertFrom-SelfXHealthJson -Json $bad } "B22-S: the client rejects $bad"
    }
    # A single check that is stored later does not remove the mark of the other rows.
    $cachePath = Join-Path $temp 'b22s-cache.json'
    Update-SelfXHealthCache -Path $cachePath -Results @($marked, (New-SelfXHealthResult Disk OK 'C: 10.0% used; 90.0 GB free' 'C:'))
    Update-SelfXHealthCache -Path $cachePath -Results @(New-SelfXHealthResult Disk OK 'C: 11.0% used; 89.0 GB free' 'C:') -OnlyId Disk -OnlyName 'C:'
    $cachedRows = @(ConvertFrom-SelfXHealthJson -Json ([IO.File]::ReadAllText($cachePath)))
    Assert-Equal $cachedRows.Count 2 'B22-S: the cache keeps both rows'
    Assert-Equal $cachedRows[0].DetailSource 'Script' 'B22-S: the cache keeps the mark of the other row'
    Assert-Equal ($null -eq $cachedRows[1].PSObject.Properties['DetailSource']) $true 'B22-S: the row of SelfX stays without a mark'
    [IO.File]::Delete($cachePath)
    # Source contract: one place sets the mark, the window no longer guesses by a list of messages.
    $healthSourceS = [IO.File]::ReadAllText("$sources\HealthStatus.ps1")
    Assert-Equal ([regex]::Matches($healthSourceS, '-FromScript:\$fromScript').Count) 1 'B22-S: only Get-SelfXCustomHealth passes -FromScript'
    Assert-Equal ([regex]::Matches($healthSourceS, "-NotePropertyValue 'Script'").Count) 1 'B22-S: one place writes the value Script'
    Assert-Equal ([IO.File]::ReadAllText("$sources\SystemInfo.ps1")).Contains('SelfXOwnHealthMessage') $false 'B22-S: the list of SelfX messages is gone from the window'

    # B23: the repair "load virus signatures" of the compliance row is offered only when a cause lies in its area (Remediation Causes).
    # Check-Compliance.ps1 writes its causes as one line "SELFX-CAUSES: <ids>" before the result line; HealthStatus.ps1 reads only that
    # line, only for the row Compliance and only with fixed ids. The ids grant nothing: they only decide which button the window shows.
    & {
        $fix = 'SelfX_Defender_UpdateSignature.ps1'
        $notMetLine = 'Not met: x (y). Status in Intune: see Company Portal.'
        [xml]$b23 = [IO.File]::ReadAllText("$sources\Health_Config.xml")
        $b23Node = $b23.SelectSingleNode("/HealthConfig/Remediations/Remediation[@Id='Compliance']")
        Assert-Equal "$($b23Node.GetAttribute('Causes'))" 'Signatures' 'B23: the shipped repair of the compliance row names its cause (Causes="Signatures")'
        Assert-Equal "$($b23Node.GetAttribute('Script'))" $fix 'B23: the shipped repair of the compliance row is the signature update'
        $b23.Save("$temp\Health_Config.xml")
        $script:checkMissing = $false; $script:reparse = $false; $script:timeout = $false
        $script:exitCode = 1
        # Causes (marker line) -> repair offered. $null = no marker line (script of an older version or of the company).
        $cases = @(
            @('Enrollment', '', 'not enrolled'),
            @('BitLocker', '', 'BitLocker off'),
            @('SecureBoot', '', 'Secure Boot off'),
            @('Tpm', '', 'TPM not ready'),
            @('Firewall', '', 'firewall off'),
            @('Defender', '', 'Defender off'),
            @('OsVersion', '', 'Windows too old'),
            @('Unreadable', '', 'a criterion could not be read'),
            @('Signatures', $fix, 'signatures out of date'),
            @('Enrollment,BitLocker', '', 'not enrolled and BitLocker off (the finding B23)'),
            @('Enrollment,BitLocker,SecureBoot,Tpm,Firewall,Defender,OsVersion', '', 'every cause except the signatures'),
            @('Enrollment,Signatures', $fix, 'several causes, one of them the signatures'),
            @('Enrollment,BitLocker,Signatures', $fix, 'several causes with the signatures'),
            @('Signatures,Unreadable', $fix, 'signatures and an unreadable criterion'),
            @($null, '', 'no marker line (fail closed)'),
            @('signatures', '', 'wrong case is not an id'),
            @('Foo,Signatures', '', 'an unknown id makes the whole line invalid'),
            @('Signatures;Enrollment', '', 'a wrong separator makes the line invalid'),
            @('Signatures, Enrollment', '', 'a space in the list makes the line invalid'),
            @('Enrollment,Enrollment,Enrollment,Enrollment,Enrollment,Enrollment,Enrollment,Enrollment,Enrollment,Enrollment', '', 'more than nine ids make the line invalid'))
        foreach ($case in $cases) {
            $script:checkOutput = $(if ($null -eq $case[0]) { $notMetLine } else { "SELFX-CAUSES: $($case[0])`r`n$notMetLine" })
            $row = @(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0]
            Assert-Equal $row.Id 'Compliance' "B23: collection works ($($case[2]))"
            Assert-Equal $row.Remediation $case[1] "B23: repair offered or not: $($case[2])"
            Assert-Equal $row.Detail $notMetLine "B23: the marker line is not the detail ($($case[2]))"
        }
        # Causes of the row: only valid ids, canonical text, only on the row Compliance, never when the line is invalid.
        $script:checkOutput = "SELFX-CAUSES: Enrollment,Signatures`r`n$notMetLine"
        $row = @(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0]
        Assert-Equal (@($row.Causes) -join ',') 'Enrollment,Signatures' 'B23: the row carries its causes'
        Assert-Equal ((ConvertTo-Json -InputObject @($row) -Depth 4 -Compress) -match '"Causes":\["Enrollment","Signatures"\]') $true 'B23: the cache keeps the causes as a list'
        $script:checkOutput = "SELFX-CAUSES: Signatures`r`n$notMetLine"
        $row = @(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0]
        Assert-Equal ((ConvertTo-Json -InputObject @($row) -Depth 4 -Compress) -match '"Causes":\["Signatures"\]') $true 'B23: one cause stays a list in the cache'
        foreach ($noCauses in @($notMetLine, "SELFX-CAUSES: Foo`r`n$notMetLine")) {
            $script:checkOutput = $noCauses
            $row = @(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0]
            Assert-Equal ($null -eq $row.PSObject.Properties['Causes']) $true 'B23: no valid line, no field Causes (the cache schema of an older version stays)'
        }
        # Status OK: no repair, the old When="NotOK" rule still holds.
        $script:exitCode = 0
        $script:checkOutput = "SELFX-CAUSES: Signatures`r`nLocal compliance criteria met: Intune enrollment. Authoritative status: Company Portal."
        $row = @(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0]
        Assert-Equal "$($row.Status)/$($row.Remediation)" 'OK/' 'B23: OK offers no repair'
        $script:exitCode = 1
        # Other rows never get the field, whatever their script writes.
        [xml]$customRow = '<Check Name="Mock check" Script="Check-Mock.ps1" TimeoutSeconds="1"/>'
        $script:checkOutput = "SELFX-CAUSES: Signatures`r`nOwn text"
        $own = Get-SelfXCustomHealth $customRow.DocumentElement $temp
        Assert-Equal ($null -eq $own.PSObject.Properties['Causes']) $true 'B23: a custom check gets no field Causes'
        Assert-Equal $own.Detail 'Own text' 'B23: the marker line is never the detail of a custom check'
        # A company without the attribute keeps the old behaviour (every cause offers the repair); the attribute is checked strictly.
        $b23Node.RemoveAttribute('Causes')
        $b23.Save("$temp\Health_Config.xml")
        $script:checkOutput = "SELFX-CAUSES: Enrollment`r`n$notMetLine"
        Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0].Remediation) $fix 'B23: without the attribute Causes the repair is offered for every cause'
        $script:checkOutput = $notMetLine
        Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0].Remediation) $fix 'B23: without the attribute Causes the repair is offered without a marker line'
        foreach ($badValue in @('', 'Foo', 'Signatures,Foo', 'signatures', 'Signatures, Enrollment', 'Signatures;Enrollment', 'Unreadable', 'Signatures,Signatures')) {
            $b23Node.SetAttribute('Causes', $badValue)
            $b23.Save("$temp\Health_Config.xml")
            Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0].Id) 'Collection' "B23: Causes='$badValue' is rejected (fail closed)"
        }
        $b23Node.SetAttribute('Causes', 'Signatures')
        $b23Node.SetAttribute('Settings', 'windowsupdate-action')
        $b23.Save("$temp\Health_Config.xml")
        Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Compliance)[0].Id) 'Collection' 'B23: Causes together with Settings is rejected'
        $b23Node.RemoveAttribute('Settings')
        $diskNode = $b23.CreateElement('Remediation')
        $diskNode.SetAttribute('Id', 'Disk'); $diskNode.SetAttribute('Script', 'SelfX_Device_FreeSpace.ps1'); $diskNode.SetAttribute('Causes', 'Signatures')
        [void]$b23.HealthConfig.Remediations.AppendChild($diskNode)
        $b23.Save("$temp\Health_Config.xml")
        Assert-Equal (@(Get-SelfXHealth -Root $temp -OnlyId Disk)[0].Id) 'Collection' 'B23: Causes on another row is rejected'
        [IO.File]::Delete("$temp\Health_Config.xml")

        # The client checks the field (fixed ids, a list of at most nine, only on the row Compliance).
        $good = '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["Enrollment","Signatures"]}]'
        Assert-Equal (@((ConvertFrom-SelfXHealthJson -Json $good)[0].Causes) -join ',') 'Enrollment,Signatures' 'B23: the client accepts the causes'
        Assert-Equal @((ConvertFrom-SelfXHealthJson -Json '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["Tpm"]}]')[0].Causes).Count 1 'B23: the client accepts one cause'
        foreach ($bad in @(
                '[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"x","Causes":["Signatures"]}]',
                '[{"Id":"Custom","Name":"","Status":"OK","Detail":"x","Causes":["Signatures"]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":"Signatures"}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":null}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["Foo"]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["signatures"]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":[1]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":[["Signatures"]]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["Enrollment","Enrollment"]}]',
                '[{"Id":"Compliance","Name":"","Status":"Pending","Detail":"x","Causes":["Enrollment","BitLocker","SecureBoot","Tpm","Firewall","Defender","Signatures","OsVersion","Unreadable","Enrollment"]}]')) {
            Assert-Throws { ConvertFrom-SelfXHealthJson -Json $bad } "B23: the client rejects $bad"
        }

        # The text next to the card: an advice for the causes that the repair cannot fix (no button for them).
        Set-SelfXInfoText @{}
        $advice = { param($Causes, $Remediation, $Status = 'Pending', $Id = 'Compliance')
            $made = [pscustomobject]@{ Id = $Id; Name = ''; Status = $Status; Detail = 'x'; Remediation = $Remediation }
            if ($null -ne $Causes) { $made | Add-Member -NotePropertyName Causes -NotePropertyValue @($Causes) }
            Get-SelfXComplianceAdvice -Result $made }
        $enrollmentText = Get-SelfXInfoText 'HealthAdvice_Compliance_Enrollment'
        $policyText = Get-SelfXInfoText 'HealthAdvice_Compliance_Policy'
        $restText = Get-SelfXInfoText 'HealthAdvice_Compliance_Rest'
        Assert-Equal ($enrollmentText -and $policyText -and $restText -and ($enrollmentText -ne $policyText)) $true 'B23: the three advice texts exist and differ'
        Assert-Equal (& $advice @('Enrollment') '') $enrollmentText 'B23 advice: not enrolled, no button: Company Portal text'
        Assert-Equal (& $advice @('BitLocker') '') $policyText 'B23 advice: BitLocker off, no button: text for settings of the IT'
        foreach ($one in @('SecureBoot', 'Tpm', 'Firewall', 'Defender', 'OsVersion')) { Assert-Equal (& $advice @($one) '') $policyText "B23 advice: $one, no button: text for settings of the IT" }
        Assert-Equal (& $advice @('Enrollment', 'BitLocker') '') $enrollmentText 'B23 advice: not enrolled and BitLocker off: enrollment first'
        Assert-Equal (& $advice @('Unreadable') '') $policyText 'B23 advice: only an unreadable criterion: the general text'
        Assert-Equal (& $advice $null '') $policyText 'B23 advice: not met without a list of causes: the general text, no button'
        Assert-Equal (& $advice @('Signatures') $fix) '' 'B23 advice: only signatures, button: no text'
        Assert-Equal (& $advice @('Signatures', 'Unreadable') $fix) '' 'B23 advice: signatures and unreadable, button: no text'
        Assert-Equal (& $advice @('Signatures', 'Enrollment') $fix) ($restText + ' ' + $enrollmentText) 'B23 advice: several causes: the button and the text for the rest'
        Assert-Equal (& $advice @('Signatures', 'BitLocker', 'Tpm') $fix) ($restText + ' ' + $policyText) 'B23 advice: signatures and settings of the IT: the button and the text for the rest'
        Assert-Equal (& $advice @('Enrollment') '' 'OK') '' 'B23 advice: status OK: no text'
        Assert-Equal (& $advice @('Enrollment') '' 'Unknown') '' 'B23 advice: status Unknown: no text'
        # B-12-R: a health script that crashed or timed out (Status Error, no causes, no button) did not check anything: no advice.
        Assert-Equal (& $advice $null '' 'Error') '' 'B23 advice: status Error without causes and without a button: no text'
        Assert-Equal (& $advice @('Enrollment') '' 'Error') '' 'B23 advice: status Error: no text, the row did not report a result'
        # B-12-R: the three lists of the cause ids (check script, service, client) are checked on each side on their own; this test reads them
        # from the files (parser, no line pattern) and compares content and order.
        $getIdList = {
            param([string]$Path, [string]$Marker)
            $parsed = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
            $lists = @($parsed.FindAll({ param($n) $n -is [System.Management.Automation.Language.ArrayLiteralAst] -and
                        @($n.Elements | Where-Object { $_ -isnot [System.Management.Automation.Language.StringConstantExpressionAst] }).Count -eq 0 -and
                        @($n.Elements | Where-Object { $_.Value -ceq $Marker }).Count -eq 1 }, $true))
            if ($lists.Count -ne 1) { throw "$Path : expected one list of strings with '$Marker', found $($lists.Count)." }
            return @($lists[0].Elements | ForEach-Object { $_.Value })
        }
        $compareIdLists = {
            param($Reference, $Other)
            return ((@($Reference) -join ',') -ceq (@($Other) -join ','))
        }
        $checkIds = & $getIdList "$sources\HealthChecks\Check-Compliance.ps1" 'Tpm'
        $serviceIds = & $getIdList "$sources\HealthStatus.ps1" 'Tpm'
        $clientIds = & $getIdList "$sources\SelfXServiceClient.ps1" 'Tpm'
        Assert-Equal $checkIds.Count 9 'B23 ids: the check script lists nine cause ids'
        Assert-Equal (& $compareIdLists $checkIds $serviceIds) $true 'B23 ids: Check-Compliance.ps1 and HealthStatus.ps1 list the same ids in the same order'
        Assert-Equal (& $compareIdLists $checkIds $clientIds) $true 'B23 ids: Check-Compliance.ps1 and SelfXServiceClient.ps1 list the same ids in the same order'
        # The comparison itself reports a difference (changed in memory only): a missing id, another order, an extra id.
        Assert-Equal (& $compareIdLists $checkIds @($serviceIds | Where-Object { $_ -cne 'Tpm' })) $false 'B23 ids: a missing id is reported'
        Assert-Equal (& $compareIdLists $checkIds (@($clientIds[1], $clientIds[0]) + @($clientIds[2..8]))) $false 'B23 ids: another order is reported'
        Assert-Equal (& $compareIdLists $checkIds @($serviceIds + 'Foo')) $false 'B23 ids: an extra id is reported'
        Assert-Equal (& $advice @('Enrollment') '' 'Pending' 'Disk') '' 'B23 advice: only the row Compliance has the text'
        $infoRow = @(ConvertTo-SelfXHealthInfo -Results @([pscustomobject]@{ Id = 'Compliance'; Name = ''; Status = 'Pending'; Detail = 'Not met: Intune enrollment (not enrolled). Status in Intune: see Company Portal.'; DetailSource = 'Script'; Remediation = ''; UserRemediation = ''; SettingsPage = ''; FixBlocked = ''; FixBlockedUntil = ''; Causes = @('Enrollment') }))[0]
        Assert-Equal $infoRow.Advice $enrollmentText 'B23: the row of the window carries the advice'
        $infoDisk = @(ConvertTo-SelfXHealthInfo -Results @([pscustomobject]@{ Id = 'Disk'; Name = 'C:'; Status = 'Error'; Detail = 'C: 95% used'; Remediation = ''; UserRemediation = ''; SettingsPage = ''; FixBlocked = ''; FixBlockedUntil = '' }))[0]
        Assert-Equal "$($infoDisk.Advice)" '' 'B23: other rows carry an empty advice'
        $englishAdvice = [xml][IO.File]::ReadAllText("$sources\Languages\en.xml")
        foreach ($key in @('HealthAdvice_Compliance_Enrollment', 'HealthAdvice_Compliance_Policy', 'HealthAdvice_Compliance_Rest')) {
            Assert-Equal ($englishAdvice.SelfX_Language.SystemInfo.$key -ceq $Script:SelfXInfoDefaultText[$key]) $true "B23: en.xml has $key like the default"
        }
        Assert-Equal ([string]$englishAdvice.SelfX_Language.UI.Health_Signatures_Button) 'Update virus signatures' 'B23: the button of the compliance row is named by what it does'
        # Window (static): the button of the compliance row has its own name, the advice stands under the detail text of the card.
        $windowB23 = [IO.File]::ReadAllText("$sources\Self_X.ps1")
        Assert-Equal $windowB23.Contains("Get-SelfXString 'Health_Signatures_Button'") $true 'B23: the window names the button "Update virus signatures"'
        Assert-Equal $windowB23.Contains('$Card_Detail + "`n" + $Card_Advice') $true 'B23: the window shows the advice under the detail text'
    }

    # The shipped check script and the texts of the service are the contract of the window: a change of a text there must fail here.
    $complianceSource = [IO.File]::ReadAllText("$sources\HealthChecks\Check-Compliance.ps1")
    foreach ($fragment in @("'Not met: '", "'. Status in Intune: see Company Portal.'", "'Local compliance criteria met: '", "'Intune enrollment'", "'BitLocker'", "'Secure Boot'", "'TPM'", "'Firewall'", "'Defender'", "'Defender signatures'", "'OS version'", "(not readable: ", "'SELFX-CAUSES: '")) {
        Assert-Equal $complianceSource.Contains($fragment) $true "B22: Check-Compliance.ps1 still writes $fragment (the window reads it)"
    }
    $planSource = [IO.File]::ReadAllText("$sources\SystemInfo.ps1")
    Assert-Equal ($planSource -match 'function ConvertTo-SelfXHealthPlainText') $true 'B22: the window has one function for the plain texts'
    $plainBody = $planSource.Substring($planSource.IndexOf('function ConvertTo-SelfXHealthPlainText'))
    $plainBody = $plainBody.Substring(0, $plainBody.IndexOf("`nfunction ConvertTo-SelfXHealthInfo"))
    Assert-Equal ($plainBody -notmatch 'Start-Process|Invoke-|Get-Item|Set-|Remove-|New-Item|Write-SelfXLog|Out-File|Get-Service|Get-Cim|Get-Wmi|Invoke-Expression') $true 'B22: the plain text reads nothing, starts nothing and writes nothing'
    $windowSource = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal $windowSource.Contains('Get-SelfXStatusCardDetail') $true 'B22: the status cards show DetailText (Get-SelfXStatusCardDetail)'
    $traySource = [IO.File]::ReadAllText("$sources\SelfX_Tray.ps1")
    Assert-Equal $traySource.Contains('Get-SelfXTrayNoticeDetail') $true 'B22: the notice of the tray shows DetailText (Get-SelfXTrayNoticeDetail)'

    # Every key of the plain texts is in the English defaults and in en.xml with the same text and the same placeholders.
    $plainKeys = @($Script:SelfXInfoDefaultText.Keys | Where-Object { $_ -like 'HealthText_*' })
    Assert-Equal $plainKeys.Count 50 'B22: 50 texts for the plain sentences'
    $englishFile = [xml][IO.File]::ReadAllText("$sources\Languages\en.xml")
    foreach ($key in $plainKeys) {
        Assert-Equal ($englishFile.SelfX_Language.SystemInfo.$key -ceq $Script:SelfXInfoDefaultText[$key]) $true "B22: en.xml has $key like the default"
    }
    Write-Output "PASS: $script:assertions assertions. System probes and script execution mocked; service whitelist tested without starting the service."
} finally {
    $env:SystemRoot = $originalRoot
    foreach ($file in @('Health_Config.xml','report.json','Issues_List.xml')) {
        $path = Join-Path $temp $file
        if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
    }
    [IO.Directory]::Delete($temp, $true)
}
