<#
.SYNOPSIS
    Collect bounded local device health results for SelfX Service.
.DESCRIPTION
    Runs as SYSTEM only when the service receives the fixed HEALTH request. Reads services,
    Defender, BitLocker, Secure Boot certificates, disks, pending-reboot markers, the offline Windows Update Agent
    cache and the Intune Win32 app reporting cache. Missing sources are
    Unknown, not OK. Intune cloud compliance cannot be inferred offline; an administrator can
    supply a compliance check. Optional scripts run from the protected HealthChecks folder: a script of the
    project from App\HealthChecks, an own script of the company from Config\HealthChecks only when it is listed
    in Config\SelfX.Config.json with its current SHA256 (Resolve-SelfXScriptPath in SelfXPaths.ps1).
    Health_Config.xml is read from the configuration folder (Config next to App).
    Dot-sourcing defines functions only. -Collect writes a single compact JSON response.
    -CacheFile (set by the service) also stores the result for the background status cache:
    a full collection replaces the file, a single check replaces only its own rows.
.NOTES
    Version: 3.1.16
    History:
    3.1.0  2026-11-27  fubu2k          Health_Config.xml from the configuration folder; own health scripts of the company only from
                                       Config\HealthChecks with an entry in SelfX.Config.json (SelfXPaths.ps1)
    3.1.0  2026-11-27  fubu2k          Remediation UserScript (part in the context of the user, started by SelfX before the
                                       SYSTEM part): returned as UserRemediation, same name rule, never the same file as Script
    3.1.0  2026-11-27  fubu2k          Environment_Mode TerminalServer (Tool_Config.xml): a repair not classified TerminalServer="Show"
                                       is returned without Remediation and UserRemediation (SelfXEnvironment.ps1)
    3.1.0  2026-11-28  fubu2k          The mode comes from Windows (Get-SelfXEnvironmentMode), not from Tool_Config.xml
    3.1.0  2026-11-28  fubu2k          Row Applications: an app that is not installed yet and whose content file in
                                       Content\Incoming has not changed for StalledMinutes (Health_Config.xml, 30-1440, default 120)
                                       is an error "download stalled since ..."; failed and stalled apps are listed in Apps (ID, name,
                                       problem; at most 20) for the retry of one app
    3.1.0  2026-11-28  fubu2k          Apps: also Code (error code of a failed app, 0x........) for tools\Intune\Detect-SelfXHealth.ps1 and
                                       the inventory file of the service
    3.1.0  2026-11-29  fubu2k          Row SearchIndex (Windows search, Windows 11 only, read only): Private Bytes of SearchIndexer.exe and the state of the
                                       catalog (SelfXSearch.dll); settings in the element SearchIndex of Health_Config.xml
    3.1.0  2026-11-29  fubu2k          New field FixBlocked (IndexBusy, OnBattery, Cooldown, LowDisk, Unavailable; FixBlockedUntil for Cooldown): a repair that
                                       is assigned but not possible at the moment; set only when a repair is assigned
    3.1.0  2026-11-29  fubu2k          Row SearchIndex: SelfXSearch.dll ends a read after 15 s when the Search service does not answer (ERROR_TIMEOUT,
                                       state unreadable), so the other rows are not held up
    3.1.0  2026-11-29  fubu2k          Remediation Settings (instead of Script): the repair only opens a page of the fixed list of
                                       Get-SelfXSettingsUri (SelfXEnvironment.ps1) in the Settings app of the user; returned as
                                       SettingsPage, never together with Script or UserScript
    3.1.0  2026-11-29  fubu2k          Windows Update orchestrator (SelfXWinRT.dll) removed: updates that are installed and only wait for the
                                       restart come from the Windows Update Agent (IUpdate.RebootRequired, offline search); rows Updates and
                                       PendingReboot no longer load a library
    3.1.0  2026-11-29  fubu2k          Row SearchIndex: while the catalog is rebuilt after a rebuild by SelfX (state 2 or 3, valid LastResetUtc
                                       inside the cooldown), the row is Pending (IndexBusy) also with low memory
    3.1.1  2026-12-01  fubu2k          Empty catch blocks write one fixed line to the log (the type of the exception, never its text) when the log function exists.
    3.1.2  2026-12-03  fubu2k          B22: the detail text of Disk and BitLocker names the drive once ("C:" instead of "C::"); no other change of the checks.
    3.1.3  2026-12-03  fubu2k          The checks IME, Defender and BitLocker can be switched off (<IME Enabled="false" /> and so on in Health_Config.xml):
                                       no row, so no repair, not counted by the tray, empty in the inventory; missing = on, an invalid value
                                       = on with one warning in the log (Test-SelfXHealthSwitchOn)
    3.1.4  2026-12-03  fubu2k          B54 review: more than one element of a switch = on, with one fixed warning (no values)
    3.1.5  2026-12-03  fubu2k          B22-S: a result whose detail is the line that a health script wrote itself carries DetailSource = 'Script'
                                       (Get-SelfXCustomHealth); messages of SelfX (exit code, errors) do not. The window shows company text only with it.
    3.1.6  2026-12-03  fubu2k          B23: the row Compliance carries Causes (fixed ids) from the line "SELFX-CAUSES: ..." of the check script; the attribute Causes
                                       of a Remediation (only Id Compliance, only with Script) offers the repair only when one of its causes is there.
    3.1.7  2026-12-03  fubu2k          B62: When="NotOK" of the row Applications offers the app retry only while the row is Error or Pending (a failed
                                       or stalled app); Unknown (no IME cache, installations running) offers none. Other rows unchanged.
    3.1.8  2026-12-04  fubu2k          R2-F: the row Applications (it reaches every user) names no app from the key of a user account: Get-SelfXAppReports
                                       returns Scope (Device = user ID all zeros, otherwise User); the row names a device app and an app that
                                       Health_Config.xml names (Application Id/Name), every other app of a user account is counted as "App of a user
                                       account" and is not in Apps (retry list). The exclusion still works by name and ID. Errors of the row: a fixed
                                       text or the type of the exception, no key path and no user object ID.
    3.1.9  2026-12-04  fubu2k          R4: policy of SelfX (HKLM\SOFTWARE\Policies\SelfX, SelfXPolicy.ps1): Health_IME, Health_BitLocker, Health_Defender
                                       and Health_Inventory come before Health_Config.xml (written into the loaded document in memory only)
    3.1.10 2026-12-06  fubu2k          B63: the log line of a row names the name of the row in brackets ("Disk (C:): OK - ..."), as the window
                                       does; before, a drive letter and the colon of the line gave "Disk C:: ...". Only the log text changed
                                       (Format-SelfXHealthLogLine); detail, cache and JSON response stay the same.
    3.1.11   2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.12   2026-12-13  fubu2k               F26: row SearchIndex measures only the SearchIndexer.exe of the service WSearch (process ID from the Service
                                              Control Manager, name SearchIndexer, session 0; Get-SelfXSearchIndexerProcess), never every process of that
                                              name: a program a user names SearchIndexer.exe no longer makes the row an error or allows the rebuild
    3.1.13   2026-12-25  fubu2k               The logs of the Intune agent are read with a time limit (Read-SelfXTextLimited); a name from a
                                              request is cleaned and shortened before it is logged (Get-SelfXHealthLogName).
    3.1.14   2026-12-28  fubu2k               Row Updates names an open update whose installation failed at least twice in the last 30 days since its last
                                              success (update history of the Windows Update Agent, read only): KB number or title, error code, number of
                                              attempts and time of the last one. The status of the row does not change.
    3.1.15   2026-12-28  fubu2k               Row SecureBoot: state of the Secure Boot certificates of 2023 (UEFICA2023Status, read only, no repair); can be
                                              switched off with <SecureBoot Enabled="false" />
    3.1.16   2026-12-28  fubu2k               For the events 4024 and 4025 of the service: the row Updates carries FailedUpdates (update ID, KB number, error
                                              code, attempts), the row SecureBoot carries Certificates (status, error code, event of Windows). Status and
                                              detail of the rows do not change
#>
    param([switch]$Collect, [string]$OnlyId = '', [string]$OnlyName = '', [string]$CacheFile = '')

    function New-SelfXHealthResult {
        # Pending is a warning (action outstanding, e.g. updates to install), not an error.
        param([string]$Id, [ValidateSet('OK','Pending','Error','Unknown')][string]$Status,
        [string]$Detail, [string]$Name = '', [switch]$FromScript)
    $result = [pscustomobject]@{
        Id = $Id; Name = $Name; Status = $Status
        Detail = $Detail.Substring(0, [Math]::Min(600, $Detail.Length))
        CheckedAt = [datetime]::UtcNow.ToString('o')
    }
    # Only the output of a health script is marked. The window uses the mark to decide what is a text of the company (it is display only, it grants nothing).
    if ($FromScript) { $result | Add-Member -NotePropertyName DetailSource -NotePropertyValue 'Script' }
    $result
}

function Format-SelfXHealthTime {
    # Times in detail texts are written as UTC markers; the GUI (SystemInfo.ps1) shows them in the
    # time zone of the user. Unspecified kinds must be passed as UTC by the caller.
    param([datetime]$Time)
    if ($Time.Kind -eq [DateTimeKind]::Local) { $Time = $Time.ToUniversalTime() }
    '{utc:' + $Time.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture) + '}'
}

function Get-SelfXServiceHealth {
    param([string]$Name, [string]$Expected = 'Running', [string]$Id = 'Service')
    try {
        $service = Get-Service -Name $Name -ErrorAction Stop
        $status = if ("$($service.Status)" -eq $Expected) { 'OK' } else { 'Error' }
        New-SelfXHealthResult $Id $status "$Name : $($service.Status) (expected $Expected)" $Name
    } catch { New-SelfXHealthResult $Id Error $_.Exception.Message $Name }
}

function Get-SelfXDiskHealth {
    param([double]$UsedPercentError, [double]$MinimumFreeGB)
    try {
        $disks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)
        if (-not $disks.Count) { throw 'No fixed disks were returned.' }
        foreach ($disk in $disks) {
            if ($disk.Size -le 0 -or $null -eq $disk.FreeSpace) {
                New-SelfXHealthResult Disk Unknown "Cannot read capacity: $($disk.DeviceID)" $disk.DeviceID
                continue
            }
            $used = 100 * (1 - $disk.FreeSpace / $disk.Size)
            $free = $disk.FreeSpace / 1GB
            $status = if ($used -ge $UsedPercentError -or $free -lt $MinimumFreeGB) { 'Error' } else { 'OK' }
            New-SelfXHealthResult Disk $status ('{0} {1:N1}% used; {2:N1} GB free' -f $disk.DeviceID, $used, $free) $disk.DeviceID
        }
    } catch { New-SelfXHealthResult Disk Unknown $_.Exception.Message }
}

# Paths of the configuration (Health_Config.xml) and of the health scripts (App\HealthChecks, Config\HealthChecks).
. (Join-Path $PSScriptRoot 'SelfXPaths.ps1')
# R4: policies of SelfX (the switches of the checks; read only from the protected key HKLM\SOFTWARE\Policies\SelfX).
. (Join-Path $PSScriptRoot 'SelfXPolicy.ps1')
# The mode of Windows (Client or TerminalServer) and the TerminalServer classification of the repairs.
. (Join-Path $PSScriptRoot 'SelfXEnvironment.ps1')

# Defender status through CIM (SelfXDefender.ps1, no Defender module).
. (Join-Path $PSScriptRoot 'SelfXDefender.ps1')
# State of the Windows Search catalog through the built SelfXSearch.dll (SelfXSearch.ps1, read only, row SearchIndex).
. (Join-Path $PSScriptRoot 'SelfXSearch.ps1')

function Get-SelfXDefenderHealth {
    try {
        $mp = Get-SelfXDefenderStatus
        if ($null -eq $mp -or $null -eq $mp.AMServiceEnabled -or $null -eq $mp.AntivirusEnabled -or
            $null -eq $mp.RealTimeProtectionEnabled -or $null -eq $mp.AntivirusSignatureAge -or
            $null -eq $mp.DefenderSignaturesOutOfDate) {
            throw 'Defender did not return the required health properties.'
        }
        $healthy = $mp.AMServiceEnabled -and $mp.AntivirusEnabled -and $mp.RealTimeProtectionEnabled -and
            -not $mp.DefenderSignaturesOutOfDate -and $mp.AntivirusSignatureAge -le 7
        $status = if ($healthy) { 'OK' } else { 'Error' }
        $updated = 'unknown'
        if ($mp.AntivirusSignatureLastUpdated -is [datetime]) { $updated = Format-SelfXHealthTime $mp.AntivirusSignatureLastUpdated }
        New-SelfXHealthResult Defender $status ("Signature version {0}; last update {1}; Product={2}; Engine={3}; Service={4}; Antivirus={5}; RealTime={6}; SignatureAgeDays={7}; Mode={8}" -f
            $mp.AntivirusSignatureVersion, $updated, $mp.AMProductVersion, $mp.AMEngineVersion,
            $mp.AMServiceEnabled, $mp.AntivirusEnabled, $mp.RealTimeProtectionEnabled, $mp.AntivirusSignatureAge, $mp.AMRunningMode)
    } catch { New-SelfXHealthResult Defender Unknown $_.Exception.Message }
}

# BitLocker status through CIM (SelfXDeviceSecurity.ps1, no BitLocker module).
. (Join-Path $PSScriptRoot 'SelfXDeviceSecurity.ps1')

function Get-SelfXBitLockerHealth {
    try {
        $volumes = @(Get-SelfXBitLockerVolumes)
        $volumes = @($volumes | Where-Object { "$($_.VolumeType)" -in @('OperatingSystem','FixedData') })
        if (-not $volumes.Count) { throw 'No fixed BitLocker volumes were returned.' }
        foreach ($volume in $volumes) {
            if ($null -eq $volume.ProtectionStatus -or $null -eq $volume.VolumeStatus) {
                New-SelfXHealthResult BitLocker Unknown 'Required BitLocker status properties are missing.' $volume.MountPoint
                continue
            }
            $status = if ("$($volume.ProtectionStatus)" -eq 'On' -and "$($volume.VolumeStatus)" -eq 'FullyEncrypted') { 'OK' } else { 'Error' }
            New-SelfXHealthResult BitLocker $status ("{0} Protection={1}; Encryption={2}" -f
                $volume.MountPoint, $volume.ProtectionStatus, $volume.VolumeStatus) $volume.MountPoint
        }
    } catch { New-SelfXHealthResult BitLocker Unknown $_.Exception.Message }
}

function Get-SelfXSecureBootHealth {
    # Row SecureBoot: have the Secure Boot certificates of 2023 replaced those of 2011 (expired in June and October 2026)? Only reads
    # what Windows publishes; there is no repair, because the renewal writes to the firmware of the device and is planned by the IT.
    # No row while Secure Boot is off or not supported (legacy BIOS): the row Compliance names that. Not renewed = Pending: the device
    # still starts and gets updates. The detail holds only fixed words and numbers.
    try {
        try { if (-not (Get-SelfXSecureBootEnabled)) { return } } catch [System.PlatformNotSupportedException] { return }
        $state = Get-SelfXSecureBootCertificateState
        if (-not $state.Status) { return (New-SelfXHealthResult SecureBoot Unknown 'Secure Boot certificates 2023: Windows reports no known state (UEFICA2023Status).') }
        $detail = "Secure Boot certificates 2023: Status=$($state.Status)"
        if ($state.Error -ne 0) { $detail += '; Error=0x{0:X8}; ErrorEvent={1}' -f $state.Error, $state.ErrorEvent }
        $result = New-SelfXHealthResult SecureBoot $(if ($state.Status -ceq 'Updated') { 'OK' } else { 'Pending' }) $detail
        # For event 4025 of the service. Without a known state the field is missing (nothing is known, no event).
        $result | Add-Member -NotePropertyName Certificates -NotePropertyValue ([pscustomobject]@{ Status = $state.Status; Code = ('0x{0:X8}' -f $state.Error); ErrorEvent = $state.ErrorEvent })
        $result
    } catch { New-SelfXHealthResult SecureBoot Unknown $_.Exception.Message }
}

# Windows Update Agent: ISystemInformation.RebootRequired (documented, readable without administrator rights).
function Get-SelfXWuaRebootRequired {
    return [bool](New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired
}

# Windows Update Agent: titles of the updates that are installed and only wait for the restart (IUpdate.RebootRequired:
# "a system restart is required to complete the installation"). Searches only the local cache (Online = false): no network
# scan, no download, no installation. An update can be reported as installed (IsInstalled=1) or not yet (IsInstalled=0)
# while it waits; both are asked in one search (OR is allowed at the top level of the criteria).
function Get-SelfXWuaRebootTitles {
    $searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
    $searcher.Online = $false
    $result = $searcher.Search('IsInstalled=1 and RebootRequired=1 or IsInstalled=0 and IsHidden=0 and RebootRequired=1')
    # OperationResultCode: 2 = Succeeded, 3 = SucceededWithErrors.
    if ($result.ResultCode -notin @(2, 3)) { throw "Windows Update search result code $($result.ResultCode)." }
    @(foreach ($update in $result.Updates) { "$($update.Title)" })
}

function Get-SelfXPendingRebootMarkers {
    # Read-only registry markers. PendingFileRenameOperations is ignored on purpose: many
    # installers and security products set it permanently, which would cause false errors.
    $markers = @()
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') {
        $markers += 'Component Based Servicing'
    }
    # Updates installed on Windows 11 24H2+ do not always set this key: the documented Windows Update Agent
    # APIs below are asked as well. They only add markers; failing APIs do not hide the registry.
    $wuaReboot = $false
    try { $wuaReboot = Get-SelfXWuaRebootRequired } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Restart check: the reboot flag of the Windows Update Agent could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' } }
    $waiting = @()
    try { $waiting = @(Get-SelfXWuaRebootTitles | Where-Object { $_ } | Select-Object -Unique) } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Restart check: the titles of updates waiting for a restart could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' } }
    if ($waiting.Count) { $markers += 'Windows Update (' + ($waiting -join ', ') + ')' }
    elseif ($wuaReboot -or (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) {
        $markers += 'Windows Update'
    }
    $names = 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName'
    $active = (Get-ItemProperty -LiteralPath "$names\ActiveComputerName" -Name ComputerName -ErrorAction Stop).ComputerName
    $pending = (Get-ItemProperty -LiteralPath "$names\ComputerName" -Name ComputerName -ErrorAction Stop).ComputerName
    if (-not $active -or -not $pending) { throw 'Computer name registry values are missing.' }
    if ($active -ne $pending) { $markers += 'Computer rename' }
    $markers
}

# Read-only times that tell how long a restart has been waiting: the last restart (CIM) and the last successful
# Windows update installation (IAutomaticUpdatesResults, UTC with an unspecified kind). Either one may be missing.
function Get-SelfXRestartTimes {
    $boot = $null
    $install = $null
    try { $boot = (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Restart times: the last boot time could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' } }
    try { $install = (New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastInstallationSuccessDate } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Restart times: the last update installation time could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' } }
    [pscustomobject]@{ LastBoot = $boot; LastInstall = $install }
}

function Get-SelfXPendingRebootTimeText {
    # " Last restart {utc}; last update installed {utc}." The installation time is only named when it is after the
    # last restart (otherwise it cannot be the update that waits). Failing sources only shorten the text.
    try { $times = Get-SelfXRestartTimes } catch { return '' }
    $parts = @()
    $boot = $times.LastBoot
    if ($boot -is [datetime] -and $boot.Year -gt 2000) {
        if ($boot.Kind -eq [DateTimeKind]::Unspecified) { $boot = [datetime]::SpecifyKind($boot, [DateTimeKind]::Utc) }
        $parts += 'Last restart ' + (Format-SelfXHealthTime $boot)
        $install = $times.LastInstall
        if ($install -is [datetime] -and $install.Year -gt 2000) {
            $install = [datetime]::SpecifyKind($install, [DateTimeKind]::Utc)
            if ($install -gt $boot.ToUniversalTime()) { $parts += 'last update installed ' + (Format-SelfXHealthTime $install) }
        }
    }
    if ($parts.Count) { return ' ' + ($parts -join '; ') + '.' }
    return ''
}

function Get-SelfXPendingRebootHealth {
    try {
        $markers = @(Get-SelfXPendingRebootMarkers)
        if ($markers.Count) { New-SelfXHealthResult PendingReboot Error ('Restart required: ' + ($markers -join ', ') + '.' + (Get-SelfXPendingRebootTimeText)) }
        else { New-SelfXHealthResult PendingReboot OK 'No restart pending.' }
    } catch { New-SelfXHealthResult PendingReboot Unknown $_.Exception.Message }
}

function Get-SelfXUpdateSearchResult {
    # Searches only the local Windows Update Agent cache (Online = false): no network scan,
    # no download and no installation. ConfigMgr deployments are not part of this cache view.
    $session = New-Object -ComObject Microsoft.Update.Session
    $searcher = $session.CreateUpdateSearcher()
    $searcher.Online = $false
    $result = $searcher.Search('IsInstalled=0 and IsHidden=0')
    # OperationResultCode: 2 = Succeeded, 3 = SucceededWithErrors.
    if ($result.ResultCode -notin @(2, 3)) { throw "Windows Update search result code $($result.ResultCode)." }
    # An update that only waits for the restart (RebootRequired) is not "to install": it is named on the row PendingReboot.
    $open = @(foreach ($update in $result.Updates) {
        if (-not $update.BrowseOnly -and -not $update.RebootRequired) { [pscustomobject]@{ UpdateId = "$($update.Identity.UpdateID)"; Title = "$($update.Title)" } }
    })
    $lastSearch = $null
    try { $lastSearch = (New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastSearchSuccessDate } catch { $lastSearch = $null }
    [pscustomobject]@{ Titles = @($open | ForEach-Object { $_.Title }); Updates = $open; LastSearch = $lastSearch }
}

function Get-SelfXUpdateHistory {
    # Installations in the update history of the Windows Update Agent (IUpdateSearcher.QueryHistory, newest first, times in UTC).
    # Read only: no scan, no download, no installation. The number of entries is limited; Defender alone adds several per day.
    param([int]$MaxEntries = 500)
    $searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
    $count = [int]$searcher.GetTotalHistoryCount()
    # QueryHistory refuses a count of 0 (WU_E_INVALIDINDEX).
    if ($count -lt 1) { return }
    foreach ($entry in $searcher.QueryHistory(0, [Math]::Min($count, $MaxEntries))) {
        # UpdateOperation: 1 = installation, 2 = uninstallation.
        if ($entry.Operation -ne 1) { continue }
        [pscustomobject]@{ UpdateId = "$($entry.UpdateIdentity.UpdateID)"; Date = [datetime]$entry.Date; ResultCode = [int]$entry.ResultCode; HResult = [int]$entry.HResult }
    }
}

function Get-SelfXUpdateName {
    # Short name of an update for the detail text: the KB number, without one the title (for example a driver).
    param([string]$Title)
    if ($Title -match '\bKB\d{6,8}\b') { return $Matches[0].ToUpperInvariant() }
    # Only a title can hold the separator of the detail text or a control character.
    $name = ($Title -replace '[;\x00-\x1F\x7F-\x9F]+', ' ').Trim()
    if ($name.Length -gt 60) { $name = $name.Substring(0, 60).Trim() }
    return $name
}

function Get-SelfXFailedUpdates {
    # Open updates whose installation failed at least MinimumFailures times since the last success, not older than MaxAgeDays.
    # An update that is no longer open (installed, replaced by a newer one, hidden) is never named. A single failure is not
    # named either: Windows Update tries again by itself. Updates are compared by their UpdateID: a KB number can belong to several
    # updates and stays the same for every version of the Defender signatures.
    param([object[]]$OpenUpdates, [object[]]$History, [int]$MinimumFailures = 2, [int]$MaxAgeDays = 30)
    $oldest = [datetime]::UtcNow.AddDays(-$MaxAgeDays)
    $entries = @($History | Where-Object { $_ -and $_.Date -ge $oldest } | Sort-Object -Property Date -Descending)
    foreach ($update in @($OpenUpdates | Where-Object { $_ -and $_.UpdateId })) {
        $failures = 0
        $last = $null
        foreach ($entry in $entries) {
            if ($entry.UpdateId -ne $update.UpdateId) { continue }
            # OperationResultCode: 2 = Succeeded, 3 = SucceededWithErrors, 4 = Failed; 5 (Aborted) counts as neither.
            if ($entry.ResultCode -in @(2, 3)) { break }
            if ($entry.ResultCode -ne 4) { continue }
            $failures++
            if (-not $last) { $last = $entry }
        }
        if ($failures -ge $MinimumFailures) {
            [pscustomobject]@{ UpdateId = $update.UpdateId; Name = (Get-SelfXUpdateName $update.Title); Failures = $failures; Code = ('0x{0:X8}' -f $last.HResult); LastAttempt = [datetime]::SpecifyKind($last.Date, [DateTimeKind]::Utc) }
        }
    }
}

function Get-SelfXFailedUpdateText {
    # "1 update(s) failed repeatedly: KB5143579 0x800F081F (3 times, last {utc}). " or ''. At most three updates are named, so the
    # rest of the detail keeps its place. SystemInfo.ps1 reads this format (ConvertTo-SelfXHealthPlainText).
    param([object[]]$Failed)
    if (-not $Failed.Count) { return '' }
    $items = foreach ($update in ($Failed | Sort-Object -Property LastAttempt -Descending | Select-Object -First 3)) {
        '{0} {1} ({2} times, last {3})' -f $update.Name, $update.Code, $update.Failures, (Format-SelfXHealthTime $update.LastAttempt)
    }
    "$($Failed.Count) update(s) failed repeatedly: " + ($items -join '; ') + '. '
}

function Add-SelfXFailedUpdateList {
    # For event 4024 of the service: the updates that failed repeatedly in the row Updates, without a title. An empty list means that there is none; a
    # row without the field means that nothing is known. At most 10 (MaxFailedUpdatesTracked of the service), always in the same order:
    # the service drops a health answer that is longer than 20,000 characters.
    param([object]$Result, [object[]]$Failed)
    $list = @($Failed | Where-Object { $_ } | Sort-Object -Property UpdateId | Select-Object -First 10 | ForEach-Object {
        [pscustomobject]@{ Id = "$($_.UpdateId)".ToLowerInvariant(); Kb = $(if ("$($_.Name)" -cmatch '^KB\d{6,8}\z') { $_.Name } else { '' }); Code = $_.Code; Failures = $_.Failures }
    })
    $Result | Add-Member -NotePropertyName FailedUpdates -NotePropertyValue $list
}

function Get-SelfXUpdateHealth {
    param([int]$MaxSearchAgeDays = 14)
    try {
        $search = Get-SelfXUpdateSearchResult
        $titles = @($search.Titles | Where-Object { $_ })
        # Installed and only waiting for the restart (Windows Update Agent): shown on the "Restart pending" row.
        $restart = @()
        try { $restart = @(Get-SelfXWuaRebootTitles | Where-Object { $_ } | Select-Object -Unique) } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Update check: the titles of updates waiting for a restart could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' } }
        $titles = @($titles | Where-Object { $restart -notcontains $_ })
        $restartText = ''
        if ($restart.Count) { $restartText = " $($restart.Count) installed update(s) wait for the restart." }
        $last = $search.LastSearch
        $lastText = 'unknown'
        $stale = $true
        if ($last -is [datetime] -and $last.Year -gt 2000) {
            # IAutomaticUpdatesResults.LastSearchSuccessDate is UTC (returned with an unspecified kind).
            if ($last.Kind -ne [DateTimeKind]::Local) { $last = [datetime]::SpecifyKind($last, [DateTimeKind]::Utc) }
            $lastText = Format-SelfXHealthTime $last
            $stale = ([datetime]::UtcNow - $last.ToUniversalTime()).TotalDays -gt $MaxSearchAgeDays
        }
        if ($titles.Count) {
            # The failed updates come first and the titles are shortened, so the limit of the detail (600 characters) cuts neither of them nor the restart text.
            $failed = @()
            $historyRead = $true
            try { $failed = @(Get-SelfXFailedUpdates -OpenUpdates @($search.Updates | Where-Object { $_ -and $titles -contains $_.Title }) -History @(Get-SelfXUpdateHistory)) }
            catch {
                $historyRead = $false
                if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Update check: the update history could not be read ({0}).') -f $_.Exception.GetType().Name) 'Info' }
            }
            $lead = (Get-SelfXFailedUpdateText -Failed $failed) + ("{0} update(s) to install (last scan {1}): " -f $titles.Count, $lastText)
            $list = $titles -join '; '
            $room = [Math]::Max(0, 600 - $lead.Length - $restartText.Length)
            if ($list.Length -gt $room) { $list = $list.Substring(0, [Math]::Max(0, $room - 3)) + '...' }
            $result = New-SelfXHealthResult Updates Pending ($lead + $list + $restartText)
            if ($historyRead) { Add-SelfXFailedUpdateList -Result $result -Failed $failed }
            $result
        } elseif ($stale -and -not $restart.Count) {
            # An empty cache that is old or was never filled does not prove the device is current.
            New-SelfXHealthResult Updates Unknown "No pending updates in the local cache, but the last successful scan ($lastText) is older than $MaxSearchAgeDays day(s) or unknown."
        } else {
            $result = New-SelfXHealthResult Updates OK ("No updates to install (last scan $lastText)." + $restartText)
            Add-SelfXFailedUpdateList -Result $result -Failed @()
            $result
        }
    } catch { New-SelfXHealthResult Updates Unknown $_.Exception.Message }
}

function Get-SelfXAppReports {
    # This is an implementation-specific IME cache, not an installed-software inventory or live Intune query.
    # Layout: Win32Apps\<user object id>\<app id>_<revision> (older layouts: ...\<app id>\...). The app is the
    # last key segment that is a GUID (optionally with _<revision>); the user segment before it is never used.
    $root = 'HKLM:\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps'
    if (-not (Test-Path -LiteralPath $root)) { return }
    foreach ($key in (Get-ChildItem -LiteralPath $root -Recurse -ErrorAction Stop)) {
        $values = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
        $message = $values.EnforcementStateMessage
        if (-not $message) { continue }
        $report = ConvertFrom-Json -InputObject $message -ErrorAction Stop
        $segments = @($key.Name -split '\\')
        $index = -1
        $id = ''
        for ($i = $segments.Count - 1; $i -ge 0; $i--) {
            if ($segments[$i] -match '^([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})(_\d+)?$') { $id = $Matches[1]; $index = $i; break }
        }
        # A fixed text: the key name holds the object ID of a user and must not reach the row that every user sees.
        if ($index -lt 1) { throw 'The IME cache holds a key that is not an app result.' }
        $name = $values.DisplayName
        if (-not $name) { $name = $report.ApplicationName }
        # Scope: the key of the device has the user ID 00000000-0000-0000-0000-000000000000; every other user segment is a user account
        # (also an unusual form or the old layout without a user segment). The row Applications names only device apps.
        $scope = $(if ($segments[$index - 1] -match '^0{8}(-0{4}){3}-0{12}$') { 'Device' } else { 'User' })
        [pscustomobject]@{
            Id = $id; Name = "$name"; Scope = $scope; State = $report.EnforcementState; ErrorCode = $report.ErrorCode
            AppKey = 'Registry::' + ($segments[0..$index] -join '\'); UserKey = 'Registry::' + ($segments[0..($index - 1)] -join '\')
        }
    }
}

function Get-SelfXAppDownloads {
    # Content that the IME is downloading: Content\Incoming\<app id>_<revision>.bin below the folder of the Intune Management
    # Extension (Microsoft Learn: "Understanding the flow behind deployment, delivery, and processing of a Win32 application
    # through Intune", step 15). Returns a hashtable app id (lower case) -> newest write time (UTC) of such a file. The time is
    # the last progress of the download. Links and other names are ignored; at most 500 files are looked at. Only reads.
    param([string]$Folder = (Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Intune Management Extension\Content\Incoming'))
    $downloads = @{}
    if (-not $Folder -or -not (Test-Path -LiteralPath $Folder -PathType Container)) { return $downloads }
    foreach ($file in @(Get-ChildItem -LiteralPath $Folder -File -Force -ErrorAction Stop | Select-Object -First 500)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.Name -notmatch '^([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})_\d{1,9}\.bin$') { continue }
        $id = $Matches[1].ToLowerInvariant()
        $time = $file.LastWriteTimeUtc
        if (-not $downloads.ContainsKey($id) -or $downloads[$id] -lt $time) { $downloads[$id] = $time }
    }
    return $downloads
}

function Read-SelfXTextLimited {
    # Text of a file that users can read, with a time limit. A user can hold such a file with an oplock and never let it go; the open of it
    # then waits without end. So the file is opened and read in a runspace of its own; after the limit a TimeoutException is thrown and the
    # waiting thread is left alone (stopping it would wait for the same open); it ends with this process.
    param([Parameter(Mandatory = $true)][string]$Path, [int]$Seconds = 15)
    $shell = [PowerShell]::Create()
    $done = $false
    try {
        $shell.Runspace = [runspacefactory]::CreateRunspace([Management.Automation.Runspaces.InitialSessionState]::CreateDefault2())
        $shell.Runspace.Open()
        [void]$shell.AddScript({
            param($Path)
            $ErrorActionPreference = 'Stop'
            # The IME keeps its log open: read with shared access.
            $stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
            try { ([IO.StreamReader]::new($stream)).ReadToEnd() } finally { $stream.Dispose() }
        }.ToString()).AddArgument($Path)
        $async = $shell.BeginInvoke()
        if (-not $async.AsyncWaitHandle.WaitOne($Seconds * 1000)) { throw [TimeoutException]::new("The file was not read within $Seconds seconds.") }
        $done = $true
        return "$($shell.EndInvoke($async))"
    } finally {
        if ($done) { $shell.Runspace.Dispose(); $shell.Dispose() }
    }
}

function Get-SelfXImeAppNames {
    # The IME registry cache contains no app names; the app policies in the IME logs do ("Id":"..","Name":"..").
    # Only the newest logs are read, only for the requested IDs. Returns a hashtable id (lower case) -> name.
    param([string[]]$Ids, [string]$LogFolder = (Join-Path $env:ProgramData 'Microsoft\IntuneManagementExtension\Logs'), [int]$ReadSeconds = 15)
    $names = @{}
    $wanted = @($Ids | Where-Object { $_ } | ForEach-Object { "$_".ToLowerInvariant() } | Sort-Object -Unique)
    if (-not $wanted.Count -or -not (Test-Path -LiteralPath $LogFolder)) { return $names }
    $files = @(Get-ChildItem -LiteralPath $LogFolder -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'AppWorkload*.log' -or $_.Name -like 'IntuneManagementExtension*.log' } |
        Where-Object { $_.Length -lt 50MB } | Sort-Object LastWriteTime -Descending | Select-Object -First 4)
    foreach ($file in $files) {
        # A file that is not read in time ends the search: the apps are then shown with their ID.
        try { $text = Read-SelfXTextLimited -Path $file.FullName -Seconds $ReadSeconds } catch [TimeoutException] { break } catch { continue }
        foreach ($match in [regex]::Matches($text, '"Id":"([0-9a-fA-F-]{36})","Name":"((?:[^"\\]|\\.)*)"')) {
            $id = $match.Groups[1].Value.ToLowerInvariant()
            if ($wanted -contains $id -and -not $names.ContainsKey($id)) {
                try { $names[$id] = [regex]::Unescape($match.Groups[2].Value) } catch { $names[$id] = $match.Groups[2].Value }
            }
        }
        if ($names.Count -ge $wanted.Count) { break }
    }
    return $names
}

function Format-SelfXAppError {
    # Intune error codes are stored as signed 32-bit numbers (for example -2016345060 = 0x87D1041C).
    param($Code)
    $value = 0L
    if ($null -eq $Code -or -not [long]::TryParse("$Code", [ref]$value) -or $value -eq 0) { return '' }
    if ($value -lt 0) { $value += 4294967296L }
    return ('0x{0:X8}' -f $value)
}

function Get-SelfXStalledMinutes {
    # StalledMinutes of <Applications> in Health_Config.xml: 30-1440, default 120. Any other value is an error.
    param([System.Xml.XmlElement]$Configuration)
    $minutes = 120
    if ($Configuration.HasAttribute('StalledMinutes') -and
        (-not [int]::TryParse($Configuration.GetAttribute('StalledMinutes'), [ref]$minutes) -or $minutes -lt 30 -or $minutes -gt 1440)) {
        throw 'StalledMinutes must be between 30 and 1440.'
    }
    return $minutes
}

function Get-SelfXImeAppStates {
    # The apps of the IME cache for the row Applications and for the retry of one app (SelfX_Apps_RetryInstall.ps1), with the same
    # rules: names from Health_Config (Application Id/Name), otherwise from the cache, otherwise from the IME logs; Exclude entries
    # and "not applicable" (3000-3999) are left out. Status OK (1000), Error (5000-5999: Problem Failed) or Unknown; an Unknown app
    # whose content file in Content\Incoming has not changed for StalledMinutes is Error with Problem Stalled ("download stalled
    # since ..."). Returns objects with Id (lower case), Name, Status, State (text), Problem and Code (error code 0x........ or '').
    param([System.Xml.XmlElement]$Configuration)
    $stalledMinutes = Get-SelfXStalledMinutes -Configuration $Configuration
    $reports = @(Get-SelfXAppReports)
    $downloads = Get-SelfXAppDownloads
    $configured = @($Configuration.SelectNodes('Application') | ForEach-Object { $_.GetAttribute('Id') } | Where-Object { $_ })
    $missing = @(foreach ($report in $reports) { if (-not $report.Name -and $configured -notcontains $report.Id) { $report.Id } })
    $logNames = @{}
    if ($missing.Count) { $logNames = Get-SelfXImeAppNames -Ids $missing }
    foreach ($report in $reports) {
        $name = $report.Name
        $mapping = @($Configuration.SelectNodes('Application') | Where-Object { $_.GetAttribute('Id') -eq $report.Id })
        if ($mapping.Count) { $name = $mapping[0].GetAttribute('Name') }
        if (-not $name -and $logNames.ContainsKey("$($report.Id)".ToLowerInvariant())) { $name = $logNames["$($report.Id)".ToLowerInvariant()] }
        if (-not $name) { $name = $report.Id }
        # The row reaches every user and the cache holds the apps of other users (Win32Apps\<user object ID>): only a device app and an app that
        # Health_Config.xml names are named. The real name is used for the exclusion only (the patterns come from the administrator).
        $listed = ("$($report.Scope)" -ceq 'Device') -or $mapping.Count -gt 0
        $excluded = $false
        foreach ($entry in $Configuration.SelectNodes('Exclude')) {
            if ($name -like $entry.GetAttribute('Name') -or $report.Id -like $entry.GetAttribute('Name')) { $excluded = $true }
        }
        if ($excluded) { continue }
        $state = 0
        if (-not [int]::TryParse("$($report.State)", [ref]$state)) { $state = 0 }
        # 3000-3999: the app does not apply to this device (requirements not met); it is not counted.
        if ($state -ge 3000 -and $state -lt 4000) { continue }
        # Only known success is OK. In-progress, absent and unsupported cache states remain Unknown.
        $status = if ($state -eq 1000) { 'OK' } elseif ($state -ge 5000 -and $state -lt 6000) { 'Error' } else { 'Unknown' }
        $code = Format-SelfXAppError $report.ErrorCode
        $text = $(if ($code) { "error $code" } else { "state $state" })
        $problem = $(if ($status -eq 'Error') { 'Failed' } else { '' })
        $key = "$($report.Id)".ToLowerInvariant()
        # The write time of the content file is the last progress of the download (Get-SelfXAppDownloads).
        if ($status -eq 'Unknown' -and $downloads.ContainsKey($key) -and ([datetime]::UtcNow - $downloads[$key]).TotalMinutes -ge $stalledMinutes) {
            $status = 'Error'
            $problem = 'Stalled'
            $text = 'download stalled since ' + (Format-SelfXHealthTime ([datetime]::SpecifyKind($downloads[$key], [DateTimeKind]::Utc)))
        }
        [pscustomobject]@{ Id = $key; Name = $(if ($listed) { $name } else { 'App of a user account' }); Listed = $listed; Status = $status; State = $text; Problem = $problem; Code = $code }
    }
}

function Get-SelfXApplicationHealth {
    param([System.Xml.XmlElement]$Configuration, [string]$Root = $PSScriptRoot)
    try {
        $included = @(Get-SelfXImeAppStates -Configuration $Configuration)
        foreach ($app in $Configuration.SelectNodes('Application[@Script]')) {
            $excluded = $false
            foreach ($entry in $Configuration.SelectNodes('Exclude')) {
                if ($app.GetAttribute('Name') -like $entry.GetAttribute('Name') -or
                    ($app.GetAttribute('Id') -and $app.GetAttribute('Id') -like $entry.GetAttribute('Name'))) { $excluded = $true }
            }
            if ($excluded) { continue }
            $check = Get-SelfXCustomHealth -Check $app -Root $Root -Id Applications
            $included += [pscustomobject]@{ Id = ''; Name = $check.Name; Status = $check.Status; State = $check.Detail; Problem = '' }
        }
        $errors = @($included | Where-Object Status -eq 'Error')
        $unknown = @($included | Where-Object Status -eq 'Unknown')
        $status = if ($errors.Count) { 'Error' } elseif (-not $included.Count -or $unknown.Count) { 'Unknown' } else { 'OK' }
        if (-not $included.Count) {
            $detail = 'No Intune app results in the local cache yet.'
        } elseif (-not $errors.Count -and -not $unknown.Count) {
            $detail = "All $($included.Count) app(s) installed."
        } else {
            $parts = @()
            $failed = @($errors | Where-Object { $_.Problem -ne 'Stalled' })
            $stalled = @($errors | Where-Object { $_.Problem -eq 'Stalled' })
            if ($failed.Count) { $parts += "$($failed.Count) of $($included.Count) app(s) could not be installed: " + (($failed | ForEach-Object { "$($_.Name) ($($_.State))" }) -join '; ') + '.' }
            if ($stalled.Count) { $parts += "$($stalled.Count) app(s) stalled in the download: " + (($stalled | ForEach-Object { "$($_.Name) ($($_.State))" }) -join '; ') + '.' }
            if ($unknown.Count) { $parts += "$($unknown.Count) app(s) not installed yet or status unknown: " + (($unknown | ForEach-Object { "$($_.Name) ($($_.State))" }) -join '; ') + '.' }
            $detail = $parts -join ' '
        }
        $result = New-SelfXHealthResult Applications $status $detail
        # The apps a retry of one app can help (failed or download stalled), for the window: ID, name (no control characters, at most
        # 100 characters), problem and, for a failed app, the error code (0x........; tools\Intune\Detect-SelfXHealth.ps1 and the
        # inventory file of the service report it). The service accepts only IDs that its own reading of the IME cache lists (APPRETRY).
        $apps = @($included | Where-Object { $_.Problem -in @('Failed', 'Stalled') -and $_.Id -and $_.Listed -eq $true } | Select-Object -First 20 | ForEach-Object {
            $appName = ("$($_.Name)" -replace '[\x00-\x1F\x7F]', '').Trim()
            $appCode = $(if ($_.Problem -eq 'Failed' -and "$($_.Code)" -match '^0x[0-9A-F]{8}\z') { "$($_.Code)" } else { '' })
            [pscustomobject]@{ Id = $_.Id; Name = $appName.Substring(0, [Math]::Min(100, $appName.Length)); Problem = $_.Problem; Code = $appCode }
        })
        if ($apps.Count) { $result | Add-Member -NotePropertyName Apps -NotePropertyValue @($apps) }
        $result
    } catch {
        # Only the fixed texts of this file are shown as they are. Every other text (Windows, the JSON parser) can hold a key path with the object
        # ID of a user or a part of the cache: the row gives the type of the exception.
        $known = @('StalledMinutes must be between 30 and 1440.', 'The IME cache holds a key that is not an app result.')
        $detail = $(if ($known -ccontains "$($_.Exception.Message)") { "$($_.Exception.Message)" } else { "The app results of the local Intune cache could not be read ($($_.Exception.GetType().Name))." })
        New-SelfXHealthResult Applications Unknown $detail
    }
}

# ---- Row "Windows search" (SearchIndex): Windows 11 client only, read only ----------------------------------------------------
# Settings, measurement and blocking reasons are kept in small functions, so the tests can replace every source of a value.
$script:SelfXSearchFixBlockedReasons = @('IndexBusy', 'OnBattery', 'Cooldown', 'LowDisk', 'Unavailable')
$script:SelfXSearchMinimumBuild = 26200

function Write-SelfXSearchLog {
    param([string]$Message, [string]$Level = 'Info')
    if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog $Message $Level }
}

function Get-SelfXWindowsBuildNumber {
    # Build number of the running Windows; 0 when it cannot be read.
    try { return [int](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber }
    catch { return 0 }
}

function Read-SelfXSearchIndexSettings {
    # Element SearchIndex of Health_Config.xml. A missing element or attribute = default. Any other value than the documented
    # ones makes the settings invalid (Valid = $false): the row is Unknown and offers no repair.
    param([System.Xml.XmlElement]$Node)
    $settings = [pscustomobject]@{ Valid = $true; Enabled = $true; MemoryThresholdGB = 4; CooldownHours = 72; MinimumFreeGB = 2 }
    if (-not $Node) { return $settings }
    if ($Node.HasAttribute('Enabled')) {
        $text = $Node.GetAttribute('Enabled')
        if ($text -ceq 'true') { $settings.Enabled = $true }
        elseif ($text -ceq 'false') { $settings.Enabled = $false }
        else { $settings.Valid = $false }
    }
    foreach ($limit in @(@('MemoryThresholdGB', 1, 64), @('CooldownHours', 24, 720), @('MinimumFreeGB', 1, 100))) {
        if (-not $Node.HasAttribute($limit[0])) { continue }
        $text = $Node.GetAttribute($limit[0])
        if ($text -notmatch '^[0-9]{1,3}$' -or [int]$text -lt $limit[1] -or [int]$text -gt $limit[2]) { $settings.Valid = $false; continue }
        $settings.($limit[0]) = [int]$text
    }
    return $settings
}

function Get-SelfXSearchService {
    # The service WSearch (fixed name): $null when it does not exist.
    try { return Get-Service -Name 'WSearch' -ErrorAction Stop } catch { return $null }
}

function Get-SelfXSearchIndexerProcess {
    # The SearchIndexer.exe of the service WSearch: the process whose ID the Service Control Manager names for WSearch
    # (Win32_Service.ProcessId), and only while that process is SearchIndexer in session 0. $null when it cannot be read.
    # Never a process found by its name: a standard user can start a program called SearchIndexer.exe in the own session, and its
    # memory would make the row an error and let SYSTEM rebuild the index for every user. The name and the session also keep a
    # process ID that was used again after WSearch ended from counting.
    try {
        $services = @(Get-CimInstance -ClassName Win32_Service -Filter "Name='WSearch'" -ErrorAction Stop)
        if ($services.Count -ne 1) { return $null }
        $id = [int]$services[0].ProcessId
        if ($id -le 0) { return $null }
        $process = Get-Process -Id $id -ErrorAction Stop
        if ("$($process.ProcessName)" -ne 'SearchIndexer' -or [int]$process.SessionId -ne 0) {
            Write-SelfXSearchLog 'The process of WSearch is not SearchIndexer.exe in session 0; its memory is not read.' 'Warning'
            return $null
        }
        return $process
    } catch { Write-SelfXSearchLog "The process of WSearch could not be read ($($_.Exception.GetType().Name))." 'Warning'; return $null }
}

function Get-SelfXSearchIndexerMemory {
    # Private Bytes (PrivateMemorySize64) of the SearchIndexer.exe of the service WSearch (Get-SelfXSearchIndexerProcess); -1 when it
    # cannot be read. The Private Working Set (of the same process) is only written to the log.
    try {
        $process = Get-SelfXSearchIndexerProcess
        if (-not $process) { return [long]-1 }
        $bytes = [long]$process.PrivateMemorySize64
        try {
            $perf = @(Get-CimInstance -ClassName Win32_PerfFormattedData_PerfProc_Process -Filter ('IDProcess={0}' -f [int]$process.Id) -ErrorAction Stop)
            if ($perf.Count) { Write-SelfXSearchLog ('SearchIndexer: private bytes {0:N1} MB, private working set {1:N1} MB.' -f ($bytes / 1MB), ([double]$perf[0].WorkingSetPrivate / 1MB)) }
        } catch { Write-SelfXSearchLog ('SearchIndexer: private bytes {0:N1} MB (private working set not readable).' -f ($bytes / 1MB)) }
        return $bytes
    } catch { return [long]-1 }
}

function Get-SelfXSearchCatalogInfo {
    # State of the catalog "SystemIndex" through SelfXSearch.dll. Available = $false when the library is missing, changed or
    # blocked (nothing is loaded then); Status = -1 when a call failed.
    param([string]$Root = $PSScriptRoot)
    $info = [pscustomobject]@{ Available = $false; Hresult = 0; Status = -1; PausedReason = -1; ItemCount = -1 }
    try {
        if (-not (Initialize-SelfXSearch -InstallFolder $Root)) { Write-SelfXSearchLog 'SelfXSearch.dll was not loaded (missing, changed or blocked).' 'Warning'; return $info }
        $info.Available = $true
        $state = [SelfX.SelfXSearch]::GetCatalogState()
        $info.Hresult = [int]$state.Hresult; $info.Status = [int]$state.Status; $info.PausedReason = [int]$state.PausedReason; $info.ItemCount = [int]$state.ItemCount
        # 0x800705B4 (ERROR_TIMEOUT): the Search service did not answer within 15 s; the row reports the state as unreadable.
        if ($info.Hresult -eq -2147023436) { Write-SelfXSearchLog 'The Search service did not answer within 15 seconds; the state of the catalog is unreadable.' 'Warning' }
    } catch { Write-SelfXSearchLog "The state of the search catalog could not be read ($($_.Exception.GetType().Name))." 'Warning' }
    return $info
}

function Test-SelfXOnBattery {
    # $true while the device runs on its battery (Win32_Battery: 1 discharging, 4 low, 5 critical). No battery = mains power. An
    # error while reading counts as battery (the repair stays blocked). Same meaning as IsOnBattery of the service.
    try {
        $batteries = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop)
        foreach ($battery in $batteries) { if ([int]$battery.BatteryStatus -in @(1, 4, 5)) { return $true } }
        return $false
    } catch { Write-SelfXSearchLog 'The power source could not be read; the repair stays blocked.' 'Warning'; return $true }
}

function Get-SelfXSearchLastReset {
    # HKLM\SOFTWARE\SelfX\SearchIndex, value LastResetUtc (REG_SZ, ISO 8601 UTC, written only by the SYSTEM script of the repair).
    # State: None (no value), Valid (Time) or Invalid (not readable, wrong format, kind or in the future).
    $result = [pscustomobject]@{ State = 'None'; Time = $null }
    try {
        $key = Get-Item -LiteralPath 'HKLM:\SOFTWARE\SelfX\SearchIndex' -ErrorAction SilentlyContinue
        if (-not $key) { return $result }
        if ($null -eq $key.GetValue('LastResetUtc', $null)) { return $result }
        if ($key.GetValueKind('LastResetUtc') -ne [Microsoft.Win32.RegistryValueKind]::String) { $result.State = 'Invalid'; return $result }
        $text = [string]$key.GetValue('LastResetUtc')
        $time = [datetime]::MinValue
        $formats = [string[]]@("yyyy-MM-dd'T'HH:mm:ss'Z'", "yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'")
        if ($text -notmatch '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,7})?Z$' -or
            -not [datetime]::TryParseExact($text, $formats, [Globalization.CultureInfo]::InvariantCulture,
                [Globalization.DateTimeStyles]'AssumeUniversal,AdjustToUniversal', [ref]$time) -or $time -gt [datetime]::UtcNow.AddMinutes(5)) {
            $result.State = 'Invalid'; return $result
        }
        $result.State = 'Valid'; $result.Time = $time
        return $result
    } catch { $result.State = 'Invalid'; return $result }
}

function Test-SelfXSearchRecentReset {
    # $true when LastResetUtc is valid and lies inside the cooldown (a rebuild started by SelfX that may still run).
    param([int]$CooldownHours)
    $last = Get-SelfXSearchLastReset
    return ($last.State -eq 'Valid' -and [datetime]::UtcNow -lt $last.Time.AddHours($CooldownHours))
}

function Get-SelfXSearchIndexFreeGB {
    # Free space (GB) on the drive of the index (below ProgramData); -1 when it cannot be read.
    try {
        $root = [IO.Path]::GetPathRoot([Environment]::GetFolderPath('CommonApplicationData'))
        return [double]((New-Object IO.DriveInfo($root)).AvailableFreeSpace / 1GB)
    } catch { return [double]-1 }
}

function Get-SelfXSearchFixBlock {
    # First requirement of the repair that is not met (order V10, V5, V6, V7, V8 of the plan). Returns Reason ('' = none) and, for
    # Cooldown, Until (UTC, ISO 8601). Reads only. $CatalogAvailable = $false means SelfXSearch.dll cannot be used (V10).
    param([bool]$CatalogAvailable, [int]$CatalogStatus, [pscustomobject]$Settings)
    $block = [pscustomobject]@{ Reason = ''; Until = '' }
    if (-not $CatalogAvailable) { $block.Reason = 'Unavailable'; return $block }
    if ($CatalogStatus -ne 0) { $block.Reason = 'IndexBusy'; return $block }
    if (Test-SelfXOnBattery) { $block.Reason = 'OnBattery'; return $block }
    $last = Get-SelfXSearchLastReset
    $now = [datetime]::UtcNow
    $until = $null
    if ($last.State -eq 'Invalid') {
        Write-SelfXSearchLog 'LastResetUtc is not valid or lies in the future: the cooldown is active.' 'Warning'
        $until = $now.AddHours($Settings.CooldownHours)
    } elseif ($last.State -eq 'Valid' -and $now -lt $last.Time.AddHours($Settings.CooldownHours)) { $until = $last.Time.AddHours($Settings.CooldownHours) }
    if ($until) { $block.Reason = 'Cooldown'; $block.Until = $until.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture); return $block }
    $free = Get-SelfXSearchIndexFreeGB
    if ($free -lt 0 -or $free -lt $Settings.MinimumFreeGB) { $block.Reason = 'LowDisk'; return $block }
    return $block
}

function New-SelfXSearchIndexResult {
    # Result of the row. Reason (Normal, Busy, High, NotRunning, Unreadable, Invalid) selects the text in the language of the user
    # (SystemInfo.ps1); MemoryGB is only set for High. FixBlockedHint and FixBlockedUntil are taken over (and removed) by Get-SelfXHealth.
    param([string]$Status, [string]$Reason, [string]$Detail, [double]$MemoryGB = -1, [string]$Hint = '', [string]$Until = '')
    $result = New-SelfXHealthResult SearchIndex $Status $Detail
    $result | Add-Member -NotePropertyName Reason -NotePropertyValue $Reason
    $result | Add-Member -NotePropertyName MemoryGB -NotePropertyValue $(if ($MemoryGB -ge 0) { [math]::Round($MemoryGB, 1) } else { 0 })
    $result | Add-Member -NotePropertyName FixBlockedHint -NotePropertyValue $Hint
    $result | Add-Member -NotePropertyName FixBlockedUntil -NotePropertyValue $Until
    return $result
}

function Get-SelfXSearchIndexHealth {
    # Row SearchIndex (Windows search). No row (nothing is returned) on Windows Server, before Windows 11, with Enabled="false" and
    # without the service WSearch or with it disabled. Nothing is changed on the device; the state of the catalog is read through
    # SelfXSearch.dll only when WSearch is running (SelfX never starts the service).
    param([System.Xml.XmlElement]$Configuration, [string]$Root = $PSScriptRoot)
    $highText = 'Windows Search uses an unusually large amount of memory ({0} GB). This can slow down Explorer in OneDrive folders.'
    $unreadable = 'I could not check Windows Search just now.'
    try {
        if ((Get-SelfXWindowsProductType) -ne 'WinNT' -or (Get-SelfXWindowsBuildNumber) -lt $script:SelfXSearchMinimumBuild) { return }
        $settings = Read-SelfXSearchIndexSettings -Node $Configuration
        if ($settings.Valid -and -not $settings.Enabled) { return }
        $service = Get-SelfXSearchService
        if (-not $service -or "$($service.StartType)" -eq 'Disabled') { return }
        if (-not $settings.Valid) { return (New-SelfXSearchIndexResult Unknown Invalid 'The settings of SearchIndex in Health_Config.xml are not valid.') }
        if ("$($service.Status)" -ne 'Running') { return (New-SelfXSearchIndexResult Unknown NotRunning 'Windows Search is not running at the moment.') }
        $bytes = Get-SelfXSearchIndexerMemory
        if ($bytes -lt 0) { return (New-SelfXSearchIndexResult Unknown Unreadable $unreadable) }
        $catalog = Get-SelfXSearchCatalogInfo -Root $Root
        $gigabytes = [double]$bytes / 1GB
        $high = $gigabytes -ge $settings.MemoryThresholdGB
        $highDetail = $highText -f $gigabytes.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
        # Without the library the state of the catalog is not known: a high value is an error whose repair is not available.
        if (-not $catalog.Available) {
            if (-not $high) { return (New-SelfXSearchIndexResult Unknown Unreadable $unreadable) }
            return (New-SelfXSearchIndexResult Error High $highDetail $gigabytes 'Unavailable')
        }
        # A failed call or the state SHUTTING_DOWN (6) is not a measurement.
        if ($catalog.Hresult -ne 0 -or $catalog.Status -lt 0 -or $catalog.Status -gt 5) { return (New-SelfXSearchIndexResult Unknown Unreadable $unreadable) }
        if (-not $high) {
            # Right after a rebuild by SelfX the memory is low but the catalog is still being rebuilt: Pending while it recovers or
            # crawls everything (2 RECOVERING, 3 FULL_CRAWL), only with a valid LastResetUtc inside the cooldown. Pauses and the normal
            # incremental work of the indexer (1, 4, 5) stay OK, so the row does not turn yellow for days.
            if ($catalog.Status -in @(2, 3) -and (Test-SelfXSearchRecentReset -CooldownHours $settings.CooldownHours)) {
                return (New-SelfXSearchIndexResult Pending Busy 'Windows Search is building its index at the moment.' $gigabytes 'IndexBusy')
            }
            return (New-SelfXSearchIndexResult OK Normal 'Windows Search works normally.')
        }
        if ($catalog.Status -ne 0) { return (New-SelfXSearchIndexResult Pending Busy 'Windows Search is building its index at the moment.' $gigabytes 'IndexBusy') }
        $block = Get-SelfXSearchFixBlock -CatalogAvailable $true -CatalogStatus $catalog.Status -Settings $settings
        return (New-SelfXSearchIndexResult Error High $highDetail $gigabytes $block.Reason $block.Until)
    } catch {
        Write-SelfXSearchLog "Row SearchIndex: $($_.Exception.GetType().Name)." 'Warning'
        return (New-SelfXSearchIndexResult Unknown Unreadable $unreadable)
    }
}

function Invoke-SelfXHealthScript {
    param([string]$Path, [int]$TimeoutSeconds)
    # Same PowerShell 7 (fixed machine-wide path) that the service uses for this script.
    $exe = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).' }
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $exe
    $start.Arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Path`""
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.WorkingDirectory = [IO.Path]::GetDirectoryName($Path)
    $process = New-Object Diagnostics.Process
    $process.StartInfo = $start
    try {
        [void]$process.Start()
        # Custom output must not corrupt the collector's JSON or block a full pipe: both streams are
        # drained asynchronously; only the last stdout line is used as detail text.
        $stdout = $process.StandardOutput.ReadToEndAsync()
        [void]$process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            & "$env:SystemRoot\System32\taskkill.exe" /PID $process.Id /T /F | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Health check timeout; failed to terminate process $($process.Id)." }
            throw "Health check exceeded $TimeoutSeconds seconds."
        }
        $output = ''
        if ($stdout.Wait(5000)) { $output = $stdout.Result }
        return [pscustomobject]@{ ExitCode = $process.ExitCode; Output = $output }
    } finally { $process.Dispose() }
}

# Ids of the causes that Check-Compliance.ps1 reports (line "SELFX-CAUSES: <id>,<id>"). Fixed list: the ids decide only which button the
# window shows, they grant nothing. Unreadable = a criterion could not be read (no repair of the list fits it).
$script:SelfXComplianceCauseIds = @('Enrollment', 'BitLocker', 'SecureBoot', 'Tpm', 'Firewall', 'Defender', 'Signatures', 'OsVersion', 'Unreadable')

function Get-SelfXHealthScriptText {
    # Last non-empty stdout line of a health script, without control characters, at most 400 characters. The line of the causes is not a text.
    param([string]$Output)
    $line = @("$Output" -split "`r?`n" | ForEach-Object { ($_ -replace '[\x00-\x1F\x7F]', ' ').Trim() } | Where-Object { $_ -and $_ -cnotmatch '^SELFX-CAUSES: ' }) | Select-Object -Last 1
    if (-not $line) { return '' }
    return $line.Substring(0, [Math]::Min(400, $line.Length))
}

function Get-SelfXHealthScriptCauses {
    # B23: the causes of a compliance script, from the last output line "SELFX-CAUSES: <id>,<id>" (at most nine ids, no space, no duplicate).
    # One id that is not on the fixed list makes the whole line invalid: no causes, so no repair that depends on them (fail closed).
    param([string]$Output)
    $line = @("$Output" -split "`r?`n" | ForEach-Object { ($_ -replace '[\x00-\x1F\x7F]', ' ').Trim() } | Where-Object { $_ -cmatch '^SELFX-CAUSES: ' }) | Select-Object -Last 1
    if (-not $line -or -not ($line -cmatch '^SELFX-CAUSES: ([A-Za-z]{1,20}(?:,[A-Za-z]{1,20}){0,8})$')) { return @() }
    $ids = @($Matches[1].Split(','))
    foreach ($id in $ids) {
        if ($id -cnotin $script:SelfXComplianceCauseIds) { return @() }
    }
    if (@($ids | Select-Object -Unique).Count -ne $ids.Count) { return @() }
    return $ids
}

function Get-SelfXCustomHealth {
    # FailStatus is the status for a non-zero exit code (Compliance uses Pending as a warning).
    param([System.Xml.XmlElement]$Check, [string]$Root, [string]$Id = 'Custom',
        [ValidateSet('Error','Pending')][string]$FailStatus = 'Error')
    $name = $Check.GetAttribute('Name')
    try {
        $file = $Check.GetAttribute('Script')
        if ($file -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1$' -or $file.Contains('..')) { throw 'Invalid health script filename.' }
        # The script of the project (App\HealthChecks) wins; an own script (Config\HealthChecks) needs its entry in SelfX.Config.json.
        $path = Resolve-SelfXScriptPath -Folder 'HealthChecks' -FileName $file -CodeRoot $Root
        if (-not $path) { throw "Health script not found or not listed in SelfX.Config.json: $file" }
        # Reject reparse points rather than allowing a protected filename to redirect outside the package.
        foreach ($target in @((Split-Path -Parent $path), $path)) {
            if ((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Health script reparse points are not allowed.' }
        }
        $timeout = 30
        if ($Check.HasAttribute('TimeoutSeconds')) {
            if (-not [int]::TryParse($Check.GetAttribute('TimeoutSeconds'), [ref]$timeout) -or $timeout -lt 1 -or $timeout -gt 30) { throw 'TimeoutSeconds must be between 1 and 30.' }
        }
        $run = Invoke-SelfXHealthScript -Path $path -TimeoutSeconds $timeout
        $code = $run.ExitCode
        $status = if ($code -eq 0) { 'OK' } else { $FailStatus }
        # The exit code defines the status; the last output line of the script is shown as detail.
        $text = Get-SelfXHealthScriptText $run.Output
        # Only a line that the script wrote itself is marked; "Exit code" and every error text come from SelfX.
        $fromScript = [bool]$text
        if (-not $text) { $text = "Exit code: $code" }
        $made = New-SelfXHealthResult $Id $status $text $name -FromScript:$fromScript
        # B23: only the row Compliance, only when something is not met. The ids come from the fixed list above or the field is not there.
        if ($Id -ceq 'Compliance' -and $status -ne 'OK') {
            $causes = @(Get-SelfXHealthScriptCauses $run.Output)
            if ($causes.Count) { $made | Add-Member -NotePropertyName Causes -NotePropertyValue ([string[]]$causes) }
        }
        $made
    } catch { New-SelfXHealthResult $Id Error $_.Exception.Message $name }
}

function Read-SelfXHealthConfig {
    # Health_Config.xml of the configuration folder, read once without DTD; the root and <Applications> must exist.
    param([string]$Root = $PSScriptRoot)
    $config = New-Object System.Xml.XmlDocument
    $config.XmlResolver = $null
    $XmlSettings = New-Object System.Xml.XmlReaderSettings
    $XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $XmlSettings.XmlResolver = $null
    $XmlReader = [System.Xml.XmlReader]::Create((Get-SelfXConfigPath -Name 'Health_Config.xml' -CodeRoot $Root), $XmlSettings)
    Try { $config.Load($XmlReader) } Finally { $XmlReader.Dispose() }
    if ($config.DocumentElement.LocalName -ne 'HealthConfig') { throw 'Invalid Health_Config.xml root.' }
    if (-not $config.SelectSingleNode('/HealthConfig/Applications')) { throw 'Applications configuration is missing.' }
    # R4: the switches of the policy come before the file (IME, BitLocker, Defender, SecureBoot, Inventory; in memory only).
    $null = Add-SelfXPolicyToConfig -Document $config -File 'Health_Config.xml' -Policy (Get-SelfXPolicy)
    # The comma keeps the document as one object (PowerShell would enumerate its child nodes).
    return , $config
}

function Test-SelfXHealthSwitchOn {
    # Element <IME|Defender|BitLocker|SecureBoot Enabled="true|false" /> of Health_Config.xml. A missing element or attribute = on. Any other value
    # than exactly true or false, or more than one element, = on with one warning in the log: a wrong value never hides a check (the value
    # itself is not logged).
    param([System.Xml.XmlDocument]$Config, [ValidateSet('IME', 'Defender', 'BitLocker', 'SecureBoot')][string]$Id)
    $nodes = @($Config.SelectNodes("/HealthConfig/$Id"))
    if ($nodes.Count -gt 1) {
        # More than one element: the file is ambiguous, so the check runs (one fixed warning, no values).
        if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) {
            Write-SelfXLog "Health_Config.xml: the element $Id is there more than once; the check runs." 'Warning'
        }
        return $true
    }
    $node = $(if ($nodes.Count) { $nodes[0] } else { $null })
    if (-not $node -or -not $node.HasAttribute('Enabled')) { return $true }
    $text = $node.GetAttribute('Enabled')
    if ($text -ceq 'false') { return $false }
    if ($text -ceq 'true') { return $true }
    if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) {
        Write-SelfXLog "Health_Config.xml: Enabled of the element $Id is not valid (only true or false); the check runs." 'Warning'
    }
    return $true
}

function Get-SelfXHealth {
    # OnlyId/OnlyName restrict collection to one check (used by the per-row OK/recheck button).
    param([string]$Root = $PSScriptRoot, [string]$OnlyId = '', [string]$OnlyName = '')
    $want = { param($id, $name = $null) (-not $OnlyId -or $OnlyId -eq $id) -and ($null -eq $name -or -not $OnlyName -or $OnlyName -eq $name) }
    try {
        $config = Read-SelfXHealthConfig -Root $Root
        $disk = $config.SelectSingleNode('/HealthConfig/Disk')
        if (-not $disk) { throw 'Disk configuration is missing.' }
        $used = 0.0; $free = 0.0
        if (-not [double]::TryParse($disk.GetAttribute('UsedPercentError'), [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture, [ref]$used) -or $used -le 0 -or $used -gt 100 -or [double]::IsNaN($used)) { throw 'UsedPercentError must be greater than 0 and at most 100.' }
        if (-not [double]::TryParse($disk.GetAttribute('MinimumFreeGB'), [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture, [ref]$free) -or $free -lt 0 -or [double]::IsInfinity($free) -or [double]::IsNaN($free)) { throw 'MinimumFreeGB must be a non-negative finite number.' }
        $checks = @($config.SelectNodes('/HealthConfig/CustomChecks/Check'))
        $updateAge = 14
        $updates = $config.SelectSingleNode('/HealthConfig/Updates')
        if ($updates -and $updates.HasAttribute('MaxSearchAgeDays') -and
            (-not [int]::TryParse($updates.GetAttribute('MaxSearchAgeDays'), [ref]$updateAge) -or $updateAge -lt 1 -or $updateAge -gt 365)) {
            throw 'MaxSearchAgeDays must be between 1 and 365.'
        }
        $services = @($config.SelectNodes('/HealthConfig/Services/Service'))
        $scriptChecks = @($config.SelectNodes('/HealthConfig/CustomChecks/Check | /HealthConfig/Applications/Application[@Script] | /HealthConfig/Compliance'))
        if ($scriptChecks.Count -gt 5 -or $services.Count -gt 16) { throw 'At most 5 script checks in total and 16 additional services are supported.' }
        # Checks that are switched off return no row (B54): no repair, not counted, "" in the inventory.
        $on = @{}
        foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') { if (& $want $id) { $on[$id] = Test-SelfXHealthSwitchOn -Config $config -Id $id } }
        $results = @(
            if ((& $want IME) -and $on.IME) { Get-SelfXServiceHealth -Name IntuneManagementExtension -Id IME }
            if ((& $want Defender) -and $on.Defender) { Get-SelfXDefenderHealth }
            if (& $want Compliance) {
                $compliance = $config.SelectSingleNode('/HealthConfig/Compliance')
                if ($compliance) { Get-SelfXCustomHealth $compliance $Root Compliance -FailStatus Pending }
                else { New-SelfXHealthResult Compliance Unknown 'Intune evaluates compliance in the cloud; Windows stores no local compliance state. See the Company Portal, or configure the Compliance check in Health_Config.xml.' }
            }
            if (& $want Applications) { Get-SelfXApplicationHealth -Configuration $config.SelectSingleNode('/HealthConfig/Applications') -Root $Root }
            if (& $want Disk) { Get-SelfXDiskHealth $used $free }
            if ((& $want BitLocker) -and $on.BitLocker) { Get-SelfXBitLockerHealth }
            if ((& $want SecureBoot) -and $on.SecureBoot) { Get-SelfXSecureBootHealth }
            if (& $want PendingReboot) { Get-SelfXPendingRebootHealth }
            if (& $want Updates) { Get-SelfXUpdateHealth -MaxSearchAgeDays $updateAge }
            if (& $want SearchIndex) { Get-SelfXSearchIndexHealth -Configuration $config.SelectSingleNode('/HealthConfig/SearchIndex') -Root $Root }
            foreach ($service in $services) {
                if (-not (& $want Service $service.GetAttribute('Name'))) { continue }
                if ($service.GetAttribute('Expected') -notin @('Running','Stopped') -or $service.GetAttribute('Name') -notmatch '^[A-Za-z0-9_.-]+$') {
                    New-SelfXHealthResult Service Error 'Invalid service name or Expected value.' $service.GetAttribute('Name')
                } else { Get-SelfXServiceHealth -Name $service.GetAttribute('Name') -Expected $service.GetAttribute('Expected') }
            }
            foreach ($check in $checks) {
                if (& $want Custom $check.GetAttribute('Name')) { Get-SelfXCustomHealth $check $Root }
            }
        )
        # Multi-row checks (Disk, BitLocker) are narrowed to the requested drive afterwards.
        if ($OnlyId -and $OnlyName) { $results = @($results | Where-Object { $_.Name -eq $OnlyName -or -not $_.Name }) }
        $environment = Get-SelfXEnvironmentMode
        foreach ($result in $results) {
            # When="NotOK" offers the remediation only while the status is not OK (default: Always).
            $matches = @($config.SelectNodes('/HealthConfig/Remediations/Remediation') | Where-Object {
                $_.GetAttribute('Id') -eq $result.Id -and
                (-not $_.HasAttribute('Name') -or $_.GetAttribute('Name') -eq $result.Name)
            })
            $script = ''
            $userScript = ''
            $settingsPage = ''
            $hasSettings = $false
            $causesWanted = @()
            if ($matches.Count -gt 1) { throw "Ambiguous remediation for $($result.Id) / $($result.Name)." }
            if ($matches.Count -eq 1) {
                $when = 'Always'
                if ($matches[0].HasAttribute('When')) { $when = $matches[0].GetAttribute('When') }
                if ($when -cnotin @('Always','NotOK')) { throw "Invalid remediation When value for $($result.Id)." }
                $script = $matches[0].GetAttribute('Script')
                # Read before the first -match/-notmatch below: they overwrite the automatic variable $Matches (= $matches).
                $userScript = $matches[0].GetAttribute('UserScript')
                $terminalServer = $matches[0].GetAttribute('TerminalServer')
                $hasSettings = $matches[0].HasAttribute('Settings')
                $settingsValue = $matches[0].GetAttribute('Settings')
                # B23: Causes="<id>,<id>" offers the repair only when one of these causes is reported by the check (only the row Compliance, only with Script).
                if ($matches[0].HasAttribute('Causes')) {
                    $causesValue = $matches[0].GetAttribute('Causes')
                    $wanted = @($causesValue.Split(','))
                    # [regex]::IsMatch: -match would overwrite $matches (the variable of this loop is the automatic $Matches).
                    if ($result.Id -cne 'Compliance' -or $hasSettings -or -not [regex]::IsMatch($causesValue, '^[A-Za-z]{1,20}(,[A-Za-z]{1,20}){0,8}$') -or
                        @($wanted | Where-Object { $_ -cnotin $script:SelfXComplianceCauseIds -or $_ -ceq 'Unreadable' }).Count -or
                        @($wanted | Select-Object -Unique).Count -ne $wanted.Count) {
                        throw "Invalid remediation Causes value for $($result.Id)."
                    }
                    $causesWanted = $wanted
                }
            }
            # When="NotOK": the repair is offered while the row is not OK. B62: the app retry of the row Applications fits only a failed
            # or stalled app (Error) or a warning (Pending); Unknown (no IME cache yet, installations still running) offers no repair.
            # The service applies the same rule before it starts the repair for a normal user (IsRemediationNeeded).
            $repairFits = $result.Status -ne 'OK'
            if ($result.Id -ceq 'Applications') { $repairFits = $result.Status -cin @('Error', 'Pending') }
            if ($matches.Count -eq 1 -and $hasSettings) {
                # Repair that only opens a page of the Settings app in the window of the user: no script, nothing runs as SYSTEM.
                # Only a page of the fixed list (SelfXEnvironment.ps1); never together with Script or UserScript.
                if ($script -or $userScript -or -not (Get-SelfXSettingsUri $settingsValue)) {
                    throw "Invalid remediation Settings value for $($result.Id)."
                }
                $script = ''
                $settingsPage = $settingsValue
                if ($when -eq 'NotOK' -and -not $repairFits) { $settingsPage = '' }
                if (-not (Test-SelfXShownInEnvironment $environment.Mode $terminalServer)) { $settingsPage = '' }
            }
            elseif ($matches.Count -eq 1) {
                if ($script -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1$' -or $script.Contains('..')) {
                    throw "Invalid remediation filename for $($result.Id)."
                }
                # Optional first part in the context of the user (SelfX starts it itself, the service never runs it).
                if ($userScript -and ($userScript -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1$' -or $userScript.Contains('..') -or $userScript -eq $script)) {
                    throw "Invalid remediation UserScript for $($result.Id)."
                }
                if ($when -eq 'NotOK' -and -not $repairFits) { $script = ''; $userScript = '' }
                # B23: without one of the wanted causes in the result the repair does not fit (no field Causes = no cause known = no repair).
                if ($causesWanted.Count) {
                    $resultCauses = @()
                    if ($null -ne $result.PSObject.Properties['Causes']) { $resultCauses = @($result.Causes) }
                    if (-not @($resultCauses | Where-Object { $_ -cin $causesWanted }).Count) { $script = ''; $userScript = '' }
                }
                # Terminal server: a repair that is not classified Show is not offered (the service refuses it as well).
                if (-not (Test-SelfXShownInEnvironment $environment.Mode $terminalServer)) { $script = ''; $userScript = '' }
            }
            # FixBlocked: the repair is assigned but not possible at the moment (fixed list; any other value = Unavailable). Set only
            # when a repair is assigned; the internal hints of the check are removed from the result.
            $blocked = ''
            $blockedUntil = ''
            $hint = ''
            $hintUntil = ''
            if ($null -ne $result.PSObject.Properties['FixBlockedHint']) { $hint = "$($result.FixBlockedHint)"; $result.PSObject.Properties.Remove('FixBlockedHint') }
            if ($null -ne $result.PSObject.Properties['FixBlockedUntil']) { $hintUntil = "$($result.FixBlockedUntil)"; $result.PSObject.Properties.Remove('FixBlockedUntil') }
            if ($script -and $hint) {
                if ($hint -cin $script:SelfXSearchFixBlockedReasons) { $blocked = $hint }
                else { $blocked = 'Unavailable'; Write-SelfXSearchLog "Unknown FixBlocked reason for $($result.Id); Unavailable is used." 'Warning' }
                if ($blocked -ceq 'Cooldown') { $blockedUntil = $hintUntil }
            }
            $result | Add-Member -NotePropertyName Remediation -NotePropertyValue $script
            $result | Add-Member -NotePropertyName UserRemediation -NotePropertyValue $userScript
            $result | Add-Member -NotePropertyName SettingsPage -NotePropertyValue $settingsPage
            $result | Add-Member -NotePropertyName FixBlocked -NotePropertyValue $blocked
            $result | Add-Member -NotePropertyName FixBlockedUntil -NotePropertyValue $blockedUntil
        }
        return $results
    } catch { New-SelfXHealthResult Collection Error $_.Exception.Message }
}

function Update-SelfXHealthCache {
    # Stores results for the background status cache. A full collection replaces the file; a single
    # check replaces only the rows of that check and keeps their position. Without a full cache a
    # single check is not stored, so the cache never contains only part of the checks.
    # The cache is shared by all users and every signed-in user can request a single check (HEALTH <Id> <name>),
    # so a single check never ADDS rows: an unknown name or Id leaves the cache unchanged.
    param([Parameter(Mandatory = $true)][string]$Path, [object[]]$Results, [string]$OnlyId = '', [string]$OnlyName = '')
    $items = @($Results)
    # 'Collection' is only the placeholder for "no result" and is never stored.
    if (@($items | Where-Object { "$($_.Id)" -eq 'Collection' }).Count) { return }
    if ($OnlyId) {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
        # Windows PowerShell 5.1 returns a JSON array as one object; assigning it first unrolls the items.
        $parsed = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($Path)) -ErrorAction Stop
        $cached = @($parsed)
        $merged = New-Object System.Collections.Generic.List[object]
        $inserted = $false
        foreach ($entry in $cached) {
            if ("$($entry.Id)" -eq $OnlyId -and (-not $OnlyName -or "$($entry.Name)" -eq $OnlyName)) {
                if (-not $inserted) { foreach ($result in $items) { $merged.Add($result) }; $inserted = $true }
            } else { $merged.Add($entry) }
        }
        if (-not $inserted) { return }
        $items = $merged.ToArray()
    }
    # Write a temporary file and rename it, so readers never see a half-written cache.
    $temp = "$Path.tmp"
    [IO.File]::WriteAllText($temp, (ConvertTo-Json -InputObject @($items) -Depth 4 -Compress), (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

function Get-SelfXHealthLogName {
    # A name for the log: the request of a user can carry the name of a check, so control characters and line breaks become '?' and the
    # text is cut to 64 characters. One request then never writes more than a few short lines.
    param([string]$Name)
    $text = "$Name" -replace '[\p{C}\p{Zl}\p{Zp}]', '?'
    if ($text.Length -gt 64) { $text = $text.Substring(0, 64) + '...' }
    return $text
}

function Format-SelfXHealthLogLine {
    # Text of the log line of one row. The name (drive, service, app) is in brackets, so a drive letter such as "C:" is not followed
    # by the colon of the line ("Disk C:: ..."). Only the log text; Detail, cache and JSON keep their form.
    param([object]$Result)
    $label = $(if ("$($Result.Name)") { "$($Result.Id) ($(Get-SelfXHealthLogName $Result.Name))" } else { "$($Result.Id)" })
    '{0}: {1} - {2}' -f $label, $Result.Status, $Result.Detail
}

if ($Collect) {
    $ErrorActionPreference = 'Stop'
    [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
    # Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1); the JSON response on stdout is not changed by it.
    $logScript = Join-Path $PSScriptRoot 'SelfXLog.ps1'
    if (Test-Path -LiteralPath $logScript) { . $logScript; Initialize-SelfXLog -Component 'HealthStatus' } else { function Write-SelfXLog { param($Message, $Level) } }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $name = ''
    if ($OnlyName) { $name = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($OnlyName)) }
    $results = @(Get-SelfXHealth -Root $PSScriptRoot -OnlyId $OnlyId -OnlyName $name)
    if (-not $results.Count) { $results = @(New-SelfXHealthResult Collection Unknown 'The requested check is no longer configured or returned no result.' $name) }
    foreach ($result in $results) {
        $level = $(if ($result.Status -eq 'Error') { 'Warning' } else { 'Info' })
        Write-SelfXLog (Format-SelfXHealthLogLine $result) $level
    }
    if ($CacheFile) {
        # The cache is an optimization; a failure must not change the response.
        try { Update-SelfXHealthCache -Path $CacheFile -Results $results -OnlyId $OnlyId -OnlyName $name } catch { Write-SelfXLog "Status cache not updated: $($_.Exception.Message)" Warning }
    }
    Write-SelfXLog ("Health check {0} finished: {1} result(s) in {2:N1} s." -f $(if ($OnlyId) { "$OnlyId $(Get-SelfXHealthLogName $name)".Trim() } else { '(all)' }), $results.Count, $watch.Elapsed.TotalSeconds)
    ConvertTo-Json -InputObject $results -Depth 4 -Compress
}
