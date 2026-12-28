<#
.SYNOPSIS
    Run isolated regression tests for the device logs feature (send logs to support).
.DESCRIPTION
    Tests SelfX_Device_CollectLogs.ps1 (System wrapper), SupportReport.ps1 (e-mail helper),
    the Post_Action field of the catalogue and the MailReport step of the GUI. All external
    commands are mocked: the collector, icacls, Outlook (COM and outlook.exe), Start-Process,
    Explorer and the scheduled task cmdlets. Nothing is sent, no e-mail or window is opened,
    no ACL is changed and no service is contacted. Files are created only in a temporary folder.
    Module autoloading is disabled and SystemRoot points to a non-existent folder.
    Run in Windows PowerShell 5.1: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-DeviceLogs.ps1
.NOTES
    Version: 3.1.17
    History:
    3.1.0  2026-11-28  fubu2k          The e-mail of the device logs goes to Report_Mail (address of the own support unit, otherwise
                                       Support_Mail); an address that is not one plain address is not used.
    3.1.0  2026-11-29  fubu2k          Expected German texts in the du form (fallback recipient and action name).
    3.1.0  2026-11-29  fubu2k          Log file names of the test use today's date; a fixed date fell outside the 7-day window.
    3.1.0  2026-11-30  fubu2k          The runspace of a System action comes from New-SelfXActionRunspace (taken from Self_X.ps1 too).
    3.1.1  2026-12-01  fubu2k          Comment and check text: the address of the assignment of the device.
    3.1.1  2026-12-02  fubu2k          Follow-up to B24: the MailReport step asks Update-SelfXHelpContact for the recipient first (stub that counts
                                       the calls; Report_Mail is set by the test).
    3.1.2  2026-12-03  fubu2k          B43: old copies are deleted after 14 days only; the MailReport step passes the folder of the user, the text for
                                       mailto and the note; the result names the file and the folder, not the whole path, and the run ID.
    3.1.2  2026-12-03  fubu2k          R2: the zip of a normal user holds the own actions and the problem report (3 entries); the administrator zip stays at 5.
    3.1.2  2026-12-03  fubu2k          R2-R: version of the problem report from ToolVersion; administrator zip with the problem report of the own account,
                                       the run files of Logs\Runs and SelfXService.log.2.old/.3.old (link, unsafe rights, 30 MB); the collector as a
                                       whole for a normal user with the logs of two users (zip and text).
    3.1.2  2026-12-03  fubu2k          B-2-R: the copies whose age is checked get the own SID as owner (Set-TestOwner), so the test passes
                                       in an elevated run too; Send logs without a folder (NoFolder); the message bar shows <path> instead of a path.
    3.1.3  2026-12-04  fubu2k          F1: the mode field of the problem report is the Mode text of Get-SelfXEnvironmentMode (stubs, the real
                                       SelfXEnvironment.ps1, missing file).
    3.1.4  2026-12-04  fubu2k          R8b: the session report of a terminal server (Q_/D_Device_SendSessionLogs) is the other action with a Post_Action
    3.1.5  2026-12-04  fubu2k          R5b: Add-SelfXUserLogsToReport with a fixed mode and a LocalRoot that does not exist (the host may have logs in the profile)
    3.1.6  2026-12-04  fubu2k          R5b-R: SelfX above the profile folder is a junction: the report adds nothing from it; the order of the
                                       places without SelfXEnvironment.ps1 (background runspace) comes from the mode of the caller, fail closed
    3.1.7  2026-12-05  fubu2k          The German name of Q_Device_SendLogs is the one of D_Device_SendLogs (one name per action, the list shows it once)
    3.1.8  2026-12-06  fubu2k          F1 (data folder): Reports or the user folder that Users may change is refused (exit code 1, nothing written
                                       or deleted); the cleaning leaves such a folder of another user alone; Test-SafeFolder with a file and a
                                       missing folder
    3.1.9  2026-12-06  fubu2k          F8 (two service logs): SelfXService.Requests.log and the older files .old, .2.old, .3.old of both logs are
                                       always in the administrator report, no other name
    3.1.10 2026-12-06  fubu2k          F26: the user folder of the test gets the own SID as owner; Read-SelfXUserLogText refuses a file of another
                                       owner at the handle; the owner check of Logs\Users\<SID> comes before the listing (static)
    3.1.11 2026-12-06  fubu2k          F26: the large test log gets the own SID as owner before Read-SelfXUserLogText reads it (an elevated run
                                       creates files owned by Administrators)
    3.1.12 2026-12-06  fubu2k          Read-SelfXUserLogText uses the check of the session report (Open-SelfXOwnLogFile): AllowedRoots, a path outside,
                                       a folder, a file link and a file of another owner are refused with the fixed reasons; both report kinds
                                       pass the own folders (static)
    3.1.13 2026-12-06  fubu2k          The subject of the device logs e-mail starts with the fixed marker [SelfX] (static and in the run)
    3.1.14   2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.15   2026-12-13  fubu2k               An old report of another user that is held open is kept and counted; the report of the caller is still made
    3.1.16   2026-12-25  fubu2k               Read right of the caller only at the end, own report that is still open, report of another owner or behind a link
    3.1.17   2026-12-28  fubu2k               Requires=EntraJoined (hidden only when the device is clearly not joined to Microsoft Entra ID)
#>
$ErrorActionPreference = 'Stop'
Import-Module Microsoft.PowerShell.Utility
Import-Module Microsoft.PowerShell.Management
# Start-SelfXSystemAction sets a WPF cursor; the assembly is loaded without opening a window.
Add-Type -AssemblyName PresentationCore
$PSModuleAutoLoadingPreference = 'None'
$sources = Join-Path $PSScriptRoot 'Sources'
# Log files are named with today's date, so the 7-day window of the log filter always selects them.
$logDay = (Get-Date).ToString('yyyy-MM-dd')

$script:assertions = 0
function Assert-Equal($Actual, $Expected, $Message) {
    $script:assertions++
    if ($Actual -ne $Expected) { throw "$Message : expected '$Expected', got '$Actual'." }
}
function Assert-Throws([scriptblock]$Action, $Message) {
    $threw = $false
    try { & $Action | Out-Null } catch { $threw = $true }
    Assert-Equal $threw $true $Message
}

# An elevated administrator (for example a CI runner) creates files owned by the Administrators group (S-1-5-32-544), not by
# the own SID. SelfX accepts only files and folders of the own SID, so the test gives its files that owner (PowerShell 7 and 5.1).
function Set-TestOwner([string]$Path) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
    if ([IO.Directory]::Exists($Path)) { $item = New-Object IO.DirectoryInfo($Path) } else { $item = New-Object IO.FileInfo($Path) }
    if ($PSVersionTable.PSEdition -eq 'Core') {
        $acl = [IO.FileSystemAclExtensions]::GetAccessControl($item)
        $acl.SetOwner($sid)
        [IO.FileSystemAclExtensions]::SetAccessControl($item, $acl)
    } elseif ($item -is [IO.DirectoryInfo]) {
        $acl = [IO.Directory]::GetAccessControl($Path); $acl.SetOwner($sid); [IO.Directory]::SetAccessControl($Path, $acl)
    } else {
        $acl = [IO.File]::GetAccessControl($Path); $acl.SetOwner($sid); [IO.File]::SetAccessControl($Path, $acl)
    }
}

# Explicit rights of a test log folder: SYSTEM, administrators and this account full control, nothing inherited, owner this account,
# so the check of the log folders (SelfXOwnRuns.ps1) does not depend on who owns a new folder (an elevated CI runner).
function Set-TestLogRights([string]$Path) {
    $self = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $info = New-Object System.IO.DirectoryInfo($Path)
    # .NET directly (owner and rules only): Set-Acl may also write the audit part, which needs SeSecurityPrivilege.
    if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($info) } else { $acl = [System.IO.Directory]::GetAccessControl($Path) }
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($old in @($acl.GetAccessRules($true, $false, [System.Security.Principal.SecurityIdentifier]))) { [void]$acl.RemoveAccessRuleSpecific($old) }
    $acl.SetOwner($self)
    foreach ($ruleSid in @('S-1-5-18', 'S-1-5-32-544', $self.Value)) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($ruleSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($info, $acl) } else { [System.IO.Directory]::SetAccessControl($Path, $acl) }
}
function Add-TestRule([string]$Path, [string]$Sid, [string]$Rights) {
    $info = New-Object System.IO.DirectoryInfo($Path)
    # .NET directly (owner and rules only): Set-Acl may also write the audit part, which needs SeSecurityPrivilege.
    if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($info) } else { $acl = [System.IO.Directory]::GetAccessControl($Path) }
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), $Rights, 'Allow')))
    if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($info, $acl) } else { [System.IO.Directory]::SetAccessControl($Path, $acl) }
}

# Function definitions of the code under test (dot-sourcing the wrapper only defines functions).
. "$sources\Scripts_to_run\SelfX_Device_CollectLogs.ps1"
. "$sources\SupportReport.ps1"
. "$sources\TicketMail.ps1"   # Test-SelfXTicketAddress (the MailReport step takes only one valid recipient)
. "$sources\Localization.ps1"
# Logger functions without Initialize-SelfXLog: they write nothing during the tests.
. "$sources\SelfXLog.ps1"
. "$sources\SelfXFlow.ps1"   # Get-SelfXFlowRunIdText (run ID in the result of the MailReport step)
# The former folder %LOCALAPPDATA%\SelfX\Reports is cleaned by SelfX (B-2-R); the tests never touch the real one of the test machine.
$legacyTestFolder = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLegacy-' + [guid]::NewGuid().ToString('N'))
$PSDefaultParameterValues['Save-SelfXTicketAttachment:LegacyFolder'] = $legacyTestFolder
$PSDefaultParameterValues['Copy-SelfXReport:LegacyFolder'] = $legacyTestFolder
$realSetReportAcl = (Get-Command Set-ReportAcl).ScriptBlock
$realStartManualMail = (Get-Command Start-SelfXManualMail).ScriptBlock

# Mocks, defined after dot-sourcing so that they replace the real functions.
function Set-ReportAcl { param([string]$Path, [string]$ReaderSid) $script:aclCalls += ,@($Path, $ReaderSid) }
function Invoke-DeviceLogCollector {
    param([string]$CollectorPath, [string]$OutputPath, [int]$Days, [switch]$UserView, [string]$CallerSid)
    $script:collectorDays = $Days
    $script:collectorUserView = [bool]$UserView
    $script:collectorCallerSid = $CallerSid
    if ($script:collectorContent -ne $null) { [IO.File]::WriteAllText($OutputPath, $script:collectorContent) }
    'Collector line 1'
    'Done. Mock report'
}
function Test-SelfXClassicOutlook { $script:classicOutlook }
# The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
function Open-SelfXUriUnelevated { return $false }
function Test-SelfXElevatedOverDesktop { return $false }
function Get-SelfXOutlookPath { $script:outlookPath }
function New-Object {
    param([Parameter(Position = 0)][string]$TypeName, [Parameter(Position = 1)][object[]]$ArgumentList, [string]$ComObject)
    if ($ComObject) {
        if ($script:comFails) { throw 'Mock COM failure' }
        $script:fakeMail = [pscustomobject]@{ To = $null; Subject = $null; Body = $null; Attached = @(); Shown = $null }
        $script:fakeMail | Add-Member -MemberType ScriptMethod -Name Display -Value { param($Modal) $this.Shown = "Modal=$Modal" }
        $attachments = [pscustomobject]@{ Mail = $script:fakeMail }
        $attachments | Add-Member -MemberType ScriptMethod -Name Add -Value { param($Path) $this.Mail.Attached += $Path; 'attachment' }
        $script:fakeMail | Add-Member -MemberType NoteProperty -Name Attachments -Value $attachments
        $outlook = [pscustomobject]@{ Mail = $script:fakeMail }
        $outlook | Add-Member -MemberType ScriptMethod -Name CreateItem -Value { param($Type) $this.Mail }
        return $outlook
    }
    if ($ArgumentList) { return Microsoft.PowerShell.Utility\New-Object -TypeName $TypeName -ArgumentList $ArgumentList }
    return Microsoft.PowerShell.Utility\New-Object -TypeName $TypeName
}
function Start-Process {
    param([string]$FilePath, [object[]]$ArgumentList)
    if ($script:startFails -contains ($FilePath -replace '^(mailto):.*$', '$1')) { throw "Mock start failure $FilePath" }
    $script:started += ,@($FilePath, ($ArgumentList -join ' '))
}
function Invoke-CimMethod { throw 'Forbidden in tests' }
function Register-ScheduledTask { throw 'Forbidden in tests' }
function New-ScheduledTask { throw 'Forbidden in tests' }
function New-ScheduledTaskAction { throw 'Forbidden in tests' }
function New-ScheduledTaskTrigger { throw 'Forbidden in tests' }
function New-ScheduledTaskPrincipal { throw 'Forbidden in tests' }
function New-ScheduledTaskSettingsSet { throw 'Forbidden in tests' }
foreach ($name in @('Set-ReportAcl', 'Invoke-DeviceLogCollector', 'Test-SelfXClassicOutlook', 'Get-SelfXOutlookPath',
    'New-Object', 'Start-Process', 'Invoke-CimMethod', 'Register-ScheduledTask', 'New-ScheduledTask',
    'New-ScheduledTaskAction', 'New-ScheduledTaskTrigger', 'New-ScheduledTaskPrincipal', 'New-ScheduledTaskSettingsSet')) {
    Assert-Equal (Get-Command $name).CommandType Function "Mock resolution: $name"
}

$originalRoot = $env:SystemRoot
$originalSid = $env:SELFX_CALLER_SID
$originalAdmin = $env:SELFX_CALLER_ADMIN
# The existing tests below run as an administrator (full report); the user view has its own tests.
$env:SELFX_CALLER_ADMIN = '1'
$env:SystemRoot = 'Z:\SelfX-Nonexistent-Test-Windows'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDeviceLogsTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$junction = $null
try {
    $sid = 'S-1-12-1-1111111111-2222222222-333333333-444444444'
    $root = Join-Path $temp 'Reports'
    $collector = Join-Path $temp 'Collect-DeviceLogs.ps1'

    # --- R2-R3: the version of the problem report is ToolVersion of SelfX.Code.json (rules of Get-SelfXToolVersion) ---------
    # ConvertFrom-Json of Windows PowerShell 5.1 needs the real Windows folder; the collector itself runs in PowerShell 7 as SYSTEM.
    $env:SystemRoot = $originalRoot
    $codeRoot = Join-Path $temp 'App'
    [void][IO.Directory]::CreateDirectory($codeRoot)
    $codeList = Join-Path $codeRoot 'SelfX.Code.json'
    [IO.File]::WriteAllText($codeList, '{ "ManifestVersion": 1, "ToolVersion": "3.1.1", "Files": [] }')
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Version '3.1.1' 'Problem report: the version is ToolVersion of SelfX.Code.json'
    [IO.File]::WriteAllText($codeList, '{ "ToolVersion": "3.1.1; <b>", "Files": [] }')
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Version 'unknown' 'Problem report: a version outside the pattern is unknown'
    [IO.File]::WriteAllText($codeList, '{ "ToolVersion": "3.1.1", ')
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Version 'unknown' 'Problem report: a broken SelfX.Code.json gives unknown'
    [IO.File]::WriteAllText($codeList, '{ "ToolVersion": "3.1.1", "Pad": "' + ('x' * 1048576) + '" }')
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Version 'unknown' 'Problem report: a SelfX.Code.json over 1 MB gives unknown'
    Remove-Item -LiteralPath $codeList -Force
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Version 'unknown' 'Problem report: a missing SelfX.Code.json gives unknown'
    # F1: the mode field is the Mode text of Get-SelfXEnvironmentMode (an object with Mode and Valid), never the object itself.
    $environmentFile = Join-Path $codeRoot 'SelfXEnvironment.ps1'
    Set-Content -LiteralPath $environmentFile -Value 'function Get-SelfXEnvironmentMode { return [pscustomobject]@{ Mode = ''TerminalServer''; Valid = $true } }'
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Mode 'TerminalServer' 'Problem report: the mode is the Mode text of Get-SelfXEnvironmentMode'
    Set-Content -LiteralPath $environmentFile -Value 'function Get-SelfXEnvironmentMode { return [pscustomobject]@{ Mode = ''Client''; Valid = $true } }'
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Mode 'Client' 'Problem report: the mode Client is taken'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources\SelfXEnvironment.ps1') -Destination $environmentFile -Force
    $realMode = (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Mode
    Assert-Equal ($realMode -ceq 'Client' -or $realMode -ceq 'TerminalServer') $true "Problem report: the real SelfXEnvironment.ps1 gives Client or TerminalServer (got '$realMode')"
    Remove-Item -LiteralPath $environmentFile -Force
    Assert-Equal (Get-SelfXProblemReportFacts -CodeRoot $codeRoot).Mode 'unknown' 'Problem report: a missing SelfXEnvironment.ps1 gives unknown'
    $env:SystemRoot = 'Z:\SelfX-Nonexistent-Test-Windows'
    Set-Content -LiteralPath $collector -Value '# mock collector, never started'
    $config = Join-Path $temp 'Tool_Config.xml'
    function Set-TestConfig($Days, $Compress) {
        Set-Content -LiteralPath $config -Value "<GUI_Config><DeviceLogs_Days>$Days</DeviceLogs_Days><DeviceLogs_Compress>$Compress</DeviceLogs_Compress></GUI_Config>"
    }
    function Invoke-Wrapper([string]$Collector = $collector) {
        $script:aclCalls = @()
        $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $Collector -ConfigPath $config)
        $script:wrapperOutput = $output | Select-Object -SkipLast 1
        return ($output | Select-Object -Last 1)
    }

    # --- Caller SID validation -------------------------------------------------------------
    Remove-Item Env:\SELFX_CALLER_SID -ErrorAction SilentlyContinue
    $script:collectorContent = 'report'
    Set-TestConfig 7 True
    Assert-Equal (Invoke-Wrapper) 2 'Missing caller SID'
    Assert-Equal (Test-Path $root) $false 'No folder without caller SID'
    foreach ($bad in @('abc', '..\..\Windows', 'S-1-5-18\..\x', ' ')) {
        $env:SELFX_CALLER_SID = $bad
        Assert-Equal (Invoke-Wrapper) 2 "Invalid caller SID '$bad'"
    }

    # Only the SID of a user account may read the report: groups and well-known SIDs are refused (nothing is created).
    foreach ($group in @('S-1-1-0', 'S-1-5-11', 'S-1-5-32-545', 'S-1-5-32-544', 'S-1-5-18', 'S-1-5-4', 'S-1-5-21-1-2-3', 'S-1-12-1-1-2-3')) {
        $env:SELFX_CALLER_SID = $group
        Assert-Equal (Invoke-Wrapper) 2 "Caller SID '$group' is not a user account"
        Assert-Equal (Test-Path $root) $false "No folder for caller SID '$group'"
    }
    Assert-Equal (Test-SelfXReaderSid -Sid 'S-1-5-21-111-222-333-1001') $true 'Local/domain user SID is accepted'
    Assert-Equal (Test-SelfXReaderSid -Sid 'S-1-12-1-1111111111-2222222222-333333333-444444444') $true 'Entra ID user SID is accepted'
    Assert-Equal (Test-SelfXReaderSid -Sid '') $false 'Empty SID is refused'
    Assert-Equal (Test-SelfXReaderSid -Sid 'S-1-5-21-111-222-333-1001; x') $false 'SID with a suffix is refused'
    # The message must be the SID refusal (icacls is not reachable in the tests, so any call would throw otherwise).
    foreach ($group in @('S-1-1-0', 'S-1-5-32-545', 'S-1-5-11')) {
        $refusal = ''
        try { & $realSetReportAcl -Path $temp -ReaderSid $group } catch { $refusal = $_.Exception.Message }
        Assert-Equal ($refusal -like '*is not a user account SID*') $true "Set-ReportAcl refuses $group as reader before icacls runs"
    }

    # --- Success with compression ----------------------------------------------------------
    $env:SELFX_CALLER_SID = $sid
    Set-TestConfig 14 True
    $userFolder = Join-Path $root $sid
    [void][IO.Directory]::CreateDirectory($userFolder)
    Set-Content -LiteralPath (Join-Path $userFolder 'DeviceLogs-OLD-1.zip') -Value 'previous'
    $otherOld = Join-Path $root 'S-1-5-21-1-2-3-1001'
    $otherNew = Join-Path $root 'S-1-5-21-1-2-3-1002'
    [void][IO.Directory]::CreateDirectory($otherOld)
    [void][IO.Directory]::CreateDirectory($otherNew)
    Set-Content -LiteralPath (Join-Path $otherOld 'DeviceLogs-A.zip') -Value 'old'
    (Get-Item -LiteralPath (Join-Path $otherOld 'DeviceLogs-A.zip')).LastWriteTime = (Get-Date).AddDays(-8)
    Set-Content -LiteralPath (Join-Path $otherNew 'DeviceLogs-B.zip') -Value 'new'
    $script:collectorContent = "Collect-DeviceLogs mock report`r`nline 2"
    Assert-Equal (Invoke-Wrapper) 0 'Report created'
    Assert-Equal $script:collectorDays 14 'DeviceLogs_Days passed to the collector'
    Assert-Equal $script:aclCalls.Count 3 'ACL set for root and user folder, the reader at the end'
    Assert-Equal $script:aclCalls[0][0] $root 'Root ACL path'
    Assert-Equal $script:aclCalls[0][1] '' 'Root ACL without reader'
    Assert-Equal $script:aclCalls[1][0] $userFolder 'User folder ACL path'
    Assert-Equal $script:aclCalls[1][1] '' 'User folder without reader while the report is made'
    Assert-Equal $script:aclCalls[2][0] $userFolder 'User folder ACL path at the end'
    Assert-Equal $script:aclCalls[2][1] $sid 'User folder reader is the caller, set when the report is complete'
    $files = @(Get-ChildItem -LiteralPath $userFolder -File)
    Assert-Equal $files.Count 1 'Only the new report is kept'
    Assert-Equal $files[0].Extension '.zip' 'Report is compressed'
    Assert-Equal ($files[0].Name -like "DeviceLogs-$env:COMPUTERNAME-*.zip") $true 'Report name'
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($files[0].FullName)
    try {
        Assert-Equal $zip.Entries.Count 1 'One entry in the zip'
        Assert-Equal $zip.Entries[0].Name ($files[0].BaseName + '.txt') 'Zip entry name'
        $reader = New-Object System.IO.StreamReader($zip.Entries[0].Open())
        Assert-Equal $reader.ReadToEnd() $script:collectorContent 'Zip content'
        $reader.Dispose()
    } finally { $zip.Dispose() }
    Assert-Equal (Test-Path -LiteralPath $otherOld) $false 'Old report of another user removed'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $otherNew 'DeviceLogs-B.zip')) $true 'Recent report of another user kept'
    Assert-Equal (@($script:wrapperOutput) -match '^Report: ').Count 1 'Report path written to the service log'
    Assert-Equal (@($script:wrapperOutput) -contains 'Done. Mock report') $true 'Collector summary in the service log'

    # --- Settings ----------------------------------------------------------------------------
    Set-TestConfig 7 False
    Assert-Equal (Invoke-Wrapper) 0 'Report without compression'
    $files = @(Get-ChildItem -LiteralPath $userFolder -File)
    Assert-Equal $files.Count 1 'Previous zip replaced'
    Assert-Equal $files[0].Extension '.txt' 'DeviceLogs_Compress False keeps the text file'
    foreach ($days in @('99', '0', 'abc', '')) {
        Set-TestConfig $days True
        Assert-Equal (Invoke-Wrapper) 0 "Days '$days' accepted"
        Assert-Equal $script:collectorDays 7 "Days '$days' falls back to 7"
    }
    Remove-Item -LiteralPath $config
    Assert-Equal (Invoke-Wrapper) 0 'Missing Tool_Config.xml'
    Assert-Equal @(Get-ChildItem -LiteralPath $userFolder -File)[0].Extension '.zip' 'Compression is the default'
    Set-TestConfig 7 True

    # --- SelfX logs in the report ------------------------------------------------------
    $logRoot = Join-Path $temp 'SelfXLogs'
    function New-LogFile([string]$Name, [int]$AgeDays, [string]$Content = 'line') {
        $path = Join-Path $logRoot $Name
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
        [IO.File]::WriteAllText($path, $Content)
        (Get-Item -LiteralPath $path).LastWriteTime = (Get-Date).AddDays(-$AgeDays)
        # An elevated administrator creates files owned by the Administrators group. Own user logs are only
        # accepted when the own SID owns them (as for a normal user), so the test files get that owner.
        if ($Name -like 'Users\*') {
            $mySid = [Security.Principal.WindowsIdentity]::GetCurrent().User
            # .NET Framework (Windows PowerShell 5.1) has File.GetAccessControl; .NET 10 (PowerShell 7) only the FileSystemAclExtensions.
            $item = New-Object IO.FileInfo($path)
            if ($PSVersionTable.PSEdition -eq 'Core') {
                $acl = [IO.FileSystemAclExtensions]::GetAccessControl($item)
                $acl.SetOwner($mySid)
                [IO.FileSystemAclExtensions]::SetAccessControl($item, $acl)
            } else {
                $acl = [IO.File]::GetAccessControl($path)
                $acl.SetOwner($mySid)
                [IO.File]::SetAccessControl($path, $acl)
            }
        }
    }
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    New-LogFile 'SelfXService.log' 40 'service log'
    New-LogFile 'Install.log' 60 'install log'
    New-LogFile "HealthStatus_$logDay.log" 0 'health today'
    New-LogFile 'HealthStatus_2026-09-01.log' 30 'health old'
    New-LogFile 'notes.txt' 0 'not a log'
    New-LogFile "Users\$me\SelfX_$logDay.log" 0 'my gui log'
    New-LogFile "Users\S-1-5-21-9-9-9-1001\SelfX_$logDay.log" 0 'other user'
    $bigContent = (('x' * 1023) + "`n") * 2600
    New-LogFile "Big_$logDay.log" 0 $bigContent
    # 2.6.10: the System action reads only the machine logs. Logs\Users is user-writable and is never read as SYSTEM.
    $selected = @(Get-SelfXServiceLogFiles -LogRoot $logRoot -Days 7 | ForEach-Object { $_.Entry })
    Assert-Equal ($selected -join ';') "SelfX-Logs\Big_$logDay.log;SelfX-Logs\HealthStatus_$logDay.log;SelfX-Logs\Install.log;SelfX-Logs\SelfXService.log" 'SelfX logs: service/install always, others of the last days, nothing from Logs\Users'
    Assert-Equal ((Get-Command Get-SelfXServiceLogFiles).Parameters.ContainsKey('CallerSid')) $false 'SelfX logs: the System function has no user (SID) parameter'
    $tail = Read-SelfXLogText -Path (Join-Path $logRoot "Big_$logDay.log")
    Assert-Equal ($tail.StartsWith('[... only the last 2 MB') -and $tail.Length -lt 2.2MB) $true 'SelfX logs: only the last 2 MB of a large file'
    # F8: the request log of the service and the older files of both service logs are always added, also when they are older than
    # DeviceLogs_Days (own folder, so the counts above stay).
    $savedLogRoot = $logRoot
    $logRoot = Join-Path $temp 'SelfXLogsF8'
    foreach ($f8Name in @('SelfXService.log', 'SelfXService.log.old', 'SelfXService.log.2.old', 'SelfXService.log.3.old', 'SelfXService.Requests.log',
            'SelfXService.Requests.log.old', 'SelfXService.Requests.log.2.old', 'SelfXService.Requests.log.3.old')) { New-LogFile $f8Name 40 $f8Name }
    New-LogFile 'SelfXService.Requests.log.4.old' 0 'not a generation of the service'
    $f8Selected = @(Get-SelfXServiceLogFiles -LogRoot $logRoot -Days 7 | ForEach-Object { $_.Entry })
    Assert-Equal ($f8Selected -join ';') 'SelfX-Logs\SelfXService.log;SelfX-Logs\SelfXService.log.2.old;SelfX-Logs\SelfXService.log.3.old;SelfX-Logs\SelfXService.log.old;SelfX-Logs\SelfXService.Requests.log;SelfX-Logs\SelfXService.Requests.log.2.old;SelfX-Logs\SelfXService.Requests.log.3.old;SelfX-Logs\SelfXService.Requests.log.old' 'F8: both service logs and their three older files are always added (40 days old), no other name'
    $logRoot = $savedLogRoot
    $env:SELFX_CALLER_SID = $me
    $meFolder = Join-Path $root $me
    $script:aclCalls = @()
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    Assert-Equal ($output | Select-Object -Last 1) 0 'Report with SelfX logs created'
    Assert-Equal (@($output) -contains 'SelfX logs added: 4 file(s)') $true 'Number of SelfX logs reported'
    $zipPath = @(Get-ChildItem -LiteralPath $meFolder -Filter '*.zip')[0].FullName
    $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        Assert-Equal $names.Count 6 'Zip: report, 4 SelfX machine logs and the problem report of the own account'
        Assert-Equal (@($names | Where-Object { $_ -eq 'SelfX-Problembericht.md' }).Count) 1 'Zip: an administrator gets the problem report of the own account'
        Assert-Equal (@($names | Where-Object { $_ -like '*Own-Actions*' }).Count) 0 'Zip: an administrator gets no Own-Actions.txt (the full logs are in the report)'
        Assert-Equal (@($names | Where-Object { $_ -like '*User*' }).Count) 0 'Zip: no user logs from the System action'
        $reader = New-Object System.IO.StreamReader($zip.GetEntry('SelfX-Logs\SelfXService.log').Open())
        Assert-Equal $reader.ReadToEnd() 'service log' 'Zip: content of the service log'
        $reader.Dispose()
    } finally { $zip.Dispose() }
    Set-TestConfig 7 False
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    $text = [IO.File]::ReadAllText(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.txt')[0].FullName)
    Assert-Equal ($text.StartsWith($script:collectorContent) -and $text.Contains('SelfX logs (ProgramData\SelfXService\Logs)') -and $text.Contains("----- SelfX-Logs\SelfXService.log -----`r`nservice log")) $true 'Text report: SelfX machine logs appended as last section'
    Assert-Equal ($text.Contains('my gui log') -or $text.Contains('other user') -or $text.Contains('not a log') -or $text.Contains('health old')) $false 'Text report: no user logs (not read as SYSTEM), no other files, no old logs'
    Assert-Equal $script:collectorUserView $false 'Administrator: the collector runs without -UserView (full report)'
    Remove-Item -LiteralPath $meFolder -Recurse -Force

    # --- R2-R4: the administrator report with the run files of the debug mode and the debug generations --------------
    Set-TestLogRights $logRoot
    New-LogFile 'SelfXService.log.2.old' 1 'debug generation 2'
    New-LogFile 'SelfXService.log.3.old' 1 'debug generation 3'
    $runsDir = Join-Path $logRoot 'Runs'
    [void][IO.Directory]::CreateDirectory($runsDir)
    $stampNow = (Get-Date).ToUniversalTime().ToString("yyyyMMdd'T'HHmmss'Z'")
    $runName = "$stampNow-ABCDEFGH-SelfX_Device_SyncTime.log"
    $runBody = "SelfX run file (debug mode)`r`nRun ID: ABCDEFGH`r`nScript: SelfX_Device_SyncTime.ps1`r`nCaller SID: S-1-5-21-9-9-9-1001`r`nOutput (out = standard output, err = error output):`r`n    out | admin sees C:\Users\jdoe unfiltered`r`n"
    [IO.File]::WriteAllText((Join-Path $runsDir $runName), $runBody)
    [IO.File]::WriteAllText((Join-Path $runsDir "20200101T000000Z-JKMNPQRS-Old.log"), $runBody)
    (Get-Item -LiteralPath (Join-Path $runsDir '20200101T000000Z-JKMNPQRS-Old.log')).LastWriteTime = (Get-Date).AddDays(-30)
    [IO.File]::WriteAllText((Join-Path $runsDir 'notes.log'), 'not a run file')
    [IO.File]::WriteAllText((Join-Path $runsDir "$stampNow-TVWXYZ23-Big.log"), ('x' * (1MB + 1)))
    $runTarget = Join-Path $temp 'RunTarget'
    [void][IO.Directory]::CreateDirectory($runTarget)
    $runJunction = Join-Path $runsDir "$stampNow-HJKMNPQR-Link.log"
    New-Item -ItemType Junction -Path $runJunction -Target $runTarget | Out-Null
    $env:SELFX_CALLER_ADMIN = '1'
    $env:SELFX_CALLER_SID = $me
    Set-TestConfig 7 True
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    Assert-Equal ($output | Select-Object -Last 1) 0 'Administrator with run files: report created'
    Assert-Equal (@($output) -contains 'Run files of the debug mode added: 1 file(s)') $true "Administrator: one run file added (not the old one, not a wrong name, not over 1 MB, not a link) ($(@($output) -join ' | '))"
    $zip = [IO.Compression.ZipFile]::OpenRead(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.zip')[0].FullName)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        Assert-Equal (@($names | Where-Object { $_ -ceq "SelfX-Logs\Runs\$runName" }).Count) 1 'Administrator: the run file is in the zip as SelfX-Logs\Runs\<name>'
        Assert-Equal (@($names | Where-Object { $_ -like 'SelfX-Logs\Runs\*' }).Count) 1 'Administrator: no other entry below SelfX-Logs\Runs'
        Assert-Equal (@($names | Where-Object { $_ -ceq 'SelfX-Logs\SelfXService.log.2.old' -or $_ -ceq 'SelfX-Logs\SelfXService.log.3.old' }).Count) 2 'Administrator: SelfXService.log.2.old and .3.old are in the zip'
        $reader = New-Object System.IO.StreamReader($zip.GetEntry("SelfX-Logs\Runs\$runName").Open())
        Assert-Equal ($reader.ReadToEnd().Contains('C:\Users\jdoe unfiltered')) $true 'Administrator: the run file is not filtered'
        $reader.Dispose()
    } finally { $zip.Dispose() }
    Set-TestConfig 7 False
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    $text = [IO.File]::ReadAllText(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.txt')[0].FullName)
    Assert-Equal ($text.Contains("----- SelfX-Logs\Runs\$runName -----") -and $text.Contains("----- SelfX-Logs\SelfXService.log.2.old -----") -and $text.Contains('SelfX-Problembericht.md') -and -not $text.Contains('SelfX actions of the user')) $true 'Administrator text report: run files, debug generations and the problem report as sections, no own-actions section'
    Set-TestConfig 7 True
    # The limit of 30 MB (a constant): when it is reached, no further log and no run file is added.
    $savedLimit = $Script:SelfXReportLogLimitBytes
    $Script:SelfXReportLogLimitBytes = 10
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    $Script:SelfXReportLogLimitBytes = $savedLimit
    $zip = [IO.Compression.ZipFile]::OpenRead(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.zip')[0].FullName)
    try { Assert-Equal (@($zip.Entries | Where-Object { $_.FullName -like 'SelfX-Logs\*' }).Count) 1 'Administrator: after the limit no further log or run file' } finally { $zip.Dispose() }
    Assert-Equal (@($output | Where-Object { "$_" -like 'SelfX logs: limit of * MB reached*' }).Count) 1 'Administrator: the limit is said in the output'
    Assert-Equal ($Script:SelfXReportLogLimitBytes) 30MB 'Administrator: the limit of all SelfX logs is 30 MB'
    # Logs\Runs as a junction, or with a write right for Users: nothing of it is read, a line says it.
    [IO.Directory]::Delete($runJunction)
    $runsMoved = Join-Path $temp 'RunsReal'
    [IO.Directory]::Move($runsDir, $runsMoved)
    New-Item -ItemType Junction -Path $runsDir -Target $runsMoved | Out-Null
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    Assert-Equal (@($output) -contains 'Run files not added: Logs\Runs is a link or can be changed by an account other than SYSTEM and administrators.') $true 'Administrator: Logs\Runs as a junction is not read'
    Assert-Equal (@($output | Where-Object { "$_" -like 'Run files of the debug mode added*' }).Count) 0 'Administrator: no run file through the junction'
    [IO.Directory]::Delete($runsDir)
    [IO.Directory]::Move($runsMoved, $runsDir)
    Add-TestRule $runsDir 'S-1-5-32-545' 'Modify'
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    Assert-Equal (@($output) -contains 'Run files not added: Logs\Runs is a link or can be changed by an account other than SYSTEM and administrators.') $true 'Administrator: Logs\Runs with a write right for Users (S-1-5-32-545) is not read'
    Set-TestLogRights $runsDir
    Remove-Item -LiteralPath $meFolder -Recurse -Force

    # --- R2-R16 a: helper files that cannot be loaded give a fixed line in the output of the action, the report is still made ---
    $savedAvailable = $Script:SelfXOwnRunsAvailable
    $Script:SelfXOwnRunsAvailable = $false
    $Script:SelfXOwnRunsLoadError = 'FileNotFoundException'
    $env:SELFX_CALLER_SID = $me
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
    $Script:SelfXOwnRunsAvailable = $savedAvailable
    Assert-Equal ($output | Select-Object -Last 1) 0 'Helpers missing: the report is still created'
    Assert-Equal (@($output) -contains 'Own actions and problem report not added: SelfXPrivacy.ps1 or SelfXOwnRuns.ps1 could not be loaded (FileNotFoundException).') $true 'Helpers missing: a fixed line in the output of the action'
    Remove-Item -LiteralPath $meFolder -Recurse -Force

    # --- R2-R6 b: the collector as a whole for a normal user with the logs of two users --------------------------------
    $ownLogRoot = Join-Path $temp 'OwnLogs'
    [void][IO.Directory]::CreateDirectory($ownLogRoot)
    Set-TestLogRights $ownLogRoot
    $otherSid = 'S-1-5-21-9-9-9-1001'
    $stamp = { param([int]$Minutes) (Get-Date).AddMinutes(-$Minutes).ToString('yyyy-MM-dd HH:mm:ss') }
    $ownService = @(
        "$(& $stamp 50)  Start 'SelfX_Device_SyncTime.ps1' for $me requested by TEST\me (timeout 900 s, run ABCDEFGH).",
        "$(& $stamp 49)  End 'SelfX_Device_SyncTime.ps1' for $me requested by TEST\me: DONE 4 after 3 s (run ABCDEFGH, process start 5 ms).",
        "    own output line",
        "$(& $stamp 40)  End 'SelfX_Device_GpUpdate.ps1' for $otherSid requested by TEST\other: DONE 1 after 3 s (run TVWXYZ23, process start 5 ms).",
        "    output of the other user",
        "$(& $stamp 30)  Background health check: DONE 0 after 3 s (run 4567TVWX, process start 5 ms).",
        "$(& $stamp 20)  End 'HealthStatus.ps1' for $me requested by TEST\me: DONE 1 after 3 s (run HJKMNPQR, process start 5 ms)."
    ) -join "`r`n"
    [IO.File]::WriteAllText((Join-Path $ownLogRoot 'SelfXService.log'), $ownService + "`r`n")
    [void][IO.Directory]::CreateDirectory((Join-Path $ownLogRoot 'Runs'))
    $ownRunStamp = (Get-Date).ToUniversalTime().ToString("yyyyMMdd'T'HHmmss'Z'")
    [IO.File]::WriteAllText((Join-Path $ownLogRoot "Runs\$ownRunStamp-ABCDEFGH-SelfX_Device_SyncTime.log"), "SelfX run file (debug mode)`r`nRun ID: ABCDEFGH`r`nScript: SelfX_Device_SyncTime.ps1`r`nCaller SID: $me`r`nResult: DONE 4`r`nOutput (out = standard output, err = error output):`r`n    out | own run file line password=hunter2`r`n")
    [IO.File]::WriteAllText((Join-Path $ownLogRoot "Runs\$ownRunStamp-TVWXYZ23-SelfX_Device_GpUpdate.log"), "SelfX run file (debug mode)`r`nRun ID: TVWXYZ23`r`nScript: SelfX_Device_GpUpdate.ps1`r`nCaller SID: $otherSid`r`nResult: DONE 1`r`nOutput (out = standard output, err = error output):`r`n    out | run file line of the other user`r`n")
    Remove-Item Env:\SELFX_CALLER_ADMIN -ErrorAction SilentlyContinue
    Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue
    $env:SELFX_CALLER_SID = $me
    foreach ($compressed in @($true, $false)) {
        Set-TestConfig 7 $(if ($compressed) { 'True' } else { 'False' })
        $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $ownLogRoot)
        Assert-Equal ($output | Select-Object -Last 1) 0 "Normal user ($(if ($compressed) { 'zip' } else { 'text' })): report created"
        if ($compressed) {
            $zip = [IO.Compression.ZipFile]::OpenRead(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.zip')[0].FullName)
            try {
                $reader = New-Object System.IO.StreamReader($zip.GetEntry('SelfX-Logs\Own-Actions.txt').Open()); $own = $reader.ReadToEnd(); $reader.Dispose()
                $reader = New-Object System.IO.StreamReader($zip.GetEntry('SelfX-Problembericht.md').Open()); $problem = $reader.ReadToEnd(); $reader.Dispose()
                Assert-Equal (@($zip.Entries | Where-Object { $_.FullName -like 'SelfX-Logs\Runs\*' }).Count) 0 'Normal user: no entry below SelfX-Logs\Runs'
            } finally { $zip.Dispose() }
        } else {
            $own = [IO.File]::ReadAllText(@(Get-ChildItem -LiteralPath $meFolder -Filter '*.txt')[0].FullName)
            $problem = $own
            Assert-Equal ($own.Contains('SelfX actions of the user (filtered)') -and $own.Contains('SelfX-Problembericht.md')) $true 'Normal user (text): both parts are sections of the text report'
        }
        $kind = $(if ($compressed) { 'zip' } else { 'text' })
        Assert-Equal ($own.Contains('ABCDEFGH') -and $own.Contains('own output line') -and $own.Contains('own run file line password=<secret>')) $true "Normal user ($kind): the own lines (service log and run file, filtered)"
        Assert-Equal ($own.Contains('TVWXYZ23') -or $own.Contains('output of the other user') -or $own.Contains('run file line of the other user') -or $own.Contains('4567TVWX') -or $own.Contains('HJKMNPQR') -or $own.Contains('hunter2')) $false "Normal user ($kind): nothing of the second user, no background run, no status check, no secret"
        Assert-Equal ($problem.Contains('- Run ID: ABCDEFGH') -and $problem.Contains('- Exit code: 4') -and -not $problem.Contains('TVWXYZ23')) $true "Normal user ($kind): the problem report describes the own failed action"
        Remove-Item -LiteralPath $meFolder -Recurse -Force
    }

    # --- User view for normal users -----------------------------------------------------
    # Only SELFX_CALLER_ADMIN=1 (set by the service from the client token) gives the full report; everything else is a normal user.
    foreach ($value in @('1', '0', '', 'true', 'yes', ' 1', '11')) {
        $env:SELFX_CALLER_ADMIN = $value
        Assert-Equal (Test-SelfXCallerIsAdmin) ($value -eq '1') "Caller admin flag '$value'"
    }
    Remove-Item Env:\SELFX_CALLER_ADMIN
    Assert-Equal (Test-SelfXCallerIsAdmin) $false 'Caller admin flag missing (older service): normal user'
    foreach ($value in @('0', $null)) {
        if ($null -eq $value) { Remove-Item Env:\SELFX_CALLER_ADMIN -ErrorAction SilentlyContinue } else { $env:SELFX_CALLER_ADMIN = $value }
        $env:SELFX_CALLER_SID = $me
        Set-TestConfig 7 True
        $output = @(Invoke-SelfXCollectLogs -ReportRoot $root -CollectorPath $collector -ConfigPath $config -LogRoot $logRoot)
        Assert-Equal ($output | Select-Object -Last 1) 0 'User view: report created'
        Assert-Equal $script:collectorUserView $true 'User view: the collector is started with -UserView'
        Assert-Equal $script:collectorCallerSid $me 'User view: the collector gets the SID of the caller'
        Assert-Equal (@($output) -contains 'Report scope: own data of the requesting user') $true 'User view: scope is logged'
        $zipPath = @(Get-ChildItem -LiteralPath $meFolder -Filter '*.zip')[0].FullName
        $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
        try {
            $names = @($zip.Entries | ForEach-Object { $_.FullName })
            Assert-Equal $names.Count 3 'User view: zip holds the report, the own actions and the problem report, no machine logs (the GUI adds the own user logs)'
            Assert-Equal (@($names | Where-Object { $_ -eq 'SelfX-Logs\Own-Actions.txt' -or $_ -eq 'SelfX-Logs/Own-Actions.txt' }).Count) 1 'User view: the own actions are in the zip'
            Assert-Equal (@($names | Where-Object { $_ -eq 'SelfX-Logs\SelfX-Problembericht.md' -or $_ -eq 'SelfX-Logs/SelfX-Problembericht.md' -or $_ -eq 'SelfX-Problembericht.md' }).Count) 1 'User view: the problem report is in the zip'
            Assert-Equal (@($names | Where-Object { $_ -like '*SelfXService*' -or $_ -like '*Runs*' }).Count) 0 'User view: no service log and no run file of the machine in the zip'
        } finally { $zip.Dispose() }
        Remove-Item -LiteralPath $meFolder -Recurse -Force
    }
    $env:SELFX_CALLER_ADMIN = '1'
    $env:SELFX_CALLER_SID = $sid
    Set-TestConfig 7 True

    # --- Failures ------------------------------------------------------------------------------
    $script:collectorContent = $null
    Assert-Equal (Invoke-Wrapper) 1 'Collector without report'
    $script:collectorContent = ''
    Assert-Equal (Invoke-Wrapper) 1 'Empty report'
    $script:collectorContent = 'report'
    Assert-Equal (Invoke-Wrapper (Join-Path $temp 'missing.ps1')) 1 'Collector missing'
    Remove-Item -LiteralPath $userFolder -Recurse -Force
    $target = Join-Path $temp 'JunctionTarget'
    [void][IO.Directory]::CreateDirectory($target)
    Set-Content -LiteralPath (Join-Path $target 'keep.txt') -Value 'must survive'
    $junction = $userFolder
    New-Item -ItemType Junction -Path $junction -Value $target | Out-Null
    Assert-Equal (Invoke-Wrapper) 1 'Junction as user folder refused'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $target 'keep.txt')) $true 'Junction target untouched'
    Assert-Equal @(Get-ChildItem -LiteralPath $target).Count 1 'Nothing written through the junction'
    [IO.Directory]::Delete($junction)
    $junction = $null

    # F1: a folder that another account may change (here Users with Modify) is never used by SYSTEM: no report, nothing deleted.
    # Folders of this account with inherited rules of the test folder pass (this account counts as trusted, like SYSTEM in production).
    [void][IO.Directory]::CreateDirectory($userFolder)
    Set-Content -LiteralPath (Join-Path $userFolder 'DeviceLogs-OLD-2.zip') -Value 'previous'
    Assert-Equal (Test-SafeFolder -Path $userFolder) $true 'F1: a folder of this account without foreign write rights is safe'
    Add-TestRule $userFolder 'S-1-5-32-545' 'Modify'
    Assert-Equal (Test-SafeFolder -Path $userFolder) $false 'F1: a folder that Users may change is not safe'
    Assert-Equal (Invoke-Wrapper) 1 'F1: a user folder that Users may change is refused'
    Assert-Equal @(Get-ChildItem -LiteralPath $userFolder -Force).Count 1 'F1: nothing written to or deleted from a user folder that Users may change'
    Remove-Item -LiteralPath $userFolder -Recurse -Force
    Add-TestRule $root 'S-1-5-32-545' 'Modify'
    Assert-Equal (Invoke-Wrapper) 1 'F1: a Reports folder that Users may change is refused'
    Assert-Equal (Test-Path -LiteralPath $userFolder) $false 'F1: no user folder is created in a Reports folder that Users may change'
    Remove-Item -LiteralPath $root -Recurse -Force
    # The cleaning of old reports leaves a folder alone that another account may change (it would delete through a folder that a user
    # controls); a safe folder of another user is cleaned as before.
    [void][IO.Directory]::CreateDirectory($root)
    $otherUnsafe = Join-Path $root 'S-1-5-21-1-2-3-1003'
    $otherSafe = Join-Path $root 'S-1-5-21-1-2-3-1004'
    foreach ($other in @($otherUnsafe, $otherSafe)) {
        [void][IO.Directory]::CreateDirectory($other)
        Set-Content -LiteralPath (Join-Path $other 'DeviceLogs-C.zip') -Value 'old'
        (Get-Item -LiteralPath (Join-Path $other 'DeviceLogs-C.zip')).LastWriteTime = (Get-Date).AddDays(-20)
    }
    Add-TestRule $otherUnsafe 'S-1-5-32-545' 'Modify'
    Assert-Equal (Invoke-Wrapper) 0 'F1: the report is made with a foreign-writable folder of another user in Reports'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $otherUnsafe 'DeviceLogs-C.zip')) $true 'F1: an old report in a folder that Users may change is not deleted'
    Assert-Equal (Test-Path -LiteralPath $otherSafe) $false 'F1: an old report in a safe folder of another user is deleted with its folder'
    # An old report that its user keeps open without delete sharing (every user may read the own folder) is kept with its folder and
    # counted; it never stops the report of the caller. Once it is closed, a later run removes it.
    $otherHeld = Join-Path $root 'S-1-5-21-1-2-3-1005'
    [void][IO.Directory]::CreateDirectory($otherHeld)
    $heldFile = Join-Path $otherHeld 'DeviceLogs-D.zip'
    Set-Content -LiteralPath $heldFile -Value 'old'
    (Get-Item -LiteralPath $heldFile).LastWriteTime = (Get-Date).AddDays(-20)
    $heldStream = [IO.File]::Open($heldFile, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        Assert-Equal (Invoke-Wrapper) 0 'An old report of another user that is in use does not stop the report of the caller'
    } finally { $heldStream.Dispose() }
    Assert-Equal (Test-Path -LiteralPath $heldFile) $true 'An old report that is in use is kept with its folder'
    Assert-Equal (@($script:wrapperOutput) -contains 'Old reports not removed (in use or not accessible): 1') $true 'The report that is in use is counted in the output, without its name'
    Assert-Equal (Invoke-Wrapper) 0 'Report made after the old report was closed'
    Assert-Equal (Test-Path -LiteralPath $otherHeld) $false 'The closed old report is removed with its folder'
    Assert-Equal (@($script:wrapperOutput | Where-Object { "$_" -like 'Old reports not removed*' }).Count) 0 'No count line when every old report was removed'
    # An own old report that is still open: the action ends with a reason instead of waiting, and nobody gets a right.
    $ownHeld = Join-Path (Join-Path $root $sid) 'DeviceLogs-HELD-1.zip'
    Set-Content -LiteralPath $ownHeld -Value 'old'
    $heldStream = [IO.File]::Open($ownHeld, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        Assert-Equal ((Invoke-Wrapper) -ne 0) $true 'An own report that is still open ends the action'
    } finally { $heldStream.Dispose() }
    Assert-Equal (@($script:aclCalls | Where-Object { $_[1] }).Count) 0 'An own report that is still open: no read right is given'
    Assert-Equal (Invoke-Wrapper) 0 'Report made after the own report was closed'
    # A file in the place of a folder is not a folder.
    $plainFile = Join-Path $temp 'PlainFile'
    Set-Content -LiteralPath $plainFile -Value 'x'
    Assert-Equal (Test-SafeFolder -Path $plainFile) $false 'F1: a file is not a safe folder'
    Assert-Equal (Test-SafeFolder -Path (Join-Path $temp 'MissingFolder')) $false 'F1: a missing folder is not safe'
    Assert-Throws { & $realSetReportAcl -Path $temp -ReaderSid $sid } 'Real icacls is not reachable in tests'

    # The other Send-SelfXSupportReport tests must not read the real ProgramData of the test machine.
    $PSDefaultParameterValues['Send-SelfXSupportReport:UsersRoot'] = (Join-Path $temp 'NoUserLogs')
    # R5b: the user logs of the report also come from %LOCALAPPDATA%\SelfX\Logs (order by mode): fixed to the client order and a folder that does not exist.
    $PSDefaultParameterValues['Add-SelfXUserLogsToReport:LocalRoot'] = (Join-Path $temp 'NoLocalLogs')
    $PSDefaultParameterValues['Add-SelfXUserLogsToReport:Mode'] = 'Client'

    # The reports of the tests belong to this account (or to the administrators in an elevated run), not to SYSTEM.
    $PSDefaultParameterValues['Send-SelfXSupportReport:TrustedOwnerSids'] = @('S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    # --- Report lookup and copy (SupportReport.ps1)----------------------------------------------
    Assert-Equal (Get-SelfXReportFolder -Root 'C:\R') ('C:\R\' + [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) 'Report folder of the current user'
    $reports = Join-Path $temp 'UserReports'
    Assert-Equal (Get-SelfXLatestReport -Folder $reports) $null 'Missing report folder'
    [void][IO.Directory]::CreateDirectory($reports)
    $dest = Join-Path $temp 'Copies'
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'NotFound' 'No report'
    Set-Content -LiteralPath (Join-Path $reports 'DeviceLogs-PC-1.zip') -Value 'older'
    (Get-Item -LiteralPath (Join-Path $reports 'DeviceLogs-PC-1.zip')).LastWriteTime = (Get-Date).AddMinutes(-5)
    Set-Content -LiteralPath (Join-Path $reports 'DeviceLogs-PC-2.zip') -Value 'newest'
    Set-Content -LiteralPath (Join-Path $reports 'DeviceLogs-PC-3.log') -Value 'other type'
    (Get-Item -LiteralPath (Join-Path $reports 'DeviceLogs-PC-3.log')).LastWriteTime = (Get-Date).AddMinutes(5)
    Set-Content -LiteralPath (Join-Path $reports 'Other.zip') -Value 'other name'
    (Get-Item -LiteralPath (Join-Path $reports 'Other.zip')).LastWriteTime = (Get-Date).AddMinutes(5)
    Assert-Equal (Get-SelfXLatestReport -Folder $reports).Name 'DeviceLogs-PC-2.zip' 'Newest DeviceLogs zip/txt selected'
    [void][IO.Directory]::CreateDirectory($dest)
    # B43: an own copy older than 14 days is deleted, a younger one stays (the user may still attach it).
    Set-Content -LiteralPath (Join-Path $dest 'DeviceLogs-PC-9-20261001-101010.zip') -Value 'old copy'
    (Get-Item -LiteralPath (Join-Path $dest 'DeviceLogs-PC-9-20261001-101010.zip')).LastWriteTime = (Get-Date).AddDays(-20)
    Set-Content -LiteralPath (Join-Path $dest 'DeviceLogs-PC-8-20261201-101010.zip') -Value 'younger copy'
    # Only copies of the own SID are deleted; in an elevated run the test files belong to the Administrators group otherwise.
    foreach ($ownCopy in 'DeviceLogs-PC-9-20261001-101010.zip', 'DeviceLogs-PC-8-20261201-101010.zip') { Set-TestOwner (Join-Path $dest $ownCopy) }
    Set-Content -LiteralPath (Join-Path $dest 'notes.txt') -Value 'user file'

    # A report that neither SYSTEM nor the administrators wrote (another user made the folder) is not attached.
    $foreign = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest -TrustedOwnerSids @('S-1-5-21-1-2-3-4')
    Assert-Equal "$($foreign.Status)|$($foreign.Path)" 'Error|' 'A report of another owner is not attached'
    $reportLink = Join-Path $temp 'ReportLink'
    New-Item -ItemType Junction -Path $reportLink -Value $reports | Out-Null
    try { Assert-Equal (Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reportLink -Destination $dest).Status 'Error' 'A report folder that is a link is not used' }
    finally { [IO.Directory]::Delete($reportLink) }

    # --- Classic Outlook through COM -------------------------------------------------------------
    $script:classicOutlook = $true
    $script:comFails = $false
    $script:started = @()
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'Device logs from PC' -Body "Hello`r`n`r`nIssue:" -ReportFolder $reports -Destination $dest
    $copy = Join-Path $dest 'DeviceLogs-PC-2.zip'
    Assert-Equal $result.Status 'Outlook' 'Outlook COM used'
    Assert-Equal $result.Path $copy 'Attached copy path'
    Assert-Equal (Get-Content -LiteralPath $copy -Raw).Trim() 'newest' 'Copy content'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $dest 'DeviceLogs-PC-9-20261001-101010.zip')) $false 'Copy older than 14 days removed'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $dest 'DeviceLogs-PC-8-20261201-101010.zip')) $true 'Younger copy kept'
    Assert-Equal (Test-Path -LiteralPath (Join-Path $dest 'notes.txt')) $true 'Other user files kept'
    Assert-Equal $script:fakeMail.To 'help@contoso.com' 'Recipient'
    Assert-Equal $script:fakeMail.Subject 'Device logs from PC' 'Subject'
    Assert-Equal $script:fakeMail.Body "Hello`r`n`r`nIssue:" 'Body'
    Assert-Equal ($script:fakeMail.Attached -join '|') $copy 'Attachment'
    Assert-Equal $script:fakeMail.Shown 'Modal=False' 'E-mail displayed, not modal and not sent'
    Assert-Equal $script:started.Count 0 'No process started with Outlook COM'
    $result = Send-SelfXSupportReport -To '' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'Outlook' 'Outlook without support address'
    Assert-Equal $script:fakeMail.To $null 'Empty recipient is not set'

    # --- outlook.exe /a ---------------------------------------------------------------------------
    $script:classicOutlook = $false
    $script:outlookPath = 'Z:\Office\OUTLOOK.EXE'
    $script:started = @()
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'OutlookCommandLine' 'outlook.exe fallback'
    Assert-Equal $script:started.Count 1 'One process'
    Assert-Equal $script:started[0][0] 'Z:\Office\OUTLOOK.EXE' 'outlook.exe path'
    Assert-Equal $script:started[0][1] "/a `"$copy`"" 'outlook.exe /a argument'
    Assert-Equal ($result.Message -like 'Outlook: Classic Outlook is not installed*') $true 'COM failure reported'
    $script:classicOutlook = $true
    $script:comFails = $true
    $script:started = @()
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'OutlookCommandLine' 'COM error falls back to outlook.exe'

    # --- Default mail app (mailto) and Explorer ---------------------------------------------------------
    $script:outlookPath = $null
    $script:started = @()
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'Device logs from PC' -Body "Hello & bye`r`nLine 2" -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'Manual' 'Manual fallback'
    Assert-Equal $script:started.Count 2 'mailto and Explorer'
    Assert-Equal $script:started[0][0] 'mailto:help@contoso.com?subject=Device%20logs%20from%20PC&body=Hello%20%26%20bye%0D%0ALine%202' 'mailto URI is encoded'
    Assert-Equal $script:started[1][0] 'Z:\SelfX-Nonexistent-Test-Windows\explorer.exe' 'Explorer from SystemRoot'
    Assert-Equal $script:started[1][1] "/select,`"$copy`"" 'Explorer selects the report'
    $script:startFails = @('mailto')
    $script:started = @()
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'Manual' 'Missing mail app still shows the file'
    Assert-Equal $script:started.Count 1 'Explorer only'
    $script:startFails = @('mailto', 'Z:\SelfX-Nonexistent-Test-Windows\explorer.exe')
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $dest
    Assert-Equal $result.Status 'Error' 'All methods failed'
    $script:startFails = @()
    $blocked = Join-Path $temp 'blocked'
    Set-Content -LiteralPath $blocked -Value 'a file, not a folder'
    $result = Send-SelfXSupportReport -To 'x' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination $blocked
    Assert-Equal $result.Status 'Error' 'Copy failure'

    # --- Own user logs added by the GUI with the rights of the user -------------------------------
    $usersRoot = Join-Path $logRoot 'Users'
    New-LogFile "Users\$me\old_2026-09-01.log" 30 'old user log'
    New-LogFile "Users\$me\notes.txt" 0 'not a log'
    # F26: the folder of the own SID is read only when that SID owns it (an elevated test creates folders owned by Administrators).
    Set-TestOwner (Join-Path $usersRoot $me)
    $mine = @(Get-SelfXUserLogFiles -UsersRoot $usersRoot -Sid $me -Days 7 | ForEach-Object { $_.Entry })
    Assert-Equal ($mine -join ';') "SelfX-Logs\User\SelfX_$logDay.log" 'User logs: only *.log of the last days from the folder of the own SID'
    # Files that another account owns in a folder (for example planted in a folder created in advance) are skipped.
    Assert-Equal (@(Get-SelfXUserLogFiles -UsersRoot $usersRoot -Sid 'S-1-5-21-9-9-9-1001' -Days 7).Count) 0 'User logs: files not owned by the SID are skipped'
    $outside = Join-Path $temp 'Outside'; [void][IO.Directory]::CreateDirectory($outside); [IO.File]::WriteAllText((Join-Path $outside 'secret.log'), 'secret')
    $linkSid = 'S-1-5-21-9-9-9-1002'
    New-Item -ItemType Junction -Path (Join-Path $usersRoot $linkSid) -Value $outside | Out-Null
    Assert-Equal (@(Get-SelfXUserLogFiles -UsersRoot $usersRoot -Sid $linkSid -Days 7).Count) 0 'User logs: a junction as user folder is not followed'
    [IO.Directory]::Delete((Join-Path $usersRoot $linkSid))
    Assert-Equal (@(Get-SelfXUserLogFiles -UsersRoot (Join-Path $temp 'NoSuchFolder') -Sid $me -Days 7).Count) 0 'User logs: missing folder'
    foreach ($case in @(@('99', 7), @('0', 7), @('abc', 7), @('', 7), @('14', 14), @('1', 1), @('60', 60))) {
        Assert-Equal (ConvertTo-SelfXLogDays $case[0]) $case[1] "Days '$($case[0])'"
    }
    # F26: Read-SelfXUserLogText accepts only a file of the own SID (an elevated run creates files owned by Administrators).
    Set-TestOwner (Join-Path $logRoot "Big_$logDay.log")
    $tail = Read-SelfXUserLogText -Path (Join-Path $logRoot "Big_$logDay.log") -AllowedRoots @($logRoot)
    # F26: the owner is checked at the open handle: a file of another owner is not read.
    $ownRoots = @((Join-Path $usersRoot $me))
    function Get-RefusalReason([scriptblock]$Read) { try { $null = & $Read; return 'read' } catch [Security.SecurityException] { return $_.Exception.Message } catch { return $_.Exception.GetType().Name } }
    Assert-Equal (Get-RefusalReason { Read-SelfXUserLogText -Path (Join-Path $usersRoot "$me\SelfX_$logDay.log") -AllowedRoots $ownRoots -Sid 'S-1-5-21-9-9-9-1001' }) 'owner' 'F26: Read-SelfXUserLogText refuses a file that another account owns'
    Assert-Equal (Read-SelfXUserLogText -Path (Join-Path $usersRoot "$me\SelfX_$logDay.log") -AllowedRoots $ownRoots -Sid $me) 'my gui log' 'F26: Read-SelfXUserLogText reads a file of the own SID'
    # The check of the session report (Open-SelfXOwnLogFile): only below the own folders, no folder, no link.
    Assert-Equal (Get-RefusalReason { Read-SelfXUserLogText -Path (Join-Path $usersRoot "$me\SelfX_$logDay.log") -AllowedRoots @((Join-Path $temp 'Elsewhere')) -Sid $me }) 'outside' 'Report: a log outside the own folders is not read'
    Assert-Equal (Get-RefusalReason { Read-SelfXUserLogText -Path (Join-Path $usersRoot ("$me\..\$me" + 'x\SelfX.log')) -AllowedRoots $ownRoots -Sid $me }) 'outside' 'Report: a path with .. out of the own folder is not read'
    Assert-Equal (Get-RefusalReason { Read-SelfXUserLogText -Path (Join-Path $usersRoot $me) -AllowedRoots @($usersRoot) -Sid $me }) 'notfile' 'Report: a folder is not read'
    $fileLink = Join-Path $usersRoot "$me\Link_$logDay.log"
    $linkMade = $false
    try { $null = New-Item -ItemType SymbolicLink -Path $fileLink -Target (Join-Path $usersRoot "$me\SelfX_$logDay.log") -ErrorAction Stop; $linkMade = $true } catch { Write-Output "SKIP: a file link needs the right to create symbolic links ($($_.Exception.GetType().Name))" }
    if ($linkMade) {
        Assert-Equal (Get-RefusalReason { Read-SelfXUserLogText -Path $fileLink -AllowedRoots $ownRoots -Sid $me }) 'link' 'Report: a file link is not read'
        [IO.File]::Delete($fileLink)
    }
    $supportText = [IO.File]::ReadAllText((Join-Path $sources 'SupportReport.ps1'))
    $listStart = $supportText.IndexOf('function Get-SelfXUserLogFiles {')
    $listBody = $supportText.Substring($listStart, $supportText.IndexOf("`n}", $listStart) - $listStart)
    Assert-Equal ($listBody.IndexOf('if ($folderOwner -ne $Sid) { return $files }') -ge 0 -and $listBody.IndexOf('if ($folderOwner -ne $Sid) { return $files }') -lt $listBody.IndexOf('Get-ChildItem -LiteralPath $folder')) $true 'F26: the owner of Logs\Users\<SID> is checked before the folder is listed'
    Assert-Equal ([regex]::Matches($supportText, 'Read-SelfXUserLogText -Path \$log\.Path -AllowedRoots \$roots -Sid \$Sid').Count) 2 'F26: both report kinds read the user logs with the SID of the user and the own folders'
    $readBody = $supportText.Substring($supportText.IndexOf('function Read-SelfXUserLogText {'), 1200)
    Assert-Equal ($readBody.Contains('Open-SelfXOwnLogFile -Path $Path -AllowedRoots $AllowedRoots -Sid $Sid') -and $readBody -notmatch 'FileStream\]::new') $true 'Report: Read-SelfXUserLogText opens the log only through Open-SelfXOwnLogFile'
    $sessionText = [IO.File]::ReadAllText((Join-Path $sources 'SessionReport.ps1'))
    Assert-Equal ($sessionText.Contains('$stream = Open-SelfXOwnLogFile -Path $Path -AllowedRoots $AllowedRoots -Sid $Sid') -and $sessionText -notmatch 'FileStream\]::new|PSEdition') $true 'Report: the session report uses the same check and has no branch for Windows PowerShell 5.1'
    Assert-Equal ($tail.StartsWith('[... only the last 2 MB') -and $tail.Length -lt 2.2MB) $true 'User logs: only the last 2 MB of a large file'

    # zip copy: the user log is added as SelfX-Logs\User\<name>, other users' logs never
    $copyZip = Join-Path $temp 'Copy.zip'
    $archive = [IO.Compression.ZipFile]::Open($copyZip, [IO.Compression.ZipArchiveMode]::Create)
    try { [void]$archive.CreateEntry('Report.txt') } finally { $archive.Dispose() }
    # R5b: the report also looks into %LOCALAPPDATA%\SelfX\Logs of the user; the test points it to a folder that does not exist (the host may have logs there).
    $noLocal = Join-Path $temp 'NoLocalLogs'
    Assert-Equal (Add-SelfXUserLogsToReport -Report $copyZip -UsersRoot $usersRoot -LocalRoot $noLocal -Mode Client -Sid $me -Days 7) 1 'Zip copy: one user log added'
    $zip = [IO.Compression.ZipFile]::OpenRead($copyZip)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        Assert-Equal ($names -join ';') "Report.txt;SelfX-Logs\User\SelfX_$logDay.log" 'Zip copy: report and the own user log'
        $reader = New-Object System.IO.StreamReader($zip.GetEntry("SelfX-Logs\User\SelfX_$logDay.log").Open())
        Assert-Equal $reader.ReadToEnd() 'my gui log' 'Zip copy: content of the user log'
        $reader.Dispose()
    } finally { $zip.Dispose() }

    # text copy: appended as a last section
    $copyTxt = Join-Path $temp 'Copy.txt'
    [IO.File]::WriteAllText($copyTxt, 'report')
    Assert-Equal (Add-SelfXUserLogsToReport -Report $copyTxt -UsersRoot $usersRoot -LocalRoot $noLocal -Mode Client -Sid $me -Days 7) 1 'Text copy: one user log added'
    $text = [IO.File]::ReadAllText($copyTxt)
    Assert-Equal ($text.StartsWith('report') -and $text.Contains('SelfX logs of the user') -and $text.Contains("----- SelfX-Logs\User\SelfX_$logDay.log -----`r`nmy gui log")) $true 'Text copy: user log appended as last section'
    Assert-Equal ($text.Contains('other user') -or $text.Contains('old user log') -or $text.Contains('not a log')) $false 'Text copy: no other users, no old logs, no other files'
    Assert-Equal (Add-SelfXUserLogsToReport -Report $copyTxt -UsersRoot (Join-Path $temp 'NoSuchFolder') -LocalRoot $noLocal -Mode Client -Sid $me -Days 7) 0 'Nothing to add: copy unchanged'
    # R5b-R (R8): SelfX above the profile folder is a junction: no entry of the profile folder (the same check as the writer).
    $parentLinkTarget = Join-Path $temp 'ParentLinkTarget'
    [void][IO.Directory]::CreateDirectory((Join-Path $parentLinkTarget 'Logs'))
    $parentLinkLog = Join-Path $parentLinkTarget "Logs\SelfX_$logDay.log"
    [IO.File]::WriteAllText($parentLinkLog, 'log through a link')
    Set-TestOwner $parentLinkLog
    $parentLinkSelfX = Join-Path $temp 'ParentLinkProfile\SelfX'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $parentLinkSelfX))
    New-Item -ItemType Junction -Path $parentLinkSelfX -Value $parentLinkTarget | Out-Null
    try {
        Assert-Equal @(Get-SelfXUserLogFiles -Folder (Join-Path $parentLinkSelfX 'Logs') -EntryFolder Local -Sid $me -Days 7).Count 0 'User logs: SelfX above the profile folder is a junction: nothing is read'
        $copyLink = Join-Path $temp 'CopyLink.txt'
        [IO.File]::WriteAllText($copyLink, 'report')
        Assert-Equal (Add-SelfXUserLogsToReport -Report $copyLink -UsersRoot (Join-Path $temp 'NoSuchFolder') -LocalRoot (Join-Path $parentLinkSelfX 'Logs') -Mode TerminalServer -Sid $me -Days 7) 0 'User logs (terminal server): SelfX as a junction adds nothing'
    } finally { [IO.Directory]::Delete($parentLinkSelfX) }
    # R5b-R: the background runspace of the window has SupportReport.ps1 but not SelfXEnvironment.ps1. Then the mode given by the caller decides
    # the order of the places; only the exact mode Client reads Logs\Users first (fail closed).
    $savedOrder = $null
    if (Test-Path -LiteralPath 'Function:\Get-SelfXUserLogOrder') { $savedOrder = ${function:Get-SelfXUserLogOrder}; Remove-Item -LiteralPath 'Function:\Get-SelfXUserLogOrder' }
    try {
        Assert-Equal ((Get-SelfXUserLogPlaces -Mode 'Client') -join '|') 'Users|Local' 'User logs without SelfXEnvironment.ps1: mode Client reads Logs\Users first'
        Assert-Equal ((Get-SelfXUserLogPlaces -Mode 'TerminalServer') -join '|') 'Local|Users' 'User logs without SelfXEnvironment.ps1: mode TerminalServer reads the profile first'
        Assert-Equal ((Get-SelfXUserLogPlaces -Mode '') -join '|') 'Local|Users' 'User logs without SelfXEnvironment.ps1: no mode reads the profile first (fail closed)'
        Assert-Equal ((Get-SelfXUserLogPlaces -Mode 'client') -join '|') 'Local|Users' 'User logs without SelfXEnvironment.ps1: another spelling is not the client (fail closed)'
    } finally { if ($savedOrder) { Set-Item -Path 'Function:script:Get-SelfXUserLogOrder' -Value $savedOrder } }
    $windowText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    Assert-Equal ($windowText -match 'Mode\s+= "\$\(\$Global:SelfX_Environment\.Mode\)"') $true 'Device report: the window passes its mode to the background runspace'
    $reportText = [IO.File]::ReadAllText((Join-Path $sources 'SupportReport.ps1'))
    Assert-Equal ($reportText -match 'Add-SelfXUserLogsToReport -Report \$copy [^\r\n]*@placeArgs') $true 'Device report: Send-SelfXSupportReport passes the mode on'

    # end to end: Send-SelfXSupportReport adds the logs to the COPY only; the System report stays untouched
    $script:classicOutlook = $true
    $script:comFails = $false
    $realReports = Join-Path $temp 'RealZipReports'
    [void][IO.Directory]::CreateDirectory($realReports)
    $systemZip = Join-Path $realReports 'DeviceLogs-PC-9.zip'
    $archive = [IO.Compression.ZipFile]::Open($systemZip, [IO.Compression.ZipArchiveMode]::Create)
    try { [void]$archive.CreateEntry('DeviceLogs-PC-9.txt') } finally { $archive.Dispose() }
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $realReports -Destination (Join-Path $temp 'RealCopies') -UsersRoot $usersRoot -Days 7
    Assert-Equal $result.Status 'Outlook' 'Send: e-mail opened'
    Assert-Equal $result.UserLogs 1 'Send: user log added to the copy'
    $zip = [IO.Compression.ZipFile]::OpenRead($result.Path)
    try { Assert-Equal $zip.Entries.Count 2 'Send: copy holds report and user log' } finally { $zip.Dispose() }
    $zip = [IO.Compression.ZipFile]::OpenRead($systemZip)
    try { Assert-Equal $zip.Entries.Count 1 'Send: the System report itself is not changed' } finally { $zip.Dispose() }
    # A broken copy never stops the e-mail
    $result = Send-SelfXSupportReport -To 'help@contoso.com' -Subject 'S' -Body 'B' -ReportFolder $reports -Destination (Join-Path $temp 'BrokenCopies') -UsersRoot $usersRoot -Days 7
    Assert-Equal $result.Status 'Outlook' 'Send: a copy that is not a valid zip still opens the e-mail'
    Assert-Equal $result.UserLogs 0 'Send: no user logs counted for a broken copy'
    Assert-Equal (Get-Content -LiteralPath $result.Path -Raw).Trim() 'newest' 'Send: broken copy unchanged'

    # --- Catalogue: Post_Action and translations ---------------------------------------------------------
    $catalog = New-Object System.Xml.XmlDocument
    $catalog.Load("$sources\Issues_List.xml")
    [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'de')
    $quick = @(Get-SelfXLocalizedActions -Catalog $catalog -Section 'Quick_Solution')
    $detailed = @(Get-SelfXLocalizedActions -Catalog $catalog -Section 'Detailed_Solution')
    $mailActions = @($quick + $detailed | Where-Object { $_.Post_Action -eq 'MailReport' })
    Assert-Equal $mailActions.Count 2 'Two MailReport actions'
    foreach ($action in $mailActions) {
        Assert-Equal $action.Context 'System' "$($action.Id) runs as System"
        Assert-Equal $action.Script 'SelfX_Device_CollectLogs.ps1' "$($action.Id) script"
        Assert-Equal (Test-Path -LiteralPath (Join-Path "$sources\Scripts_to_run" $action.Script)) $true "$($action.Id) script exists"
    }
    Assert-Equal (Test-Path -LiteralPath "$sources\Scripts_to_run\Collect-DeviceLogs.ps1") $true 'Collector is packaged'
    Assert-Equal ($quick | Where-Object Id -eq 'Q_Device_SendLogs').Name 'Protokolle deines Geräts sammeln und per E-Mail an den Support senden' 'German action name'
    Assert-Equal (($quick | Where-Object Id -eq 'Q_Device_SendLogs').Alerte_MSG -like 'SelfX sammelt jetzt*') $true 'German confirmation text'
    Assert-Equal @($quick + $detailed | Where-Object { $_.Id -notlike '*_SendLogs' -and $_.Id -notlike '*_SendSessionLogs' -and $_.Post_Action -ne '' }).Count 0 'Other actions have no Post_Action'
    $pwAction = $detailed | Where-Object Id -eq 'D_Account_PasswordReset'
    Assert-Equal "$($pwAction.Context)|$($pwAction.Link)|$($pwAction.Script)|$($pwAction.CategoryId)|$($pwAction.Category)" 'Link|Link_PasswordReset||Account|Konto' 'Link action: Context, Link key, no script, German category'
    Assert-Equal ($pwAction.Name -like 'Passwort vergessen*') $true 'Link action: German name'
    # Link actions are shown only when their setting of Tool_Config.xml is a valid https address (Select-SelfXLinkActions of Self_X.ps1).
    . "$sources\SupportLinks.ps1"
    $selectDef = ([System.Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1", [ref]$null, [ref]$null)).Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Select-SelfXLinkActions' }, $true)
    Assert-Equal ($selectDef -ne $null) $true 'Select-SelfXLinkActions found in Self_X.ps1'
    . ([scriptblock]::Create($selectDef.Extent.Text))
    $script:linkConfig = @{}
    function Get-SelfXText($Name, $Default) { if ($script:linkConfig.ContainsKey($Name)) { return $script:linkConfig[$Name] }; return $Default }
    function Write-SelfXLog { param($Message, $Level) }
    $linkRows = @([pscustomobject]@{ Id = 'A'; Context = 'Link'; Link = 'Link_A' }, [pscustomobject]@{ Id = 'B'; Context = 'Link'; Link = 'Link_B' }, [pscustomobject]@{ Id = 'C'; Context = 'User'; Link = '' })
    $script:linkConfig = @{ Link_A = 'https://example.com/a'; Link_B = 'http://example.com/b' }
    Assert-Equal ((@(Select-SelfXLinkActions $linkRows) | ForEach-Object Id) -join ',') 'A,C' 'Link actions: invalid address hides the action, other actions stay'
    $script:linkConfig = @{ Link_A = 'Off'; Link_B = 'https://example.com/b' }
    Assert-Equal ((@(Select-SelfXLinkActions $linkRows) | ForEach-Object Id) -join ',') 'B,C' 'Link actions: Off hides the action'
    $script:linkConfig = @{}
    Assert-Equal ((@(Select-SelfXLinkActions $linkRows) | ForEach-Object Id) -join ',') 'C' 'Link actions: missing setting hides the action'
    # Requires=DomainJoined (Select-SelfXRequirementActions of Self_X.ps1): hidden only when the device is clearly not joined.
    $reqDef = ([System.Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1", [ref]$null, [ref]$null)).Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Select-SelfXRequirementActions' }, $true)
    Assert-Equal ($reqDef -ne $null) $true 'Select-SelfXRequirementActions found in Self_X.ps1'
    . ([scriptblock]::Create($reqDef.Extent.Text))
    $reqRows = @([pscustomobject]@{ Id = 'G'; Requires = 'DomainJoined' }, [pscustomobject]@{ Id = 'H'; Requires = '' })
    Assert-Equal ((@(Select-SelfXRequirementActions $reqRows $false) | ForEach-Object Id) -join ',') 'H' 'Requires: a device that is not joined hides the action'
    Assert-Equal ((@(Select-SelfXRequirementActions $reqRows $true) | ForEach-Object Id) -join ',') 'G,H' 'Requires: a joined device shows the action'
    Assert-Equal ((@(Select-SelfXRequirementActions $reqRows $null) | ForEach-Object Id) -join ',') 'G,H' 'Requires: an unknown state keeps the action visible (the script checks again)'
    $entraRows = @([pscustomobject]@{ Id = 'E'; Requires = 'EntraJoined' }) + $reqRows
    foreach ($case in @(@($true, $false, 'G,H'), @($false, $true, 'E,H'), @($false, $false, 'H'), @($null, $null, 'E,G,H'), @($true, $true, 'E,G,H'))) {
        Assert-Equal ((@(Select-SelfXRequirementActions $entraRows $case[0] $case[1]) | ForEach-Object Id) -join ',') $case[2] "Requires: domain '$($case[0])', Entra ID '$($case[1])'"
    }
    $gp = ([xml][IO.File]::ReadAllText("$sources\Issues_List.xml")).SelectSingleNode("//Action[@Id='D_Device_GpUpdate']")
    Assert-Equal "$($gp.Requires)" 'DomainJoined' 'GPUpdate action requires a domain joined device'
    Remove-Item -LiteralPath Function:\Select-SelfXRequirementActions
    # Write-SelfXLog stays as a stub: Start-SelfXSystemAction (tested below) logs the request.
    Remove-Item -LiteralPath Function:\Get-SelfXText, Function:\Select-SelfXLinkActions
    Assert-Equal (Get-SelfXString 'Report_Mail_Subject' 'PC1') 'Geräteprotokolle von PC1' 'German subject'
    $guiMailText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    Assert-Equal ($guiMailText.Contains("Subject     = '[SelfX] ' + [string](Get-SelfXString 'Report_Mail_Subject' `$env:COMPUTERNAME)")) $true 'The subject of the device logs e-mail starts with the fixed marker [SelfX]'
    $timeout = $catalog.SelectSingleNode("//Action[@Id='Q_Device_SendLogs']/TimeoutSeconds").InnerText
    Assert-Equal $timeout '1800' 'Timeout of the collection'

    # --- GUI: MailReport step in the background runspace (functions taken from Self_X.ps1) ---------------
    $ast = [System.Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1", [ref]$null, [ref]$null)
    $statusDef = ([System.Management.Automation.Language.Parser]::ParseFile("$sources\SystemInfo.ps1", [ref]$null, [ref]$null)).Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-SelfXStatusMessage' }, $true)
    . ([scriptblock]::Create($statusDef.Extent.Text))
    foreach ($fn in @('Start-SelfXSystemAction', 'New-SelfXActionRunspace', 'Show-SelfXReportMailResult', 'Get-SelfXReportFolderText')) {
        $def = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $fn }, $true)
        Assert-Equal ($def -ne $null) $true "$fn found in Self_X.ps1"
        . ([scriptblock]::Create($def.Extent.Text))
    }
    function Update-SelfXFixAllButton {}
    function Get-SelfXLogDataRoot { return 'C:\ProgramData\SelfXService' }
    # Update-SelfXHelpContact determines Report_Mail again in Self_X.ps1 (tested in Test-UI.ps1); here it only counts, the test sets Report_Mail.
    $script:helpContactUpdates = 0
    function Update-SelfXHelpContact { $script:helpContactUpdates++ }
    function Update-SelfXStatusView {}
    # Folder of the user (Get-SelfXUserReportFolder in Self_X.ps1, Resolve-SelfXUserReportFolder is tested in Test-ReportMail.ps1).
    function Get-SelfXUserReportFolder { [pscustomobject]@{ Path = 'C:\Users\x\Downloads\SelfX-Berichte'; Display = 'Downloads > SelfX-Berichte'; Fallback = $false; Reason = '' } }
    function Set-SelfXActionRunning { param($Row, $Running) if ($Row) { $Row.Running = $Running } }
    function ConvertTo-SelfXUserTime { param([datetime]$Time) $Time.ToLocalTime() }
    function Get-SelfXConfigValue { param([string]$Name, [string]$Default) $Default }
    $script:alerts = @()
    $msgbar = [pscustomobject]@{}
    foreach ($kind in 'Clear', 'SetSuccessAlert', 'SetWarningAlert', 'SetDangerAlert', 'SetInformationAlert') {
        $msgbar | Add-Member -MemberType ScriptMethod -Name $kind -Value ([scriptblock]::Create("param(`$t) `$script:alerts += ,@('$kind', `$t)"))
    }
    $Form = [pscustomobject]@{ Cursor = $null }
    $SvcAction_Timer = [pscustomobject]@{}
    $SvcAction_Timer | Add-Member -MemberType ScriptMethod -Name Start -Value { }
    # Recipient of the device logs e-mail: Get-SelfXHelpContact.ReportMail (the address of the ticket; with the ticket off Support_Mail).
    $Report_Mail = 'help@contoso.com'
    $Global:SvcAction_Running = $false
    # Stubs instead of the real pipe client and e-mail helper: they only echo what they receive.
    $Global:SelfXClient_Script = 'function Invoke-SelfXSystemAction { param($Script) [pscustomobject]@{ Status = "Success"; ExitCode = 0; Message = "DONE 0"; Script = $Script } }'
    $Global:SelfXSupportReport_Script = 'function Send-SelfXSupportReport { param($To, $Subject, $Body, $ManualBody, $CutNote, $Destination, $Days) [pscustomobject]@{ Status = "Outlook"; To = $To; Subject = $Subject; Body = $Body; ManualBody = $ManualBody; CutNote = $CutNote; Destination = $Destination; Apartment = [Threading.Thread]::CurrentThread.GetApartmentState().ToString() } }'
    Start-SelfXSystemAction -Script "Selfx_O'Test.ps1" -ActionName 'Send logs' -PostAction 'MailReport'
    $result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal $result.Script "Selfx_O'Test.ps1" 'Script name with quote passed unchanged'
    Assert-Equal $result.Report.Status 'Outlook' 'MailReport step runs after success'
    Assert-Equal $result.Report.To 'help@contoso.com' 'Recipient from Report_Mail'
    Assert-Equal $script:helpContactUpdates 1 'The MailReport step determines the recipient again before the e-mail opens (Update-SelfXHelpContact)'
    $Report_Mail = 'it1@contoso.com'
    Start-SelfXSystemAction -Script 'SelfX_Device_CollectLogs.ps1' -ActionName 'Send logs' -PostAction 'MailReport'
    $result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal $result.Report.To 'it1@contoso.com' 'Recipient is the address of the assignment of the device when there is one'
    $Report_Mail = 'a@contoso.com;b@contoso.com'
    Start-SelfXSystemAction -Script 'SelfX_Device_CollectLogs.ps1' -ActionName 'Send logs' -PostAction 'MailReport'
    $result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal $result.Report.To '' 'A recipient that is not one plain address is not used'
    $Report_Mail = 'help@contoso.com'
    Assert-Equal $result.Report.Subject ("[SelfX] Geräteprotokolle von $env:COMPUTERNAME") 'Localized subject with computer name, after the fixed marker [SelfX]'
    Assert-Equal ($result.Report.Body -like "Hallo,*im Anhang*$env:COMPUTERNAME*Beschreibung des Problems:`r`n`r`n") $true 'Localized body (Outlook, attached) ends with an empty line for the user'
    Assert-Equal ($result.Report.ManualBody -like "Hallo,*$env:COMPUTERNAME*als Datei an.*Beschreibung des Problems:`r`n`r`n") $true 'Localized body for mailto says that the file is added by the user'
    Assert-Equal ($result.Report.ManualBody -match 'Anhang') $false 'Body for mailto does not say that the file is attached'
    Assert-Equal ($result.Report.CutNote -like 'Hinweis:*{0}*') $true 'Note for a shortened mailto text with the place of the file name'
    Assert-Equal $result.Report.Destination 'C:\Users\x\Downloads\SelfX-Berichte' 'The copy goes to the folder of the user'
    # B-2-R (R9): without a usable folder the mail program is not opened (status NoFolder), the report of the service stays.
    function Get-SelfXUserReportFolder { [pscustomobject]@{ Path = ''; Display = ''; Fallback = $true; Reason = 'NotLocal' } }
    Start-SelfXSystemAction -Script 'SelfX_Device_CollectLogs.ps1' -ActionName 'Send logs' -PostAction 'MailReport'
    $noFolder = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal "$($noFolder.Report.Status)|$($noFolder.Report.To)" 'NoFolder|' 'No folder: Send-SelfXSupportReport is not called, the status is NoFolder'
    function Get-SelfXUserReportFolder { [pscustomobject]@{ Path = 'C:\Users\x\Downloads\SelfX-Berichte'; Display = 'Downloads > SelfX-Berichte'; Fallback = $false; Reason = '' } }
    Assert-Equal $result.Report.Apartment 'STA' 'Background runspace is STA for Outlook COM'
    Assert-Equal $Global:SvcAction_PostAction 'MailReport' 'Post action remembered for the result message'

    $Global:SelfXClient_Script = 'function Invoke-SelfXSystemAction { param($Script) [pscustomobject]@{ Status = "Failed"; ExitCode = 2; Message = "DONE 2" } }'
    Start-SelfXSystemAction -Script 'SelfX_Device_CollectLogs.ps1' -ActionName 'Send logs' -PostAction 'MailReport'
    $result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal ($result.PSObject.Properties.Name -contains 'Report') $false 'No e-mail after a failed collection'
    Start-SelfXSystemAction -Script 'SelfX_Teams_Reboot.ps1' -ActionName 'Teams'
    $result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false
    Assert-Equal $Global:SvcAction_PostAction '' 'Normal actions have no post action'
    # The start button of the action shows that it runs (Running) until the result has arrived.
    $row = [pscustomobject]@{ Name = 'Intune'; Running = $false }
    Start-SelfXSystemAction -Script 'SelfX_Intune_RestartService.ps1' -ActionName 'Intune' -Row $row
    Assert-Equal "$($row.Running)/$([object]::ReferenceEquals($Global:SvcAction_Row, $row))" 'True/True' 'System action marks its row as running'
    [void]$Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)
    $Global:SvcAction_PS.Dispose(); $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Running = $false; $Global:SvcAction_Row = $null

    # Without a folder of the user the text names the fallback (the folder of the MailReport step above is dropped first).
    $Global:SelfX_ReportFolder = $null
    foreach ($case in @(
        @('Outlook', 'SetSuccessAlert', 'Eine neue E-Mail mit den Protokollen im Anhang ist geöffnet*'),
        @('OutlookCommandLine', 'SetSuccessAlert', '*Empfänger „help@contoso.com“ ein*'),
        @('Manual', 'SetWarningAlert', '*„x.zip“*einem SelfX-Ordner deines Benutzerprofils*help@contoso.com*'),
        @('NotFound', 'SetDangerAlert', '*sich nicht vorbereiten: <path>'),
        @('Error', 'SetDangerAlert', '*sich nicht vorbereiten: <path>'))) {
        $script:alerts = @()
        Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = $case[0]; Path = 'C:\x.zip'; Message = 'C:\r' })
        Assert-Equal $script:alerts[0][0] $case[1] "Alert type for $($case[0])"
        Assert-Equal ($script:alerts[0][1] -like $case[2]) $true "Alert text for $($case[0]): $($script:alerts[0][1])"
    }
    # B43: the run ID of the collection follows the text; only one of the fixed format.
    $script:alerts = @()
    Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'Outlook' }) -RunId 'K7M2QX4P'
    Assert-Equal ($script:alerts[0][1] -like '*Vorgangsnummer für den Support: K7M2QX4P') $true 'Run ID after the text'
    $script:alerts = @()
    Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'Outlook' }) -RunId 'bad id'
    Assert-Equal ($script:alerts[0][1] -like '*Vorgangsnummer*') $false 'No run ID of another format'
    $Global:SelfX_ReportFolder = [pscustomobject]@{ Path = 'C:\Users\x\Downloads\SelfX-Berichte'; Display = 'Downloads > SelfX-Berichte'; Fallback = $false }
    $script:alerts = @()
    Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'Manual'; Path = 'C:\Users\x\Downloads\SelfX-Berichte\x.zip' })
    Assert-Equal ($script:alerts[0][1] -like '*„x.zip“*Downloads > SelfX-Berichte*') $true 'Manual: file name and folder of the user'
    Assert-Equal ($script:alerts[0][1] -like '*C:\Users*') $false 'Manual: no profile path'
    $Global:SelfX_ReportFolder = $null
    $Report_Mail = ''
    $script:alerts = @()
    Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'OutlookCommandLine' })
    Assert-Equal ($script:alerts[0][1] -like '*Empfänger „Dein Support“ ein*') $true 'Fallback recipient text without a recipient'
} finally {
    if ($junction -and (Test-Path -LiteralPath $junction)) { [IO.Directory]::Delete($junction) }
    $env:SystemRoot = $originalRoot
    if ($originalSid) { $env:SELFX_CALLER_SID = $originalSid } else { Remove-Item Env:\SELFX_CALLER_SID -ErrorAction SilentlyContinue }
    if ($originalAdmin) { $env:SELFX_CALLER_ADMIN = $originalAdmin } else { Remove-Item Env:\SELFX_CALLER_ADMIN -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output "Device logs tests passed: $script:assertions assertions."
