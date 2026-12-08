<#
.SYNOPSIS
    Clear the printer queue of this device as SYSTEM: stop the service Spooler, delete the waiting print jobs, start it again.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service. No parameters: nothing from the caller is used. The way is
    described by Microsoft (https://learn.microsoft.com/troubleshoot/windows-server/printing/printer-not-responding, step 8).
      1. Read the start type and the state of Spooler. Disabled (usually a decision of the IT, the spooler is an attack surface) or not
         installed: nothing is changed. The start type is never changed and a disabled service is never started.
      2. Remember the running services that depend on Spooler, stop them and Spooler (fixed name, no -Force) and wait for Stopped, at
         most 60 seconds together. The process is never ended by force. Not stopped in time: nothing is deleted (exit 20, or 22 when it does not run afterwards).
      3. Delete the files *.SPL and *.SHD directly in System32\spool\PRINTERS with SelfXService.exe /cleanspool. The folder is treated as
         if users could create files in it, so the script deletes nothing by path: the helper opens the folder once, refuses a link in the path, checks and
         deletes every entry through handles and leaves folders, links and other files alone. It has no path argument, deletes
         only while Spooler is stopped and stops deleting after 60 seconds. No job file is read.
         A program that holds a job file or the folder with an oplock can make the helper wait; the script ends the helper after 75
         seconds and starts Spooler again (exit 21, some jobs may be left).
         When Windows or a printer uses another spool folder (DefaultSpoolDirectory, SpoolDirectory) or that cannot be read, nothing is
         deleted: the service is only restarted (exit 12). The values of the registry are only compared, never used as a path.
      4. Always (finally): start Spooler, wait for Running (at most 60 seconds), then start the remembered services.
    The sum of all limits is below TimeoutSeconds of the catalogue entry, with the 30 seconds that one call to stop or start a service
    can block in Windows, so the time limit does not end the script between stop and start. When the SelfX service itself is stopped in
    that moment (or the device is switched off), the script ends with it: Spooler then stays stopped until the next start of Windows or
    the next run of this action.
    Every waiting job of this device is lost, also those of other users. The service refuses the action to a normal user while another
    user is signed in (OtherSessions="Block") and on a terminal server (TerminalServer="Hide").
    Logs to ProgramData\SelfXService\Logs (SelfXLog.ps1): states before and after and numbers. No name of a document, printer, server,
    user or file, and of an error only its type.
    Exit 0 = queue cleared, Spooler runs; 10 = Spooler is disabled, 11 = Spooler is not installed (both: nothing changed);
    12 = other spool folder, only restarted; 20 = Spooler did not stop in time or a running dependent service is disabled, nothing deleted,
    Spooler runs; 21 = the jobs were not or
    not all deleted, Spooler runs; 22 = Spooler or a service that depends on it does not run again (also after a stop that hangs).

.NOTES
    Name    : SelfX_Printer_ClearQueue.ps1
    Package : SelfX Service
    Context : System
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.3    2026-12-08  fubu2k               Initial version
#>

$ErrorActionPreference = 'Stop'
# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.GetType().Name)" Error; break }

# The service (fixed name) and the limits in seconds. Their sum stays below TimeoutSeconds of D_Device_PrinterQueue in Issues_List.xml
# (Test-PrinterQueue.ps1 checks it). One call to stop or start a service can block for 30 seconds more (ControlService, StartService), so
# no such call is made after its deadline.
$script:SelfXPrinterServiceName = 'Spooler'
$script:SelfXPrinterStopSeconds = 60
$script:SelfXPrinterLateStopSeconds = 30
$script:SelfXPrinterHelperSeconds = 75
$script:SelfXPrinterOutputSeconds = 5
$script:SelfXPrinterStartSeconds = 60
$script:SelfXPrinterDependentStartSeconds = 60
# Key with the spool folders of Windows (DefaultSpoolDirectory) and of every printer (SpoolDirectory in its sub key).
$script:SelfXPrinterRegistryKey = 'SYSTEM\CurrentControlSet\Control\Print\Printers'

function Get-SelfXPrinterService {
	# The service Spooler, or $null when it is not installed.
	return (Get-Service -Name $script:SelfXPrinterServiceName -ErrorAction SilentlyContinue)
}

function Get-SelfXPrinterRunningDependent {
	# Names of the services that depend on Spooler and do not stand still, in the order in which Windows stops them (also indirect ones).
	param([Parameter(Mandatory = $true)]$Service)
	return @($Service.DependentServices | Where-Object { "$($_.Status)" -ne 'Stopped' } | ForEach-Object { $_.Name })
}

function Get-SelfXPrinterSpoolFolder {
	# The spool folders that are set in the registry (empty values left out: they mean the default). Throws when a key cannot be read.
	$folders = New-Object System.Collections.Generic.List[string]
	$key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($script:SelfXPrinterRegistryKey, $false)
	if ($null -eq $key) { throw [InvalidOperationException]::new('The key of the printers is missing.') }
	try {
		$folders.Add([string]$key.GetValue('DefaultSpoolDirectory', ''))
		foreach ($name in $key.GetSubKeyNames()) {
			$printer = $key.OpenSubKey($name, $false)
			# Removed in the meantime.
			if ($null -eq $printer) { continue }
			try { $folders.Add([string]$printer.GetValue('SpoolDirectory', '')) } finally { $printer.Dispose() }
		}
	} finally { $key.Dispose() }
	return @($folders | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

function Test-SelfXPrinterSpoolRedirected {
	# $true when Windows or a printer uses another folder than System32\spool\PRINTERS, and when that cannot be read (fail closed).
	try {
		$default = [IO.Path]::Combine([Environment]::SystemDirectory, 'spool', 'PRINTERS')
		foreach ($folder in @(Get-SelfXPrinterSpoolFolder)) {
			$text = [Environment]::ExpandEnvironmentVariables($folder).Trim().TrimEnd('\')
			if (-not [string]::Equals($text, $default, [StringComparison]::OrdinalIgnoreCase)) { return $true }
		}
		return $false
	} catch {
		Write-SelfXLog "The spool folders could not be read ($($_.Exception.GetBaseException().GetType().Name))." Warning
		return $true
	}
}

function Wait-SelfXPrinterServiceState {
	# Waits until the service has the state, at most until the deadline. Throws System.ServiceProcess.TimeoutException.
	param([Parameter(Mandatory = $true)]$Service, [Parameter(Mandatory = $true)][string]$State, [Parameter(Mandatory = $true)][datetime]$Deadline)
	$left = $Deadline - [datetime]::UtcNow
	if ($left -lt [TimeSpan]::Zero) { $left = [TimeSpan]::Zero }
	$Service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]$State, $left)
}

function Assert-SelfXPrinterDeadline {
	# Throws when the deadline has passed. Called before every call that stops or starts a service.
	param([Parameter(Mandatory = $true)][datetime]$Deadline)
	if ([datetime]::UtcNow -ge $Deadline) { throw [TimeoutException]::new('No time left.') }
}

function Stop-SelfXPrinterService {
	# Stops the remembered services and then Spooler, at most SelfXPrinterStopSeconds together. No -Force, never ends a process. Throws.
	param([string[]]$Dependent = @())
	$deadline = [datetime]::UtcNow.AddSeconds($script:SelfXPrinterStopSeconds)
	foreach ($name in @($Dependent) + $script:SelfXPrinterServiceName) {
		$service = Get-Service -Name $name -ErrorAction Stop
		if ("$($service.Status)" -notin 'Stopped', 'StopPending') {
			Assert-SelfXPrinterDeadline -Deadline $deadline
			Stop-Service -Name $name -NoWait -ErrorAction Stop
		}
		Wait-SelfXPrinterServiceState -Service $service -State Stopped -Deadline $deadline
	}
}

function Start-SelfXPrinterServiceByName {
	# Starts one service unless it runs or starts already, and waits for Running. A disabled service is never started (throws).
	# ServiceController.Start() because Start-Service has no time limit.
	param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][datetime]$Deadline)
	$service = Get-Service -Name $Name -ErrorAction Stop
	if ("$($service.Status)" -eq 'StopPending') {
		# A stop that took too long may still end: wait for it (within the deadline), so a slow service does not stay switched off.
		$late = [datetime]::UtcNow.AddSeconds($script:SelfXPrinterLateStopSeconds)
		Wait-SelfXPrinterServiceState -Service $service -State Stopped -Deadline $(if ($late -lt $Deadline) { $late } else { $Deadline })
	}
	if ("$($service.Status)" -eq 'Stopped') {
		if ("$($service.StartType)" -eq 'Disabled') { throw [InvalidOperationException]::new('The service is disabled.') }
		Assert-SelfXPrinterDeadline -Deadline $Deadline
		try { $service.Start() }
		catch {
			# Started by Windows or another program in the meantime: only wait.
			$service.Refresh()
			if ("$($service.Status)" -eq 'Stopped') { throw }
		}
	}
	Wait-SelfXPrinterServiceState -Service $service -State Running -Deadline $Deadline
}

function Start-SelfXPrinterService {
	# Starts Spooler and then the remembered services (the last one stopped first). Throws when one of them does not run.
	param([string[]]$Dependent = @())
	Start-SelfXPrinterServiceByName -Name $script:SelfXPrinterServiceName -Deadline ([datetime]::UtcNow.AddSeconds($script:SelfXPrinterLateStopSeconds + $script:SelfXPrinterStartSeconds))
	$deadline = [datetime]::UtcNow.AddSeconds($script:SelfXPrinterDependentStartSeconds)
	$names = @($Dependent)
	[array]::Reverse($names)
	$failed = 0
	foreach ($name in $names) {
		try { Start-SelfXPrinterServiceByName -Name $name -Deadline $deadline }
		catch { $failed++; Write-SelfXLog "A service that depends on Spooler did not start again ($($_.Exception.GetBaseException().GetType().Name))." Warning }
	}
	if ($failed) { throw [InvalidOperationException]::new('A dependent service does not run.') }
}

function ConvertFrom-SelfXCleanSpoolOutput {
	# Result line of SelfXService.exe /cleanspool (SELFX-CLEANSPOOL-OK removed=<n> failed=<n> skipped=<n>), or $null.
	param([object[]]$Lines)
	foreach ($line in @($Lines)) {
		if ("$line" -cmatch '\ASELFX-CLEANSPOOL-OK removed=([0-9]{1,9}) failed=([0-9]{1,9}) skipped=([0-9]{1,9})\z') {
			return [pscustomobject]@{ Removed = [int]$Matches[1]; Failed = [int]$Matches[2]; Skipped = [int]$Matches[3] }
		}
	}
	return $null
}

function Invoke-SelfXPrinterSpoolHelper {
	# Runs the delete helper of the installation with its one fixed argument, at most SelfXPrinterHelperSeconds. Returns the exit code
	# and the output lines. A user could hold a file in the spool folder and make the helper wait, so nothing here waits without a limit: otherwise the
	# service would end this script by its own time limit, before Spooler is started again. Only the helper is ended, never Spooler.
	param([string]$Helper = (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXService.exe'))
	if (-not (Test-Path -LiteralPath $Helper -PathType Leaf)) { throw [IO.FileNotFoundException]::new('The delete helper is missing.') }
	$start = [Diagnostics.ProcessStartInfo]::new($Helper)
	$start.UseShellExecute = $false
	$start.CreateNoWindow = $true
	$start.RedirectStandardOutput = $true
	$start.ArgumentList.Add('/cleanspool')
	$process = [Diagnostics.Process]::Start($start)
	try {
		$reader = $process.StandardOutput.ReadToEndAsync()
		if (-not $process.WaitForExit($script:SelfXPrinterHelperSeconds * 1000)) {
			try { $process.Kill() } catch { Write-SelfXLog "The delete helper could not be ended ($($_.Exception.GetBaseException().GetType().Name))." Warning }
			throw [TimeoutException]::new('The delete helper took too long.')
		}
		$output = @()
		if ($reader.Wait($script:SelfXPrinterOutputSeconds * 1000)) { $output = @($reader.Result -split "`r?`n" | Where-Object { $_ }) }
		return [pscustomobject]@{ ExitCode = $process.ExitCode; Output = $output }
	} finally { $process.Dispose() }
}

function Clear-SelfXPrinterSpoolFolder {
	# Deletes the waiting jobs. $true when every job file is gone. Throws when the helper cannot be started.
	$run = Invoke-SelfXPrinterSpoolHelper
	$result = ConvertFrom-SelfXCleanSpoolOutput -Lines $run.Output
	if ($run.ExitCode -ne 0 -or $null -eq $result) {
		# Fixed texts of the helper: no file name and no path.
		$reason = @($run.Output | ForEach-Object { "$_" } | Where-Object { $_ -clike 'SELFX-CLEANSPOOL-ERROR: *' }) | Select-Object -First 1
		Write-SelfXLog "No job file was deleted: the delete helper ended with exit code $($run.ExitCode). $reason" Error
		return $false
	}
	Write-SelfXLog "Job files deleted: $($result.Removed); not deleted (in use or no time left): $($result.Failed); other entries left alone: $($result.Skipped)." $(if ($result.Failed) { 'Warning' } else { 'Info' })
	return ($result.Failed -eq 0)
}

function Invoke-SelfXPrinterQueueClear {
	# The whole action; returns the exit code (see the header).
	$service = Get-SelfXPrinterService
	if ($null -eq $service) { Write-SelfXLog 'The service Spooler is not installed; nothing was changed.'; return 11 }
	Write-SelfXLog "Spooler before: $($service.Status), start type $($service.StartType)."
	if ("$($service.StartType)" -eq 'Disabled') { Write-SelfXLog 'Spooler is disabled; nothing was changed.'; return 10 }
	$redirected = Test-SelfXPrinterSpoolRedirected
	$dependent = @(Get-SelfXPrinterRunningDependent -Service $service)
	if ($dependent.Count) { Write-SelfXLog "Running services that depend on Spooler: $($dependent.Count)." }
	# A dependent service that runs but is disabled could not be started again: nothing is stopped.
	if (@($service.DependentServices | Where-Object { "$($_.Status)" -ne 'Stopped' -and "$($_.StartType)" -eq 'Disabled' }).Count) {
		Write-SelfXLog 'A running service that depends on Spooler is disabled and could not be started again; nothing was changed.' Error
		return 20
	}
	# Until the end is known, the run counts as failed.
	$exitCode = 20
	try {
		Stop-SelfXPrinterService -Dependent $dependent
		$exitCode = 21
		if ($redirected) {
			Write-SelfXLog 'Windows or a printer uses another spool folder, or the folders cannot be read: no job file is deleted, Spooler is only restarted.' Warning
			$exitCode = 12
		} elseif (Clear-SelfXPrinterSpoolFolder) { $exitCode = 0 }
	} catch {
		if ($exitCode -eq 20) { Write-SelfXLog "Spooler could not be stopped within $($script:SelfXPrinterStopSeconds) seconds ($($_.Exception.GetBaseException().GetType().Name)); nothing was deleted and no process was ended by force." Error }
		else { Write-SelfXLog "The job files could not be deleted ($($_.Exception.GetBaseException().GetType().Name))." Error }
	} finally {
		try { Start-SelfXPrinterService -Dependent $dependent }
		catch {
			Write-SelfXLog "Spooler or a service that depends on it does not run again ($($_.Exception.GetBaseException().GetType().Name))." Error
			$exitCode = 22
		}
	}
	$after = Get-SelfXPrinterService
	$status = $(if ($null -eq $after) { 'missing' } else { "$($after.Status)" })
	Write-SelfXLog "Spooler after: $status."
	if ($status -ne 'Running') { $exitCode = 22 }
	return $exitCode
}

$SelfXExitCode = Invoke-SelfXPrinterQueueClear
Write-Output "Printer queue: exit $SelfXExitCode"
exit $SelfXExitCode
