<#
.SYNOPSIS
    Policies of SelfX Service: the fixed list of values that a group policy or Intune may set below HKLM\SOFTWARE\Policies\SelfX,
    and the functions that read, check and apply them.

.DESCRIPTION
    Dot-sourced by Self_X.ps1, SelfX_Tray.ps1, HealthStatus.ps1, SelfXLog.ps1, SupportReport.ps1, SystemInfo.ps1 (runspaces) and the
    scripts that collect logs. Windows PowerShell 5.1 and PowerShell 7. Nothing runs when the file is loaded; nothing is changed on
    the device (the functions only read the registry).

    One place for the list: $Script:SelfXPolicyDefinitions. The ADMX template (tools\Policy\SelfX.admx), the service (the values it
    reads itself, constants in SelfXService.cs) and the tests (Test-Policy.ps1) are compared with it.

    Rules:
      - Only the computer key HKLM\SOFTWARE\Policies\SelfX (64-bit view) counts, never HKCU.
      - The key is used only when it is protected like the trust anchor: owner SYSTEM or Administrators, and no other identity may
        change it (set a value, create a sub key or a link, delete, change rights, take ownership; generic write and generic all count
        too). The same holds for the sub key BlockedActions. Otherwise no policy applies at all (State Unsafe); the service writes
        event 4019.
      - Every value is checked like the value of the file (type, range, length, form). An invalid value is dropped and the value of
        the file applies. A value that is not in the list is ignored.
      - A policy never adds code, a script, a path or a catalogue entry. It can only change settings of the list, and actions can only
        be blocked (BlockedActions), never added. Support_Agent, SystemInfo_Drive_Paths, Network_Drives, TerminalServer_Health and
        TerminalServer_RemoteHelp accept only Off.
      - Order: policy before file. The window marks a managed setting with "managed by your organization".

.NOTES
    Name    : SelfXPolicy.ps1
    Package : SelfX Service
    Context : User and System, dot-sourced
    Version : 3.1.8

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-04  fubu2k               Initial version (R4): fixed list of policy values, protected key, checks, overlay of
                                              Tool_Config.xml, Health_Config.xml and Network_Test_Config.xml, blocked actions
    3.1.2    2026-12-04  fubu2k               R4-R: Ids of BlockedActions are compared without case (ordinal, also doubled entries);
                                              Get-SelfXPolicyUnknownIds (Ids that no catalogue entry carries), Test-SelfXPolicyRepairBlocked
                                              (no repair of the device status whose script is blocked), Test-SelfXPolicyNoteShown (the note
                                              "managed by your organization" for every applied value and BlockedActions)
    3.1.3    2026-12-06  fubu2k               Tool_Color, Brand_TitleBar_Color, Brand_Run_Button_Color and Brand_Info_Button_Color added to
                                              the forbidden names: they stay in the package, a policy never sets them (Test-Policy.ps1 checks the list)
    3.1.4    2026-12-06  fubu2k               F22: Health_IME, Health_BitLocker and Health_Defender are read by the service too (Service = $true): a
                                              check that is off has no repair as SYSTEM
    3.1.5    2026-12-07  fubu2k               F3: Support_Teams and the kind Teams removed; Support_Agent accepts only Off (the agent ID comes only from the package)
    3.1.6    2026-12-07  fubu2k               F5: Network_Drives and SystemInfo_Drive_Paths accept only Off; a choice for Network_Test_Config.xml is written as its text
    3.1.7    2026-12-10  fubu2k               F11: Link_OutOfOffice added to the forbidden names (like the other catalogue links it stays in the package)
    3.1.8    2026-12-28  fubu2k               Health_SecureBoot: switches the row Secure Boot certificates off or on (read by the service too)
#>

# The key of the policies (64-bit view of HKLM) and its sub key with the blocked actions.
$Script:SelfXPolicyKeyPath = 'SOFTWARE\Policies\SelfX'
$Script:SelfXPolicyBlockedKeyName = 'BlockedActions'
# The only identities that may own or change the key (the rule of the trust anchor, TrustAnchorWriterSids in SelfXService.cs).
$Script:SelfXPolicyWriterSids = @('S-1-5-18', 'S-1-5-32-544')
# At most this many blocked actions are read; more entries are ignored (State stays Applied, one problem is reported).
$Script:SelfXPolicyMaxBlocked = 200
# Form of an action Id of the catalogue (Issues_List.xml).
$Script:SelfXPolicyActionIdPattern = '^[A-Za-z0-9_-]{1,64}\z'
# One plain e-mail address: the pattern of Test-SelfXTicketAddress (TicketMail.ps1); Test-Policy.ps1 checks that both are the same.
$Script:SelfXPolicyMailPattern = '^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,}\z'
# Characters that are never accepted in a text: control characters, marks that change the reading direction, line separators.
$Script:SelfXPolicyBadTextPattern = '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069\uFEFF]'
# The languages of Tool_Language: Auto or one of the bundled language files (Test-Policy.ps1 compares with Sources\Languages).
$Script:SelfXPolicyLanguages = @('Auto', 'ar', 'bn', 'de', 'en', 'es', 'fa', 'fr', 'hi', 'id', 'it', 'ja', 'ko', 'nl', 'pl', 'pt', 'ru', 'sw', 'th', 'tr', 'uk', 'ur', 'vi', 'zh-Hans', 'zh-Hant')

# The fixed list. Fields:
#   Name     name of the registry value (and of the element of Tool_Config.xml for Target Tool)
#   Kind     Bool (REG_DWORD 0/1), Number (REG_DWORD Min-Max), Text (REG_SZ, at most Length, optional Pattern), Choice (REG_SZ, one of
#            Choices, case is ignored, the result is the written form of Choices), Mail (one plain address), Url (https, no user name
#            or password, at most Length), Phone, Color (#RRGGBB), Time (yyyy-MM-ddTHH:mm:ssZ)
#   Target   Tool (element of Tool_Config.xml), Health (attribute Enabled of the element Element of Health_Config.xml), Network
#            (attribute Element of Settings in Network_Test_Config.xml) or Own (read by name where it is used)
#   Category group of the ADMX template
#   Service  $true when the service (SelfXService.cs) reads the value itself
$Script:SelfXPolicyDefinitions = @(
	# Support and ticket
	@{ Name = 'Support_Hours'; Kind = 'Text'; Length = 100; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Support_Phone_number'; Kind = 'Phone'; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Show_Support_Phone'; Kind = 'Bool'; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Support_Mail'; Kind = 'Mail'; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Support_Agent'; Kind = 'Choice'; Choices = @('Off'); Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Support_Website'; Kind = 'Url'; Length = 2000; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Provider_Name'; Kind = 'Text'; Length = 60; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Provider_Url'; Kind = 'Url'; Length = 2000; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'TerminalServer_Support_Mail'; Kind = 'Mail'; Target = 'Tool'; Category = 'Support' }
	@{ Name = 'Ticket_Enabled'; Kind = 'Bool'; Target = 'Tool'; Category = 'Ticket' }
	@{ Name = 'Ticket_Mail'; Kind = 'Mail'; Target = 'Tool'; Category = 'Ticket' }
	@{ Name = 'Ticket_Org_Mail'; Kind = 'Mail'; Target = 'Own'; Category = 'Ticket' }
	@{ Name = 'Ticket_Org_Cc'; Kind = 'Mail'; Target = 'Own'; Category = 'Ticket' }
	@{ Name = 'Ticket_Subject_Tag'; Kind = 'Text'; Length = 20; Pattern = '^[A-Za-z0-9._-]{1,20}\z'; Target = 'Tool'; Category = 'Ticket' }
	# Window
	@{ Name = 'Tool_Name'; Kind = 'Text'; Length = 60; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Tool_Language'; Kind = 'Choice'; Choices = $Script:SelfXPolicyLanguages; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Tool_Theme'; Kind = 'Choice'; Choices = @('Auto', 'Dark', 'Light'); Target = 'Tool'; Category = 'View' }
	@{ Name = 'Ui_Accent'; Kind = 'Choice'; Choices = @('Pink', 'Blue'); Target = 'Tool'; Category = 'View' }
	@{ Name = 'Brand_Accent_Color'; Kind = 'Color'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Default_Solution_Mode'; Kind = 'Choice'; Choices = @('Simplified', 'Detailed'); Target = 'Tool'; Category = 'View' }
	@{ Name = 'Disturb_Warning'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Status_Page'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_SystemInfo_Tab'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'SystemInfo_Drive_Paths'; Kind = 'Choice'; Choices = @('Off'); Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_SystemInfo_Intune_Actions'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Support_Button'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Reboot_Warning'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Computer_Name_MainGUI'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Computer_Name_title_bar'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_About_Button'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Theme_Button'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	@{ Name = 'Show_Language_Setting'; Kind = 'Bool'; Target = 'Tool'; Category = 'View' }
	# Status icon
	@{ Name = 'Show_Tray_Icon'; Kind = 'Bool'; Target = 'Tool'; Category = 'Tray' }
	@{ Name = 'Tray_Notifications'; Kind = 'Bool'; Target = 'Tool'; Category = 'Tray' }
	@{ Name = 'Tray_Pin_Icon'; Kind = 'Bool'; Target = 'Tool'; Category = 'Tray' }
	@{ Name = 'Tray_Poll_Seconds'; Kind = 'Number'; Min = 15; Max = 3600; Target = 'Tool'; Category = 'Tray' }
	# Copilot Chat and wiki
	@{ Name = 'Copilot_Enabled'; Kind = 'Bool'; Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Copilot_Url'; Kind = 'Url'; Length = 500; Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Copilot_Audience'; Kind = 'Choice'; Choices = @('User', 'Admin'); Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Copilot_Include_AppNames'; Kind = 'Bool'; Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Copilot_Clear_Clipboard'; Kind = 'Bool'; Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Copilot_Clear_Clipboard_Seconds'; Kind = 'Number'; Min = 30; Max = 600; Target = 'Tool'; Category = 'Copilot' }
	@{ Name = 'Wiki_Enabled'; Kind = 'Bool'; Target = 'Tool'; Category = 'Wiki' }
	@{ Name = 'Wiki_Url'; Kind = 'Url'; Length = 2000; Target = 'Tool'; Category = 'Wiki' }
	@{ Name = 'Wiki_Name'; Kind = 'Text'; Length = 40; Target = 'Tool'; Category = 'Wiki' }
	# Device status and network measurements
	@{ Name = 'Health_IME'; Kind = 'Bool'; Target = 'Health'; Element = 'IME'; Category = 'Health'; Service = $true }
	@{ Name = 'Health_BitLocker'; Kind = 'Bool'; Target = 'Health'; Element = 'BitLocker'; Category = 'Health'; Service = $true }
	@{ Name = 'Health_Defender'; Kind = 'Bool'; Target = 'Health'; Element = 'Defender'; Category = 'Health'; Service = $true }
	@{ Name = 'Health_SecureBoot'; Kind = 'Bool'; Target = 'Health'; Element = 'SecureBoot'; Category = 'Health'; Service = $true }
	@{ Name = 'Health_Inventory'; Kind = 'Bool'; Target = 'Health'; Element = 'Inventory'; Category = 'Health'; Service = $true }
	@{ Name = 'Network_Enabled'; Kind = 'Bool'; Target = 'Network'; Element = 'Enabled'; Category = 'Network' }
	@{ Name = 'Network_Microsoft'; Kind = 'Bool'; Target = 'Network'; Element = 'Microsoft'; Category = 'Network' }
	@{ Name = 'Network_Drives'; Kind = 'Choice'; Choices = @('Off'); Target = 'Network'; Element = 'Drives'; Category = 'Network' }
	# Logs and diagnostics
	@{ Name = 'Log_Retention_Days'; Kind = 'Number'; Min = 1; Max = 3650; Target = 'Tool'; Category = 'Logs'; Service = $true }
	@{ Name = 'DeviceLogs_Days'; Kind = 'Number'; Min = 1; Max = 60; Target = 'Tool'; Category = 'Logs' }
	@{ Name = 'DeviceLogs_Compress'; Kind = 'Bool'; Target = 'Tool'; Category = 'Logs' }
	@{ Name = 'EventLog_CallerSid'; Kind = 'Bool'; Target = 'Tool'; Category = 'Logs'; Service = $true }
	@{ Name = 'User_Verbose_Log_Allowed'; Kind = 'Bool'; Target = 'Own'; Category = 'Logs' }
	@{ Name = 'DebugUntilUtc'; Kind = 'Time'; Target = 'Own'; Category = 'Logs'; Service = $true }
	# Terminal server: only Off (a policy can only restrict there)
	@{ Name = 'TerminalServer_Health'; Kind = 'Choice'; Choices = @('Off'); Target = 'Tool'; Category = 'TerminalServer'; Service = $true }
	@{ Name = 'TerminalServer_RemoteHelp'; Kind = 'Choice'; Choices = @('Off'); Target = 'Tool'; Category = 'TerminalServer' }
)
# BlockedActions is the sub key (list of action Ids, category Actions); the service reads it itself.

# Settings that a policy never sets (Test-Policy.ps1 fails when one of them is in the list).
$Script:SelfXPolicyForbiddenNames = @(
	'Service_FileCheck', 'Service_Privileges', 'Environment_Mode', 'TerminalServer_Tray', 'TerminalServer_Copilot', 'Brand_Logo',
	'Brand_Icon', 'About_Logo', 'Brand_Logo_Height', 'Shortcut_Desktop', 'Shortcut_StartMenu', 'Shortcut_Name',
	'SystemInfo_Internet_Test_Host', 'SystemInfo_Internet_Test_Port', 'Link_PasswordReset', 'Link_SecurityInfo', 'Link_OutOfOffice', 'Trust', 'Signers', 'Mode',
	'Tool_Color', 'Brand_TitleBar_Color', 'Brand_Run_Button_Color', 'Brand_Info_Button_Color'
)

function Get-SelfXPolicyDefinition {
	# The definition of a policy value by its exact name, or $null.
	param([string]$Name)
	foreach ($definition in $Script:SelfXPolicyDefinitions) { if ($definition.Name -ceq $Name) { return $definition } }
	return $null
}

function Get-SelfXPolicyKeyProblem {
	# $null when the key is protected (owner in WriterSids, no other identity may change it), otherwise the reason. Uses .NET only (no
	# module), the same in PowerShell 7 and 5.1; the rule of IsKeyProtected in SelfXService.cs.
	param([Parameter(Mandatory = $true)]$Key, [string[]]$WriterSids = $Script:SelfXPolicyWriterSids)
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

function Test-SelfXPolicyUrl {
	# An absolute https address with a host, without user name or password, spaces, control characters or \ < > ", at most Length.
	param($Value, [int]$Length = 2000)
	$text = "$Value"
	if ($text.Length -lt 9 -or $text.Length -gt $Length) { return $false }
	if ($text -match '[\x00-\x20\x7F\\<>"]') { return $false }
	$uri = $null
	if (-not [Uri]::TryCreate($text, [UriKind]::Absolute, [ref]$uri)) { return $false }
	if ($uri.Scheme -cne 'https' -or -not $uri.Host -or $uri.UserInfo) { return $false }
	return $true
}

function ConvertTo-SelfXPolicyValue {
	# Checks one raw registry value against its definition. Result: Ok, Value (Bool as $true/$false, Number as int, the rest as the
	# trimmed text; Choice in the written form of Choices) and Reason (why it is not used; never the value itself).
	param([Parameter(Mandatory = $true)][hashtable]$Definition, $Raw, [string]$ValueKind)
	$result = [pscustomobject]@{ Ok = $false; Value = $null; Reason = '' }
	if ($Definition.Kind -eq 'Bool' -or $Definition.Kind -eq 'Number') {
		if ($ValueKind -ne 'DWord') { $result.Reason = 'not a number (REG_DWORD)'; return $result }
		$number = [int64]0
		if (-not [int64]::TryParse("$Raw", [ref]$number)) { $result.Reason = 'not a number'; return $result }
		if ($Definition.Kind -eq 'Bool') {
			if ($number -ne 0 -and $number -ne 1) { $result.Reason = 'not 0 or 1'; return $result }
			$result.Ok = $true; $result.Value = ($number -eq 1); return $result
		}
		if ($number -lt $Definition.Min -or $number -gt $Definition.Max) { $result.Reason = "outside $($Definition.Min)-$($Definition.Max)"; return $result }
		$result.Ok = $true; $result.Value = [int]$number; return $result
	}
	if ($ValueKind -ne 'String') { $result.Reason = 'not a text (REG_SZ)'; return $result }
	$text = "$Raw".Trim()
	if (-not $text) { $result.Reason = 'empty'; return $result }
	if ($text -match $Script:SelfXPolicyBadTextPattern) { $result.Reason = 'contains control or text direction characters'; return $result }
	switch ($Definition.Kind) {
		'Text' {
			if ($text.Length -gt $Definition.Length) { $result.Reason = "longer than $($Definition.Length) characters"; return $result }
			if ($Definition.Pattern -and $text -cnotmatch $Definition.Pattern) { $result.Reason = 'not in the allowed form'; return $result }
		}
		'Choice' {
			$match = $null
			foreach ($choice in $Definition.Choices) { if ($choice -ieq $text) { $match = $choice; break } }
			if ($null -eq $match) { $result.Reason = 'not one of the allowed values'; return $result }
			$text = $match
		}
		'Mail' { if ($text -notmatch $Script:SelfXPolicyMailPattern) { $result.Reason = 'not one plain e-mail address'; return $result } }
		'Url' { if (-not (Test-SelfXPolicyUrl $text $Definition.Length)) { $result.Reason = 'not an https address'; return $result } }
		'Phone' { if ($text -notmatch '^[0-9+()./ -]{3,40}\z') { $result.Reason = 'not a phone number (digits, space, + ( ) . / -, 3 to 40 characters)'; return $result } }
		'Color' { if ($text -notmatch '^#[0-9A-Fa-f]{6}\z') { $result.Reason = 'not a color #RRGGBB'; return $result } }
		'Time' {
			$time = [datetime]::MinValue
			if (-not [datetime]::TryParseExact($text, "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture,
				([Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal), [ref]$time)) { $result.Reason = 'not a time yyyy-MM-ddTHH:mm:ssZ'; return $result }
		}
		default { $result.Reason = 'unknown kind'; return $result }
	}
	$result.Ok = $true
	$result.Value = $text
	return $result
}

function New-SelfXPolicyResult {
	# An empty result: no policy (State None).
	return [pscustomobject]@{ State = 'None'; Values = @{}; Blocked = @(); Problems = @() }
}

function Get-SelfXPolicy {
	# Reads HKLM\SOFTWARE\Policies\SelfX (64-bit view). State: None (no key), Applied (the key is protected; Values and Blocked hold the
	# checked values), Unsafe (the key or BlockedActions may be changed by another identity: nothing applies) or Error (the key cannot be
	# read: nothing applies). Problems: one line per dropped value (name and reason, never the value). Hive, SubKey and WriterSids are
	# parameters for the tests only (a test key below HKCU); callers in the product pass nothing.
	param(
		[Microsoft.Win32.RegistryHive]$Hive = [Microsoft.Win32.RegistryHive]::LocalMachine,
		[string]$SubKey = $Script:SelfXPolicyKeyPath,
		[string[]]$WriterSids = $Script:SelfXPolicyWriterSids
	)
	$result = New-SelfXPolicyResult
	$problems = New-Object System.Collections.Generic.List[string]
	$baseKey = $null
	$key = $null
	try {
		$baseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive, [Microsoft.Win32.RegistryView]::Registry64)
		$key = $baseKey.OpenSubKey($SubKey, $false)
		if ($null -eq $key) { return $result }
		$problem = Get-SelfXPolicyKeyProblem -Key $key -WriterSids $WriterSids
		if ($problem) { $result.State = 'Unsafe'; $result.Problems = @("HKLM\$SubKey is not used: $problem.") ; return $result }
		$blockedKey = $key.OpenSubKey($Script:SelfXPolicyBlockedKeyName, $false)
		$blocked = New-Object System.Collections.Generic.List[string]
		# Ids without case (ordinal): D_Defender_QuickScan and d_defender_quickscan are one entry (the first written form stays).
		$blockedSeen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
		if ($null -ne $blockedKey) {
			try {
				$problem = Get-SelfXPolicyKeyProblem -Key $blockedKey -WriterSids $WriterSids
				if ($problem) { $result.State = 'Unsafe'; $result.Problems = @("HKLM\$SubKey\$($Script:SelfXPolicyBlockedKeyName) is not used: $problem."); return $result }
				foreach ($valueName in $blockedKey.GetValueNames()) {
					if ($blockedKey.GetValueKind($valueName) -ne [Microsoft.Win32.RegistryValueKind]::String) { $problems.Add('BlockedActions: an entry is not a text (REG_SZ) and is ignored.'); continue }
					$id = "$($blockedKey.GetValue($valueName, '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames))".Trim()
					if ($id -cnotmatch $Script:SelfXPolicyActionIdPattern) { $problems.Add('BlockedActions: an entry is not an action Id and is ignored.'); continue }
					if ($blocked.Count -ge $Script:SelfXPolicyMaxBlocked) { $problems.Add("BlockedActions: more than $($Script:SelfXPolicyMaxBlocked) entries; the rest is ignored."); break }
					if ($blockedSeen.Add($id)) { $blocked.Add($id) }
				}
			} finally { $blockedKey.Dispose() }
		}
		$values = @{}
		foreach ($valueName in $key.GetValueNames()) {
			if (-not $valueName) { continue }
			$definition = Get-SelfXPolicyDefinition $valueName
			if ($null -eq $definition) {
				$shown = ($valueName -replace '[^A-Za-z0-9_.-]', '_')
				if ($shown.Length -gt 60) { $shown = $shown.Substring(0, 60) }
				$problems.Add("$shown is not a value of SelfX and is ignored.")
				continue
			}
			$kind = "$($key.GetValueKind($valueName))"
			$raw = $key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
			$checked = ConvertTo-SelfXPolicyValue -Definition $definition -Raw $raw -ValueKind $kind
			if (-not $checked.Ok) { $problems.Add("$($definition.Name) is ignored ($($checked.Reason)); the value of the file applies."); continue }
			$values[$definition.Name] = $checked.Value
		}
		$result.State = 'Applied'
		$result.Values = $values
		$result.Blocked = $blocked.ToArray()
		$result.Problems = $problems.ToArray()
		return $result
	} catch {
		$result = New-SelfXPolicyResult
		$result.State = 'Error'
		$result.Problems = @("HKLM\$SubKey cannot be read ($($_.Exception.GetType().Name)); no policy applies.")
		return $result
	} finally {
		if ($null -ne $key) { $key.Dispose() }
		if ($null -ne $baseKey) { $baseKey.Dispose() }
	}
}

function Get-SelfXPolicyValue {
	# The checked value of a policy, or Default when the policy does not set it.
	param($Policy, [Parameter(Mandatory = $true)][string]$Name, $Default = $null)
	if ($null -eq $Policy -or $Policy.State -ne 'Applied') { return $Default }
	if ($Policy.Values.ContainsKey($Name)) { return $Policy.Values[$Name] }
	return $Default
}

function Get-SelfXPolicyManagedNames {
	# The names of the values that the policy sets, sorted (for the log and the hint in the window).
	param($Policy)
	if ($null -eq $Policy -or $Policy.State -ne 'Applied') { return @() }
	$names = @($Policy.Values.Keys | Sort-Object)
	if (@($Policy.Blocked).Count -gt 0) { $names += $Script:SelfXPolicyBlockedKeyName }
	return $names
}

function Add-SelfXPolicyToConfig {
	# Writes the values of the policy into a loaded configuration file (only in memory, never to the disk), so that every reader of the
	# document sees the policy before the file. File: Tool_Config.xml (element below GUI_Config; Bool as True/False), Health_Config.xml
	# (attribute Enabled of IME, BitLocker, Defender, SecureBoot, Inventory; true/false) or Network_Test_Config.xml (attribute of Settings;
	# True/False, a choice as its text: Off is not True). Returns the names that were applied.
	param([Parameter(Mandatory = $true)][System.Xml.XmlDocument]$Document, [Parameter(Mandatory = $true)][ValidateSet('Tool_Config.xml', 'Health_Config.xml', 'Network_Test_Config.xml')][string]$File, $Policy)
	$applied = New-Object System.Collections.Generic.List[string]
	if ($null -eq $Policy -or $Policy.State -ne 'Applied' -or $null -eq $Document.DocumentElement) { return $applied.ToArray() }
	$target = @{ 'Tool_Config.xml' = 'Tool'; 'Health_Config.xml' = 'Health'; 'Network_Test_Config.xml' = 'Network' }[$File]
	$root = $Document.DocumentElement
	foreach ($definition in $Script:SelfXPolicyDefinitions) {
		if ($definition.Target -ne $target -or -not $Policy.Values.ContainsKey($definition.Name)) { continue }
		$value = $Policy.Values[$definition.Name]
		switch ($target) {
			'Tool' {
				if ($root.LocalName -cne 'GUI_Config') { return $applied.ToArray() }
				$text = $(if ($definition.Kind -eq 'Bool') { $(if ($value) { 'True' } else { 'False' }) } else { "$value" })
				$node = $root.SelectSingleNode($definition.Name)
				if ($null -eq $node) { $node = $Document.CreateElement($definition.Name); [void]$root.AppendChild($node) }
				$node.InnerText = $text
			}
			'Health' {
				if ($root.LocalName -cne 'HealthConfig') { return $applied.ToArray() }
				# The policy wins: one element with its value (a second element would make the file ambiguous, and an ambiguous file runs the check).
				$nodes = @($root.SelectNodes($definition.Element))
				if ($nodes.Count -eq 0) { $nodes = @($root.AppendChild($Document.CreateElement($definition.Element))) }
				for ($i = 1; $i -lt $nodes.Count; $i++) { [void]$nodes[$i].ParentNode.RemoveChild($nodes[$i]) }
				$nodes[0].SetAttribute('Enabled', $(if ($value) { 'true' } else { 'false' }))
			}
			'Network' {
				$settings = $Document.SelectSingleNode('/Network_Test_Config/Settings')
				if ($null -eq $settings) { return $applied.ToArray() }
				$settings.SetAttribute($definition.Element, $(if ($definition.Kind -ne 'Bool') { "$value" } elseif ($value) { 'True' } else { 'False' }))
			}
		}
		$applied.Add($definition.Name)
	}
	return $applied.ToArray()
}

function Get-SelfXPolicyBlockedIdSet {
	# The blocked action Ids of an applied policy as a set without case (ordinal); empty without a policy.
	param($Policy)
	$ids = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
	if ($null -eq $Policy -or $Policy.State -ne 'Applied') { return ,$ids }
	foreach ($id in @($Policy.Blocked)) { if ("$id") { [void]$ids.Add("$id") } }
	return ,$ids
}

function Get-SelfXPolicyBlockedScripts {
	# The scripts of the blocked action Ids (any case): every script that a blocked catalogue entry names. A script is blocked as a whole,
	# so the window hides every entry of it, offers no repair of the device status with it, and the service refuses it (also for
	# administrators). Ids are compared without case (ordinal), the same as in the service.
	param($Policy, [System.Xml.XmlDocument]$Catalog)
	$scripts = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
	$ids = Get-SelfXPolicyBlockedIdSet $Policy
	if ($ids.Count -eq 0 -or $null -eq $Catalog) { return ,$scripts }
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		if (-not $ids.Contains($action.GetAttribute('Id'))) { continue }
		$scriptNode = $action.SelectSingleNode('Script')
		if ($null -eq $scriptNode) { continue }
		$script = "$($scriptNode.InnerText)".Trim()
		if ($script) { [void]$scripts.Add($script) }
	}
	return ,$scripts
}

function Get-SelfXPolicyUnknownIds {
	# The Ids of BlockedActions that no entry of the catalogue carries (compared without case), in the order of the policy. Such an Id
	# blocks nothing; the window and the service log it. Empty without a policy or a catalogue.
	param($Policy, [System.Xml.XmlDocument]$Catalog)
	if ($null -eq $Policy -or $Policy.State -ne 'Applied' -or $null -eq $Catalog) { return @() }
	$known = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
	foreach ($action in @($Catalog.SelectNodes('//Action'))) { [void]$known.Add($action.GetAttribute('Id')) }
	return @(@($Policy.Blocked) | Where-Object { "$_" -and -not $known.Contains("$_") })
}

function Remove-SelfXPolicyBlockedActions {
	# Removes from a loaded catalogue (in memory only) every entry that the policy blocks: an entry whose Id is in BlockedActions (any
	# case) and every entry of a script that a blocked entry names (Get-SelfXPolicyBlockedScripts). Returns the number of removed entries.
	# The window and the status icon use it; the service refuses blocked scripts itself.
	param($Policy, [System.Xml.XmlDocument]$Catalog)
	$ids = Get-SelfXPolicyBlockedIdSet $Policy
	if ($ids.Count -eq 0 -or $null -eq $Catalog) { return 0 }
	$scripts = Get-SelfXPolicyBlockedScripts -Policy $Policy -Catalog $Catalog
	$removed = 0
	foreach ($action in @($Catalog.SelectNodes('//Action'))) {
		$scriptNode = $action.SelectSingleNode('Script')
		$script = $(if ($null -ne $scriptNode) { "$($scriptNode.InnerText)".Trim() } else { '' })
		if (($script -and $scripts.Contains($script)) -or $ids.Contains($action.GetAttribute('Id'))) {
			[void]$action.ParentNode.RemoveChild($action)
			$removed++
		}
	}
	return $removed
}

function Test-SelfXPolicyRepairBlocked {
	# $true when a repair of the device status must not be offered: its script (Script) or its part of the user (UserScript) is a
	# blocked script (Get-SelfXPolicyBlockedScripts, taken from the catalogue before blocked entries are removed). Without blocked
	# scripts nothing is blocked. The service refuses the script anyway (R35); this only keeps the window from offering it.
	param($BlockedScripts, [string]$Script, [string]$UserScript)
	if ($null -eq $BlockedScripts -or $BlockedScripts.Count -eq 0) { return $false }
	foreach ($name in @("$Script".Trim(), "$UserScript".Trim())) {
		if ($name -and $BlockedScripts.Contains($name)) { return $true }
	}
	return $false
}

function Test-SelfXPolicyNoteShown {
	# $true when the settings show the note "Some settings are managed by your organization": the policy is applied and sets at least
	# one value of the list or blocks an action (Get-SelfXPolicyManagedNames). An unprotected or unreadable policy shows nothing.
	param($Policy)
	return (@(Get-SelfXPolicyManagedNames $Policy).Count -gt 0)
}

function Write-SelfXPolicyLog {
	# One line per state and per dropped value, through Write-SelfXLog when it is loaded. Text only from the checks (no value).
	param($Policy, [string]$Component = 'SelfX')
	if ($null -eq $Policy -or -not (Get-Command -Name Write-SelfXLog -CommandType Function -ErrorAction SilentlyContinue)) { return }
	switch ($Policy.State) {
		'Applied' {
			$names = @(Get-SelfXPolicyManagedNames $Policy)
			Write-SelfXLog ("Policy HKLM\$($Script:SelfXPolicyKeyPath): $($names.Count) value(s) applied" + $(if ($names.Count) { ': ' + ($names -join ', ') } else { '' }) + '.')
		}
		'Unsafe' { Write-SelfXLog 'Policy: the key is not protected; no policy applies.' 'Warning' }
		'Error' { Write-SelfXLog 'Policy: the key cannot be read; no policy applies.' 'Warning' }
	}
	foreach ($line in @($Policy.Problems)) { Write-SelfXLog "Policy: $line" 'Warning' }
}
