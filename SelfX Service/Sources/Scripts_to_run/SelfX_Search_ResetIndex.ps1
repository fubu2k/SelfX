<#
.SYNOPSIS
    Rebuild the Windows Search index as SYSTEM (ISearchCatalogManager::Reset of "SystemIndex") and restart the service WSearch.

.DESCRIPTION
    Repair of the row "Windows search" of the device status (Health_Config.xml, Remediation Id SearchIndex). Runs non-interactively
    as LOCAL SYSTEM through the local SelfX service, only after the user confirmed it in the window; never part of "Fix all
    problems", never in the background. No parameters: nothing from the caller is used.

    The window is not a security boundary, and the service does not check FixBlocked: every signed-in user can ask the service to
    start this script at any time. Therefore the script checks every requirement again itself, with the same functions as the row
    (HealthStatus.ps1, Get-SelfXSearchIndexHealth), and trusts neither the status cache nor anything a client sent:
      V1  Windows 11 client (product type WinNT, build 26200 or newer)        else exit 10
      V2  SearchIndex Enabled="true" and valid settings in Health_Config.xml  else exit 11
      V3  service WSearch exists, is not disabled and runs                   else exit 11 (SelfX never switches it on)
      V4  Private Bytes of SearchIndexer.exe >= MemoryThresholdGB            else exit 14 (nothing to do)
          (only the process of the service WSearch counts, never another process of that name)
      V10 SelfXSearch.dll present and its SHA256 matches SelfX.Code.json     else exit 21
      V5  catalog idle (CatalogStatus 0)                                     else exit 15
      V6  device on mains power                                              else exit 12
      V7  last rebuild (HKLM\SOFTWARE\SelfX\SearchIndex\LastResetUtc) older than CooldownHours; unreadable or in the future
          counts as a running cooldown                                       else exit 13
      V8  free space on the index drive >= MinimumFreeGB                     else exit 16
    A state of the row that cannot be read (settings invalid, WSearch not running, catalog unreadable) is exit 11. V9 (another
    signed-in user) is checked by the service before the start (OtherSessions="Block"); the script must not decide from the SID of
    the caller. When a requirement is not met, the script changes nothing: no registry value, no call of the library, no service.

    When every requirement is met:
      1. LastResetUtc (REG_SZ, ISO 8601 UTC) is written before the call, so a failed rebuild also starts the cooldown. When it
         cannot be written, nothing else happens (exit 20).
      2. ResetCatalog() of SelfXSearch.dll (loaded by the row through Sources\SelfXSearch.ps1 after its hash check): HRESULT 0 =
         the Search service rebuilds the index in the background. Any other HRESULT, also ERROR_TIMEOUT after 60 s, is exit 20.
      3. The service WSearch is restarted (the reset runs in the same process, so only a new process frees its memory):
         Stop-Service -NoWait with the fixed name, then a wait of at most 60 s for Stopped; ServiceController.Start() and a wait
         of at most 60 s for Running (Start-Service has no time limit). No -Force (a service that depends on WSearch is not
         stopped; the stop then fails), never a hard end of the process, no taskkill, no sc.exe, no net.exe, never a start of
         a disabled service. When Windows has started WSearch itself in the meantime, the script only waits for Running. A stop or start that fails or takes too long is exit 22 (the search runs again after a restart of
         the device).
    Logs to ProgramData\SelfXService\Logs (SelfXLog.ps1): the requirement that stopped it, Private Bytes before and after, whether the
    process ID of SearchIndexer.exe is new (log only), the HRESULT. Event 4015 in the log SelfX for exit 20 (after the timestamp
    was written) and 22: fixed text, exit code, HRESULT as 0x and eight hex digits, step; no names, no paths. The service writes
    4010 to 4012 (started, succeeded, failed with exit code) as for every action. Event 10024 of Windows Search (filter host did
    not respond) is normal while the index is built and no error. No file is deleted, no process is started, no registry value
    other than LastResetUtc is written.
    Exit 0 = rebuild started and WSearch runs again; 10-16 = a requirement is not met, nothing changed; 20 = reset failed;
    21 = SelfXSearch.dll missing or changed; 22 = WSearch could not be stopped or started in time after the reset.

.NOTES
    Name    : SelfX_Search_ResetIndex.ps1
    Package : SelfX Service
    Context : System
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (own check of every requirement, timestamp before the call, reset,
                                              time-limited restart of WSearch without a hard end, event 4015)
    3.1.0    2026-11-29  fubu2k               Start only a stopped WSearch; a start by Windows between stop and start is no error
    3.1.1    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.2    2026-12-13  fubu2k               F26: V4 and the log of Private Bytes read only the SearchIndexer.exe of the service WSearch
                                              (Get-SelfXSearchIndexerProcess of HealthStatus.ps1), never every process of that name
#>

$ErrorActionPreference = 'Stop'
# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.GetType().Name)" Error; break }

# The service WSearch (fixed name) and the limits of the restart.
$script:SelfXSearchServiceName = 'WSearch'
$script:SelfXSearchStopSeconds = 60
$script:SelfXSearchStartSeconds = 60
# Event of this script in the log SelfX (source of the service, created by Install.ps1).
$script:SelfXSearchEventId = 4015
$script:SelfXSearchEventLog = 'SelfX'
$script:SelfXSearchEventSource = 'SelfXService'
# HRESULTs of the library (SelfXSearch.cs).
$script:SelfXSearchEFail = -2147467259
$script:SelfXSearchETimeout = -2147023436

function Format-SelfXSearchHresult {
	# 0x and eight hex digits (two's complement of a negative HRESULT).
	param([int]$Hresult)
	return ('0x{0:X8}' -f $Hresult)
}

function Get-SelfXSearchResetBlock {
	# Exit code of the first requirement that is not met (see the header), 0 when the reset may run. Uses only the functions of the
	# row (HealthStatus.ps1): no second copy of the rules, no status cache, no value of a client.
	param([Parameter(Mandatory = $true)][string]$Root)
	if ((Get-SelfXWindowsProductType) -ne 'WinNT' -or (Get-SelfXWindowsBuildNumber) -lt $script:SelfXSearchMinimumBuild) { return 10 }
	try { $config = Read-SelfXHealthConfig -Root $Root }
	catch { Write-SelfXLog "Health_Config.xml cannot be read ($($_.Exception.GetType().Name))." Warning; return 11 }
	$rows = @(Get-SelfXSearchIndexHealth -Configuration $config.SelectSingleNode('/HealthConfig/SearchIndex') -Root $Root)
	# No row: switched off, or WSearch missing or disabled.
	if (-not $rows.Count) { return 11 }
	$row = $rows[0]
	switch -CaseSensitive ("$($row.Status)") {
		'OK' { return 14 }
		'Pending' { return 15 }
		'Error' {
			switch -CaseSensitive ("$($row.FixBlockedHint)") {
				'' { if ("$($row.Reason)" -ceq 'High') { return 0 } else { return 11 } }
				'IndexBusy' { return 15 }
				'OnBattery' { return 12 }
				'Cooldown' { return 13 }
				'LowDisk' { return 16 }
				# Unavailable and every unknown reason: the library cannot be used (fail closed).
				default { return 21 }
			}
		}
		# Unknown: settings invalid, WSearch not running, state unreadable.
		default { return 11 }
	}
}

function Test-SelfXSearchLibraryLoaded {
	# $true when SelfXSearch.dll was loaded in this process (by the row, through the loader with the hash check).
	return [bool]('SelfX.SelfXSearch' -as [type])
}

function Get-SelfXSearchIndexerSnapshot {
	# Process ID and Private Bytes of the SearchIndexer.exe of the service WSearch (read only, Get-SelfXSearchIndexerProcess of the row:
	# never a process found by its name); Id 0 and Bytes -1 when it cannot be read.
	$snapshot = [pscustomobject]@{ Id = 0; Bytes = [long]-1 }
	try {
		$indexer = Get-SelfXSearchIndexerProcess
		if ($indexer) { $snapshot.Id = [int]$indexer.Id; $snapshot.Bytes = [long]$indexer.PrivateMemorySize64 }
		else { Write-SelfXLog 'SearchIndexer.exe could not be read.' Warning }
	} catch { Write-SelfXLog 'SearchIndexer.exe could not be read.' Warning }
	return $snapshot
}

function Set-SelfXSearchLastResetUtc {
	# HKLM\SOFTWARE\SelfX\SearchIndex, value LastResetUtc (REG_SZ, ISO 8601 UTC). The only registry value this script writes.
	# Throws when it cannot be written.
	param([Parameter(Mandatory = $true)][datetime]$Time)
	$text = $Time.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
	$key = 'HKLM:\SOFTWARE\SelfX\SearchIndex'
	if (-not (Test-Path -LiteralPath $key)) { [void](New-Item -Path $key -Force) }
	Set-ItemProperty -LiteralPath $key -Name 'LastResetUtc' -Value $text -Type String -Force
	return $text
}

function Invoke-SelfXSearchCatalogReset {
	# One call of ResetCatalog (never throws, never repeats): the HRESULT.
	try { return [int][SelfX.SelfXSearch]::ResetCatalog() }
	catch { Write-SelfXLog "ResetCatalog could not be called ($($_.Exception.GetType().Name))." Warning; return $script:SelfXSearchEFail }
}

function Stop-SelfXSearchService {
	# Stops WSearch: Stop-Service with the fixed name and without -Force, then at most SelfXSearchStopSeconds for Stopped. Throws on
	# an error or when the time is up (System.ServiceProcess.TimeoutException). Never ends the process.
	Stop-Service -Name $script:SelfXSearchServiceName -NoWait -ErrorAction Stop
	$service = Get-Service -Name $script:SelfXSearchServiceName -ErrorAction Stop
	$service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds($script:SelfXSearchStopSeconds))
}

function Start-SelfXSearchService {
	# Starts WSearch again and waits at most SelfXSearchStartSeconds for Running. A service that is disabled now is not started
	# (throws). ServiceController.Start() because Start-Service has no time limit. Windows can start WSearch itself after the stop
	# (a program that uses the Search API): then the script does not start it again, it only waits for Running.
	$service = Get-Service -Name $script:SelfXSearchServiceName -ErrorAction Stop
	if ("$($service.StartType)" -eq 'Disabled') { throw [InvalidOperationException]::new('WSearch is disabled.') }
	if ("$($service.Status)" -eq 'Stopped') {
		try { $service.Start() }
		catch {
			$service.Refresh()
			if ("$($service.Status)" -eq 'Stopped') { throw }
			Write-SelfXLog "WSearch was started by Windows in the meantime ($($service.Status))."
		}
	} else { Write-SelfXLog "WSearch was started by Windows in the meantime ($($service.Status))." }
	$service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds($script:SelfXSearchStartSeconds))
}

function Write-SelfXSearchResetEvent {
	# Event 4015 (Warning) in the log SelfX: fixed text, exit code, HRESULT, step. Written only when the source belongs to the log
	# SelfX. A failure is logged and changes nothing else (the exit code stays).
	param([int]$ExitCode, [int]$Hresult, [ValidateSet('Reset', 'Stop', 'Start')][string]$Step)
	try {
		if (-not [Diagnostics.EventLog]::SourceExists($script:SelfXSearchEventSource) -or
			[Diagnostics.EventLog]::LogNameFromSourceName($script:SelfXSearchEventSource, '.') -ne $script:SelfXSearchEventLog) {
			Write-SelfXLog "Event $($script:SelfXSearchEventId) not written: the event log $($script:SelfXSearchEventLog) is not set up." Warning
			return
		}
		$instance = New-Object Diagnostics.EventInstance($script:SelfXSearchEventId, 0, [Diagnostics.EventLogEntryType]::Warning)
		$fields = [object[]]@('The rebuild of the Windows Search index failed.', "$ExitCode", (Format-SelfXSearchHresult $Hresult), $Step)
		[Diagnostics.EventLog]::WriteEvent($script:SelfXSearchEventSource, $instance, $fields)
	} catch { Write-SelfXLog "Event $($script:SelfXSearchEventId) not written ($($_.Exception.GetType().Name))." Warning }
}

function Invoke-SelfXSearchIndexReset {
	# The whole repair; returns the exit code (see the header).
	param([Parameter(Mandatory = $true)][string]$Root)
	$block = Get-SelfXSearchResetBlock -Root $Root
	if ($block -ne 0) { Write-SelfXLog "Requirement not met (exit $block); nothing was changed."; return $block }
	if (-not (Test-SelfXSearchLibraryLoaded)) { Write-SelfXLog 'SelfXSearch.dll is not loaded; nothing was changed.' Warning; return 21 }
	$before = Get-SelfXSearchIndexerSnapshot
	Write-SelfXLog ('Before the rebuild: SearchIndexer private bytes {0:N1} MB.' -f ($before.Bytes / 1MB))
	try { $stamp = Set-SelfXSearchLastResetUtc -Time ([datetime]::UtcNow); Write-SelfXLog "LastResetUtc set to $stamp." }
	catch { Write-SelfXLog "LastResetUtc could not be written ($($_.Exception.GetType().Name)); nothing else was changed." Error; return 20 }
	$hresult = Invoke-SelfXSearchCatalogReset
	if ($hresult -ne 0) {
		$why = $(if ($hresult -eq $script:SelfXSearchETimeout) { ' (no answer within 60 seconds)' } else { '' })
		Write-SelfXLog "ResetCatalog failed: $(Format-SelfXSearchHresult $hresult)$why. WSearch was not restarted." Error
		Write-SelfXSearchResetEvent -ExitCode 20 -Hresult $hresult -Step Reset
		return 20
	}
	Write-SelfXLog 'ResetCatalog: S_OK. Windows Search rebuilds the index in the background.'
	try { Stop-SelfXSearchService }
	catch {
		Write-SelfXLog "WSearch did not stop within $($script:SelfXSearchStopSeconds) seconds or could not be stopped ($($_.Exception.GetType().Name)); it was not ended by force." Error
		Write-SelfXSearchResetEvent -ExitCode 22 -Hresult 0 -Step Stop
		return 22
	}
	try { Start-SelfXSearchService }
	catch {
		Write-SelfXLog "WSearch did not start within $($script:SelfXSearchStartSeconds) seconds or could not be started ($($_.Exception.GetType().Name))." Error
		Write-SelfXSearchResetEvent -ExitCode 22 -Hresult 0 -Step Start
		return 22
	}
	$after = Get-SelfXSearchIndexerSnapshot
	$newProcess = $after.Id -ne 0 -and $after.Id -ne $before.Id
	Write-SelfXLog ('After the restart: SearchIndexer private bytes {0:N1} MB; new process: {1}.' -f ($after.Bytes / 1MB), $newProcess)
	return 0
}

# Functions of the row (HealthStatus.ps1 in the install folder): the same rules as the device status.
$SelfXAppRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $SelfXAppRoot 'HealthStatus.ps1')
$SelfXExitCode = Invoke-SelfXSearchIndexReset -Root $SelfXAppRoot
Write-Output "Windows search rebuild: exit $SelfXExitCode"
exit $SelfXExitCode
