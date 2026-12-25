<#
.SYNOPSIS
    Shared logging of the SelfX Service scripts in ProgramData\SelfXService\Logs.

.DESCRIPTION
    Dot-sourced by every SelfX Service script (window, status icon, health checks, action and repair
    scripts). Initialize-SelfXLog selects the log file once; Write-SelfXLog appends one line per call.
    Logging never stops a script: all errors of the logger are ignored.

    Log files (one file per script and day, so the housekeeping can delete whole days):
      - SYSTEM and elevated administrators: %ProgramData%\SelfXService\Logs\<Component>_<yyyy-MM-dd>.log
        (only SYSTEM and administrators can read this folder). Used only while ProgramData\SelfXService and Logs are real folders that
        SYSTEM, administrators or this account own and that no other account may change (Test-SelfXLogMachineFolder); otherwise
        nothing is logged.
      - Users (SelfX window, status icon, user actions): the place depends on the mode (Get-SelfXUserLogOrder in SelfXEnvironment.ps1).
        Client (Windows 11): %ProgramData%\SelfXService\Logs\Users\<SID>\...; Install.ps1 lets users create only their own folder (CREATOR
        OWNER) and not read the folders of other users. A folder that is a reparse point or belongs to another account is never used;
        then, and on installations without the Users folder, %LOCALAPPDATA%\SelfX\Logs is used.
        TerminalServer (Windows Server): %LOCALAPPDATA%\SelfX\Logs of the user first, so a profile solution (Citrix profile
        management, FSLogix) takes the logs along; Logs\Users\<SID> only when that folder cannot be used. The folder in the profile is
        not used when SelfX or Logs there is a link, or when the folder is owned by an account other than the user, the administrators
        or SYSTEM; the profile itself is protected against other users by the rights Windows gives it. SYSTEM never reads or deletes in it.
    Line format: yyyy-MM-dd HH:mm:ss.fff | Level | PID | Message (local time of the device).
    One message is one entry: a line break in it continues on an indented line; control characters, ESC and the line and paragraph
    separators U+0085, U+2028 and U+2029 become '?' (ConvertTo-SelfXLogText), as in SelfXService.log. So no message can fake an entry.
    Run ID: a script that the SelfX service starts gets the run ID of its start in SELFX_RUN_ID (the same ID as in
    SelfXService.log, the events 4010-4012 and the answer to the window). In a log of the machine folder (SYSTEM, elevated
    administrator) every message then starts with "[Run <run id>] ". The value is used only in the fixed form of the service
    (8 characters of 23456789ABCDEFGHJKMNPQRSTVWXYZ); another value is ignored with one warning line. User logs never carry
    a run ID: a user can set the variable in the own environment, so it would prove nothing there.

    Level Debug (R1): Write-SelfXLog writes it only while debug logging is on, otherwise the call does nothing. In the machine
    folder it is on when the SelfX service started the script in debug mode (SELFX_DEBUG = 1; the service removes every inherited
    SELFX_* value first and sets it only while an administrator switched debug mode on in HKLM\SOFTWARE\SelfX\Diagnostics); the
    value of the start counts for the whole run. In a user log SELFX_DEBUG is ignored (the user controls the own environment);
    there it is on while the user switched on "Detailed logging (24 hours)" in the settings of the window: the value
    VerboseLogUntilUtc in HKCU\Software\SelfX (a time in UTC, form yyyy-MM-ddTHH:mm:ssZ, at most 24 hours ahead; a later or
    invalid value counts as off). The user switch only makes the logs of this user more detailed, which the user can read anyway;
    it never switches the service. A user log reads the state again at most every 60 seconds, so the end of the 24 hours also
    reaches a window that stays open. Lines of this level: every request of the window and the status icon to the service
    (SelfXServiceClient.ps1), the run of an action of the user, the change of a page. Set-SelfXVerbosePreference is the only
    place where a script sets $VerbosePreference (Continue while debug logging is on); no installed script uses Start-Transcript.
    Not logged, also not at the level Debug: contents of user files, the clipboard, tokens, passwords, the text of a search and
    the values of a request to the service (only its kind).

    Housekeeping: log files older than Log_Retention_Days of Tool_Config.xml (1-3650, default 90)
    are deleted. The SelfX service deletes old files in ProgramData\SelfXService\Logs once a day. Each user
    deletes the old files of the own user log folder at most once a day when a SelfX script starts
    (with the rights of the user, so a manipulated user folder can never make SYSTEM delete files).

.NOTES
    Name    : SelfXLog.ps1
    Package : SelfX Service
    Context : User and System (dot-sourced)
    Version : 3.1.9
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               The default Tool_Config.xml is the one of the configuration folder (Config next to App, SelfXPaths.ps1)
    3.1.1    2026-12-03  fubu2k               B48: the run ID of the service (SELFX_RUN_ID) at the start of every message of a log in the machine
                                              folder; a value in another form is ignored, user logs are unchanged
    3.1.1    2026-12-03  fubu2k               B39: one entry per message: ConvertTo-SelfXLogText replaces control characters, ESC, U+0085, U+2028 and
                                              U+2029 with '?' like the service log; a line break (also CR alone) keeps its indented continuation line
    3.1.1    2026-12-03  fubu2k               B39 review: comment why the log text and the status text are cleaned apart
    3.1.1    2026-12-03  fubu2k               R1: level Debug, only in the machine folder and only with SELFX_DEBUG = 1 of the service (user
                                              logs never); Set-SelfXVerbosePreference
    3.1.1    2026-12-03  fubu2k               R1 user switch: in a user log the level Debug is on while VerboseLogUntilUtc in HKCU is set (at most
                                              24 hours, read again every 60 seconds); Get-SelfXUserVerboseUntil; a user log is shared in the process
                                              for the runspaces of the window and the status icon
    3.1.2    2026-12-04  fubu2k               R5b: on a terminal server the user log goes to %LOCALAPPDATA%\SelfX\Logs first (Get-SelfXUserLogOrder,
                                              Get-SelfXLocalLogFolder: no link in SelfX or Logs, owner checked); on a client Users stays first. A
                                              fallback in the profile that is a link is refused (before it was used without a check)
    3.1.3    2026-12-04  fubu2k               R5b-R: a user process also cleans the other place of the order (old logs left in Logs\Users\<SID>
                                              after an update on a terminal server, or an old fallback in the profile on a client) with the same
                                              retention, only when that place exists and passes the checks of the writer (-NoCreate: nothing is
                                              created); a failure there is a warning line, logging goes on. Get-SelfXLocalLogFolder -OwnerQuery
                                              (tests only) for the owner check. LocalRoot is resolved from LOCALAPPDATA in the user branch only (the
                                              machine branch no longer evaluates it, also without the variable)
    3.1.4    2026-12-04  fubu2k               R4: policy of SelfX (SelfXPolicy.ps1, HKLM\SOFTWARE\Policies\SelfX): Log_Retention_Days of the policy before
                                              Tool_Config.xml; User_Verbose_Log_Allowed = 0 switches the user switch off (the value in HKCU is ignored).
                                              SelfXPolicy.ps1 is loaded from the folder of this file when it is not loaded yet
    3.1.5    2026-12-06  fubu2k               F1: the machine folder (SYSTEM, elevated administrators) is used only when ProgramData\SelfX and Logs are real
                                              folders that SYSTEM, administrators or this account own and that no other account may change
                                              (Test-SelfXLogMachineFolder); otherwise nothing is logged. Logs is created only in a data folder that passed
                                              the check
    3.1.6    2026-12-06  fubu2k               Machine log: every line is written only through a check on the open file. Write-SelfXLog checks
                                              ProgramData\SelfX and Logs before and after it opens the file (no link, trusted owner, no other account may
                                              change them), and the owner and rules of the open file at its handle (Test-SelfXLogStream); otherwise the
                                              line is not written. Before, the folders were checked once at the start by path
    3.1.7    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.8    2026-12-13  fubu2k               F34: Initialize-SelfXLog takes the data folder from Get-SelfXLogDataRoot (SelfXPaths.ps1: the published name below %ProgramData%) unless -DataRoot
                                              is given
    3.1.9    2026-12-25  fubu2k               A machine log takes at most 10 MB per day, because a request of any user can cause its lines; the
                                              last line says so.
#>

$Script:SelfXLogState = $null

# R4: the policy of SelfX (SelfXPolicy.ps1). Loaded from the folder of this file when the caller has not loaded it (a runspace gets its text
# before this file). Without it the settings of the file apply.
if (-not (Get-Command -Name Get-SelfXPolicy -CommandType Function -ErrorAction SilentlyContinue) -and $PSScriptRoot -and
	(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'SelfXPolicy.ps1') -PathType Leaf)) { . (Join-Path $PSScriptRoot 'SelfXPolicy.ps1') }

# R4: the policy of SelfX, or $null when SelfXPolicy.ps1 is not loaded.
function Get-SelfXLogPolicy {
	if (-not (Get-Command -Name Get-SelfXPolicy -CommandType Function -ErrorAction SilentlyContinue)) { return $null }
	return (Get-SelfXPolicy)
}

# B39: makes the text of one message safe for one log entry. A line break (CRLF, CR alone or LF) stays one break and the line after it is
# indented, so a message can never start a line with its own time. Every other control character becomes '?', like in SelfXService.log
# (CleanLogText): ESC (a terminal reads it as a command), DEL, the C1 characters including U+0085 and the separators U+2028 and U+2029
# (viewers show them as line breaks). The tab stays. The length is not cut. Used only by Write-SelfXLog, so the window, the status icon
# and every script share it. Pattern and indent are literals here, not script variables, so a copy of the function alone works too.
# It is kept apart from ConvertTo-SelfXStatusMessage (SystemInfo.ps1) on purpose: that one cuts a status text to one short line for the
# banner, this one keeps every message whole, and a status text passes through this function anyway when it is logged.
function ConvertTo-SelfXLogText {
	param([Parameter(Position = 0)][AllowEmptyString()][AllowNull()][string]$Text = '')
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	$clean = [regex]::Replace($Text, '\r\n?', "`n")
	$clean = [regex]::Replace($clean, '[\x00-\x08\x0B-\x1F\x7F-\x9F\u2028\u2029]', '?')
	return $clean.Replace("`n", "`r`n" + (' ' * 49))
}

# Days to keep log files: Log_Retention_Days of Tool_Config.xml (1-3650), default 90.
function Get-SelfXLogRetentionDays {
	# R4: Log_Retention_Days of the policy (checked there) comes before the file.
	param([string]$ConfigPath = '')
	$days = 90
	$policy = Get-SelfXLogPolicy
	if ($null -ne $policy) {
		$policyDays = Get-SelfXPolicyValue $policy 'Log_Retention_Days' $null
		if ($null -ne $policyDays) { return [int]$policyDays }
	}
	try {
		if ($ConfigPath -and (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
			$xml = New-Object System.Xml.XmlDocument
			$xml.XmlResolver = $null
			$XmlSettings = New-Object System.Xml.XmlReaderSettings
			$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
			$XmlSettings.XmlResolver = $null
			$XmlReader = [System.Xml.XmlReader]::Create($ConfigPath, $XmlSettings)
			Try { $xml.Load($XmlReader) } Finally { $XmlReader.Dispose() }
			$node = $xml.SelectSingleNode('/GUI_Config/Log_Retention_Days')
			$value = 0
			if ($node -and [int]::TryParse($node.InnerText.Trim(), [ref]$value) -and $value -ge 1 -and $value -le 3650) { $days = $value }
		}
	} catch { }
	return $days
}

# F1: true for a real folder (no link) that SYSTEM, the administrators or the account of this process own and that gives no other SID a
# right to change it (write, append, delete, change rights or owner). Every allow rule counts, also one for the entries below it. By SID;
# a folder that cannot be checked is not used. The machine folder of the logs (ProgramData\SelfXService and Logs) is used only then: a user who
# owned one of them could make SYSTEM append to a file of the user's choice through a link.
function Test-SelfXLogMachineFolder {
	param([string]$Path)
	try {
		$item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
		if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
		$trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
		$sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
		if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]::new($Path), $sections) }
		else { $acl = [IO.Directory]::GetAccessControl($Path, $sections) }
		$owner = $acl.GetOwner([Security.Principal.SecurityIdentifier])
		if ($null -eq $owner -or $trusted -notcontains $owner.Value) { return $false }
		foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
			if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
			# WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions,
			# TakeOwnership and the generic rights MAXIMUM_ALLOWED, GENERIC_ALL, GENERIC_WRITE.
			if (([int]$rule.FileSystemRights -band 0x520D0156) -eq 0) { continue }
			if ($trusted -notcontains $rule.IdentityReference.Value) { return $false }
		}
		return $true
	} catch { return $false }
}

# Machine log: true when the open log file belongs to SYSTEM, the administrators or the account of this process and gives no other SID a
# right to change it (same mask as Test-SelfXLogMachineFolder). Read at the handle of the open file (no second look by path); in PowerShell 7
# the file must not be a link either. A file that cannot be checked is not written.
function Test-SelfXLogStream {
	param([Parameter(Mandatory = $true)][IO.FileStream]$Stream)
	try {
		$trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
		if ($PSVersionTable.PSEdition -eq 'Core') {
			if ([IO.File]::GetAttributes($Stream.SafeFileHandle) -band [IO.FileAttributes]::ReparsePoint) { return $false }
			$acl = [IO.FileSystemAclExtensions]::GetAccessControl($Stream)
		} else { $acl = $Stream.GetAccessControl() }
		$owner = $acl.GetOwner([Security.Principal.SecurityIdentifier])
		if ($null -eq $owner -or $trusted -notcontains $owner.Value) { return $false }
		foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
			if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
			if (([int]$rule.FileSystemRights -band 0x520D0156) -eq 0) { continue }
			if ($trusted -notcontains $rule.IdentityReference.Value) { return $false }
		}
		return $true
	} catch { return $false }
}

# True for LOCAL SYSTEM and for elevated administrators (they may write to ProgramData\SelfXService\Logs).
function Test-SelfXLogElevated {
	$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
	if ($identity.User.Value -eq 'S-1-5-18') { return $true }
	return ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Fixed form of a run ID of the SelfX service (RunIdPattern in SelfXService.cs): 8 characters without 0, 1, I, L, O and U.
$Script:SelfXRunIdLogPattern = '^[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}\z'

# B48: the run ID that the service set for this process in SELFX_RUN_ID. Returns Value (empty when there is none or its form is
# wrong) and Invalid (a value was set, but not in the fixed form). Case-sensitive; \z, so no line break after the ID passes.
function Get-SelfXLogRunId {
	$value = [Environment]::GetEnvironmentVariable('SELFX_RUN_ID', 'Process')
	if ([string]::IsNullOrEmpty($value)) { return [pscustomobject]@{ Value = ''; Invalid = $false } }
	if ($value -cmatch $Script:SelfXRunIdLogPattern) { return [pscustomobject]@{ Value = $value; Invalid = $false } }
	return [pscustomobject]@{ Value = ''; Invalid = $true }
}

# R1: form of the times of the debug switches (UTC), the longest time of the user switch, how often a user log reads the switch again,
# and where the user switch is.
$Script:SelfXDebugTimeFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
$Script:SelfXUserVerboseMaxHours = 24
$Script:SelfXDebugRecheckSeconds = 60
$Script:SelfXUserVerboseKey = 'HKCU:\Software\SelfX'
$Script:SelfXUserVerboseValue = 'VerboseLogUntilUtc'

# R1: the end of the user switch "Detailed logging (24 hours)" as a UTC time, or $null when it is off: no value, not a text in the fixed
# form, over, or more than 24 hours ahead (one minute more for clock differences). Read with the rights of the user from HKCU.
# R4: with User_Verbose_Log_Allowed = 0 in the policy the switch is off for every user ($null), whatever HKCU holds.
function Get-SelfXUserVerboseUntil {
	param([datetime]$NowUtc = [datetime]::UtcNow, [string]$Key = $Script:SelfXUserVerboseKey)
	if (-not (Test-SelfXUserVerboseAllowed)) { return $null }
	try {
		if (-not (Test-Path -LiteralPath $Key)) { return $null }
		$item = Get-Item -LiteralPath $Key -ErrorAction Stop
		if ($item.GetValueNames() -notcontains $Script:SelfXUserVerboseValue) { return $null }
		if ($item.GetValueKind($Script:SelfXUserVerboseValue) -ne [Microsoft.Win32.RegistryValueKind]::String) { return $null }
		$text = [string]$item.GetValue($Script:SelfXUserVerboseValue, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
		$until = [datetime]::MinValue
		$styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
		if (-not [datetime]::TryParseExact($text, $Script:SelfXDebugTimeFormat, [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$until)) { return $null }
		if ($until -le $NowUtc) { return $null }
		if ($until -gt $NowUtc.AddHours($Script:SelfXUserVerboseMaxHours).AddMinutes(1)) { return $null }
		return $until
	} catch { return $null }
}

# R4: $false when the policy of SelfX sets User_Verbose_Log_Allowed = 0 (the switch of the user is off and greyed out), otherwise $true.
function Test-SelfXUserVerboseAllowed {
	$policy = Get-SelfXLogPolicy
	if ($null -eq $policy) { return $true }
	return ((Get-SelfXPolicyValue $policy 'User_Verbose_Log_Allowed' $true) -ne $false)
}

# R1: true while debug logging is on for this log (see the description at the top). A user log reads the switch again at most every
# 60 seconds; the machine folder keeps the value of the start (the service decides it per run).
function Test-SelfXLogDebug {
	$state = $Script:SelfXLogState
	if (-not $state -or -not $state.PSObject.Properties['Debug']) { return $false }
	if ($state.UserLog) {
		$now = [datetime]::UtcNow
		if (($now - $state.DebugChecked).TotalSeconds -ge $Script:SelfXDebugRecheckSeconds -or $now -lt $state.DebugChecked) {
			$state.Debug = ($null -ne (Get-SelfXUserVerboseUntil -NowUtc $now))
			$state.DebugChecked = $now
		}
	}
	return [bool]$state.Debug
}

# R1: the only place where a SelfX script sets $VerbosePreference: Continue while debug logging is on, otherwise SilentlyContinue. Sets
# the variable in the scope of the caller (call it at the script level, after Initialize-SelfXLog).
function Set-SelfXVerbosePreference {
	$value = $(if (Test-SelfXLogDebug) { 'Continue' } else { 'SilentlyContinue' })
	Set-Variable -Name VerbosePreference -Value $value -Scope 1
}

# Returns the user log folder Logs\Users\<SID> when it can be used safely, otherwise $null. NoCreate: a missing folder is not created
# (R5b-R, housekeeping of the other place), the result is then $null.
function Get-SelfXUserLogFolder {
	param([string]$UsersFolder, [string]$Sid, [switch]$NoCreate)
	try {
		if (-not (Test-Path -LiteralPath $UsersFolder -PathType Container)) { return $null }
		$folder = Join-Path $UsersFolder $Sid
		if (-not (Test-Path -LiteralPath $folder -PathType Container)) {
			if ($NoCreate) { return $null }
			[void][IO.Directory]::CreateDirectory($folder)
		}
		$item = Get-Item -LiteralPath $folder -Force
		if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $null }
		# Another account could have created a folder with this name in advance: never write into it.
		$owner = (Get-Acl -LiteralPath $folder).GetOwner([Security.Principal.SecurityIdentifier]).Value
		if ($owner -ne $Sid) { return $null }
		return $folder
	} catch { return $null }
}

# R5b: the log folder %LOCALAPPDATA%\SelfX\Logs of the user when it can be used safely, otherwise $null. Root is a parameter for the tests.
# SelfX and Logs are created when they are missing. A folder that is a link (junction or symbolic link) or no folder is never used, and
# neither is one owned by an account other than the user (Sid), the administrators or SYSTEM: the profile is protected against other
# users by the rights Windows gives it, and a folder an administrator created for the user is still the user's.
# NoCreate (R5b-R, housekeeping of the other place): a missing SelfX or Logs is not created, the result is then $null. OwnerQuery is for the
# tests only (a scriptblock that gets the path and returns the owner SID); without it the owner comes from Get-Acl. A query that fails or
# returns nothing rejects the folder.
function Get-SelfXLocalLogFolder {
	param([string]$Root = (Join-Path $env:LOCALAPPDATA 'SelfX\Logs'), [string]$Sid, [switch]$NoCreate, [scriptblock]$OwnerQuery = $null)
	try {
		foreach ($path in @((Split-Path -Parent $Root), $Root)) {
			if (Test-Path -LiteralPath $path) {
				$item = Get-Item -LiteralPath $path -Force
				if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
			} elseif ($NoCreate) { return $null }
			else { [void][IO.Directory]::CreateDirectory($path) }
		}
		if ($OwnerQuery) { $owner = [string](& $OwnerQuery $Root) }
		else { $owner = (Get-Acl -LiteralPath $Root).GetOwner([Security.Principal.SecurityIdentifier]).Value }
		if (-not $owner -or $owner -notin @($Sid, 'S-1-5-32-544', 'S-1-5-18')) { return $null }
		return $Root
	} catch { return $null }
}

# R5b: the order of the places of the user log (Get-SelfXUserLogOrder, SelfXEnvironment.ps1; loaded here when the caller did not). When it
# cannot be loaded the order of a client (Users, then Local) is used: the log is never lost because of it.
function Get-SelfXLogPlaceOrder {
	try {
		if (-not (Get-Command -Name Get-SelfXUserLogOrder -CommandType Function -ErrorAction SilentlyContinue) -and $PSScriptRoot) { . (Join-Path $PSScriptRoot 'SelfXEnvironment.ps1') }
		return @(Get-SelfXUserLogOrder)
	} catch { return @('Users', 'Local') }
}

# R5b-R: cleans the place of the order that the writer did not choose (Users = Logs\Users\<SID>, Local = the profile folder) with the same
# retention. Logs stay there after an update on a terminal server (the log moved to the profile) or from an old fallback on a client. Only a
# place that exists and passes the checks of the writer is cleaned; nothing is created, no link is followed. User process only: the caller
# calls it in the user branch. A failure is a warning line with the type of the exception (no path); logging goes on.
function Invoke-SelfXLogOtherPlaceHousekeeping {
	param([string[]]$Order, [string]$Chosen, [string]$UsersFolder, [string]$LocalRoot, [string]$Sid, [int]$RetentionDays)
	try {
		foreach ($place in @($Order)) {
			if ($place -ceq $Chosen) { continue }
			if ($place -ceq 'Users') { $other = Get-SelfXUserLogFolder -UsersFolder $UsersFolder -Sid $Sid -NoCreate }
			elseif ($place -ceq 'Local') { $other = Get-SelfXLocalLogFolder -Root $LocalRoot -Sid $Sid -NoCreate }
			else { continue }
			if ($other) { [void](Invoke-SelfXLogHousekeeping -Folder $other -RetentionDays $RetentionDays) }
		}
	} catch {
		Write-SelfXLog ('Housekeeping of the other place of the user log failed ({0}).' -f $_.Exception.GetType().Name) 'Warning'
	}
}

# Deletes *.log / *.old files older than RetentionDays in one folder (not recursive), at most once a day.
function Invoke-SelfXLogHousekeeping {
	param([string]$Folder, [int]$RetentionDays = 90, [switch]$Force)
	$deleted = 0
	try {
		if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { return 0 }
		$marker = Join-Path $Folder '.housekeeping'
		if (-not $Force -and (Test-Path -LiteralPath $marker -PathType Leaf) -and (Get-Item -LiteralPath $marker -Force).LastWriteTime.Date -eq [datetime]::Today) { return 0 }
		$limit = [datetime]::Now.AddDays(-$RetentionDays)
		foreach ($file in @(Get-ChildItem -LiteralPath $Folder -File -Force -ErrorAction Stop)) {
			if ($file.Extension -notin @('.log', '.old')) { continue }
			if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
			if ($file.LastWriteTime -ge $limit) { continue }
			try { Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop; $deleted++ } catch { }
		}
		[IO.File]::WriteAllText($marker, [datetime]::Now.ToString('o'))
	} catch { }
	return $deleted
}

<#
.SYNOPSIS
    Selects the log file of the script. Call once at the start; Write-SelfXLog does nothing before.
.PARAMETER Component
    Name of the script (file name without extension), used in the log file name.
.PARAMETER DataRoot
    ProgramData\SelfXService (tests use a temporary folder).
.PARAMETER ConfigPath
    Tool_Config.xml for Log_Retention_Days. Default: Tool_Config.xml of the configuration folder (Config next to the code
    folder App of this file, otherwise the folder of this file; Get-SelfXConfigPath in SelfXPaths.ps1).
.PARAMETER Mode
    Auto (default) = by account. User / System force the folder (tests).
.PARAMETER LocalRoot
    %LOCALAPPDATA%\SelfX\Logs (tests use a temporary folder). Empty = taken from LOCALAPPDATA, in the user branch only.
#>
function Initialize-SelfXLog {
	param(
		[Parameter(Mandatory = $true)][string]$Component,
		[string]$DataRoot = '',
		[string]$ConfigPath = '',
		[ValidateSet('Auto', 'User', 'System')][string]$Mode = 'Auto',
		[string]$LocalRoot = ''
	)
	$Script:SelfXLogState = $null
	try {
		if (-not $ConfigPath -and $PSScriptRoot) {
			if (-not (Get-Command -Name Get-SelfXConfigPath -CommandType Function -ErrorAction SilentlyContinue)) { . (Join-Path $PSScriptRoot 'SelfXPaths.ps1') }
			$ConfigPath = Get-SelfXConfigPath -Name 'Tool_Config.xml' -CodeRoot $PSScriptRoot
		}
		# F34: the data folder (ProgramData\SelfXService or the fallback that Install.ps1 published, Get-SelfXLogDataRoot of SelfXPaths.ps1).
		if (-not $DataRoot) {
			if (-not (Get-Command -Name Get-SelfXLogDataRoot -CommandType Function -ErrorAction SilentlyContinue) -and $PSScriptRoot) { . (Join-Path $PSScriptRoot 'SelfXPaths.ps1') }
			$DataRoot = Get-SelfXLogDataRoot
		}
		$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
		$sid = $identity.User.Value
		$name = ($Component -replace '[^A-Za-z0-9_.-]', '_')
		if (-not $name) { $name = 'SelfX' }
		$logs = Join-Path $DataRoot 'Logs'
		$system = $(if ($Mode -eq 'Auto') { Test-SelfXLogElevated } else { $Mode -eq 'System' })
		$folder = $null
		$userFolder = $false
		$order = @()
		$chosen = ''
		if ($system) {
			# F1: no logging (the state stays empty) when ProgramData\SelfXService or Logs is a link or another account owns it or may change it;
			# Logs is created only in a data folder that passed the check (a missing data folder is created as before and then checked).
			if ((Get-Item -LiteralPath $DataRoot -Force -ErrorAction SilentlyContinue) -and -not (Test-SelfXLogMachineFolder -Path $DataRoot)) { return }
			[void][IO.Directory]::CreateDirectory($logs)
			if (-not (Test-SelfXLogMachineFolder -Path $DataRoot) -or -not (Test-SelfXLogMachineFolder -Path $logs)) { return }
			$folder = $logs
		} else {
			# R5b: the first usable place of the order of the mode (terminal server: the profile first; client: Logs\Users first).
			# The profile folder comes from LOCALAPPDATA here only, never in the machine branch; without the variable it is not usable.
			if (-not $LocalRoot -and $env:LOCALAPPDATA) { $LocalRoot = Join-Path $env:LOCALAPPDATA 'SelfX\Logs' }
			$order = @(Get-SelfXLogPlaceOrder)
			foreach ($place in $order) {
				if ($place -ceq 'Users') { $folder = Get-SelfXUserLogFolder -UsersFolder (Join-Path $logs 'Users') -Sid $sid }
				else { $folder = Get-SelfXLocalLogFolder -Root $LocalRoot -Sid $sid }
				if ($folder) { $chosen = $place; break }
			}
			# No usable place: no logging (the state stays empty), never a place that failed the checks.
			if (-not $folder) { return }
			$userFolder = $true
		}
		# Only the machine folder takes the run ID: only SYSTEM and administrators can write there, and the service sets the
		# variable for its own children only. In a user log the variable is ignored (the user controls the own environment).
		$runId = [pscustomobject]@{ Value = ''; Invalid = $false }
		if ($system) { $runId = Get-SelfXLogRunId }
		# R1: debug logging. Machine folder: only the fixed value 1 of the service. User log: only the user switch in HKCU; SELFX_DEBUG
		# is ignored there for the same reason as the run ID.
		$debug = $false
		if ($system) { $debug = ([Environment]::GetEnvironmentVariable('SELFX_DEBUG', 'Process') -ceq '1') }
		else { $debug = ($null -ne (Get-SelfXUserVerboseUntil)) }
		# DataRoot: the machine log checks it with Logs again for every line (Write-SelfXLog).
		$Script:SelfXLogState = [pscustomobject]@{ Folder = $folder; Component = $name; User = $identity.Name; Sid = $sid; RunId = $runId.Value; Debug = $debug; DebugChecked = [datetime]::UtcNow; UserLog = $userFolder; DataRoot = $(if ($system) { $DataRoot } else { '' }) }
		# R1 user switch: the runspaces of the window and the status icon (requests to the service) write their lines of the level Debug
		# into this log (Write-SelfXServiceDebug). Only a user log is shared in the process, never a log of the machine folder.
		if ($userFolder) { [AppDomain]::CurrentDomain.SetData('SelfX.UserLogState', $Script:SelfXLogState) }
		$retention = Get-SelfXLogRetentionDays -ConfigPath $ConfigPath
		# The SYSTEM log folder is cleaned by the SelfX service; users clean only their own folders.
		if ($userFolder) {
			[void](Invoke-SelfXLogHousekeeping -Folder $folder -RetentionDays $retention)
			Invoke-SelfXLogOtherPlaceHousekeeping -Order $order -Chosen $chosen -UsersFolder (Join-Path $logs 'Users') -LocalRoot $LocalRoot -Sid $sid -RetentionDays $retention
		}
		$caller = ''
		if ($env:SELFX_CALLER_SID) { $caller = " for $($env:SELFX_CALLER_SID)" }
		Write-SelfXLog ("Start {0} as {1}{2} (PowerShell {3})." -f $name, $identity.Name, $caller, $PSVersionTable.PSVersion)
		# The value itself is not written: its form is unknown.
		if ($runId.Invalid) { Write-SelfXLog 'The run ID in SELFX_RUN_ID does not have the form of the SelfX service and is ignored.' 'Warning' }
	} catch {
		$Script:SelfXLogState = $null
	}
}

# Path of the current log file (empty when logging is not initialized).
function Get-SelfXLogPath {
	$state = $Script:SelfXLogState
	if (-not $state) { return '' }
	return (Join-Path $state.Folder ('{0}_{1:yyyy-MM-dd}.log' -f $state.Component, [datetime]::Now))
}

<#
.SYNOPSIS
    Appends one line to the log file. Never throws.
#>
function Write-SelfXLog {
	param(
		[Parameter(Position = 0)][AllowEmptyString()][string]$Message = '',
		[Parameter(Position = 1)][ValidateSet('Info', 'Warning', 'Error', 'Debug')][string]$Level = 'Info'
	)
	$state = $Script:SelfXLogState
	if (-not $state) { return }
	# R1: the level Debug only while debug logging is on.
	if ($Level -eq 'Debug' -and -not (Test-SelfXLogDebug)) { return }
	try {
		$now = [datetime]::Now
		$path = Join-Path $state.Folder ('{0}_{1:yyyy-MM-dd}.log' -f $state.Component, $now)
		# B48: the run ID of the service at the start of the message (set by Initialize-SelfXLog, machine folder only).
		$prefix = ''
		if ($state.PSObject.Properties['RunId'] -and $state.RunId) { $prefix = '[Run {0}] ' -f $state.RunId }
		# B39: control characters and separators become '?'; continuation lines of multi-line messages are indented, so every entry
		# starts with its time and no message can fake an entry.
		$text = $prefix + (ConvertTo-SelfXLogText $Message)
		$line = '{0} | {1,-7} | {2,6} | {3}' -f $now.ToString('yyyy-MM-dd HH:mm:ss.fff'), $Level, $PID, $text
		$bytes = [Text.Encoding]::UTF8.GetBytes($line + "`r`n")
		# Machine log: ProgramData\SelfXService and Logs are checked before the file is opened and again after it is open, and the open file at its
		# handle. Only SYSTEM and the administrators can change a folder that passes, so no other account can swap it for a link between the
		# checks and the write; a check that fails writes nothing. A user log is written with the rights of the user (no check needed here).
		$machine = -not $state.UserLog -and $state.PSObject.Properties['DataRoot'] -and $state.DataRoot
		if ($machine -and -not ((Test-SelfXLogMachineFolder -Path $state.DataRoot) -and (Test-SelfXLogMachineFolder -Path $state.Folder))) { return }
		# Several SelfX processes can write at the same time: retry briefly while another one appends.
		for ($attempt = 0; $attempt -lt 10; $attempt++) {
			try {
				$stream = [IO.FileStream]::new($path, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
				try {
					if ($machine -and -not ((Test-SelfXLogMachineFolder -Path $state.DataRoot) -and (Test-SelfXLogMachineFolder -Path $state.Folder) -and (Test-SelfXLogStream -Stream $stream))) { return }
					# A machine log has a size limit per day (10 MB), because a request of any user can cause its lines; the last line says so.
					if ($machine) {
						if ($stream.Length -ge 10MB) { return }
						if (($stream.Length + $bytes.Length) -ge 10MB) {
							$note = '{0} | {1,-7} | {2,6} | {3}' -f $now.ToString('yyyy-MM-dd HH:mm:ss.fff'), 'Warning', $PID, 'This log reached its size limit for one day; further lines of this day are left out.'
							$bytes = [byte[]]($bytes + [Text.Encoding]::UTF8.GetBytes($note + "`r`n"))
						}
					}
					# A new file starts with the UTF-8 byte order mark, so every viewer shows umlauts correctly.
					if ($stream.Length -eq 0) { $stream.Write([byte[]](0xEF, 0xBB, 0xBF), 0, 3) }
					$stream.Write($bytes, 0, $bytes.Length)
				} finally { $stream.Dispose() }
				return
			} catch {
				# PowerShell wraps .NET exceptions: only a sharing violation (IOException) is worth a retry.
				$exception = $_.Exception
				while ($exception.InnerException -and -not ($exception -is [IO.IOException])) { $exception = $exception.InnerException }
				if (-not ($exception -is [IO.IOException]) -or ($exception -is [IO.DirectoryNotFoundException])) { return }
				Start-Sleep -Milliseconds (20 + 20 * $attempt)
			}
		}
	} catch { }
}
