<#
.SYNOPSIS
    Provide GUI helpers for requests to the local SelfX Windows service.

.DESCRIPTION
    Loaded by the SelfX GUI and the tray icon in the signed-in user session; defining these
    functions alone performs no action. Uses the local named pipe "SelfX.Service" for PING,
    RUN, HEALTH and STATUS requests. STATUS returns the status cache of the background checks
    without running anything.
    RUN asks the service to launch a catalog-approved System script as LOCAL SYSTEM; its
    side effects depend on the selected script. The client itself does not elevate or edit
    files. A connection timeout limits connection attempts, not the synchronous response
    read; execution timeouts are enforced by the service. Maps DONE 0 to Success and other
    DONE codes to Failed, preserving the child exit code; Busy, Timeout, Unavailable and
    Error results have no child exit code. Test-SelfXService returns a Boolean.
    Answers of the service from protocol 1.3.0 carry the run ID at the end ("DONE <code> <run id>",
    "TIMEOUT <run id>"); older services answer without it. Both are understood. A run ID must be
    exactly 8 characters of the fixed alphabet of the service; any other text there makes the
    answer an error. The result has RunId (empty without one). The client never sends a run ID.
    Every request on the pipe of the service (also PING, STATUS and HEALTH) is sent only when the pipe server is
    confirmed as the running SelfX service; otherwise the request fails and the caller shows the service as not available.
    When another process holds the name "SelfX.Service", the service listens on a fallback name
    ("SelfX.Service." and 32 lower-case hexadecimal characters) and publishes it in the value PipeName
    of HKLM\SOFTWARE\SelfX\Service. A request to the default name goes first to that published name,
    but only when the key can be changed by SYSTEM and Administrators alone and the value has exactly
    this form; the server there must be confirmed as the running service for every request. When
    nothing was sent on the published name, the fixed name is tried once.
    The service keeps one slot for System actions and checks with a queue in the order of arrival (F10): a RUN, APPRETRY or HEALTH
    that gets BUSY keeps its place only while it asks again. With -WaitForTurn these requests are sent again every 5 seconds while
    the answer is BUSY, at most 130 minutes (the longest run the service allows plus a reserve); -WaitState tells the window that the
    request waits for its turn (Test-SelfXServiceTurnWaiting). Without -WaitForTurn one request is sent, as before.

.NOTES
    Name    : SelfXServiceClient.ps1
    Package : SelfX Service
    Context : GUI helper
    Version : 3.1.11

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Health results may carry UserRemediation (first part of a repair in the context of the user);
                                              checked with the same name rule and only together with a Remediation
    3.1.0    2026-11-27  fubu2k               Answer ERROR TerminalServer (action refused in Environment_Mode TerminalServer) = status TerminalServer
    3.1.0    2026-11-28  fubu2k               Answer UNAVAILABLE TerminalServer to STATUS (state Unavailable, no rows) and HEALTH (clear error)
    3.1.0    2026-11-28  fubu2k               Invoke-SelfXAppRetry (APPRETRY <app id>, retry of one Intune app; only a GUID is sent; answer
                                              ERROR Unknown app = status AppGone). Health rows Applications may carry Apps (ID, name, problem),
                                              checked: at most 20, GUID, Failed or Stalled, name without control characters
    3.1.0    2026-11-28  fubu2k               Answer ERROR NotNeeded (repair with When="NotOK" whose check is OK in the status cache) = status NotNeeded
    3.1.0    2026-11-28  fubu2k               RUN and APPRETRY are sent only when the pipe server is confirmed as the running service (an undetermined
                                              state no longer lets them through; PING, STATUS and HEALTH as before)
    3.1.0    2026-11-28  fubu2k               The check of the pipe server is made by the built SelfXNative.dll (loaded by the window and the
                                              status icon after a hash check); no Add-Type with source text any more
    3.1.0    2026-11-29  fubu2k               Health results may carry SettingsPage (plain page name of the Settings app), never together with
                                              Remediation, UserRemediation or FixBlocked
    3.1.0    2026-11-29  fubu2k               Health rows: Reason, MemoryGB, FixBlocked and FixBlockedUntil are checked against fixed lists (Reason and
                                              MemoryGB for SearchIndex only, FixBlocked only with a repair); a FixBlockedUntil that ConvertFrom-Json
                                              read as a date is turned back into UTC text before the check
    3.1.0    2026-11-29  fubu2k               Run ID: answers DONE <code> <run id> and TIMEOUT <run id> of protocol 1.3.0 and the older
                                              answers without it are understood; the run ID is checked strictly (8 characters of the fixed
                                              alphabet, otherwise the answer is an error); every result has RunId
    3.1.1    2026-12-02  fubu2k               Start-SelfXHiddenPowerShell: switch -CaptureOutput (standard output of the script is redirected;
                                              the caller reads it after the end of the process)
    3.1.2    2026-12-03  fubu2k               Health rows: DetailSource is optional and only the value Script on the rows Compliance and Custom is accepted
    3.1.3    2026-12-03  fubu2k               B23: the row Compliance may carry Causes (list of at most nine fixed ids, no duplicate); every other row, any other id or type is refused
    3.1.4    2026-12-03  fubu2k               R1 user switch: one line of the level Debug per request (Write-SelfXServiceDebug): kind of the request, the
                                              script of RUN, kind of the answer, exit code of DONE, duration; never a HEALTH value, an app ID or the
                                              text of an answer; in a runspace without a log of its own the user log shared by the window or the
                                              status icon
    3.1.5    2026-12-06  fubu2k               F11: PING, STATUS and HEALTH also need a confirmed pipe server, like RUN and APPRETRY; an undetermined
                                              state (SelfXNative.dll not loaded, the service cannot be queried) or a failed check refuses the
                                              request before anything is sent (fail closed), so no other process can show its own device status
    3.1.6    2026-12-06  fubu2k               F9: a request to the default pipe name goes first to the fallback name that the service published in
                                              HKLM\SOFTWARE\SelfX\Service (PipeName), read only when the key is protected (owner and every writer
                                              SYSTEM or Administrators) and only in the exact form SelfX.Service.<32 hex>; there the pipe server must
                                              be confirmed for every request; when nothing was sent there, the fixed name is tried once
    3.1.7    2026-12-06  fubu2k               F10: Invoke-SelfXSystemAction, Invoke-SelfXAppRetry and Get-SelfXServiceHealthReport with -WaitForTurn send the
                                              request again every 5 s (SelfXTurnRetryMs) while the service answers BUSY, at most 130 minutes
                                              (SelfXTurnMaxWaitSeconds), so the caller keeps its place in the queue of the service and takes its turn;
                                              -WaitState (synchronized hashtable) gets the time of the last BUSY; Test-SelfXServiceTurnWaiting tells
                                              the window that the request waits. Answers and their meaning unchanged; without -WaitForTurn one request
                                              is sent, as before
    3.1.8    2026-12-09  fubu2k               A request that waits for its turn (at least one BUSY) survives a short restart of the service (after an update of
                                              .NET): while nothing was sent it is tried again for at most 90 s (SelfXServiceRestartWaitMs)
    3.1.9    2026-12-13  fubu2k               F1, F22, F37, F38, F39: Start-SelfXHiddenPowerShell -UserAction starts a user action of an elevated window with
                                              the unelevated token of the desktop shell of the same user (SelfXUserStart, SelfXNative.dll); without it
                                              nothing starts (fail closed). Test-SelfXProcessElevated (Administrators by SID; unreadable = elevated)
    3.1.10   2026-12-25  fubu2k               Test-SelfXElevatedOverDesktop and Open-SelfXUriUnelevated: an elevated window opens links only with the token of the
                                              desktop of the same user
    3.1.11   2026-12-28  fubu2k               Health rows: the Id SecureBoot is accepted
#>

$Script:SelfXDefaultPipeName = 'SelfX.Service'
$Script:SelfXDefaultServiceName = 'SelfXService'
# F9: the service publishes the name it listens on in this key (Install.ps1 creates it with the rights of the trust anchor). Only a
# fallback name of this exact form is used (NewFallbackPipeName in the service: the fixed name, a dot, 32 lower-case hexadecimal
# characters); anything else, also the fixed name itself, means the fixed name.
$Script:SelfXServiceKeyPath = 'SOFTWARE\SelfX\Service'
$Script:SelfXPipeNameValueName = 'PipeName'
$Script:SelfXServiceKeyWriterSids = @('S-1-5-18', 'S-1-5-32-544')
$Script:SelfXFallbackPipeNamePattern = '^SelfX\.Service\.[0-9a-f]{32}\z'

function Get-SelfXPipeServerState {
	# 1 = the pipe is served by the running service, 0 = it is not, -1 = cannot be determined.
	# The process ID of the pipe server (GetNamedPipeServerProcessId) is compared with the process ID that the service
	# control manager reports for the service; a user process has no access to either value to fake it. Authenticated
	# users may query the status of the service (default service ACL), so no process has to be opened.
	param(
		[Parameter(Mandatory = $true)][System.IO.Pipes.NamedPipeClientStream]$Pipe,
		[string]$ServiceName = $Script:SelfXDefaultServiceName
	)
	# The comparison is made by SelfXNative.dll (SelfXNative.ps1), which the window and the status icon load after its SHA256 was
	# checked; the background runspaces of both use the same loaded library. Nothing is compiled here. Without the library the
	# state cannot be determined.
	if (-not ('SelfX.SelfXNative' -as [type])) { return -1 }
	return [int][SelfX.SelfXNative]::GetPipeServerState($Pipe.SafePipeHandle, $ServiceName)
}

function Test-SelfXPipeServer {
	# Throws unless the pipe is confirmed as served by the running SelfX service, for every request (PING, STATUS, HEALTH, RUN,
	# APPRETRY): a process that took over the pipe name while the service was stopped could otherwise fake "done" or show a device
	# status with its own text in the window and the status icon of another user. An undetermined state or an error while checking
	# (for example SelfXNative.dll was not loaded) refuses the request too (fail closed); the callers then show the service as not available.
	param([Parameter(Mandatory = $true)]$Pipe)
	$state = -1
	try { $state = [int](Get-SelfXPipeServerState -Pipe $Pipe) } catch { $state = -1 }
	if ($state -eq 0) { throw 'The pipe is not served by the running SelfX service.' }
	if ($state -ne 1) { throw 'The pipe server could not be confirmed as the running SelfX service.' }
}

function Get-SelfXPowerShellPath {
	# PowerShell 7 at its fixed machine-wide location (writable only by administrators). No PATH search:
	# a user cannot put another pwsh.exe in front of it.
	$path = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
	if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).' }
	return $path
}

function Test-SelfXProcessElevated {
	# True when the token of this process holds the group Administrators (S-1-5-32-544) as an enabled group, that is when the window
	# was started elevated (or UAC is off). A filtered token of an administrator holds the group as deny-only and gives false. When
	# the token cannot be read, the process counts as elevated (fail closed): a user action then starts only through StartAsShellUser.
	try {
		$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
		return [bool]$principal.IsInRole((New-Object Security.Principal.SecurityIdentifier('S-1-5-32-544')))
	} catch { return $true }
}

function Test-SelfXElevatedOverDesktop {
	# True when this process is elevated and the desktop shell of the session is not, or runs as another user: then links, the status icon and
	# other programs must not get the rights of this process. False without elevation and when the desktop itself has the same rights (UAC
	# off). When this cannot be checked (no shell, SelfXNative.dll not loaded): true (fail closed).
	if (-not (Test-SelfXProcessElevated)) { return $false }
	try { if ('SelfX.SelfXUserStart' -as [type]) { return -not [SelfX.SelfXUserStart]::IsShellToken() } } catch { return $true }
	return $true
}

function Open-SelfXUriUnelevated {
	# Opens an address (https, mailto, page of the Settings app, ...) for a window with more rights than the desktop. The program behind an
	# address is chosen in the registry of the user, which every program of the user can change, so it must never start with the rights
	# of this window. Returns $false when the window has no such rights (the caller opens the address itself), $true when the address
	# was opened with the token of the desktop. Throws when that is not possible: the caller must not open it itself then.
	param([Parameter(Mandatory = $true)][string]$Uri)
	if (-not (Test-SelfXElevatedOverDesktop)) { return $false }
	if (-not ('SelfX.SelfXUserStart' -as [type])) { throw 'A link is not opened with administrator rights.' }
	[SelfX.SelfXUserStart]::OpenUriAsShellUser($Uri)
	return $true
}

function Start-SelfXHiddenPowerShell {
	# Starts a PowerShell script in the user context without a console window. CREATE_NO_WINDOW
	# (CreateNoWindow) creates no console at all, so nothing flashes and Windows Terminal (default
	# terminal on Windows 11) is not opened; -WindowStyle Hidden alone shows the console briefly.
	# -PassThru returns the process (the caller watches HasExited / ExitCode and disposes it).
	# -CaptureOutput redirects the standard output (UTF-8) for a script that reports one short result line; the caller reads it with
	# StandardOutput.ReadToEnd() after the process has ended and before it disposes the process. Only for a script with a tiny output.
	# -UserAction (F1, F22, F37, F38, F39): the script is a user action of the catalogue or the user part of a repair. It never runs
	# elevated: in an elevated window it starts with the unelevated token of the desktop shell of the same user and session
	# (SelfXUserStart.StartAsShellUser of SelfXNative.dll, which returns an object with Id, HasExited, ExitCode, StandardOutput and
	# Dispose like a process). When that is not possible (no shell, another user, UAC off, the library is not loaded), nothing starts
	# and the function throws; the caller shows "not started". A window that is not elevated starts the script as before.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[string]$Arguments = '',
		[string]$WorkingDirectory = $env:SystemRoot,
		[switch]$PassThru,
		[switch]$CaptureOutput,
		[switch]$UserAction
	)
	$start = New-Object System.Diagnostics.ProcessStartInfo
	$start.FileName = Get-SelfXPowerShellPath
	$start.Arguments = ("-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Path`" $Arguments").TrimEnd()
	$start.WorkingDirectory = $WorkingDirectory
	$start.UseShellExecute = $false
	$start.CreateNoWindow = $true
	$start.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
	if ($CaptureOutput) {
		$start.RedirectStandardOutput = $true
		$start.StandardOutputEncoding = New-Object System.Text.UTF8Encoding($false)
	}
	if ($UserAction -and (Test-SelfXProcessElevated)) {
		if (-not ('SelfX.SelfXUserStart' -as [type])) {
			if (Get-Command -Name 'Write-SelfXLog' -CommandType Function -ErrorAction Ignore) { Write-SelfXLog 'User action not started: the window runs elevated and SelfXNative.dll is not loaded.' 'Warning' }
			throw 'A user action is not started with administrator rights.'
		}
		try { $process = [SelfX.SelfXUserStart]::StartAsShellUser($start.FileName, $start.Arguments, $WorkingDirectory, [bool]$CaptureOutput) }
		catch {
			# The texts of StartAsShellUser are fixed (no path, no user name).
			$reason = $_.Exception
			if ($reason.InnerException) { $reason = $reason.InnerException }
			if (Get-Command -Name 'Write-SelfXLog' -CommandType Function -ErrorAction Ignore) { Write-SelfXLog ('User action not started: the window runs elevated and the action could not be started without administrator rights ({0}). Start SelfX without "Run as administrator".' -f $reason.Message) 'Warning' }
			throw
		}
		if ($PassThru) { return $process }
		$process.Dispose()
		return
	}
	$process = [System.Diagnostics.Process]::Start($start)
	if ($PassThru) { return $process }
	if ($process) { $process.Dispose() }
}

# R1 user switch: one line of the level Debug per request to the service (written only while debug logging is on, see SelfXLog.ps1;
# nothing when the logger is not loaded). Only fixed words and checked values: the kind of the request, for RUN the plain script name,
# the kind of the answer, for DONE the exit code, the error of a failed request (its type) and the duration. Never a value of HEALTH
# (check ID, base64 name), never the app ID of APPRETRY, never the text of an answer (the JSON of HEALTH, a free ERROR text).
# Most requests of the window and the status icon run in a runspace of their own (actions, status, system information): it loads
# SelfXLog.ps1 with this file but opens no log, so it uses the user log that Initialize-SelfXLog of the window or the status icon shared
# in this process (only a user log is shared, never a log of the machine folder).
function Write-SelfXServiceDebug {
	param([string]$Request, [AllowNull()]$Response, [string]$Failure, [long]$Milliseconds)
	if (-not (Get-Command -Name 'Write-SelfXLog' -CommandType Function -ErrorAction Ignore)) { return }
	if (-not $Script:SelfXLogState) {
		$shared = [AppDomain]::CurrentDomain.GetData('SelfX.UserLogState')
		if ($shared -and $shared.PSObject.Properties['UserLog'] -and $shared.UserLog) { $Script:SelfXLogState = $shared } else { return }
	}
	$parts = "$Request" -split ' ', 2
	$kind = $parts[0]
	if ($kind -cnotin @('PING', 'STATUS', 'HEALTH', 'RUN', 'APPRETRY')) { $kind = 'other' }
	elseif ($kind -ceq 'RUN' -and $parts.Count -eq 2 -and $parts[1] -cmatch '^[A-Za-z0-9_.-]{1,100}\.ps1\z') { $kind = 'RUN ' + $parts[1] }
	if ($Failure) { $answer = 'none, ' + $Failure }
	elseif ($null -eq $Response) { $answer = 'none' }
	else {
		$answer = ("$Response" -split ' ', 2)[0]
		if ($answer -cnotin @('PONG', 'STATUS', 'HEALTH', 'DONE', 'TIMEOUT', 'BUSY', 'ERROR', 'UNAVAILABLE')) { $answer = 'other' }
		elseif ($answer -ceq 'DONE' -and "$Response" -cmatch '^DONE (-?\d{1,10})(?: |\z)') { $answer = 'DONE ' + $Matches[1] }
		elseif ($answer -ceq 'ERROR' -and "$Response" -cmatch '^ERROR (OtherSessions|TerminalServer|NotNeeded|Unknown app)\z') { $answer = 'ERROR ' + $Matches[1] }
	}
	Write-SelfXLog ('Service request {0}: answer {1} ({2} ms).' -f $kind, $answer, $Milliseconds) 'Debug'
}

function Get-SelfXServiceKeyProblem {
	# F9: $null when the service key is protected (owner in WriterSids, no other identity may change it), otherwise the reason. The rule of
	# IsKeyProtected in the service and of Get-SelfXPolicyKeyProblem; .NET only, read from the handle of the key that is then read.
	param([Parameter(Mandatory = $true)]$Key, [string[]]$WriterSids = $Script:SelfXServiceKeyWriterSids)
	$sections = [System.Security.AccessControl.AccessControlSections]::Owner -bor [System.Security.AccessControl.AccessControlSections]::Access
	$security = $Key.GetAccessControl($sections)
	$owner = $security.GetOwner([System.Security.Principal.SecurityIdentifier])
	if ($null -eq $owner -or $WriterSids -notcontains $owner.Value) { return 'the key is not owned by SYSTEM or Administrators' }
	$rights = [System.Security.AccessControl.RegistryRights]
	$write = [int]($rights::SetValue -bor $rights::CreateSubKey -bor $rights::CreateLink -bor $rights::Delete -bor $rights::ChangePermissions -bor $rights::TakeOwnership) -bor 0x10000000 -bor 0x40000000
	foreach ($rule in $security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
		if ($rule.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Allow) { continue }
		if ((([int]$rule.RegistryRights) -band $write) -eq 0) { continue }
		if ($WriterSids -contains $rule.IdentityReference.Value) { continue }
		return ('the key can be changed by ' + $rule.IdentityReference.Value)
	}
	return $null
}

function Get-SelfXPublishedPipeName {
	# F9: the fallback name that the service published, or $null (then the fixed name is used). The key is opened read-only once; its
	# rights and its value are read through that handle. $null when the key is missing or not protected, the value is missing, not
	# REG_SZ or not exactly of the form SelfX.Service.<32 lower-case hexadecimal characters>, or anything cannot be read. Hive, KeyPath
	# and WriterSids are parameters for the tests only (a test key below HKCU); the window and the status icon use the defaults.
	param(
		[Microsoft.Win32.RegistryHive]$Hive = [Microsoft.Win32.RegistryHive]::LocalMachine,
		[string]$KeyPath = $Script:SelfXServiceKeyPath,
		[string[]]$WriterSids = $Script:SelfXServiceKeyWriterSids
	)
	$base = $null
	$key = $null
	try {
		$base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive, [Microsoft.Win32.RegistryView]::Registry64)
		$key = $base.OpenSubKey($KeyPath, $false)
		if ($null -eq $key) { return $null }
		if ($null -ne (Get-SelfXServiceKeyProblem -Key $key -WriterSids $WriterSids)) { return $null }
		if ($key.GetValueNames() -notcontains $Script:SelfXPipeNameValueName) { return $null }
		if ($key.GetValueKind($Script:SelfXPipeNameValueName) -ne [Microsoft.Win32.RegistryValueKind]::String) { return $null }
		$value = $key.GetValue($Script:SelfXPipeNameValueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
		if ($value -isnot [string] -or $value -cnotmatch $Script:SelfXFallbackPipeNamePattern) { return $null }
		return $value
	}
	catch {
		# A key or value that cannot be read publishes nothing: the fixed name is used, under the check of the pipe server.
		return $null
	}
	finally {
		if ($null -ne $key) { $key.Dispose() }
		if ($null -ne $base) { $base.Dispose() }
	}
}

function Invoke-SelfXServiceRequest {
	# F9: a request to the default name goes first to the fallback name that the service published (Get-SelfXPublishedPipeName), with
	# the server confirmed as the running service for every request. When that fails before anything was sent (the name is stale,
	# or its server is not the service), the fixed name is tried once, under its own check. A failure after the request was sent is
	# not repeated (the service may have received it). Any other PipeName (tests, console mode) is used as given.
	param(
		[Parameter(Mandatory = $true)][string]$Request,
		[string]$PipeName = $Script:SelfXDefaultPipeName,
		[int]$ConnectTimeoutMs = 3000,
		# Becomes $true when the request was written on one of the names (the service may have received it).
		[ref]$RequestSent
	)
	if ($PipeName -eq $Script:SelfXDefaultPipeName) {
		$published = Get-SelfXPublishedPipeName
		if ($published) {
			$sent = $false
			try {
				return (Invoke-SelfXPipeRequest -Request $Request -PipeName $published -ConnectTimeoutMs $ConnectTimeoutMs -Published -Sent ([ref]$sent))
			}
			catch {
				if ($sent) {
					if ($null -ne $RequestSent) { $RequestSent.Value = $true }
					throw
				}
			}
		}
	}
	$sentFixed = $false
	try { return (Invoke-SelfXPipeRequest -Request $Request -PipeName $PipeName -ConnectTimeoutMs $ConnectTimeoutMs -Sent ([ref]$sentFixed)) }
	finally { if ($null -ne $RequestSent) { $RequestSent.Value = $sentFixed } }
}

function Invoke-SelfXPipeRequest {
	# One request on one pipe name. -Published: the name came from the service key; nothing is sent unless the server is confirmed as the
	# running service (state 1), also for PING, STATUS and HEALTH. -Sent becomes $true just before the request is written.
	param(
		[Parameter(Mandatory = $true)][string]$Request,
		[Parameter(Mandatory = $true)][string]$PipeName,
		[int]$ConnectTimeoutMs = 3000,
		[switch]$Published,
		[ref]$Sent
	)
	$watch = [System.Diagnostics.Stopwatch]::StartNew()
	$response = $null
	$failure = ''
	# Identification lets the service identify the caller without granting impersonation rights.
	$pipe = New-Object System.IO.Pipes.NamedPipeClientStream('.', $PipeName, [System.IO.Pipes.PipeDirection]::InOut,
		[System.IO.Pipes.PipeOptions]::None, [System.Security.Principal.TokenImpersonationLevel]::Identification)
	try {
		$pipe.Connect($ConnectTimeoutMs)
		# Nothing is sent before the server is confirmed: only the real service may answer on the default pipe or a published name
		# (every request).
		if ($Published -or $PipeName -eq $Script:SelfXDefaultPipeName) { Test-SelfXPipeServer -Pipe $pipe }
		# A BOM-free UTF-8 line matches the service protocol; flush before waiting for a reply.
		$encoding = New-Object System.Text.UTF8Encoding($false)
		$writer = New-Object System.IO.StreamWriter($pipe, $encoding, 1024, $true)
		$writer.AutoFlush = $true
		$reader = New-Object System.IO.StreamReader($pipe, $encoding, $false, 1024, $true)
		if ($null -ne $Sent) { $Sent.Value = $true }
		$writer.WriteLine($Request)
		# ConnectTimeoutMs does not limit this blocking read; RUN is bounded by the service.
		$response = $reader.ReadLine()
		return $response
	}
	catch {
		$failure = $_.Exception.GetType().Name
		throw
	}
	finally {
		$pipe.Dispose()
		Write-SelfXServiceDebug -Request $Request -Response $response -Failure $failure -Milliseconds $watch.ElapsedMilliseconds
	}
}

# F10: the service keeps one slot for System actions and checks. A RUN, APPRETRY or HEALTH that gets BUSY is put in a queue in the order of
# arrival and keeps its place only while its user asks again within 20 seconds (TurnEntryExpirySeconds in SelfXService.cs); the free slot
# is kept for the first caller of the queue for 20 seconds (TurnReservationSeconds). A request with -WaitForTurn therefore asks again every
# SelfXTurnRetryMs, well within both times. SelfXTurnMaxWaitSeconds covers the longest run that the service allows (7200 seconds,
# MaxTimeoutSeconds) and a reserve, so a user who waits behind the longest action still gets the turn after it; the window stays usable
# meanwhile (the request runs in a background runspace).
$Script:SelfXTurnRetryMs = 5000
$Script:SelfXTurnMaxWaitSeconds = 7800
# After an update of .NET the service answers BUSY and restarts. A caller that already waits keeps trying for this time while no pipe answers.
$Script:SelfXServiceRestartWaitMs = 90000

function Invoke-SelfXServiceTurnRequest {
	# Sends the request; while the answer is exactly BUSY and the maximum time is not over, waits SelfXTurnRetryMs and sends it again.
	# Returns the last answer (also BUSY after the maximum time). An error of the connection ends the wait (the caller handles it as
	# before), except after a BUSY while nothing was sent: the service restarts, and the request is tried again for SelfXServiceRestartWaitMs. A request
	# that was sent is never repeated. WaitState (optional, a synchronized hashtable shared with the window) gets LastBusyUtc, the time of the last BUSY.
	param(
		[Parameter(Mandatory = $true)][string]$Request,
		[string]$PipeName = $Script:SelfXDefaultPipeName,
		[System.Collections.IDictionary]$WaitState = $null
	)
	$watch = [System.Diagnostics.Stopwatch]::StartNew()
	$lastBusy = -1
	while ($true) {
		$requestSent = $false
		try { $response = Invoke-SelfXServiceRequest -Request $Request -PipeName $PipeName -RequestSent ([ref]$requestSent) }
		catch {
			if ($requestSent -or $lastBusy -lt 0 -or ($watch.ElapsedMilliseconds - $lastBusy) -gt $Script:SelfXServiceRestartWaitMs) { throw }
			if ($null -ne $WaitState) { $WaitState['LastBusyUtc'] = [datetime]::UtcNow }
			Start-Sleep -Milliseconds 2000
			continue
		}
		if ("$response" -cne 'BUSY') { return $response }
		$lastBusy = $watch.ElapsedMilliseconds
		if ($null -ne $WaitState) { $WaitState['LastBusyUtc'] = [datetime]::UtcNow }
		if (($watch.ElapsedMilliseconds + $Script:SelfXTurnRetryMs) -gt ($Script:SelfXTurnMaxWaitSeconds * 1000)) { return $response }
		Start-Sleep -Milliseconds $Script:SelfXTurnRetryMs
	}
}

function Test-SelfXServiceTurnWaiting {
	# True while a request with -WaitForTurn waits for its turn: its last BUSY is younger than the time to the next try plus a reserve.
	# Once the service has taken the request no further BUSY comes, so the value turns false a few seconds later.
	param([System.Collections.IDictionary]$WaitState)
	if ($null -eq $WaitState -or $WaitState['LastBusyUtc'] -isnot [datetime]) { return $false }
	return (([datetime]::UtcNow - [datetime]$WaitState['LastBusyUtc']).TotalMilliseconds -lt ($Script:SelfXTurnRetryMs + 3000))
}

function Test-SelfXService {
	param([string]$PipeName = $Script:SelfXDefaultPipeName)
	try {
		return ((Invoke-SelfXServiceRequest -Request 'PING' -PipeName $PipeName -ConnectTimeoutMs 1000) -like 'PONG*')
	}
	catch {
		return $false
	}
}

function Invoke-SelfXSystemAction {
	param(
		[Parameter(Mandatory = $true)][string]$Script,
		[string]$PipeName = $Script:SelfXDefaultPipeName,
		# F10: wait for the turn in the queue of the service (send again while the answer is BUSY).
		[switch]$WaitForTurn,
		[System.Collections.IDictionary]$WaitState = $null
	)
	try {
		if ($WaitForTurn) { $response = Invoke-SelfXServiceTurnRequest -Request "RUN $Script" -PipeName $PipeName -WaitState $WaitState }
		else { $response = Invoke-SelfXServiceRequest -Request "RUN $Script" -PipeName $PipeName }
	}

	catch {
		return [pscustomobject]@{ Status = 'Unavailable'; ExitCode = $null; Message = $_.Exception.Message; RunId = '' }
	}
	return (ConvertFrom-SelfXActionResponse -Response $response)
}

function Invoke-SelfXAppRetry {
	# Retry of one Intune app (APPRETRY): only the ID of the app is sent, as a GUID. The service accepts it only when its own reading of
	# the IME cache lists the app as not installed, and starts the fixed repair SelfX_Apps_RetryInstall.ps1 for this app.
	param(
		[Parameter(Mandatory = $true)][ValidatePattern('^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\z')][string]$AppId,
		[string]$PipeName = $Script:SelfXDefaultPipeName,
		# F10: wait for the turn in the queue of the service (send again while the answer is BUSY).
		[switch]$WaitForTurn,
		[System.Collections.IDictionary]$WaitState = $null
	)
	try {
		if ($WaitForTurn) { $response = Invoke-SelfXServiceTurnRequest -Request ('APPRETRY ' + $AppId.ToLowerInvariant()) -PipeName $PipeName -WaitState $WaitState }
		else { $response = Invoke-SelfXServiceRequest -Request ('APPRETRY ' + $AppId.ToLowerInvariant()) -PipeName $PipeName }
	}
	catch {
		return [pscustomobject]@{ Status = 'Unavailable'; ExitCode = $null; Message = $_.Exception.Message; RunId = '' }
	}
	return (ConvertFrom-SelfXActionResponse -Response $response)
}

# Run ID of the service (protocol 1.3.0): exactly 8 characters of this alphabet (no 0, 1, I, L, O, U). Same characters as
# RunIdAlphabet in SelfXService.cs; Test-ServicePipe.ps1 checks that both agree.
$Script:SelfXRunIdPattern = '[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}'

function ConvertFrom-SelfXActionResponse {
	param([AllowNull()][AllowEmptyString()][string]$Response)
	$response = $Response
	# Only DONE carries a process exit code; transport and scheduling failures do not. The run ID at the end is optional (a
	# service before protocol 1.3.0 sends none); when there is text after the code it must be a run ID, checked case-sensitively
	# (-cmatch), otherwise the answer is an error.
	if ($response -cmatch ('^DONE (-?\d{1,10})(?: (' + $Script:SelfXRunIdPattern + '))?\z')) {
		$code = [long]$Matches[1]
		$runId = "$($Matches[2])"
		if ($code -ge [int]::MinValue -and $code -le [int]::MaxValue) {
			$exitCode = [int]$code
			$status = if ($exitCode -eq 0) { 'Success' } else { 'Failed' }
			return [pscustomobject]@{ Status = $status; ExitCode = $exitCode; Message = $response; RunId = $runId }
		}
	}
	elseif ($response -cmatch ('^TIMEOUT(?: (' + $Script:SelfXRunIdPattern + '))?\z')) {
		return [pscustomobject]@{ Status = 'Timeout'; ExitCode = $null; Message = $response; RunId = "$($Matches[1])" }
	}
	switch -Regex ($response) {
		'^BUSY'    { return [pscustomobject]@{ Status = 'Busy'; ExitCode = $null; Message = $response; RunId = '' } }
		'^ERROR OtherSessions$' { return [pscustomobject]@{ Status = 'OtherSessions'; ExitCode = $null; Message = $response; RunId = '' } }
		'^ERROR TerminalServer$' { return [pscustomobject]@{ Status = 'TerminalServer'; ExitCode = $null; Message = $response; RunId = '' } }
		# A repair with When="NotOK" whose check the status cache of the service does not list as not OK (any more).
		'^ERROR NotNeeded$' { return [pscustomobject]@{ Status = 'NotNeeded'; ExitCode = $null; Message = $response; RunId = '' } }
		# APPRETRY: the app is not (any more) in the IME cache of the service or does not need a retry.
		'^ERROR Unknown app$' { return [pscustomobject]@{ Status = 'AppGone'; ExitCode = $null; Message = $response; RunId = '' } }
		# DONE or TIMEOUT with anything else after it (a wrong run ID, a second value, an exit code out of range) is no valid answer.
		default    { return [pscustomobject]@{ Status = 'Error'; ExitCode = $null; Message = "$response"; RunId = '' } }
	}
}

function Get-SelfXServiceHealthReport {
    # HEALTH accepts only an optional whitelisted check Id and a base64 result name;
    # all probes and scripts come from the protected installation.
    param(
        [ValidateSet('', 'IME', 'Defender', 'Compliance', 'Applications', 'Disk', 'BitLocker', 'PendingReboot', 'Updates', 'Service', 'Custom')]
        [string]$Id = '',
        [ValidateLength(0, 200)][string]$Name = '',
        # F10: wait for the turn in the queue of the service (send again while the answer is BUSY).
        [switch]$WaitForTurn,
        [System.Collections.IDictionary]$WaitState = $null
    )
    $request = 'HEALTH'
    if ($Id) {
        $request += " $Id"
        if ($Name) {
            $bytes = [Text.Encoding]::UTF8.GetBytes($Name)
            if ($bytes.Length -gt 297) { throw 'Health check name is too long.' }
            $request += ' ' + [Convert]::ToBase64String($bytes)
        }
    }
    if ($WaitForTurn) { $response = Invoke-SelfXServiceTurnRequest -Request $request -WaitState $WaitState }
    else { $response = Invoke-SelfXServiceRequest -Request $request }
    # Environment_Mode TerminalServer: the service gives no device status to this caller (TerminalServer_Health).
    if ("$response" -ceq 'UNAVAILABLE TerminalServer') { throw 'The device status is not available on this terminal server.' }
    # -match (not -notmatch) fills $Matches with the base64 group used below.
    if (-not ($response -match '^HEALTH ([A-Za-z0-9+/=]+)$')) { throw "Health request failed: $response" }
    if ($response.Length -gt 30000) { throw 'Health response exceeds size limit.' }
    $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1]))
    return (ConvertFrom-SelfXHealthJson -Json $json)
}

function ConvertFrom-SelfXHealthJson {
    # Validates the health items of the service: known ids and states, bounded count and safe remediation names.
    param([Parameter(Mandatory = $true)][string]$Json)
    # Windows PowerShell 5.1 returns a JSON array as one object; assigning it first unrolls the items.
    $parsed = ConvertFrom-Json -InputObject $Json -ErrorAction Stop
    $items = @($parsed)
    if (-not $items.Count -or $items.Count -gt 128) { throw 'Invalid health result count.' }
    foreach ($item in $items) {
        if ($item.Status -notin @('OK','Pending','Error','Unknown') -or
            $item.Id -notin @('IME','Defender','Compliance','Applications','Disk','BitLocker','SecureBoot','PendingReboot','Updates','SearchIndex','Service','Custom','Collection') -or
            $null -eq $item.Detail) { throw 'Invalid health result.' }
        # Row SearchIndex: reason of the text, memory and the reason why the repair is blocked (fixed lists; nothing else is shown).
        if ($null -ne $item.PSObject.Properties['Reason']) {
            if ("$($item.Id)" -ne 'SearchIndex' -or "$($item.Reason)" -cnotin @('Normal', 'Busy', 'High', 'NotRunning', 'Unreadable', 'Invalid')) { throw 'Invalid health reason.' }
            if ($null -ne $item.MemoryGB -and (($item.MemoryGB -isnot [ValueType]) -or ([double]$item.MemoryGB -lt 0) -or ([double]$item.MemoryGB -gt 100000))) { throw 'Invalid health reason.' }
        }
        # DetailSource: the detail is the line of a health script (HealthStatus.ps1); only this value and only on the rows of the scripts of the company.
        if ($null -ne $item.PSObject.Properties['DetailSource'] -and ($item.DetailSource -isnot [string] -or $item.DetailSource -cne 'Script' -or "$($item.Id)" -cnotin @('Compliance', 'Custom'))) { throw 'Invalid health detail source.' }
        if ($item.FixBlocked -and (("$($item.FixBlocked)" -cnotin @('IndexBusy', 'OnBattery', 'Cooldown', 'LowDisk', 'Unavailable')) -or -not $item.Remediation)) { throw 'Invalid health block reason.' }
        # PowerShell 7 turns an ISO 8601 text into a date: it is written back as the UTC text with the letter Z before it is checked.
        if ($item.FixBlockedUntil -is [datetime]) { $item.FixBlockedUntil = ([datetime]$item.FixBlockedUntil).ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture) }
        if ($item.FixBlockedUntil -and (("$($item.FixBlockedUntil)" -cnotmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$') -or ("$($item.FixBlocked)" -cne 'Cooldown'))) { throw 'Invalid health block time.' }
        if ($item.Remediation -and ("$($item.Remediation)" -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1$' -or
            "$($item.Remediation)".Contains('..'))) { throw 'Invalid health remediation filename.' }
        if ($item.UserRemediation -and ("$($item.UserRemediation)" -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1$' -or
            "$($item.UserRemediation)".Contains('..') -or -not $item.Remediation)) { throw 'Invalid health remediation filename.' }
        # Repair that only opens a page of the Settings app: a plain page name, never together with a script. The window opens it only
        # when the page is on the fixed list (Get-SelfXSettingsUri, SelfXEnvironment.ps1).
        if ($item.SettingsPage -and ("$($item.SettingsPage)" -cnotmatch '^[a-z][a-z0-9-]{0,63}$' -or $item.Remediation -or $item.UserRemediation -or $item.FixBlocked)) {
            throw 'Invalid health settings page.'
        }
        # B23: causes of the row Compliance (fixed ids of Check-Compliance.ps1, at most nine, no duplicate). They decide only which button the window shows.
        if ($null -ne $item.PSObject.Properties['Causes']) {
            $causes = $item.Causes
            if ("$($item.Id)" -cne 'Compliance' -or $causes -isnot [array] -or $causes.Count -lt 1 -or $causes.Count -gt 9) { throw 'Invalid health causes.' }
            foreach ($cause in $causes) {
                if ($cause -isnot [string] -or $cause -cnotin @('Enrollment', 'BitLocker', 'SecureBoot', 'Tpm', 'Firewall', 'Defender', 'Signatures', 'OsVersion', 'Unreadable')) { throw 'Invalid health causes.' }
            }
            if (@($causes | Select-Object -Unique).Count -ne $causes.Count) { throw 'Invalid health causes.' }
        }
        # Apps of the row Applications for the retry of one app (the service checks the ID again against its own reading).
        if ($null -ne $item.PSObject.Properties['Apps']) {
            $apps = @($item.Apps)
            if ("$($item.Id)" -ne 'Applications' -or $apps.Count -gt 20) { throw 'Invalid health app list.' }
            foreach ($app in $apps) {
                if ("$($app.Id)" -cnotmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -or
                    "$($app.Problem)" -cnotin @('Failed', 'Stalled') -or $app.Name -isnot [string] -or $app.Name.Length -gt 100 -or
                    $app.Name -match '[\x00-\x1F\x7F]') { throw 'Invalid health app list.' }
            }
        }
    }
    return $items
}

function Get-SelfXServiceStatusCache {
    # Reads the status cache of the service (STATUS): no check is run, so the answer is immediate.
    # Returns CollectedAt (UTC; the GUI shows it in the time zone of the user, or $null when no check
    # has finished yet), IntervalMinutes,
    # State (Active, Battery or Disabled) and the validated Results.
    param([string]$PipeName = $Script:SelfXDefaultPipeName, [int]$ConnectTimeoutMs = 2000)
    $response = Invoke-SelfXServiceRequest -Request 'STATUS' -PipeName $PipeName -ConnectTimeoutMs $ConnectTimeoutMs
    # Environment_Mode TerminalServer: the service gives no device status to this caller (TerminalServer_Health).
    if ("$response" -ceq 'UNAVAILABLE TerminalServer') { return [pscustomobject]@{ CollectedAt = $null; IntervalMinutes = 0; State = 'Unavailable'; Results = @() } }
    # -match (not -notmatch) fills $Matches with the groups used below.
    if ("$response".Length -gt 100000 -or
        -not ("$response" -match '^STATUS (NONE|\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ) (\d{1,4}) (Active|Battery|Disabled) ([A-Za-z0-9+/=]+|-)$')) {
        throw "Status request failed: $response"
    }
    # Groups: 1 = time (UTC) or NONE, 2 = interval, 3 = background state, 4 = base64 JSON or "-".
    $time = $Matches[1]; $interval = [int]$Matches[2]; $state = $Matches[3]; $data = $Matches[4]
    $collected = $null
    $results = @()
    if ($time -ne 'NONE' -and $data -ne '-') {
        $collected = [datetime]::ParseExact($time, "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]'AssumeUniversal,AdjustToUniversal')
        $results = @(ConvertFrom-SelfXHealthJson -Json ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($data))))
    }
    return [pscustomobject]@{ CollectedAt = $collected; IntervalMinutes = $interval; State = $state; Results = $results }
}
