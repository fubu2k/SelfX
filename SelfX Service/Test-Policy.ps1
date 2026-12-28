<#
.SYNOPSIS
    Tests the policies of SelfX (Sources\SelfXPolicy.ps1) and the administrative template (tools\Policy\SelfX.admx with en-US and de-DE).

.DESCRIPTION
    Checks the fixed list (every name once, no forbidden name, the targets exist in the delivered configuration, the languages are the
    bundled language files, the address rule is the one of the ticket), the checks of every kind (valid, invalid, wrong type, too long),
    the reading of a test key below HKCU (no key, valid and invalid values, unknown values, an unprotected key or BlockedActions, more than
    200 blocked actions), the overlay of Tool_Config.xml, Health_Config.xml and Network_Test_Config.xml (in memory, policy before file),
    blocked actions in the catalogue (a script as a whole, a link by its Id), the organization address of the ticket (order and phone),
    the user switch of detailed logging and the log retention, and the ADMX against the list (each value exactly once, same kinds,
    ranges and lengths, no combo box, no namespace of Windows, every string and presentation in both language files).
    Changes nothing on the device except a test key below HKCU\Software, which it removes at the end.

.NOTES
    Name    : Test-Policy.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.10

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-04  fubu2k               New (R4): policies of SelfX and the ADMX template
    3.1.2    2026-12-04  fubu2k               R4-R: Ids without case (doubled entries, catalogue, no two catalogue Ids that differ only in case),
                                              Ids that no catalogue entry carries, no repair of a blocked script (Q_Intune_Restart and the row
                                              IME, "Fix all problems"), the note of the policy for every applied value, the organization
                                              address only with the ticket on, a key owned by the current account (owner set, shown), a key
                                              below HKCU\Software\<test>\Policies\SelfX is never read without parameters
    3.1.3    2026-12-04  fubu2k               R4-R2: every number field of both ADML has defaultValue = the value of the delivered Tool_Config.xml,
                                              inside the range of the ADMX, the same in both languages; text fields and lists have no default;
                                              a help text names another policy by its display name before the value name; every help text of a
                                              text, number or choice field says that disabled or not configured keeps the value of the package
    3.1.4    2026-12-04  fubu2k               R4-R2: a check switched off by the policy or Health_Config.xml is dropped from the status cache in the
                                              window and the status icon (Get-SelfXHealthSwitchedOff, Remove-SelfXSwitchedOffHealthRows)
    3.1.5    2026-12-07  fubu2k               F3: Support_Agent accepts only Off (an agent ID is dropped, Off wins over the file); Support_Teams is no value
    3.1.6    2026-12-07  fubu2k               F5: SystemInfo_Drive_Paths and Network_Drives accept only Off; Off switches the attribute Drives off, never on
    3.1.7    2026-12-09  fubu2k               Settings pages: BlockedActions removes the six Settings actions by their Id (also in another case), knows their Ids,
                                              and leaves the other actions; no new value in the list of the policy
    3.1.8    2026-12-10  fubu2k               F11: every Link_ setting of the delivered Tool_Config.xml (also Link_OutOfOffice) is a forbidden name and no
                                              policy value; BlockedActions removes D_Outlook_OutOfOffice by its Id (also in another case) and nothing else
    3.1.9    2026-12-28  fubu2k               Switch SecureBoot (row Secure Boot certificates)
    3.1.10   2026-12-28  fubu2k               Policy Health_SecureBoot: 61 values, overlay, switched-off rows, policy before file
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-True($Condition, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if (-not $Condition) { $script:errors.Add($Message) }
}
$sources = Join-Path $PSScriptRoot 'Sources'
$policyFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\Policy'
. (Join-Path $sources 'SelfXPolicy.ps1')
. (Join-Path $sources 'TicketMail.ps1')
. (Join-Path $sources 'TicketSend.ps1')
. (Join-Path $sources 'SelfXEnvironment.ps1')
. (Join-Path $sources 'SelfXFlow.ps1')

function Read-TestXml([string]$Path) {
	$settings = New-Object System.Xml.XmlReaderSettings
	$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
	$settings.XmlResolver = $null
	$document = New-Object System.Xml.XmlDocument
	$document.XmlResolver = $null
	$reader = [System.Xml.XmlReader]::Create($Path, $settings)
	try { $document.Load($reader) } finally { $reader.Dispose() }
	return , $document
}
function New-TestPolicy([hashtable]$Values = @{}, [string[]]$Blocked = @()) {
	return [pscustomobject]@{ State = 'Applied'; Values = $Values; Blocked = $Blocked; Problems = @() }
}

# --- The list ------------------------------------------------------------------------------------------------------------------
$definitions = @($Script:SelfXPolicyDefinitions)
$names = @($definitions | ForEach-Object { $_.Name })
Assert-True (@($names | Sort-Object -Unique).Count -eq $names.Count) 'list: every name once'
Assert-True ($names.Count -eq 61) "list: 61 values (got $($names.Count)); a new value needs the ADMX, both language files and the documentation"
Assert-True (@($definitions | Where-Object { $_.Kind -notin 'Bool', 'Number', 'Text', 'Choice', 'Mail', 'Url', 'Phone', 'Color', 'Time' }).Count -eq 0) 'list: only known kinds'
Assert-True (@($definitions | Where-Object { $_.Target -notin 'Tool', 'Health', 'Network', 'Own' }).Count -eq 0) 'list: only known targets'
foreach ($forbidden in $Script:SelfXPolicyForbiddenNames) { Assert-True ($names -cnotcontains $forbidden) "list: $forbidden is never a policy" }
Assert-True (@($names | Where-Object { $_ -match '^(Brand_Logo|Brand_Icon|Shortcut_|Service_|Link_|SystemInfo_Internet_)' }).Count -eq 0) 'list: no path, picture, shortcut, service setting, catalogue link or network target'
Assert-True (@($definitions | Where-Object { $_.Name -like 'TerminalServer_*' -and $_.Name -ne 'TerminalServer_Support_Mail' -and ((@($_.Choices) -join ',') -cne 'Off') }).Count -eq 0) 'list: a terminal server setting of a policy can only be Off (it never allows more)'
Assert-True (@($definitions | Where-Object { $_.Kind -eq 'Number' -and -not ($_.Min -ge 0 -and $_.Max -gt $_.Min) }).Count -eq 0) 'list: every number has a range'
Assert-True (@($definitions | Where-Object { $_.Kind -in 'Text', 'Url' -and -not ($_.ContainsKey('Length') -and $_['Length'] -gt 0) }).Count -eq 0) 'list: every text has a length'
$tool = Read-TestXml (Join-Path $sources 'Tool_Config.xml')
foreach ($definition in @($definitions | Where-Object { $_.Target -eq 'Tool' })) {
	Assert-True ($null -ne $tool.SelectSingleNode("/GUI_Config/$($definition.Name)")) "list: $($definition.Name) is an element of the delivered Tool_Config.xml"
}
$health = Read-TestXml (Join-Path $sources 'Health_Config.xml')
foreach ($definition in @($definitions | Where-Object { $_.Target -eq 'Health' })) {
	Assert-True ($null -ne $health.SelectSingleNode("/HealthConfig/$($definition.Element)")) "list: $($definition.Element) is an element of the delivered Health_Config.xml"
}
$network = Read-TestXml (Join-Path $sources 'Network_Test_Config.xml')
foreach ($definition in @($definitions | Where-Object { $_.Target -eq 'Network' })) {
	Assert-True ($network.SelectSingleNode('/Network_Test_Config/Settings').HasAttribute($definition.Element)) "list: $($definition.Element) is an attribute of Settings in Network_Test_Config.xml"
}
$languages = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml' | ForEach-Object { $_.BaseName } | Sort-Object)
Assert-True ((@($Script:SelfXPolicyLanguages | Where-Object { $_ -ne 'Auto' } | Sort-Object) -join ',') -ceq ($languages -join ',')) 'list: the languages are Auto and the bundled language files'
$ticketText = [IO.File]::ReadAllText((Join-Path $sources 'TicketMail.ps1'))
Assert-True ($ticketText.Contains("'" + $Script:SelfXPolicyMailPattern + "'")) 'list: the address rule is the one of Test-SelfXTicketAddress'
# F3: the agent ID comes only from the package; a policy can only switch the agent off. The old policy Support_Teams is gone.
$agentDefinition = Get-SelfXPolicyDefinition 'Support_Agent'
Assert-True ((@($agentDefinition.Choices) -join ',') -ceq 'Off' -and $agentDefinition.Target -ceq 'Tool') 'list: Support_Agent can only be Off'
Assert-True ($null -eq (Get-SelfXPolicyDefinition 'Support_Teams')) 'list: Support_Teams is no policy value any more'
. (Join-Path $sources 'SupportLinks.ps1')
foreach ($agentCase in @(@{ Values = @{}; State = 'Ok' }, @{ Values = @{ Support_Agent = 'Off' }; State = 'Off' })) {
	$agentFile = New-Object System.Xml.XmlDocument
	$agentFile.LoadXml('<GUI_Config><Support_Agent>P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD</Support_Agent></GUI_Config>')
	$null = Add-SelfXPolicyToConfig -Document $agentFile -File 'Tool_Config.xml' -Policy (New-TestPolicy $agentCase.Values)
	Assert-True ((Get-SelfXSupportAgent -Mode 'Client' -Value $agentFile.GUI_Config.Support_Agent).State -ceq $agentCase.State) "Support_Agent: the ID of the package with $($agentCase.Values.Count) policy value(s) = $($agentCase.State)"
}
$policyBytes = [IO.File]::ReadAllBytes((Join-Path $sources 'SelfXPolicy.ps1'))
Assert-True (@($policyBytes | Where-Object { $_ -gt 127 }).Count -eq 0) 'SelfXPolicy.ps1 is plain ASCII (Windows PowerShell 5.1 reads a file without byte order mark in the ANSI code page)'
Assert-True ($tool.SelectSingleNode('/GUI_Config/Tool_Language').InnerText -ceq 'Auto') 'Tool_Config.xml: the delivered language is Auto (Windows display language)'
Assert-True ($tool.SelectSingleNode('/GUI_Config/Show_Support_Phone').InnerText -ceq 'True') 'Tool_Config.xml: Show_Support_Phone is True by default'

# --- The checks of every kind --------------------------------------------------------------------------------------------------
$cases = @(
	@('Ticket_Enabled', 1, 'DWord', $true, $true), @('Ticket_Enabled', 0, 'DWord', $true, $false), @('Ticket_Enabled', 2, 'DWord', $false, $null), @('Ticket_Enabled', '1', 'String', $false, $null),
	@('Tray_Poll_Seconds', 15, 'DWord', $true, 15), @('Tray_Poll_Seconds', 3600, 'DWord', $true, 3600), @('Tray_Poll_Seconds', 14, 'DWord', $false, $null), @('Tray_Poll_Seconds', 3601, 'DWord', $false, $null),
	@('Log_Retention_Days', 0, 'DWord', $false, $null), @('DeviceLogs_Days', 61, 'DWord', $false, $null),
	@('Support_Hours', 'Mon-Fri 08:00-17:00', 'String', $true, 'Mon-Fri 08:00-17:00'), @('Support_Hours', ('Mo' + [char]0x00C4 + [char]0x00DF + [char]0x00E9 + [char]0x00E2), 'String', $true, ('Mo' + [char]0x00C4 + [char]0x00DF + [char]0x00E9 + [char]0x00E2)), @('Support_Hours', ('x' * 101), 'String', $false, $null), @('Support_Hours', "a`tb", 'String', $false, $null),
	@('Support_Hours', ([string][char]0x202E + 'abc'), 'String', $false, $null), @('Support_Hours', '  ', 'String', $false, $null), @('Support_Hours', 'x', 'ExpandString', $false, $null),
	@('Ticket_Subject_Tag', 'IT-1.a_b', 'String', $true, 'IT-1.a_b'), @('Ticket_Subject_Tag', 'IT 1', 'String', $false, $null),
	@('Tool_Language', 'zh-hans', 'String', $true, 'zh-Hans'), @('Tool_Language', 'auto', 'String', $true, 'Auto'), @('Tool_Language', 'xx', 'String', $false, $null),
	@('Ui_Accent', 'blue', 'String', $true, 'Blue'), @('Ui_Accent', 'Green', 'String', $false, $null),
	@('TerminalServer_Health', 'off', 'String', $true, 'Off'), @('TerminalServer_Health', 'AdminOnly', 'String', $false, $null), @('TerminalServer_RemoteHelp', 'On', 'String', $false, $null),
	@('Ticket_Org_Mail', 'it-site1@example.com', 'String', $true, 'it-site1@example.com'), @('Ticket_Org_Mail', 'a@example.com; b@example.com', 'String', $false, $null),
	@('Ticket_Org_Mail', 'Support <a@example.com>', 'String', $false, $null), @('Support_Mail', 'mailto:a@example.com', 'String', $false, $null),
	@('Copilot_Url', 'https://copilot.cloud.microsoft', 'String', $true, 'https://copilot.cloud.microsoft'), @('Copilot_Url', 'http://copilot.cloud.microsoft', 'String', $false, $null),
	@('Copilot_Url', 'https://user:pw@example.com/', 'String', $false, $null), @('Copilot_Url', ('https://example.com/' + ('a' * 481)), 'String', $false, $null),
	@('Copilot_Url', 'file:///C:/Windows', 'String', $false, $null), @('Wiki_Url', 'https://wiki.example.com/a b', 'String', $false, $null),
	@('Support_Agent', 'Off', 'String', $true, 'Off'), @('Support_Agent', 'off', 'String', $true, 'Off'), @('Support_Agent', 'On', 'String', $false, $null), @('Support_Agent', '', 'String', $false, $null), @('Support_Agent', 0, 'DWord', $false, $null),
	@('Support_Agent', 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD', 'String', $false, $null), @('Support_Agent', 'https://m365.cloud.microsoft/chat/agent/P_1.2', 'String', $false, $null),
	@('SystemInfo_Drive_Paths', 'off', 'String', $true, 'Off'), @('SystemInfo_Drive_Paths', 'True', 'String', $false, $null), @('SystemInfo_Drive_Paths', 1, 'DWord', $false, $null),
	@('Network_Drives', 'Off', 'String', $true, 'Off'), @('Network_Drives', 'On', 'String', $false, $null), @('Network_Drives', 'True', 'String', $false, $null), @('Network_Drives', 1, 'DWord', $false, $null),
	@('Support_Phone_number', '+49 (0)2151 12-34', 'String', $true, '+49 (0)2151 12-34'), @('Support_Phone_number', '12', 'String', $false, $null), @('Support_Phone_number', 'call me', 'String', $false, $null),
	@('Brand_Accent_Color', '#E20074', 'String', $true, '#E20074'), @('Brand_Accent_Color', 'E20074', 'String', $false, $null), @('Brand_Accent_Color', '#E2007', 'String', $false, $null),
	@('DebugUntilUtc', '2026-12-06T18:00:00Z', 'String', $true, '2026-12-06T18:00:00Z'), @('DebugUntilUtc', '2026-12-06 18:00', 'String', $false, $null)
)
foreach ($case in $cases) {
	$checked = ConvertTo-SelfXPolicyValue -Definition (Get-SelfXPolicyDefinition $case[0]) -Raw $case[1] -ValueKind $case[2]
	$shown = "$($case[1])" -replace '[^\x20-\x7E]', '?'
	if ($shown.Length -gt 40) { $shown = $shown.Substring(0, 40) + '...' }
	Assert-True ($checked.Ok -eq $case[3] -and ((-not $case[3]) -or $checked.Value -ceq $case[4])) "check: $($case[0]) = '$shown' ($($case[2])) is $(if ($case[3]) { 'used' } else { 'dropped' }) (got $($checked.Ok) '$($checked.Value)' $($checked.Reason))"
	if (-not $checked.Ok) { Assert-True (-not $checked.Reason.Contains("$($case[1])") -or "$($case[1])".Length -lt 3) "check: the reason for $($case[0]) does not repeat the value" }
}

# --- Reading a test key (below HKCU, rights like the trust anchor plus the current user) ---------------------------------------------
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$writers = [string[]]@('S-1-5-18', 'S-1-5-32-544', $currentSid)
$root = 'Software\SelfXPolicyTest_' + [guid]::NewGuid().ToString('N')
$keyPath = "$root\Policy"
$hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
function Set-TestRights([string]$Path = $keyPath, [hashtable]$Extra = @{}) {
	$security = New-Object System.Security.AccessControl.RegistrySecurity
	$security.SetAccessRuleProtection($true, $false)
	foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $currentSid) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
	}
	$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
	foreach ($sid in $Extra.Keys) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'None', 'None', 'Allow')))
	}
	$key = $hkcu.OpenSubKey($Path, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
	try { $key.SetAccessControl($security) } finally { $key.Dispose() }
}
function Reset-TestKey([hashtable]$Values = @{}, [string[]]$Blocked = $null) {
	try { $hkcu.DeleteSubKeyTree($keyPath, $false) } catch { Write-Verbose "No test key to remove ($($_.Exception.GetType().Name))." }
	$key = $hkcu.CreateSubKey($keyPath)
	try {
		foreach ($name in $Values.Keys) { $key.SetValue($name, $Values[$name][0], [Microsoft.Win32.RegistryValueKind]$Values[$name][1]) }
		if ($null -ne $Blocked) {
			$list = $key.CreateSubKey('BlockedActions')
			try { $i = 1; foreach ($id in $Blocked) { $list.SetValue([string]$i, $id, [Microsoft.Win32.RegistryValueKind]::String); $i++ } } finally { $list.Dispose() }
		}
	} finally { $key.Dispose() }
	Set-TestRights
}
function Read-TestPolicy([string[]]$Writers = $writers) { return Get-SelfXPolicy -Hive CurrentUser -SubKey $keyPath -WriterSids $Writers }
try {
	$policy = Get-SelfXPolicy -Hive CurrentUser -SubKey "$root\Missing" -WriterSids $writers
	Assert-True ($policy.State -ceq 'None' -and $policy.Values.Count -eq 0 -and @($policy.Problems).Count -eq 0) 'read: no key = State None'
	Reset-TestKey -Values @{
		Ticket_Enabled = @(1, 'DWord'); Ticket_Org_Mail = @('it-site1@example.com', 'String'); Support_Hours = @('Mon-Fri 08:00-17:00', 'String'); Tray_Poll_Seconds = @(60, 'DWord')
		Ui_Accent = @('blue', 'String'); Show_Support_Phone = @(0, 'DWord'); Health_BitLocker = @(0, 'DWord'); Network_Enabled = @(1, 'DWord')
		Copilot_Url = @('http://insecure.example.com', 'String'); Tool_Language = @(5, 'DWord'); Service_FileCheck = @('Audit', 'String'); Brand_Logo = @('C:\x.png', 'String')
	} -Blocked @('D_Defender_QuickScan', 'Not an Id', 'D_Defender_QuickScan', 'd_defender_quickscan')
	$policy = Read-TestPolicy
	Assert-True ($policy.State -ceq 'Applied') "read: a protected key is applied ($($policy.State))"
	Assert-True ($policy.Values['Ticket_Enabled'] -eq $true -and $policy.Values['Ticket_Org_Mail'] -ceq 'it-site1@example.com' -and $policy.Values['Tray_Poll_Seconds'] -eq 60 -and $policy.Values['Ui_Accent'] -ceq 'Blue' -and $policy.Values['Show_Support_Phone'] -eq $false) 'read: valid values with their checked form'
	Assert-True (-not $policy.Values.ContainsKey('Copilot_Url') -and -not $policy.Values.ContainsKey('Tool_Language')) 'read: invalid values are dropped (the file applies)'
	Assert-True (-not $policy.Values.ContainsKey('Service_FileCheck') -and -not $policy.Values.ContainsKey('Brand_Logo')) 'read: a value outside the list is never used (Service_FileCheck, Brand_Logo)'
	Assert-True (@($policy.Problems | Where-Object { $_ -match '^Service_FileCheck is not a value of SelfX' }).Count -eq 1 -and @($policy.Problems | Where-Object { $_ -match '^Copilot_Url is ignored' }).Count -eq 1) "read: dropped values are named once ($(@($policy.Problems) -join ' / '))"
	Assert-True (-not ((@($policy.Problems) -join ' ').Contains('insecure') -or (@($policy.Problems) -join ' ').Contains('Audit') -or (@($policy.Problems) -join ' ').Contains('x.png'))) 'read: a problem never names the value'
	Assert-True ((@($policy.Blocked) -join ',') -ceq 'D_Defender_QuickScan') "read: BlockedActions once each (also in another case: the first written form stays), an entry that is not an Id is dropped ($(@($policy.Blocked) -join ','))"
	Reset-TestKey -Values @{ Support_Agent = @('P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD', 'String'); Support_Teams = @('team@example.com', 'String') }
	$policy = Read-TestPolicy
	$agentProblems = @($policy.Problems) -join ' '
	Assert-True ($policy.State -ceq 'Applied' -and $policy.Values.Count -eq 0 -and $agentProblems -match 'Support_Agent is ignored' -and $agentProblems -match 'Support_Teams is not a value of SelfX' -and $agentProblems -notmatch 'P_1111|team@') "read: an agent ID and a left-over Support_Teams in the policy are dropped and named without the value ($agentProblems)"
	Reset-TestKey -Values @{ Support_Agent = @('Off', 'String') }
	Assert-True ((Read-TestPolicy).Values['Support_Agent'] -ceq 'Off') 'read: Support_Agent Off is applied'
	Reset-TestKey -Blocked @(1..205 | ForEach-Object { "Id_$_" })
	$policy = Read-TestPolicy
	Assert-True (@($policy.Blocked).Count -eq 200 -and @($policy.Problems | Where-Object { $_ -match 'more than 200' }).Count -eq 1) 'read: at most 200 blocked actions'
	foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'), @('S-1-5-32-545', 'TakeOwnership'))) {
		Reset-TestKey -Values @{ Ticket_Enabled = @(1, 'DWord') } -Blocked @('D_Defender_QuickScan')
		Set-TestRights -Extra @{ $unsafe[0] = $unsafe[1] }
		$policy = Read-TestPolicy
		Assert-True ($policy.State -ceq 'Unsafe' -and $policy.Values.Count -eq 0 -and @($policy.Blocked).Count -eq 0) "read: $($unsafe[0]) with $($unsafe[1]) on the key = no policy ($($policy.State))"
	}
	Reset-TestKey -Values @{ Ticket_Enabled = @(1, 'DWord') } -Blocked @('D_Defender_QuickScan')
	Set-TestRights -Path "$keyPath\BlockedActions" -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	$policy = Read-TestPolicy
	Assert-True ($policy.State -ceq 'Unsafe' -and $policy.Values.Count -eq 0) 'read: an unprotected BlockedActions = no policy at all'
	# R4-R: the owner is set to the current account on purpose. Without it the elevated CI runner would create the key owned by the
	# Administrators and the case would pass through the rule of the current account instead of the owner. The owner is shown.
	Reset-TestKey -Values @{ Ticket_Enabled = @(1, 'DWord') }
	$ownerKey = $hkcu.OpenSubKey($keyPath, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'TakeOwnership, ReadKey')
	try {
		$ownerSecurity = New-Object System.Security.AccessControl.RegistrySecurity
		$ownerSecurity.SetOwner((New-Object System.Security.Principal.SecurityIdentifier($currentSid)))
		$ownerKey.SetAccessControl($ownerSecurity)
	} finally { $ownerKey.Dispose() }
	$ownerKey = $hkcu.OpenSubKey($keyPath, $false)
	try { $ownerShown = $ownerKey.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Owner).GetOwner([System.Security.Principal.SecurityIdentifier]).Value } finally { $ownerKey.Dispose() }
	Write-Output "info: owner of the test key of the owner case: $ownerShown (current account: $currentSid)"
	$policy = Read-TestPolicy -Writers ([string[]]@('S-1-5-18', 'S-1-5-32-544'))
	Assert-True ($ownerShown -ceq $currentSid -and $policy.State -ceq 'Unsafe' -and (@($policy.Problems) -join ' ') -match 'not owned by SYSTEM or Administrators') "read: a key owned by a normal account = no policy, because of the owner ($ownerShown; $(@($policy.Problems) -join ' / '))"
	# R4-R (10c): a key HKCU\Software\<test>\Policies\SelfX is never read: Get-SelfXPolicy without parameters reads HKLM only.
	$hkcuPolicy = "$root\Policies\SelfX"
	$marker = 'HKCU-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
	$fake = $hkcu.CreateSubKey($hkcuPolicy)
	try { $fake.SetValue('Support_Hours', $marker, [Microsoft.Win32.RegistryValueKind]::String) } finally { $fake.Dispose() }
	$machine = Get-SelfXPolicy
	Assert-True (-not ($machine.Values.ContainsKey('Support_Hours') -and "$($machine.Values['Support_Hours'])" -ceq $marker)) "read: a policy below HKCU is never read without parameters (state $($machine.State))"
} finally {
	try { $hkcu.DeleteSubKeyTree($root, $false) } catch { Write-Verbose "Test key not removed ($($_.Exception.GetType().Name))." }
	$hkcu.Dispose()
}
Assert-True ((Get-SelfXPolicyValue (New-SelfXPolicyResult) 'Ticket_Enabled' 'file') -ceq 'file') 'value: without a policy the default applies'
Assert-True ((Get-SelfXPolicyValue ([pscustomobject]@{ State = 'Unsafe'; Values = @{ Ticket_Enabled = $true }; Blocked = @(); Problems = @() }) 'Ticket_Enabled' 'file') -ceq 'file') 'value: an unsafe policy gives nothing'

# --- Overlay of the configuration (in memory, policy before file) -------------------------------------------------------------------
$toolDoc = Read-TestXml (Join-Path $sources 'Tool_Config.xml')
$applied = @(Add-SelfXPolicyToConfig -Document $toolDoc -File 'Tool_Config.xml' -Policy (New-TestPolicy @{ Ticket_Enabled = $true; Support_Hours = 'Mo-Fr 7-16'; Tray_Poll_Seconds = 60; Ui_Accent = 'Blue'; Ticket_Org_Mail = 'x@example.com'; Health_BitLocker = $false }))
Assert-True ($toolDoc.GUI_Config.Ticket_Enabled -ceq 'True' -and $toolDoc.GUI_Config.Support_Hours -ceq 'Mo-Fr 7-16' -and $toolDoc.GUI_Config.Tray_Poll_Seconds -ceq '60' -and $toolDoc.GUI_Config.Ui_Accent -ceq 'Blue') 'overlay: Tool_Config.xml gets the values of the policy (Bool as True/False)'
Assert-True ((@($applied | Sort-Object) -join ',') -ceq 'Support_Hours,Ticket_Enabled,Tray_Poll_Seconds,Ui_Accent') "overlay: only values of Tool_Config.xml are applied there ($($applied -join ','))"
Assert-True ($null -eq $toolDoc.SelectSingleNode('/GUI_Config/Ticket_Org_Mail') -and $null -eq $toolDoc.SelectSingleNode('/GUI_Config/Health_BitLocker')) 'overlay: own values and values of other files are not written into Tool_Config.xml'
$emptyTool = New-Object System.Xml.XmlDocument; $emptyTool.LoadXml('<GUI_Config />')
$null = Add-SelfXPolicyToConfig -Document $emptyTool -File 'Tool_Config.xml' -Policy (New-TestPolicy @{ Show_Support_Phone = $false })
Assert-True ($emptyTool.GUI_Config.Show_Support_Phone -ceq 'False') 'overlay: a missing element is created'
$healthDoc = New-Object System.Xml.XmlDocument; $healthDoc.LoadXml('<HealthConfig><IME Enabled="true" /><IME Enabled="true" /><Defender Enabled="false" /></HealthConfig>')
$null = Add-SelfXPolicyToConfig -Document $healthDoc -File 'Health_Config.xml' -Policy (New-TestPolicy @{ Health_IME = $false; Health_Defender = $true; Health_BitLocker = $false })
Assert-True ($healthDoc.SelectNodes('/HealthConfig/IME').Count -eq 1 -and $healthDoc.SelectSingleNode('/HealthConfig/IME').GetAttribute('Enabled') -ceq 'false') 'overlay: Health_IME = 0 leaves one element IME with false (a second element would run the check)'
Assert-True ($healthDoc.SelectSingleNode('/HealthConfig/Defender').GetAttribute('Enabled') -ceq 'true' -and $healthDoc.SelectSingleNode('/HealthConfig/BitLocker').GetAttribute('Enabled') -ceq 'false') 'overlay: the policy switches a check on and off (both directions), a missing element is created'
$secureBootDoc = New-Object System.Xml.XmlDocument; $secureBootDoc.LoadXml('<HealthConfig><SecureBoot Enabled="true" /></HealthConfig>')
$null = Add-SelfXPolicyToConfig -Document $secureBootDoc -File 'Health_Config.xml' -Policy (New-TestPolicy @{ Health_SecureBoot = $false })
Assert-True ($secureBootDoc.SelectNodes('/HealthConfig/SecureBoot').Count -eq 1 -and $secureBootDoc.SelectSingleNode('/HealthConfig/SecureBoot').GetAttribute('Enabled') -ceq 'false') 'overlay: Health_SecureBoot = 0 switches the element SecureBoot off'
$networkDoc = Read-TestXml (Join-Path $sources 'Network_Test_Config.xml')
$null = Add-SelfXPolicyToConfig -Document $networkDoc -File 'Network_Test_Config.xml' -Policy (New-TestPolicy @{ Network_Enabled = $true; Network_Microsoft = $false })
Assert-True ($networkDoc.SelectSingleNode('/Network_Test_Config/Settings').GetAttribute('Enabled') -ceq 'True' -and $networkDoc.SelectSingleNode('/Network_Test_Config/Settings').GetAttribute('Microsoft') -ceq 'False') 'overlay: Network_Test_Config.xml gets Enabled and Microsoft'
# F5: the two settings of the network drives can only be switched off. Off must end as "not True" in both files.
$drivesDoc = New-Object System.Xml.XmlDocument; $drivesDoc.LoadXml('<Network_Test_Config><Settings Enabled="True" Drives="True" /></Network_Test_Config>')
$null = Add-SelfXPolicyToConfig -Document $drivesDoc -File 'Network_Test_Config.xml' -Policy (New-TestPolicy @{ Network_Drives = 'Off' })
Assert-True ($drivesDoc.SelectSingleNode('/Network_Test_Config/Settings').GetAttribute('Drives') -ceq 'Off' -and $drivesDoc.SelectSingleNode('/Network_Test_Config/Settings').GetAttribute('Enabled') -ceq 'True') 'overlay: Network_Drives Off switches only the check of the network drives off'
$pathsDoc = New-Object System.Xml.XmlDocument; $pathsDoc.LoadXml('<GUI_Config><SystemInfo_Drive_Paths>True</SystemInfo_Drive_Paths></GUI_Config>')
$null = Add-SelfXPolicyToConfig -Document $pathsDoc -File 'Tool_Config.xml' -Policy (New-TestPolicy @{ SystemInfo_Drive_Paths = 'Off' })
Assert-True ($pathsDoc.GUI_Config.SystemInfo_Drive_Paths -ceq 'Off') 'overlay: SystemInfo_Drive_Paths Off wins over the file'
$unchanged = Read-TestXml (Join-Path $sources 'Tool_Config.xml')
$null = Add-SelfXPolicyToConfig -Document $unchanged -File 'Tool_Config.xml' -Policy ([pscustomobject]@{ State = 'Unsafe'; Values = @{ Ticket_Enabled = $true }; Blocked = @(); Problems = @() })
Assert-True ($unchanged.GUI_Config.Ticket_Enabled -ceq $tool.GUI_Config.Ticket_Enabled) 'overlay: an unsafe policy changes nothing'
Assert-True ([IO.File]::ReadAllText((Join-Path $sources 'Tool_Config.xml')) -cnotmatch 'Mo-Fr 7-16') 'overlay: the file on the disk is never written'

# --- Blocked actions in the catalogue -------------------------------------------------------------------------------------------
$catalog = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$quickScanEntries = @($catalog.SelectNodes("//Action[normalize-space(Script)='SelfX_Defender_QuickScan.ps1']")).Count
$linkAction = $catalog.SelectSingleNode("//Action[normalize-space(Context)='Link']")
$countBefore = @($catalog.SelectNodes('//Action')).Count
$removed = Remove-SelfXPolicyBlockedActions -Policy (New-TestPolicy -Blocked @('D_Defender_QuickScan', $linkAction.GetAttribute('Id'), 'Unknown_Id')) -Catalog $catalog
Assert-True ($quickScanEntries -ge 1 -and @($catalog.SelectNodes("//Action[normalize-space(Script)='SelfX_Defender_QuickScan.ps1']")).Count -eq 0) 'blocked: every entry of a blocked script is removed'
Assert-True ($null -eq $catalog.SelectSingleNode("//Action[@Id='$($linkAction.GetAttribute('Id'))']") -and $removed -eq ($quickScanEntries + 1) -and @($catalog.SelectNodes('//Action')).Count -eq ($countBefore - $removed)) "blocked: a link action is removed by its Id, an unknown Id removes nothing ($removed removed)"
$catalog2 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
Assert-True ((Remove-SelfXPolicyBlockedActions -Policy (New-SelfXPolicyResult) -Catalog $catalog2) -eq 0) 'blocked: without a policy nothing is removed'
# R4-R (6): Ids without case. Precondition: no two Ids of the catalogue differ only in case.
$catalogIds = @((Read-TestXml (Join-Path $sources 'Issues_List.xml')).SelectNodes('//Action') | ForEach-Object { $_.GetAttribute('Id') } | Where-Object { $_ })
Assert-True (@($catalogIds | ForEach-Object { $_.ToUpperInvariant() } | Sort-Object -Unique).Count -eq @($catalogIds | Sort-Object -Unique -CaseSensitive).Count) 'blocked: no two Ids of Issues_List.xml differ only in case'
$catalog3 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$removedLower = Remove-SelfXPolicyBlockedActions -Policy (New-TestPolicy -Blocked @('d_defender_quickscan')) -Catalog $catalog3
Assert-True ($removedLower -eq $quickScanEntries -and @($catalog3.SelectNodes("//Action[normalize-space(Script)='SelfX_Defender_QuickScan.ps1']")).Count -eq 0) "blocked: an Id in another case blocks the entry ($removedLower removed)"
$catalog4 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$unknownIds = @(if (Get-Command Get-SelfXPolicyUnknownIds -ErrorAction SilentlyContinue) { Get-SelfXPolicyUnknownIds -Policy (New-TestPolicy -Blocked @('D_NoSuchAction', 'd_defender_quickscan')) -Catalog $catalog4 } else { 'function missing' })
Assert-True (($unknownIds -join ',') -ceq 'D_NoSuchAction') "blocked: an Id that no catalogue entry carries is named, an Id in another case is known ($($unknownIds -join ','))"
Assert-True ((@(if (Get-Command Get-SelfXPolicyUnknownIds -ErrorAction SilentlyContinue) { Get-SelfXPolicyUnknownIds -Policy (New-SelfXPolicyResult) -Catalog $catalog4 } else { 'x' })).Count -eq 0) 'blocked: without a policy no Id is unknown'

# Settings actions (pages of the Settings app) are blocked by their Id like a link action: only the blocked entry goes, the others stay.
$settingsIds = @('D_Device_Microphone', 'D_Device_Webcam', 'D_Device_Bluetooth', 'D_Device_Scanner', 'D_Device_Monitor', 'D_Account_WindowsHello')
$catalog5 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$count5 = @($catalog5.SelectNodes('//Action')).Count
Assert-True (@($settingsIds | Where-Object { $null -ne $catalog5.SelectSingleNode("//Action[@Id='$_' and Context='Settings']") }).Count -eq 6) 'blocked: the six Settings actions are in the catalogue'
$removed5 = Remove-SelfXPolicyBlockedActions -Policy (New-TestPolicy -Blocked @('D_Device_Bluetooth', 'd_account_windowshello')) -Catalog $catalog5
Assert-True ($removed5 -eq 2 -and $null -eq $catalog5.SelectSingleNode("//Action[@Id='D_Device_Bluetooth']") -and $null -eq $catalog5.SelectSingleNode("//Action[@Id='D_Account_WindowsHello']")) "blocked: a Settings action is removed by its Id, also in another case ($removed5 removed)"
Assert-True (@($catalog5.SelectNodes('//Action')).Count -eq ($count5 - 2) -and @($settingsIds | Where-Object { $null -ne $catalog5.SelectSingleNode("//Action[@Id='$_']") }).Count -eq 4) 'blocked: the other Settings actions and all other actions stay'
$catalog6 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$settingsScripts = Get-SelfXPolicyBlockedScripts -Policy (New-TestPolicy -Blocked $settingsIds) -Catalog $catalog6
Assert-True ($settingsScripts.Count -eq 0) "blocked: a Settings action blocks no script (it has none; found $($settingsScripts.Count))"
Assert-True (@(Get-SelfXPolicyUnknownIds -Policy (New-TestPolicy -Blocked $settingsIds) -Catalog $catalog6).Count -eq 0) 'blocked: the Ids of the Settings actions are known'
$removedAll = Remove-SelfXPolicyBlockedActions -Policy (New-TestPolicy -Blocked $settingsIds) -Catalog $catalog6
Assert-True ($removedAll -eq 6 -and @($catalog6.SelectNodes("//Action[Context='Settings']")).Count -eq 0) "blocked: all six Settings actions can be blocked ($removedAll removed)"
Assert-True (@($names | Where-Object { $_ -match '(?i)settings_?page|ms-settings|SettingsPage' }).Count -eq 0) 'list: no value of the policy names a page of the Settings app'
Assert-True ([IO.File]::ReadAllText((Join-Path $sources 'Tool_Config.xml')) -notmatch '(?i)ms-settings|SettingsPage') 'Tool_Config.xml: no setting for pages of the Settings app'

# F11: every link of a catalogue action (Link_<Name> in Tool_Config.xml) stays in the package: it is a forbidden name and no policy value.
# The out-of-office action is blocked by its Id like the other link actions.
$linkNames = @((Read-TestXml (Join-Path $sources 'Tool_Config.xml')).SelectNodes('/GUI_Config/*') | ForEach-Object { $_.LocalName } | Where-Object { $_ -clike 'Link_*' })
Assert-True ($linkNames -ccontains 'Link_OutOfOffice') "Tool_Config.xml: Link_OutOfOffice is an element ($($linkNames -join ', '))"
foreach ($linkName in $linkNames) {
	Assert-True ($Script:SelfXPolicyForbiddenNames -ccontains $linkName) "list: $linkName is a forbidden name"
	Assert-True ($null -eq (Get-SelfXPolicyDefinition -Name $linkName)) "list: $linkName is no policy value"
}
$catalog7 = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$count7 = @($catalog7.SelectNodes('//Action')).Count
Assert-True ($null -ne $catalog7.SelectSingleNode("//Action[@Id='D_Outlook_OutOfOffice' and normalize-space(Context)='Link' and normalize-space(Link)='Link_OutOfOffice']")) 'blocked: D_Outlook_OutOfOffice is a link action of the catalogue'
Assert-True (@(Get-SelfXPolicyUnknownIds -Policy (New-TestPolicy -Blocked @('D_Outlook_OutOfOffice')) -Catalog $catalog7).Count -eq 0) 'blocked: the Id D_Outlook_OutOfOffice is known'
Assert-True ((Get-SelfXPolicyBlockedScripts -Policy (New-TestPolicy -Blocked @('D_Outlook_OutOfOffice')) -Catalog $catalog7).Count -eq 0) 'blocked: the out-of-office action blocks no script (it has none)'
$removed7 = Remove-SelfXPolicyBlockedActions -Policy (New-TestPolicy -Blocked @('d_outlook_outofoffice')) -Catalog $catalog7
Assert-True ($removed7 -eq 1 -and $null -eq $catalog7.SelectSingleNode("//Action[@Id='D_Outlook_OutOfOffice']") -and @($catalog7.SelectNodes('//Action')).Count -eq ($count7 - 1)) "blocked: D_Outlook_OutOfOffice is removed by its Id, also in another case, and nothing else ($removed7 removed)"

# R4-R (1): no repair of the device status whose script is blocked. Q_Intune_Restart (and D_Intune_Sync) name SelfX_Intune_RestartService.ps1,
# the repair of the row IME when a company adds it to Health_Config.xml (the delivered file has it as an example in a comment only; no
# active repair of the delivered file has a catalogue entry). The blocked scripts are taken from the catalogue before its entries are removed.
$imeScript = 'SelfX_Intune_RestartService.ps1'
$catalogIme = Read-TestXml (Join-Path $sources 'Issues_List.xml')
Assert-True ("$($catalogIme.SelectSingleNode("//Action[@Id='Q_Intune_Restart']/Script").InnerText)".Trim() -ceq $imeScript -and "$($catalogIme.SelectSingleNode("//Action[@Id='D_Intune_Sync']/Script").InnerText)".Trim() -ceq $imeScript) 'repair: Q_Intune_Restart and D_Intune_Sync name the script of the repair IME'
$activeRepairs = @((Read-TestXml (Join-Path $sources 'Health_Config.xml')).SelectNodes('//Remediations/Remediation') | ForEach-Object { $_.GetAttribute('Script'); $_.GetAttribute('UserScript') } | Where-Object { $_ })
Assert-True (@($activeRepairs | Where-Object { $catalogIme.SelectSingleNode("//Action[normalize-space(Script)='$_']") }).Count -eq 0) "repair: no active repair of the delivered Health_Config.xml has a catalogue entry, so none is blocked through BlockedActions there (docs/Policies.md says so; $($activeRepairs.Count) scripts)"
$hasRepairCheck = [bool](Get-Command Test-SelfXPolicyRepairBlocked -ErrorAction SilentlyContinue)
function Get-TestStatusCards($Policy) {
	# The model of the status cards: the rule of Update-SelfXStatusView (offered in the mode and not blocked by the policy).
	$catalogForCards = Read-TestXml (Join-Path $sources 'Issues_List.xml')
	$blockedScripts = Get-SelfXPolicyBlockedScripts -Policy $Policy -Catalog $catalogForCards
	$null = Remove-SelfXPolicyBlockedActions -Policy $Policy -Catalog $catalogForCards
	foreach ($row in @(@{ Id = 'IME'; Script = $imeScript }, @{ Id = 'Defender'; Script = 'SelfX_Defender_UpdateSignature.ps1' })) {
		$offered = (Test-SelfXRemediationOffered -Mode 'Client' -Script $row.Script -Classification @{}) -and
			-not ($hasRepairCheck -and (Test-SelfXPolicyRepairBlocked -BlockedScripts $blockedScripts -Script $row.Script -UserScript ''))
		$remediation = $(if ($offered) { $row.Script } else { '' })
		[pscustomobject]@{ Property = $row.Id; HealthId = $row.Id; HealthName = $row.Id; Status = 'Error'; Remediation = $remediation; UserRemediation = ''; SettingsPage = ''; HasFix = [bool]$remediation; FixBlocked = ''; FixBlockedText = '' }
	}
}
$cards = @(Get-TestStatusCards (New-TestPolicy -Blocked @('Q_Intune_Restart')))
$fixAll = Get-SelfXFixAllConfirm -Cards $cards -Plain @{} -RestartScript 'SelfX_Device_Restart.ps1' -SearchIndexScript 'SelfX_Search_ResetIndex.ps1'
Assert-True ($imeScript -ceq 'SelfX_Intune_RestartService.ps1' -and $hasRepairCheck -and -not $cards[0].HasFix -and $cards[1].HasFix) "repair: Q_Intune_Restart blocked = the row IME has no repair, the other row keeps it ($($cards[0].HasFix)/$($cards[1].HasFix))"
Assert-True ($fixAll.Count -eq 1 -and (@($fixAll.Cards | ForEach-Object { $_.HealthId }) -join ',') -ceq 'Defender') "repair: ""Fix all problems"" leaves out the blocked repair and counts only the others ($($fixAll.Count))"
$cards = @(Get-TestStatusCards (New-TestPolicy -Blocked @('d_intune_sync')))
Assert-True (-not $cards[0].HasFix) 'repair: D_Intune_Sync in another case blocks the same repair'
$cards = @(Get-TestStatusCards (New-SelfXPolicyResult))
Assert-True ($cards[0].HasFix -and $cards[1].HasFix) 'repair: without a policy every repair is offered'
$cards = @(Get-TestStatusCards ([pscustomobject]@{ State = 'Unsafe'; Values = @{}; Blocked = @('Q_Intune_Restart'); Problems = @() }))
Assert-True ($cards[0].HasFix -and $cards[1].HasFix) 'repair: an unprotected policy blocks no repair'
if ($hasRepairCheck) {
	$set = Get-SelfXPolicyBlockedScripts -Policy (New-TestPolicy -Blocked @('Q_Intune_Restart')) -Catalog (Read-TestXml (Join-Path $sources 'Issues_List.xml'))
	Assert-True ((Test-SelfXPolicyRepairBlocked -BlockedScripts $set -Script 'Other.ps1' -UserScript 'selfx_intune_restartservice.ps1') -and -not (Test-SelfXPolicyRepairBlocked -BlockedScripts $set -Script 'Other.ps1' -UserScript '')) 'repair: a blocked part of the user blocks the repair too'
} else { Assert-True $false 'repair: Test-SelfXPolicyRepairBlocked exists' }

# R4-R (3): the note "managed by your organization" for every applied value and BlockedActions; never for an unprotected policy.
$hasNote = [bool](Get-Command Test-SelfXPolicyNoteShown -ErrorAction SilentlyContinue)
foreach ($case in @(@{ Health_BitLocker = $false }, @{ Ticket_Org_Mail = 'site@example.com' }, @{ Network_Enabled = $false }, @{ DebugUntilUtc = '2026-12-06T18:00:00Z' })) {
	Assert-True ($hasNote -and (Test-SelfXPolicyNoteShown (New-TestPolicy $case))) "note: shown with only $(@($case.Keys) -join ',')"
}
Assert-True ($hasNote -and (Test-SelfXPolicyNoteShown (New-TestPolicy -Blocked @('D_Defender_QuickScan')))) 'note: shown with only BlockedActions'
Assert-True ($hasNote -and -not (Test-SelfXPolicyNoteShown ([pscustomobject]@{ State = 'Unsafe'; Values = @{ Health_BitLocker = $false }; Blocked = @(); Problems = @() })) -and -not (Test-SelfXPolicyNoteShown (New-SelfXPolicyResult))) 'note: not shown without a policy or with an unprotected policy'

# --- Organization address of the ticket ---------------------------------------------------------------------------------------
$device = [pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = ''; Cc = ''; OrgMail = 'site@example.com'; OrgCc = 'cc@example.com' }
$target = Get-SelfXTicketTarget -DefaultMail 'ticket@example.com' -Config $null -DeviceValues $device
Assert-True ($target.To -ceq 'site@example.com' -and $target.Cc -ceq 'cc@example.com' -and $target.Source -ceq 'Policy') 'ticket: the address of the organization before the default'
$device.Mail = 'device@example.com'
$target = Get-SelfXTicketTarget -DefaultMail 'ticket@example.com' -Config $null -DeviceValues $device
Assert-True ($target.To -ceq 'device@example.com' -and $target.Source -ceq 'Registry') 'ticket: an address set on the device comes first'
$routing = Read-SelfXTicketConfig -Path (Join-Path $sources 'Ticket_Config.xml')
$device = [pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = ''; Cc = ''; OrgMail = 'site@example.com'; OrgCc = '' }
$target = Get-SelfXTicketTarget -DefaultMail 'ticket@example.com' -Config $routing -DeviceValues $device
Assert-True ($target.Source -ceq 'Policy') 'ticket: the address of the organization comes before the assignments of Ticket_Config.xml'
$contact = Get-SelfXSupportContact -Mode Client -SupportMail 'support@example.com' -TicketMail 'ticket@example.com' -TerminalServerMail ''
$help = Get-SelfXHelpContact -Contact $contact -TicketAvailable $true -Routing $null -DeviceValues $device -Phone '+1 555 0100' -Hours 'Mon-Fri'
Assert-True ($help.Mail -ceq 'site@example.com' -and $help.ReportMail -ceq 'site@example.com' -and $help.Phone -ceq '+1 555 0100' -and $help.Hours -ceq 'Mon-Fri' -and $help.Organization) 'ticket: the help window names the address of the organization with the phone and hours of the configuration'
$tsContact = Get-SelfXSupportContact -Mode TerminalServer -SupportMail 'support@example.com' -TicketMail 'ticket@example.com' -TerminalServerMail 'ts@example.com'
$tsHelp = Get-SelfXHelpContact -Contact $tsContact -TicketAvailable $true -Routing $null -DeviceValues $device -Phone '' -Hours ''
Assert-True ($tsHelp.Mail -ceq 'ts@example.com') 'ticket: on a terminal server the fixed address stays (no routing, no organization address)'
Assert-True ((ConvertTo-SelfXTicketAssignmentText -Unit '' -Source 'Policy') -ceq 'Policy') 'ticket: the assignment text of the organization address is Policy'
# R4-R (8c): the organization address applies only with the ticket on; with the ticket off Support_Mail applies.
$orgDevice = [pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = ''; Cc = ''; OrgMail = 'site@example.com'; OrgCc = '' }
$onTarget = Get-SelfXResponsibleTarget -Contact $contact -TicketAvailable $true -Routing $null -DeviceValues $orgDevice
$offTarget = Get-SelfXResponsibleTarget -Contact $contact -TicketAvailable $false -Routing $null -DeviceValues $orgDevice
Assert-True ($onTarget.To -ceq 'site@example.com' -and $onTarget.Source -ceq 'Policy' -and $offTarget.To -ceq 'support@example.com' -and $offTarget.Source -ceq 'Default') "ticket: Ticket_Org_Mail applies with the ticket on, Support_Mail with the ticket off ($($onTarget.To)/$($offTarget.To))"
$values = Get-SelfXTicketDeviceValues -SupportKey 'HKCU:\Software\SelfXPolicyTestMissing' -PolicyKey 'HKCU:\Software\SelfXPolicyTestMissing' -SelfXPolicy (New-TestPolicy @{ Ticket_Org_Mail = 'site@example.com'; Ticket_Org_Cc = 'bad address' })
Assert-True ($values.OrgMail -ceq 'site@example.com' -and $values.OrgCc -ceq '') 'ticket: the device values take the organization address of the policy, a bad Cc is dropped'

# --- Log retention and the user switch of detailed logging (SelfXLog.ps1) -------------------------------------------------------
. (Join-Path $sources 'SelfXLog.ps1')
function Get-SelfXPolicy { param($Hive, $SubKey, $WriterSids) return $script:fakePolicy }
$script:fakePolicy = New-TestPolicy @{ Log_Retention_Days = 7; User_Verbose_Log_Allowed = $false }
Assert-True ((Get-SelfXLogRetentionDays -ConfigPath (Join-Path $sources 'Tool_Config.xml')) -eq 7) 'log: Log_Retention_Days of the policy before the file'
Assert-True (-not (Test-SelfXUserVerboseAllowed)) 'log: User_Verbose_Log_Allowed = 0 forbids the user switch'
$verboseKey = 'HKCU:\Software\SelfXPolicyTestVerbose_' + [guid]::NewGuid().ToString('N')
try {
	New-Item -Path $verboseKey -Force | Out-Null
	Set-ItemProperty -LiteralPath $verboseKey -Name 'VerboseLogUntilUtc' -Value ([datetime]::UtcNow.AddHours(2).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture))
	Assert-True ($null -eq (Get-SelfXUserVerboseUntil -Key $verboseKey)) 'log: a switched on value in HKCU is ignored while the policy forbids it'
	$script:fakePolicy = New-TestPolicy @{}
	Assert-True ($null -ne (Get-SelfXUserVerboseUntil -Key $verboseKey) -and (Test-SelfXUserVerboseAllowed)) 'log: without the value the user switch works as before'
	Assert-True ((Get-SelfXLogRetentionDays -ConfigPath (Join-Path $sources 'Tool_Config.xml')) -eq 90) 'log: without the value the file applies'
} finally { Remove-Item -LiteralPath $verboseKey -Recurse -Force -ErrorAction SilentlyContinue }

# --- The ADMX template and its language files -----------------------------------------------------------------------------------
$admxPath = Join-Path $policyFolder 'SelfX.admx'
$admxText = [IO.File]::ReadAllText($admxPath)
$admx = Read-TestXml $admxPath
$ns = New-Object System.Xml.XmlNamespaceManager($admx.NameTable)
$ns.AddNamespace('p', 'http://schemas.microsoft.com/GroupPolicy/2006/07/PolicyDefinitions')
Assert-True ($admxText -cnotmatch '(?i)<\s*comboBox') 'ADMX: no combo box (Intune cannot import it)'
Assert-True (@($admx.SelectNodes('//p:policyNamespaces/p:using', $ns)).Count -eq 0 -and $admxText -cnotmatch 'windows:') 'ADMX: no namespace of Windows (no Windows.admx needed)'
$policies = @($admx.SelectNodes('//p:policies/p:policy', $ns))
Assert-True (@($policies | Where-Object { $_.GetAttribute('class') -cne 'Machine' }).Count -eq 0) 'ADMX: computer policies only (class Machine)'
Assert-True (@($policies | Where-Object { $_.GetAttribute('key') -cne 'Software\Policies\SelfX' }).Count -eq 0) 'ADMX: every policy writes HKLM\Software\Policies\SelfX'
$valueNames = New-Object System.Collections.Generic.List[string]
foreach ($policyNode in $policies) {
	if ($policyNode.HasAttribute('valueName')) { $valueNames.Add($policyNode.GetAttribute('valueName')) }
	foreach ($element in @($policyNode.SelectNodes('p:elements/*', $ns))) { if ($element.HasAttribute('valueName')) { $valueNames.Add($element.GetAttribute('valueName')) } }
}
Assert-True ((@($valueNames | Sort-Object) -join ',') -ceq (@($names | Sort-Object) -join ',')) "ADMX: every value of the list exactly once, nothing else (ADMX $($valueNames.Count), list $($names.Count))"
$list = @($admx.SelectNodes('//p:elements/p:list', $ns))
Assert-True ($list.Count -eq 1 -and $list[0].GetAttribute('key') -ceq 'Software\Policies\SelfX\BlockedActions') 'ADMX: one list, BlockedActions'
foreach ($definition in $definitions) {
	$policyNode = @($policies | Where-Object { $_.GetAttribute('name') -ceq $definition.Name })
	Assert-True ($policyNode.Count -eq 1) "ADMX: one policy $($definition.Name)"
	if ($policyNode.Count -ne 1) { continue }
	$node = $policyNode[0]
	switch ($definition.Kind) {
		'Bool' {
			Assert-True ($node.GetAttribute('valueName') -ceq $definition.Name -and $node.SelectSingleNode('p:enabledValue/p:decimal', $ns).GetAttribute('value') -ceq '1' -and $node.SelectSingleNode('p:disabledValue/p:decimal', $ns).GetAttribute('value') -ceq '0') "ADMX: $($definition.Name) is 1 when enabled and 0 when disabled (REG_DWORD)"
		}
		'Number' {
			$decimal = $node.SelectSingleNode('p:elements/p:decimal', $ns)
			Assert-True ($null -ne $decimal -and $decimal.GetAttribute('minValue') -ceq "$($definition.Min)" -and $decimal.GetAttribute('maxValue') -ceq "$($definition.Max)" -and -not $decimal.HasAttribute('storeAsText')) "ADMX: $($definition.Name) is a number $($definition.Min)-$($definition.Max) (REG_DWORD)"
		}
		'Choice' {
			if ((@($definition.Choices) -join ',') -ceq 'Off') {
				Assert-True ($node.SelectSingleNode('p:enabledValue/p:string', $ns).InnerText -ceq 'Off' -and $null -eq $node.SelectSingleNode('p:disabledValue', $ns)) "ADMX: $($definition.Name) can only be set to Off"
			} else {
				$items = @($node.SelectNodes('p:elements/p:enum/p:item/p:value/p:string', $ns) | ForEach-Object { $_.InnerText })
				Assert-True (($items -join ',') -ceq (@($definition.Choices) -join ',')) "ADMX: $($definition.Name) offers exactly the allowed values ($($items -join ','))"
			}
		}
		default {
			$text = $node.SelectSingleNode('p:elements/p:text', $ns)
			$expected = $(if ($definition.ContainsKey('Length')) { $definition['Length'] } else { @{ Mail = 254; Phone = 40; Color = 7; Time = 20 }[$definition.Kind] })
			Assert-True ($null -ne $text -and $text.GetAttribute('maxLength') -ceq "$expected" -and $text.GetAttribute('expandable') -cne 'true') "ADMX: $($definition.Name) is a text of at most $expected characters (REG_SZ)"
		}
	}
}
$stringIds = @([regex]::Matches($admxText, '\$\(string\.([A-Za-z0-9_]+)\)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$presentationIds = @([regex]::Matches($admxText, '\$\(presentation\.([A-Za-z0-9_]+)\)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$elementIds = @($admx.SelectNodes('//p:elements/*', $ns) | ForEach-Object { $_.GetAttribute('id') } | Sort-Object)
foreach ($language in 'en-US', 'de-DE') {
	$admlPath = Join-Path $policyFolder "$language\SelfX.adml"
	$adml = Read-TestXml $admlPath
	$nsl = New-Object System.Xml.XmlNamespaceManager($adml.NameTable)
	$nsl.AddNamespace('p', 'http://schemas.microsoft.com/GroupPolicy/2006/07/PolicyDefinitions')
	$strings = @($adml.SelectNodes('//p:stringTable/p:string', $nsl) | ForEach-Object { $_.GetAttribute('id') } | Sort-Object)
	Assert-True (($strings -join ',') -ceq ($stringIds -join ',')) "ADML $($language): exactly the strings of the ADMX"
	Assert-True (@($adml.SelectNodes('//p:stringTable/p:string', $nsl) | Where-Object { -not $_.InnerText.Trim() }).Count -eq 0) "ADML $($language): no empty string"
	$presentations = @($adml.SelectNodes('//p:presentationTable/p:presentation', $nsl) | ForEach-Object { $_.GetAttribute('id') } | Sort-Object)
	Assert-True (($presentations -join ',') -ceq ($presentationIds -join ',')) "ADML $($language): exactly the presentations of the ADMX"
	$refIds = @($adml.SelectNodes('//p:presentationTable/p:presentation/*', $nsl) | ForEach-Object { $_.GetAttribute('refId') } | Sort-Object)
	Assert-True (($refIds -join ',') -ceq ($elementIds -join ',')) "ADML $($language): every element of the ADMX has one field"
	Assert-True ([IO.File]::ReadAllText($admlPath) -cnotmatch '(?i)<\s*comboBox') "ADML $($language): no combo box"
}
# R4-R2 (1): number fields. Without defaultValue the editor offers 1 (schema default), which is a valid log retention of one day.
# Every decimalTextBox has defaultValue = the value of the delivered Tool_Config.xml, inside the range of the decimal element of the
# ADMX, the same in both languages. Text fields and lists have no default on purpose: a required field is filled in deliberately.
$admlDefaults = @{}
foreach ($language in 'en-US', 'de-DE') {
	$admlDoc = Read-TestXml (Join-Path $policyFolder "$language\SelfX.adml")
	$nsd = New-Object System.Xml.XmlNamespaceManager($admlDoc.NameTable)
	$nsd.AddNamespace('p', 'http://schemas.microsoft.com/GroupPolicy/2006/07/PolicyDefinitions')
	foreach ($box in @($admlDoc.SelectNodes('//p:decimalTextBox', $nsd))) {
		$ref = $box.GetAttribute('refId')
		$decimal = $admx.SelectSingleNode("//p:elements/p:decimal[@id='$ref']", $ns)
		$fileValue = "$($tool.SelectSingleNode("/GUI_Config/$ref").InnerText)".Trim()
		$default = $box.GetAttribute('defaultValue')
		$admlDefaults["$language|$ref"] = $default
		Assert-True ($box.HasAttribute('defaultValue') -and $default -ceq $fileValue -and $null -ne $decimal -and [int64]$default -ge [int64]$decimal.GetAttribute('minValue') -and [int64]$default -le [int64]$decimal.GetAttribute('maxValue')) "ADML $($language): $ref offers the value of the package ($fileValue) when it is enabled (got '$default')"
	}
	Assert-True (@($admlDoc.SelectNodes('//p:textBox/p:defaultValue | //p:dropdownList[@defaultItem]', $nsd)).Count -eq 0) "ADML $($language): text fields and lists have no default (a required field is filled in deliberately)"
}
foreach ($ref in @($admlDefaults.Keys | ForEach-Object { ($_ -split '\|')[1] } | Sort-Object -Unique)) {
	Assert-True ($admlDefaults["en-US|$ref"] -ceq $admlDefaults["de-DE|$ref"]) "ADML: $ref has the same default in en-US and de-DE"
}
Assert-True ($admlDefaults.Count -eq 8) "ADML: four number fields in each language ($($admlDefaults.Count))"
# R4-R2 (5): a help text names another policy by its display name (as the editor shows it), the value name may follow in brackets; a
# help text of a text, number or choice field says that disabled or not configured keeps the value of the package.
$policyNames = @($names) + 'BlockedActions'
$tailText = @{ 'en-US' = 'Disabled or not configured: the value of the package applies.'; 'de-DE' = 'Deaktiviert oder nicht konfiguriert: Es gilt der Wert des Pakets.' }
foreach ($language in 'en-US', 'de-DE') {
	$admlDoc = Read-TestXml (Join-Path $policyFolder "$language\SelfX.adml")
	$nsd = New-Object System.Xml.XmlNamespaceManager($admlDoc.NameTable)
	$nsd.AddNamespace('p', 'http://schemas.microsoft.com/GroupPolicy/2006/07/PolicyDefinitions')
	$display = @{}
	foreach ($string in @($admlDoc.SelectNodes('//p:stringTable/p:string', $nsd))) { $display[$string.GetAttribute('id')] = $string.InnerText }
	$bare = New-Object System.Collections.Generic.List[string]
	foreach ($id in @($display.Keys | Where-Object { $_ -like '*_Help' })) {
		$text = $display[$id]
		foreach ($name in $policyNames) {
			foreach ($match in [regex]::Matches($text, '(?<![A-Za-z0-9_])' + [regex]::Escape($name) + '(?![A-Za-z0-9_])')) {
				$before = $text.Substring(0, $match.Index)
				$shown = [regex]::Escape($display[$name])
				if ($before -cnotmatch ($shown + "['\u201C] \($")) { $bare.Add("$id names $name") }
			}
		}
	}
	Assert-True ($bare.Count -eq 0) "ADML $($language): a help text names another policy by its display name before the value name ($($bare -join '; '))"
	$missingTail = @($definitions | Where-Object { $_.Kind -ne 'Bool' } | ForEach-Object { $_.Name } | Where-Object { -not $display["$($_)_Help"].Contains($tailText[$language]) })
	Assert-True ($missingTail.Count -eq 0) "ADML $($language): every text, number and choice field says what disabled or not configured does ($($missingTail -join ', '))"
}
# R4-R2 (BitLocker on the device): a check switched off by the policy or Health_Config.xml leaves the status cache at once, in the window and
# in the status icon; the rule is that of HealthStatus.ps1 (only exactly one element with exactly "false" is off).
. (Join-Path $sources 'SystemInfo.ps1')
$hasSwitch = [bool](Get-Command Get-SelfXHealthSwitchedOff -ErrorAction SilentlyContinue) -and [bool](Get-Command Remove-SelfXSwitchedOffHealthRows -ErrorAction SilentlyContinue)
Assert-True $hasSwitch 'R4-R2: Get-SelfXHealthSwitchedOff and Remove-SelfXSwitchedOffHealthRows exist'
if ($hasSwitch) {
	$switchRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXPolicySwitch-' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path $switchRoot | Out-Null
	try {
		$switchFile = Join-Path $switchRoot 'Health_Config.xml'
		$writeHealth = { param([string]$Body) [IO.File]::WriteAllText($switchFile, "<HealthConfig>$Body<Applications /></HealthConfig>") }
		& $writeHealth ''
		Assert-True (@(Get-SelfXHealthSwitchedOff -Path $switchFile).Count -eq 0) 'R4-R2: nothing switched off without elements'
		Assert-True ((@(Get-SelfXHealthSwitchedOff -Path $switchFile -Policy (New-TestPolicy @{ Health_BitLocker = $false })) -join ',') -ceq 'BitLocker') 'R4-R2: the policy switches BitLocker off'
		Assert-True ((@(Get-SelfXHealthSwitchedOff -Path $switchFile -Policy (New-TestPolicy @{ Health_IME = $false; Health_Defender = $false })) -join ',') -ceq 'IME,Defender') 'R4-R2: the policy switches IME and Defender off'
		& $writeHealth '<BitLocker Enabled="false" /><Defender Enabled="False" /><IME Enabled="false" /><IME Enabled="false" />'
		Assert-True ((@(Get-SelfXHealthSwitchedOff -Path $switchFile) -join ',') -ceq 'BitLocker') 'R4-R2: the file switches off with exactly "false" only; a doubled element stays on'
		Assert-True (@(Get-SelfXHealthSwitchedOff -Path $switchFile -Policy (New-TestPolicy @{ Health_BitLocker = $true })).Count -eq 0) 'R4-R2: the policy switches a check on again before the file'
		[IO.File]::WriteAllText($switchFile, '<?xml version="1.0"?><!DOCTYPE HealthConfig [<!ENTITY x "y">]><HealthConfig><BitLocker Enabled="false" /></HealthConfig>')
		Assert-True (@(Get-SelfXHealthSwitchedOff -Path $switchFile).Count -eq 0) 'R4-R2: a file with a DTD is not read (every row stays)'
		Assert-True (@(Get-SelfXHealthSwitchedOff -Path (Join-Path $switchRoot 'Missing.xml')).Count -eq 0) 'R4-R2: a missing file switches nothing off'
		$rows = @([pscustomobject]@{ Id = 'BitLocker'; Name = 'C:' }, [pscustomobject]@{ Id = 'BitLocker'; Name = 'D:' }, [pscustomobject]@{ Id = 'IME'; Name = '' }, [pscustomobject]@{ Id = 'Disk'; Name = 'C:' }, [pscustomobject]@{ Id = 'Custom'; Name = 'BitLocker' })
		Assert-True ((@(Remove-SelfXSwitchedOffHealthRows -Results $rows -SwitchedOff @('BitLocker')) | ForEach-Object { $_.Id }) -join ',' -ceq 'IME,Disk,Custom') 'R4-R2: only the rows of the switched-off check are dropped'
		& $writeHealth '<SecureBoot Enabled="false" />'
		Assert-True ((@(Get-SelfXHealthSwitchedOff -Path $switchFile) -join ',') -ceq 'SecureBoot') 'The file switches SecureBoot off'
		Assert-True (@(Get-SelfXHealthSwitchedOff -Path $switchFile -Policy (New-TestPolicy @{ Health_SecureBoot = $true })).Count -eq 0) 'The policy Health_SecureBoot = 1 switches the check on before the file'
		& $writeHealth '<SecureBoot Enabled="true" />'
		Assert-True ((@(Get-SelfXHealthSwitchedOff -Path $switchFile -Policy (New-TestPolicy @{ Health_SecureBoot = $false })) -join ',') -ceq 'SecureBoot') 'The policy Health_SecureBoot = 0 switches the check off before the file'
		Assert-True (@(Remove-SelfXSwitchedOffHealthRows -Results @([pscustomobject]@{ Id = 'SecureBoot'; Name = '' }) -SwitchedOff @('SecureBoot')).Count -eq 0) 'The row SecureBoot of an older status cache is dropped'
		Assert-True (@(Remove-SelfXSwitchedOffHealthRows -Results $rows -SwitchedOff @('Disk', 'Custom', 'bitlocker')).Count -eq 5) 'R4-R2: no other check and no other spelling can be dropped'
	} finally {
		Remove-Item -LiteralPath $switchRoot -Recurse -Force -ErrorAction SilentlyContinue
	}
}
$guiText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
$trayText = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
$infoText = [IO.File]::ReadAllText((Join-Path $sources 'SystemInfo.ps1'))
Assert-True ($guiText.Contains(".AddParameter('SwitchedOff', [string[]]`$Global:SelfX_HealthSwitchedOff)") -and $trayText.Contains(".AddParameter('SwitchedOff', [string[]]`$Global:Tray_HealthSwitchedOff)")) 'R4-R2: window and status icon pass the switched-off checks to the status job'
Assert-True ($infoText.Contains('Remove-SelfXSwitchedOffHealthRows -Results @($status.Results) -SwitchedOff $SwitchedOff')) 'R4-R2: the rows of the status cache are filtered before they are shown or counted'

Assert-True ((Get-Item -LiteralPath $admxPath).Length -lt 1MB -and (Get-Item -LiteralPath (Join-Path $policyFolder 'en-US\SelfX.adml')).Length -lt 1MB) 'ADMX: below the limit of 1 MB of the Intune import'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
