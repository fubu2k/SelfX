<#
.SYNOPSIS
    Diagnostic payload for the on-premises AI interface (schema 1 of selfx_analyze_v1): one ordered object built from
    the facts that SelfX already collects for Copilot Chat, the device status rows, the user's own SelfX log and the
    visible action catalogue. Building blocks only: nothing is sent, no network is used.

.DESCRIPTION
    New-SelfXDiagnosticPayload returns an ordered object with the fields of docs\schemas\selfx_analyze_v1.input.json:
    schemaVersion, requestId, client, dataMode, identity, problem, device (optional blocks), history and catalog.
    Only fields of the positive list reach the object; every value is checked against a fixed list, a number range or
    a pattern, everything else is left out.

    Data modes:
      - Pseudonymized: every text runs through ConvertTo-SelfXCopilotText (CopilotPrompt.ps1), the same cleaning as
        the Copilot Chat hand-over: names, addresses, IDs, host names and user folders become placeholders.
        identity is null.
      - Identified: only the fields named in -IdentifiedFields are sent in plain text (identity, the host names of
        the network targets with TargetHostnames, the description with FreeTextUnmasked). All other texts are
        pseudonymized as above.
      In both modes secrets are removed (Remove-SelfXSecretValues, Remove-SelfXLongTokens in CopilotPrompt.ps1),
    control and direction characters are removed, every text has a length limit and the whole object is at most
    16 KB as UTF-8 JSON (details and the description are shortened first; if it still does not fit, an error).
    The same input can be built in both modes (the user may switch from Identified to Pseudonymized per request).

    Device blocks (-DeviceBlocks): windows, uptimeDays, disks, health, security, network, apps, updates. Only the
    named blocks are built; an empty list leaves out the device object. The values come from the facts table of
    Get-SelfXCopilotFacts and the device status rows of the window (fixed fields and the fixed key=value parts of the
    Defender, BitLocker and compliance details). Firewall, Secure Boot and TPM are Off only when the compliance check
    names them as not met, otherwise Unknown; no new query of the device is made for them.

    History: the window writes one line with fixed fields when a catalogue action ends (Write-SelfXActionRecord,
    "ACTION-RESULT v1 sid=... id=... result=... exit=... origin=..."). Read-SelfXActionRecords reads only these lines
    from the log folder of the signed-in user (SelfX_<date>.log, last 7 days) and only lines with the SID of this
    user. No free text of the log is used. healthIssues come from the device status rows (status cache of the
    service) that are not OK, with the time of the collection.

.NOTES
    Name    : DiagnosticPayload.ps1
    Package : SelfX Service
    Context : GUI helper (signed-in user), functions only; dot-sourced after CopilotPrompt.ps1 and CopilotFacts.ps1
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version: payload of schema 1 (Pseudonymized / Identified), device blocks, history from fixed log lines, offered actions, JSON with fixed order
    3.1.0    2026-11-28  fubu2k               A proxy address with '@' (user name or password in it) is not sent with Identified
#>

# Fixed lists of the contract (concept 5.2 and 6.1). Nothing outside these lists is accepted.
$Script:SelfXDiagnosticIdentifiedFieldNames = @('ComputerName', 'UserPrincipalName', 'EntraDeviceId', 'IntuneDeviceId', 'SerialNumber',
	'NetworkAddresses', 'TargetHostnames', 'ProxyAddress', 'FreeTextUnmasked')
$Script:SelfXDiagnosticDeviceBlockNames = @('windows', 'uptimeDays', 'disks', 'health', 'security', 'network', 'apps', 'updates')
# Limits of the payload.
$Script:SelfXDiagnosticMaxBytes = 16384
$Script:SelfXDiagnosticMaxOffered = 100
$Script:SelfXDiagnosticMaxHistory = 10
$Script:SelfXDiagnosticMaxHealthIssues = 5
$Script:SelfXDiagnosticHistoryMinutes = 10080
# Log lines of the action history are read only from files up to this size.
$Script:SelfXDiagnosticMaxLogBytes = 10MB
$Script:SelfXDiagnosticIdPattern = '^[A-Za-z0-9_.-]{1,64}$'
$Script:SelfXDiagnosticGuidPattern = '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
# Line written when a catalogue action ends (fixed fields only; the reader accepts nothing else).
$Script:SelfXActionRecordPattern = '^(?<time>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3}) \| (?:Info|Warning|Error) *\| *\d{1,10} \| ACTION-RESULT v1 sid=(?<sid>S-1-[0-9]{1,3}(?:-[0-9]{1,10}){1,15}) id=(?<id>[A-Za-z0-9_.-]{1,64}) result=(?<result>Success|Failed|Cancelled) exit=(?<exit>-?[0-9]{1,10}|-) origin=(?<origin>User|AiSuggestion)$'

function ConvertTo-SelfXDiagnosticPlainText {
	<#
	.SYNOPSIS
	    Text that is sent without pseudonymization (Identified fields): one line, no control or direction characters,
	    secrets removed, limited length.
	#>
	param($Value, [int]$MaxLength = 200)
	if ($null -eq $Value) { return '' }
	$text = "$Value"
	if ($text.Length -gt ($MaxLength * 4)) { $text = $text.Substring(0, $MaxLength * 4) }
	$text = [regex]::Replace($text, '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]+', ' ')
	$text = Remove-SelfXSecretValues $text
	$text = [regex]::Replace($text, '\s+', ' ').Trim()
	$text = Remove-SelfXLongTokens $text
	if ($text.Length -gt $MaxLength) { $text = $text.Substring(0, $MaxLength).TrimEnd() }
	return $text
}

function ConvertTo-SelfXDiagnosticCleanText {
	<#
	.SYNOPSIS
	    Pseudonymized text: the cleaning of the Copilot Chat hand-over (ConvertTo-SelfXCopilotText, with the secret
	    filter), after the C1 control and direction characters that the schema does not allow are removed.
	#>
	param($Value, [int]$MaxLength = 200, [hashtable]$Context = @{}, [hashtable]$Map)
	if ($null -eq $Value) { return '' }
	$text = [regex]::Replace("$Value", '[\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]+', ' ')
	return (ConvertTo-SelfXCopilotText -Value $text -MaxLength $MaxLength -Context $Context -Map $Map)
}

function Get-SelfXDiagnosticProperty {
	# Value of a key of a hashtable or a property of an object; $null when it is missing.
	param($Object, [string]$Name)
	if ($null -eq $Object) { return $null }
	if ($Object -is [System.Collections.IDictionary]) {
		if ($Object.Contains($Name)) { return $Object[$Name] }
		return $null
	}
	$property = $Object.PSObject.Properties[$Name]
	if ($property) { return $property.Value }
	return $null
}

function ConvertTo-SelfXDiagnosticInt {
	# Whole number in a range, or $null.
	param($Value, [long]$Minimum, [long]$Maximum)
	if ($null -eq $Value -or $Value -is [bool]) { return $null }
	$number = 0.0
	if (-not [double]::TryParse("$Value", [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) { return $null }
	if ([double]::IsNaN($number) -or [double]::IsInfinity($number)) { return $null }
	$number = [math]::Floor($number)
	if ($number -lt $Minimum -or $number -gt $Maximum) { return $null }
	return [long]$number
}

function Get-SelfXOfferedActionIds {
	<#
	.SYNOPSIS
	    IDs of the actions that the window shows to this user on this device (the lists after the filters of the
	    window: link setting, DomainJoined, TerminalServer classification). Unique, valid IDs only, at most 100.
	    OtherSessions = Block does not hide an action in the window (the service checks it when the action starts),
	    so it does not remove it here either.
	#>
	param([object[]]$Actions = @())
	$ids = New-Object System.Collections.Generic.List[string]
	foreach ($action in @($Actions)) {
		$id = "$(Get-SelfXDiagnosticProperty $action 'Id')"
		if ($id -cnotmatch $Script:SelfXDiagnosticIdPattern) { continue }
		if ($ids.Contains($id)) { continue }
		$ids.Add($id)
		if ($ids.Count -ge $Script:SelfXDiagnosticMaxOffered) { break }
	}
	return $ids.ToArray()
}

function ConvertTo-SelfXActionRecordResult {
	# Result of a finished action for the history: Success, Failed (ran and failed, or could not run to the end) or
	# Cancelled (did not start: busy, other sessions, refused by the service, not needed).
	param([string]$Status)
	switch ("$Status") {
		'Success' { return 'Success' }
		'Failed' { return 'Failed' }
		'Timeout' { return 'Failed' }
		'Error' { return 'Failed' }
		default { return 'Cancelled' }
	}
}

function Write-SelfXActionRecord {
	<#
	.SYNOPSIS
	    Writes the fixed history line of a finished catalogue action into the log of the signed-in user
	    (SelfXLog.ps1). Only the action ID, the result, the exit code, the origin and the SID of the user; no name, no
	    message, no path. Invalid values write nothing.
	#>
	param(
		[string]$ActionId,
		[ValidateSet('Success', 'Failed', 'Cancelled')][string]$Result,
		$ExitCode = $null,
		[ValidateSet('User', 'AiSuggestion')][string]$Origin = 'User'
	)
	if ("$ActionId" -cnotmatch $Script:SelfXDiagnosticIdPattern) { return }
	if (-not (Get-Command -Name Write-SelfXLog -CommandType Function -ErrorAction SilentlyContinue)) { return }
	$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$exit = ConvertTo-SelfXDiagnosticInt $ExitCode -2147483648 4294967295
	$exitText = '-'
	if ($null -ne $exit) { $exitText = $exit.ToString([Globalization.CultureInfo]::InvariantCulture) }
	Write-SelfXLog ('ACTION-RESULT v1 sid={0} id={1} result={2} exit={3} origin={4}' -f $sid, $ActionId, $Result, $exitText, $Origin)
}

function Read-SelfXActionRecords {
	<#
	.SYNOPSIS
	    Reads the history lines (Write-SelfXActionRecord) of the last 7 days from the log folder of the signed-in user.
	    Only files SelfX_<yyyy-MM-dd>.log that are no links and at most 10 MB, only lines of the fixed pattern and only
	    lines with the given SID. Returns ActionId, Result, ExitCode, Origin and MinutesAgo, newest first.
	#>
	param(
		[string]$LogFolder = '',
		[string]$Sid = '',
		[datetime]$Now = [datetime]::Now
	)
	$records = New-Object System.Collections.Generic.List[object]
	if (-not $Sid) { $Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
	if (-not $LogFolder -and (Get-Command -Name Get-SelfXLogPath -CommandType Function -ErrorAction SilentlyContinue)) {
		$current = Get-SelfXLogPath
		if ($current) { $LogFolder = Split-Path -Parent $current }
	}
	if (-not $LogFolder) { return $records.ToArray() }
	try {
		$folder = Get-Item -LiteralPath $LogFolder -Force -ErrorAction Stop
		if (-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $records.ToArray() }
		$oldest = $Now.Date.AddDays(-7)
		foreach ($file in @(Get-ChildItem -LiteralPath $LogFolder -File -Force -ErrorAction Stop)) {
			$nameMatch = [regex]::Match($file.Name, '^SelfX_(\d{4}-\d{2}-\d{2})\.log$')
			if (-not $nameMatch.Success) { continue }
			$day = [datetime]::MinValue
			if (-not [datetime]::TryParseExact($nameMatch.Groups[1].Value, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$day)) { continue }
			if ($day -lt $oldest -or $day -gt $Now.Date) { continue }
			if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
			if ($file.Length -gt $Script:SelfXDiagnosticMaxLogBytes) { continue }
			$lines = @()
			try {
				# The window appends to today's file while it is read.
				$stream = [IO.FileStream]::new($file.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
				try {
					$reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8, $true)
					try { $lines = $reader.ReadToEnd() -split "`r?`n" } finally { $reader.Dispose() }
				} finally { $stream.Dispose() }
			} catch { continue }
			foreach ($line in $lines) {
				if ($line.Length -gt 400 -or $line -notmatch 'ACTION-RESULT v1 ') { continue }
				$match = [regex]::Match($line, $Script:SelfXActionRecordPattern)
				if (-not $match.Success) { continue }
				# Only lines of this user (a copied or edited file of another user is ignored).
				if ($match.Groups['sid'].Value -cne $Sid) { continue }
				$time = [datetime]::MinValue
				if (-not [datetime]::TryParseExact($match.Groups['time'].Value, 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeLocal, [ref]$time)) { continue }
				$minutes = [math]::Floor(($Now - $time).TotalMinutes)
				if ($minutes -lt 0 -or $minutes -gt $Script:SelfXDiagnosticHistoryMinutes) { continue }
				$exit = $null
				if ($match.Groups['exit'].Value -ne '-') { $exit = ConvertTo-SelfXDiagnosticInt $match.Groups['exit'].Value -2147483648 4294967295 }
				$records.Add([pscustomobject]@{
					ActionId = $match.Groups['id'].Value; Result = $match.Groups['result'].Value; ExitCode = $exit
					Origin = $match.Groups['origin'].Value; MinutesAgo = [int]$minutes; Time = $time
				})
			}
		}
	} catch {
		return @()
	}
	return @($records.ToArray() | Sort-Object -Property Time -Descending)
}

function Get-SelfXRecentActions {
	<#
	.SYNOPSIS
	    Up to 10 SelfX actions of the last 7 days of this user, newest first, with the name from the local catalogue
	    (for the list "what you already tried" and for history.actions). An ID that the catalogue of this device does
	    not list is left out, so no text from the log is ever shown.
	.PARAMETER Actions
	    Catalogue actions of the window (objects with Id and Name).
	.PARAMETER Records
	    Records of Read-SelfXActionRecords; read from the log folder of the user when not given.
	#>
	param(
		[object[]]$Actions = @(),
		[object[]]$Records = $null,
		[string]$LogFolder = '',
		[string]$Sid = '',
		[datetime]$Now = [datetime]::Now
	)
	if ($null -eq $Records) { $Records = @(Read-SelfXActionRecords -LogFolder $LogFolder -Sid $Sid -Now $Now) }
	$names = @{}
	foreach ($action in @($Actions)) {
		$id = "$(Get-SelfXDiagnosticProperty $action 'Id')"
		if ($id -cmatch $Script:SelfXDiagnosticIdPattern -and -not $names.ContainsKey($id)) { $names[$id] = "$(Get-SelfXDiagnosticProperty $action 'Name')" }
	}
	$result = New-Object System.Collections.Generic.List[object]
	foreach ($record in @($Records | Sort-Object -Property MinutesAgo)) {
		if ($null -eq $record) { continue }
		$id = "$($record.ActionId)"
		if (-not $names.ContainsKey($id)) { continue }
		if ("$($record.Result)" -cnotin @('Success', 'Failed', 'Cancelled')) { continue }
		$minutes = ConvertTo-SelfXDiagnosticInt $record.MinutesAgo 0 $Script:SelfXDiagnosticHistoryMinutes
		if ($null -eq $minutes) { continue }
		$origin = 'User'
		if ("$($record.Origin)" -ceq 'AiSuggestion') { $origin = 'AiSuggestion' }
		$result.Add([pscustomobject]@{
			ActionId = $id; Name = $names[$id]; Result = "$($record.Result)"
			ExitCode = (ConvertTo-SelfXDiagnosticInt $record.ExitCode -2147483648 4294967295); MinutesAgo = [int]$minutes; Origin = $origin
		})
		if ($result.Count -ge $Script:SelfXDiagnosticMaxHistory) { break }
	}
	return $result.ToArray()
}

function Get-SelfXDiagnosticIdentity {
	<#
	.SYNOPSIS
	    Reads the plain values for the Identified mode, only for the fields given (no field = nothing is read). The
	    sources are those of the system information page: computer name, whoami /upn, Win32_BIOS, dsregcmd /status
	    (Get-SelfXDsregStatus of SystemInfo.ps1), Win32_NetworkAdapterConfiguration and the proxy setting of the user.
	    IntuneDeviceId and TargetHostnames are not read by SelfX today and stay empty.
	#>
	param([string[]]$Fields = @())
	$identity = @{}
	$read = {
		param([scriptblock]$Block)
		try { & $Block } catch { $null }
	}
	if ($Fields -contains 'ComputerName') { $identity.ComputerName = "$env:COMPUTERNAME" }
	if ($Fields -contains 'UserPrincipalName') {
		$upn = & $read { & "$env:SystemRoot\System32\whoami.exe" /upn 2>$null }
		if ("$upn" -match '@') { $identity.UserPrincipalName = "$upn".Trim() }
	}
	if ($Fields -contains 'SerialNumber') { $identity.SerialNumber = "$(& $read { (Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop).SerialNumber })".Trim() }
	if ($Fields -contains 'EntraDeviceId' -and (Get-Command -Name Get-SelfXDsregStatus -CommandType Function -ErrorAction SilentlyContinue)) {
		$dsreg = & $read { Get-SelfXDsregStatus }
		if ($dsreg -and $dsreg['DeviceId']) { $identity.EntraDeviceId = "$($dsreg['DeviceId'])" }
	}
	if ($Fields -contains 'NetworkAddresses') {
		$nics = @(& $read { Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction Stop })
		$identity.NetworkAddresses = @{
			Addresses = @($nics | ForEach-Object { $_.IPAddress } | Where-Object { $_ -and "$_" -notmatch '^fe80' } | Sort-Object -Unique)
			Gateways = @($nics | ForEach-Object { $_.DefaultIPGateway } | Where-Object { $_ } | Sort-Object -Unique)
			DnsServers = @($nics | ForEach-Object { $_.DNSServerSearchOrder } | Where-Object { $_ } | Select-Object -Unique)
		}
	}
	if ($Fields -contains 'ProxyAddress') {
		$proxy = & $read { Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop }
		if ($proxy -and "$($proxy.ProxyEnable)" -eq '1' -and "$($proxy.ProxyServer)") { $identity.ProxyAddress = "$($proxy.ProxyServer)" }
	}
	return $identity
}

function Get-SelfXDiagnosticAddressList {
	# Valid IP addresses only (IPv4 or IPv6, no zone), unique, at most $Maximum.
	param($Values, [int]$Maximum)
	$list = New-Object System.Collections.Generic.List[string]
	foreach ($value in @($Values)) {
		$text = "$value".Trim()
		if ($text -notmatch '^[0-9A-Fa-f:.]{2,45}$') { continue }
		$address = $null
		if (-not [Net.IPAddress]::TryParse($text, [ref]$address)) { continue }
		if ($list.Contains($text)) { continue }
		$list.Add($text)
		if ($list.Count -ge $Maximum) { break }
	}
	return $list.ToArray()
}

function New-SelfXDiagnosticIdentityBlock {
	# identity for the Identified mode: the selected fields that have a valid value (schema patterns).
	param([hashtable]$Identity, [string[]]$Fields)
	$block = [ordered]@{}
	if ($null -eq $Identity) { $Identity = @{} }
	if ($Fields -contains 'ComputerName') {
		$value = "$($Identity.ComputerName)".Trim()
		if ($value -match '^[A-Za-z0-9-]{1,63}$') { $block.computerName = $value }
	}
	if ($Fields -contains 'UserPrincipalName') {
		$value = "$($Identity.UserPrincipalName)".Trim()
		if ($value.Length -le 256 -and $value -match '^[^@\s\x00-\x1F\x7F-\x9F]{1,64}@[A-Za-z0-9.-]{1,190}$') { $block.userPrincipalName = $value }
	}
	if ($Fields -contains 'EntraDeviceId') {
		$value = "$($Identity.EntraDeviceId)".Trim()
		if ($value -match $Script:SelfXDiagnosticGuidPattern) { $block.entraDeviceId = $value }
	}
	if ($Fields -contains 'IntuneDeviceId') {
		$value = "$($Identity.IntuneDeviceId)".Trim()
		if ($value -match $Script:SelfXDiagnosticGuidPattern) { $block.intuneDeviceId = $value }
	}
	if ($Fields -contains 'SerialNumber') {
		$value = "$($Identity.SerialNumber)".Trim()
		if ($value -match '^[A-Za-z0-9 ._/-]{1,64}$') { $block.serialNumber = $value }
	}
	if ($Fields -contains 'NetworkAddresses' -and $Identity.NetworkAddresses) {
		$source = $Identity.NetworkAddresses
		$addresses = [ordered]@{}
		$list = @(Get-SelfXDiagnosticAddressList (Get-SelfXDiagnosticProperty $source 'Addresses') 8)
		if ($list.Count) { $addresses.addresses = $list }
		$list = @(Get-SelfXDiagnosticAddressList (Get-SelfXDiagnosticProperty $source 'Gateways') 4)
		if ($list.Count) { $addresses.gateways = $list }
		$list = @(Get-SelfXDiagnosticAddressList (Get-SelfXDiagnosticProperty $source 'DnsServers') 8)
		if ($list.Count) { $addresses.dnsServers = $list }
		if ($addresses.Count) { $block.networkAddresses = $addresses }
	}
	if ($Fields -contains 'ProxyAddress') {
		# A proxy address with '@' can carry a user name and a password (http://user:pass@host): it is not sent.
		$value = ConvertTo-SelfXDiagnosticPlainText $Identity.ProxyAddress 300
		if ($value -match '^[^\s\x00-\x1F\x7F-\x9F@]{1,300}$') { $block.proxyAddress = $value }
	}
	return $block
}

function Get-SelfXDiagnosticHealthItem {
	# First device status row of a check (optionally with a name, e.g. the drive of a BitLocker row).
	param([object[]]$HealthItems, [string]$Id, [string]$Name = '')
	foreach ($item in @($HealthItems)) {
		if ($null -eq $item) { continue }
		if ("$(Get-SelfXDiagnosticProperty $item 'HealthId')" -cne $Id) { continue }
		if ($Name -and "$(Get-SelfXDiagnosticProperty $item 'HealthName')" -ne $Name) { continue }
		return $item
	}
	return $null
}

function ConvertTo-SelfXDiagnosticHealthStatus {
	param($Value)
	switch ("$Value".ToLowerInvariant()) {
		'ok' { return 'OK' }
		'pending' { return 'Pending' }
		'error' { return 'Error' }
		default { return 'Unknown' }
	}
}

function New-SelfXDiagnosticSecurityBlock {
	# Security states from the fixed fields of the device status rows only (no new query of the device).
	param([object[]]$HealthItems, [string]$SystemDrive = 'C:')
	$block = [ordered]@{ defender = 'Unknown' }
	$defender = Get-SelfXDiagnosticHealthItem $HealthItems 'Defender'
	if ($defender) {
		$detail = "$(Get-SelfXDiagnosticProperty $defender 'Detail')"
		if ($detail -match '(?:^|[;\s])Antivirus=(True|False)(?:;|$)') {
			$antivirus = $Matches[1]
			if ($detail -match '(?:^|[;\s])RealTime=(True|False)(?:;|$)') {
				$block.defender = $(if ($antivirus -eq 'True' -and $Matches[1] -eq 'True') { 'On' } else { 'Off' })
			}
		}
		if ($detail -match '(?:^|[;\s])SignatureAgeDays=([0-9]{1,4})(?:;|$)') {
			$age = ConvertTo-SelfXDiagnosticInt $Matches[1] 0 3650
			if ($null -ne $age) { $block.signatureAgeDays = [int]$age }
		}
	}
	$block.bitLocker = 'Unknown'
	$bitLocker = Get-SelfXDiagnosticHealthItem $HealthItems 'BitLocker' $SystemDrive
	if ($bitLocker -and "$(Get-SelfXDiagnosticProperty $bitLocker 'Detail')" -match 'Protection=(On|Off)(?:;|$)') { $block.bitLocker = $Matches[1] }
	# The compliance check names only the criteria that are not met; "not readable" stays Unknown.
	$compliance = "$(Get-SelfXDiagnosticProperty (Get-SelfXDiagnosticHealthItem $HealthItems 'Compliance') 'Detail')"
	$block.firewall = $(if ($compliance -match '\bFirewall \((?!not readable)') { 'Off' } else { 'Unknown' })
	$block.secureBoot = $(if ($compliance -match '\bSecure Boot \((?!not readable)') { 'Off' } else { 'Unknown' })
	$block.tpm = $(if ($compliance -match '\bTPM \((?!not readable)') { 'Off' } else { 'Unknown' })
	return $block
}

function New-SelfXDiagnosticDevice {
	# The device object with the requested blocks (limits of one attempt in $Limits).
	param(
		[string[]]$Blocks,
		[hashtable]$Facts,
		[object[]]$HealthItems,
		[bool]$IncludeAppNames,
		[bool]$PlainTargets,
		[hashtable]$Identity,
		[hashtable]$Limits,
		[hashtable]$Context,
		[hashtable]$Map,
		[string]$SystemDrive
	)
	$device = [ordered]@{}
	foreach ($name in $Script:SelfXDiagnosticDeviceBlockNames) {
		if ($Blocks -notcontains $name) { continue }
		switch ($name) {
			'windows' {
				$windows = [ordered]@{}
				$edition = "$($Facts.WindowsEdition)".Trim()
				if ($edition -match '^Windows(?:\s+Server)?\s+[0-9]{1,4}\s+(.+)$') { $edition = $Matches[1].Trim() }
				if ($edition -match '^[A-Za-z0-9 ]{1,40}$') { $windows.edition = $edition }
				if ("$($Facts.WindowsVersion)" -match '^[0-9]{2}H[12]$') { $windows.version = "$($Facts.WindowsVersion)" }
				if ("$($Facts.WindowsBuild)" -match '^[0-9]{5}(\.[0-9]{1,6})?$') { $windows.build = "$($Facts.WindowsBuild)" }
				if ($windows.Count) { $device.windows = $windows }
			}
			'uptimeDays' {
				$uptime = ConvertTo-SelfXDiagnosticInt $Facts.UptimeDays 0 100000
				if ($null -ne $uptime) { $device.uptimeDays = [int]$uptime }
			}
			'disks' {
				$disks = New-Object System.Collections.Generic.List[object]
				foreach ($disk in @($Facts.Disks)) {
					if ($null -eq $disk) { continue }
					$letter = [regex]::Match("$(Get-SelfXDiagnosticProperty $disk 'Drive')", '^([A-Za-z]):?$')
					if (-not $letter.Success) { continue }
					$entry = [ordered]@{ drive = $letter.Groups[1].Value.ToUpperInvariant() }
					$used = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $disk 'UsedPercent') 0 100
					if ($null -ne $used) { $entry.usedPercent = [int]$used }
					$free = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $disk 'FreeGB') 0 1000000
					if ($null -ne $free) { $entry.freeGb = [int]$free }
					$disks.Add($entry)
					if ($disks.Count -ge 26) { break }
				}
				if ($disks.Count) { $device.disks = $disks.ToArray() }
			}
			'health' {
				$rows = New-Object System.Collections.Generic.List[object]
				foreach ($item in @($HealthItems)) {
					if ($rows.Count -ge $Limits.HealthRows) { break }
					if ($null -eq $item) { continue }
					$check = "$(Get-SelfXDiagnosticProperty $item 'HealthId')"
					if ($check -cnotmatch $Script:SelfXDiagnosticIdPattern) { continue }
					$row = [ordered]@{ check = $check; status = (ConvertTo-SelfXDiagnosticHealthStatus (Get-SelfXDiagnosticProperty $item 'Status')) }
					# Without app names the details of the company apps row are left out (they name the apps), as for Copilot Chat.
					if ($Limits.Detail -gt 0 -and ($IncludeAppNames -or $check -ne 'Applications')) {
						$detail = ConvertTo-SelfXDiagnosticCleanText -Value (Get-SelfXDiagnosticProperty $item 'Detail') -MaxLength $Limits.Detail -Context $Context -Map $Map
						if ($detail) { $row.detail = $detail }
					}
					$rows.Add($row)
				}
				if ($rows.Count) { $device.health = $rows.ToArray() }
			}
			'security' {
				$device.security = New-SelfXDiagnosticSecurityBlock -HealthItems $HealthItems -SystemDrive $SystemDrive
			}
			'network' {
				$network = [ordered]@{}
				$kinds = @(@($Facts.Connection) | ForEach-Object { "$_" })
				if ($Facts.ContainsKey('Connection')) {
					$main = @($kinds | Where-Object { $_ -cin @('LAN', 'Wi-Fi', 'Mobile') } | Select-Object -First 1)
					if ($main.Count) { $network.connection = $main[0] }
					$network.vpn = [bool]($kinds -ccontains 'VPN')
				}
				if ($Facts.Internet -is [bool]) { $network.internet = [bool]$Facts.Internet }
				if ("$($Facts.Proxy)" -cin @('None', 'Manual', 'Script')) { $network.proxy = "$($Facts.Proxy)" }
				$targets = New-Object System.Collections.Generic.List[object]
				$hostNames = @()
				if ($PlainTargets -and $Identity) { $hostNames = @($Identity.TargetHostnames) }
				$index = 0
				foreach ($target in @($Facts.Targets) | Select-Object -First 5) {
					$index++
					if ($null -eq $target) { continue }
					$label = "Target $index"
					if ($hostNames.Count -ge $index) {
						$hostName = "$($hostNames[$index - 1])".Trim()
						if ($hostName.Length -le 253 -and $hostName -match '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*$') { $label = $hostName }
					}
					$entry = [ordered]@{ name = $label }
					$value = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $target 'DnsMs') 0 600000
					if ($null -ne $value) { $entry.dnsMs = [int]$value }
					$value = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $target 'ConnectMs') 0 600000
					if ($null -ne $value) { $entry.connectMs = [int]$value }
					$lost = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $target 'Lost') 0 1000
					$samples = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $target 'Samples') 1 1000
					if ($null -ne $lost -and $null -ne $samples) { $entry.lost = [int]$lost; $entry.samples = [int]$samples }
					$targets.Add($entry)
				}
				if ($targets.Count) { $network.targets = $targets.ToArray() }
				if ($network.Count) { $device.network = $network }
			}
			'apps' {
				$apps = New-Object System.Collections.Generic.List[object]
				$row = Get-SelfXDiagnosticHealthItem $HealthItems 'Applications'
				foreach ($app in @(Get-SelfXDiagnosticProperty $row 'Apps')) {
					if ($null -eq $app) { continue }
					$problem = "$(Get-SelfXDiagnosticProperty $app 'Problem')"
					$code = "$(Get-SelfXDiagnosticProperty $app 'Code')"
					if ($problem -eq 'Stalled') { $code = 'Stalled' }
					elseif ($code -notmatch '^(0x[0-9A-Fa-f]{1,8}|-?[0-9]{1,10})$') { continue }
					$entry = [ordered]@{}
					if ($IncludeAppNames -and $Limits.AppName -gt 0) {
						$appName = ConvertTo-SelfXDiagnosticCleanText -Value (Get-SelfXDiagnosticProperty $app 'Name') -MaxLength $Limits.AppName -Context $Context -Map $Map
						if ($appName) { $entry.name = $appName }
					}
					$entry.errorCode = $code
					$apps.Add($entry)
					if ($apps.Count -ge 20) { break }
				}
				if ($apps.Count) { $device.apps = $apps.ToArray() }
			}
			'updates' {
				$updates = [ordered]@{}
				$kbs = New-Object System.Collections.Generic.List[string]
				$sources = @(@($Facts.Updates) | ForEach-Object { "$_" })
				$updateRow = Get-SelfXDiagnosticHealthItem $HealthItems 'Updates'
				if ($updateRow) { $sources += @([regex]::Matches("$(Get-SelfXDiagnosticProperty $updateRow 'Detail')", '\bKB[0-9]{6,8}\b') | ForEach-Object { $_.Value }) }
				foreach ($kb in $sources) {
					$value = "$kb".ToUpperInvariant()
					if ($value -match '^KB[0-9]{6,8}$' -and -not $kbs.Contains($value)) { $kbs.Add($value) }
					if ($kbs.Count -ge 50) { break }
				}
				if ($kbs.Count) { $updates.pending = $kbs.ToArray() }
				$reboot = Get-SelfXDiagnosticHealthItem $HealthItems 'PendingReboot'
				$rebootStatus = ConvertTo-SelfXDiagnosticHealthStatus (Get-SelfXDiagnosticProperty $reboot 'Status')
				if ($reboot -and $rebootStatus -eq 'Error') { $updates.rebootPending = $true }
				elseif ($reboot -and $rebootStatus -eq 'OK') { $updates.rebootPending = $false }
				elseif ($Facts.Reboot -is [bool]) { $updates.rebootPending = [bool]$Facts.Reboot }
				elseif ($Facts.Reboot) { $updates.rebootPending = $true }
				if ($updates.Count) { $device.updates = $updates }
			}
		}
	}
	return $device
}

function New-SelfXDiagnosticHealthIssues {
	# Device status checks that are not OK (errors first), one entry per check, with the minutes since the collection.
	param([object[]]$HealthItems, $CollectedAt, [datetime]$NowUtc)
	$issues = New-Object System.Collections.Generic.List[object]
	if ($null -eq $CollectedAt) { return $issues.ToArray() }
	$collected = [datetime]::MinValue
	if ($CollectedAt -is [datetime]) { $collected = $CollectedAt.ToUniversalTime() }
	elseif (-not [datetime]::TryParse("$CollectedAt", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$collected)) { return $issues.ToArray() }
	$minutes = [math]::Floor(($NowUtc - $collected).TotalMinutes)
	if ($minutes -lt 0) { $minutes = 0 }
	if ($minutes -gt $Script:SelfXDiagnosticHistoryMinutes) { return $issues.ToArray() }
	$seen = @{}
	foreach ($wanted in @('Error', 'Pending', 'Unknown')) {
		foreach ($item in @($HealthItems)) {
			if ($null -eq $item) { continue }
			$check = "$(Get-SelfXDiagnosticProperty $item 'HealthId')"
			if ($check -cnotmatch $Script:SelfXDiagnosticIdPattern -or $seen.ContainsKey($check)) { continue }
			if ((ConvertTo-SelfXDiagnosticHealthStatus (Get-SelfXDiagnosticProperty $item 'Status')) -ne $wanted) { continue }
			$seen[$check] = $true
			$issues.Add([ordered]@{ check = $check; status = $wanted; minutesAgo = [int]$minutes })
			if ($issues.Count -ge $Script:SelfXDiagnosticMaxHealthIssues) { return $issues.ToArray() }
		}
	}
	return $issues.ToArray()
}

function ConvertTo-SelfXDiagnosticJson {
	<#
	.SYNOPSIS
	    JSON of the payload: compressed, keys in the fixed order of the ordered objects, no type information.
	    -AsUtf8Bytes returns the UTF-8 bytes without byte order mark.
	#>
	param([Parameter(Mandatory = $true)]$Payload, [switch]$AsUtf8Bytes)
	$json = ConvertTo-Json -InputObject $Payload -Depth 10 -Compress
	if ($AsUtf8Bytes) { return , ((New-Object Text.UTF8Encoding($false)).GetBytes($json)) }
	return $json
}

function New-SelfXDiagnosticPayload {
	<#
	.SYNOPSIS
	    Builds the arguments of selfx_analyze_v1 (schema 1) as an ordered object. Throws on invalid parameters and when
	    the payload does not fit into 16 KB.
	.PARAMETER DataMode
	    Pseudonymized (all texts with placeholders, identity null) or Identified (the fields of -IdentifiedFields in
	    plain text). dataMode in the object is this value.
	.PARAMETER IdentifiedFields
	    Fields of the fixed list (ComputerName, UserPrincipalName, EntraDeviceId, IntuneDeviceId, SerialNumber,
	    NetworkAddresses, TargetHostnames, ProxyAddress, FreeTextUnmasked). Used only with Identified.
	.PARAMETER DeviceBlocks
	    Blocks of device (windows, uptimeDays, disks, health, security, network, apps, updates). Default all; an empty
	    list leaves out device.
	.PARAMETER Facts
	    Facts table of Get-SelfXCopilotFacts (CopilotFacts.ps1).
	.PARAMETER HealthItems
	    Device status rows of the window (HealthId, HealthName, Status, Detail, Apps); HealthCollectedAt is their time.
	.PARAMETER Identity
	    Plain values for Identified (Get-SelfXDiagnosticIdentity); never used with Pseudonymized.
	.PARAMETER RecentActions
	    Output of Get-SelfXRecentActions.
	.PARAMETER OfferedActionIds
	    Output of Get-SelfXOfferedActionIds.
	#>
	param(
		[Parameter(Mandatory = $true)][ValidateSet('Pseudonymized', 'Identified')][string]$DataMode,
		[AllowEmptyCollection()][ValidateSet('ComputerName', 'UserPrincipalName', 'EntraDeviceId', 'IntuneDeviceId', 'SerialNumber',
			'NetworkAddresses', 'TargetHostnames', 'ProxyAddress', 'FreeTextUnmasked')][string[]]$IdentifiedFields = @(),
		[AllowEmptyString()][string]$Description = '',
		[Parameter(Mandatory = $true)][ValidateSet('Help', 'FailedAction', 'HealthCard')][string]$Trigger,
		[string]$FailedActionId = '',
		[AllowEmptyCollection()][ValidateSet('windows', 'uptimeDays', 'disks', 'health', 'security', 'network', 'apps', 'updates')][string[]]$DeviceBlocks = @('windows', 'uptimeDays', 'disks', 'health', 'security', 'network', 'apps', 'updates'),
		[hashtable]$Facts = @{},
		[object[]]$HealthItems = @(),
		$HealthCollectedAt = $null,
		[hashtable]$Context = @{},
		[hashtable]$Identity = @{},
		[object[]]$RecentActions = @(),
		[AllowEmptyCollection()][string[]]$OfferedActionIds = @(),
		[string]$CatalogVersion = '',
		[string]$SelfXVersion = '',
		[string]$Locale = 'en',
		[ValidateSet('User', 'Admin')][string]$Audience = 'User',
		[bool]$IncludeAppNames = $true,
		[string]$RequestId = '',
		[string]$SystemDrive = 'C:',
		[datetime]$NowUtc = [datetime]::UtcNow
	)
	# Canonical names (ValidateSet compares without case); the lists are matched case-sensitively below.
	$fields = @()
	foreach ($field in @($IdentifiedFields)) {
		$canonical = @($Script:SelfXDiagnosticIdentifiedFieldNames | Where-Object { $_ -eq $field })[0]
		if ($fields -notcontains $canonical) { $fields += $canonical }
	}
	$blocks = @()
	foreach ($block in @($DeviceBlocks)) {
		$canonical = @($Script:SelfXDiagnosticDeviceBlockNames | Where-Object { $_ -eq $block })[0]
		if ($blocks -notcontains $canonical) { $blocks += $canonical }
	}
	if ($Trigger -eq 'FailedAction' -and $FailedActionId -cnotmatch $Script:SelfXDiagnosticIdPattern) {
		throw [System.ArgumentException]::new('FailedActionId is required for the trigger FailedAction and must be a catalogue ID.')
	}
	if ($FailedActionId -and $FailedActionId -cnotmatch $Script:SelfXDiagnosticIdPattern) {
		throw [System.ArgumentException]::new('FailedActionId is not a catalogue ID.')
	}
	if ($RequestId -and $RequestId -notmatch $Script:SelfXDiagnosticGuidPattern) { throw [System.ArgumentException]::new('RequestId is not a GUID.') }
	if (-not $RequestId) { $RequestId = [guid]::NewGuid().ToString() }
	if ($null -eq $Facts) { $Facts = @{} }
	$identified = ($DataMode -eq 'Identified')
	if (-not $identified) { $fields = @() }
	$identityBlock = $null
	if ($identified) {
		$identityBlock = New-SelfXDiagnosticIdentityBlock -Identity $Identity -Fields $fields
		# The schema needs at least one value with Identified; without one the request is not built (fail closed).
		if (-not $identityBlock.Count) { throw [System.InvalidOperationException]::new('Identified needs at least one valid identity value.') }
	}

	$version = "$SelfXVersion"
	if ($version -notmatch '^[0-9]{1,4}(\.[0-9]{1,6}){1,3}$') { $version = '0.0.0' }
	$locale = "$Locale"
	if ($locale -cnotmatch '^[a-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$') { $locale = 'en' }
	$catalogVersion = "$CatalogVersion"
	if ($catalogVersion -notmatch '^[0-9]{1,4}(\.[0-9]{1,6}){1,3}$') { $catalogVersion = '0.0' }
	$offered = @(Get-SelfXOfferedActionIds -Actions @($OfferedActionIds | ForEach-Object { @{ Id = "$_" } }))

	# History: fixed fields only; IDs that this device does not offer are still history, the pattern is checked again.
	$historyActions = New-Object System.Collections.Generic.List[object]
	foreach ($record in @($RecentActions)) {
		if ($null -eq $record) { continue }
		$id = "$(Get-SelfXDiagnosticProperty $record 'ActionId')"
		$result = "$(Get-SelfXDiagnosticProperty $record 'Result')"
		$minutes = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $record 'MinutesAgo') 0 $Script:SelfXDiagnosticHistoryMinutes
		if ($id -cnotmatch $Script:SelfXDiagnosticIdPattern -or $result -cnotin @('Success', 'Failed', 'Cancelled') -or $null -eq $minutes) { continue }
		$entry = [ordered]@{ actionId = $id; result = $result }
		$exit = ConvertTo-SelfXDiagnosticInt (Get-SelfXDiagnosticProperty $record 'ExitCode') -2147483648 4294967295
		if ($null -ne $exit) { $entry.exitCode = $exit }
		$entry.minutesAgo = [int]$minutes
		$entry.origin = $(if ("$(Get-SelfXDiagnosticProperty $record 'Origin')" -ceq 'AiSuggestion') { 'AiSuggestion' } else { 'User' })
		$historyActions.Add($entry)
		if ($historyActions.Count -ge $Script:SelfXDiagnosticMaxHistory) { break }
	}
	$healthIssues = @(New-SelfXDiagnosticHealthIssues -HealthItems $HealthItems -CollectedAt $HealthCollectedAt -NowUtc $NowUtc)

	# Attempts: details, description and app names are shortened first, then fewer status rows.
	$attempts = @(
		@{ Detail = 300; Description = 2000; AppName = 120; HealthRows = 50 },
		@{ Detail = 120; Description = 1000; AppName = 60; HealthRows = 30 },
		@{ Detail = 0; Description = 500; AppName = 0; HealthRows = 20 },
		@{ Detail = 0; Description = 200; AppName = 0; HealthRows = 10 }
	)
	foreach ($limits in $attempts) {
		# One map per payload: the same host name gets the same placeholder everywhere in it.
		$map = @{}
		if ($identified -and $fields -contains 'FreeTextUnmasked') { $text = ConvertTo-SelfXDiagnosticPlainText $Description $limits.Description }
		else { $text = ConvertTo-SelfXDiagnosticCleanText -Value $Description -MaxLength $limits.Description -Context $Context -Map $map }

		$problem = [ordered]@{ trigger = $Trigger }
		if ($FailedActionId) { $problem.failedActionId = $FailedActionId }
		$problem.description = $text

		$payload = [ordered]@{
			schemaVersion = 1
			requestId = $RequestId
			client = [ordered]@{ product = 'SelfX'; version = $version; locale = $locale; audience = $Audience }
			dataMode = $DataMode
			identity = $identityBlock
			problem = $problem
		}
		if ($blocks.Count) {
			$payload.device = New-SelfXDiagnosticDevice -Blocks $blocks -Facts $Facts -HealthItems $HealthItems -IncludeAppNames $IncludeAppNames `
				-PlainTargets ($identified -and $fields -contains 'TargetHostnames') -Identity $Identity -Limits $limits -Context $Context -Map $map -SystemDrive $SystemDrive
		}
		$payload.history = [ordered]@{ actions = $historyActions.ToArray(); healthIssues = $healthIssues }
		$payload.catalog = [ordered]@{ version = $catalogVersion; offeredActionIds = $offered }

		$bytes = ConvertTo-SelfXDiagnosticJson -Payload $payload -AsUtf8Bytes
		if ($bytes.Length -le $Script:SelfXDiagnosticMaxBytes) { return $payload }
	}
	throw [System.InvalidOperationException]::new('The diagnostic payload exceeds 16 KB.')
}
