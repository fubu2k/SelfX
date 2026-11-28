<#
.SYNOPSIS
    Reads and checks Assist_Config.xml (on-premises AI interface) and decides, in one place, whether Copilot Chat and the
    AI help are available (functions only, no network, no dialog).

.DESCRIPTION
    Pure functions: they read the settings file (and nothing else), change nothing and send nothing. Dot-sourced by
    Self_X.ps1 and by the package wizard (tools\Wizard) to check the answers with the same rules.

    The on-premises AI interface is only for AI services in the own network. Every rule below (docs\Configuration.md)
    is a hard rule: one violation switches the whole function off (fail closed) and the reason
    is a short code without values (Url, Auth, EntraTenantId, ...), so the log never carries a secret or an address.

    Rules (Get-SelfXAssistPolicy):
      - XML without DTD and without resolving anything external, at most 64 KB; the root element is Assist_Config with
        SchemaVersion="1"; every setting is one element with text only, at most 2000 characters, at most once.
        An unknown element is a warning and is ignored. A missing element has its default value; an element that is
        there but empty is checked like any other value.
      - Assist_Enabled False (default) = off with the reason Disabled; the other values are then not checked.
      - Assist_Url: absolute https address, no user name or password, no query and no fragment, path without "..",
        at most 300 characters, port 443 or 1024 to 65535, the host is a plain DNS name (no IP address).
      - Assist_AllowedHosts: required, at most 5 exact host names (no wildcard), contains the host of Assist_Url.
      - Assist_Auth: EntraId and Kerberos, each at most once, the order is the order of the attempts. Negotiate, Ntlm,
        Basic, None, Adfs, an empty value or anything else = off. NTLM is never supported, AD FS is not supported.
      - EntraId needs Assist_EntraTenantId and Assist_EntraClientId (GUIDs, "common" is not allowed) and one
        Assist_EntraScope (api://<host>/<name> or https://<host>/<name>, not .default).
      - Assist_KerberosTargetName: empty = HTTP/<host of the address>, otherwise HTTP/<host> with a host of the list.
      - Assist_PinnedCaThumbprints: optional list (at most 10) of SHA-256 fingerprints (64 hex characters).
      - Assist_DataMode Pseudonymized (default) or Identified; Identified needs Assist_PrivacyNotice (20 to 500
        characters); Assist_IdentifiedFields only the names of the list below.
      - Numbers: Assist_TimeoutSeconds 10 to 180, Assist_MaxRequestsPerHour 1 to 60.
      - TerminalServer_Assist accepts only Off; any other value is Off with a warning.
    There is no setting that switches off the AI label or the source line of the answers (4.5 of the concept).

    Get-SelfXAiAvailability gives the answer for Copilot Chat and for the AI help from one place: Windows 11 (mode
    Client) follows the configuration; Windows Server (mode TerminalServer, or a mode that is not exactly Client) is
    always off with the reason TerminalServer.

.NOTES
    Name    : AssistPolicy.ps1
    Package : SelfX Service
    Context : User (window), functions only; also the package wizard on the build machine
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version: Get-SelfXAssistPolicy, Get-SelfXAiAvailability, Get-SelfXAiEntryMode
#>

$Script:SelfXAssistSchemaVersion = '1'
$Script:SelfXAssistMaxFileBytes = 65536
$Script:SelfXAssistMaxElementLength = 2000
# Every setting of Assist_Config.xml (the order of the file). Anything else is an unknown element.
$Script:SelfXAssistKnownElements = @('Assist_Enabled', 'Assist_DisplayName', 'Assist_Url', 'Assist_AllowedHosts', 'Assist_RequirePrivateNetwork',
	'Assist_Auth', 'Assist_EntraTenantId', 'Assist_EntraClientId', 'Assist_EntraScope', 'Assist_EntraInteractive', 'Assist_KerberosTargetName',
	'Assist_PinnedCaThumbprints', 'Assist_DataMode', 'Assist_IdentifiedFields', 'Assist_UserMayPseudonymize', 'Assist_PrivacyNotice',
	'Assist_Include_AppNames', 'Assist_ActionSuggestions', 'Assist_SendOutcome', 'Assist_TimeoutSeconds', 'Assist_MaxRequestsPerHour',
	'TerminalServer_Assist')
# Same names as DiagnosticPayload.ps1 (Test-AssistConfig.ps1 checks that both lists are equal).
$Script:SelfXAssistIdentifiedFieldNames = @('ComputerName', 'UserPrincipalName', 'EntraDeviceId', 'IntuneDeviceId', 'SerialNumber',
	'NetworkAddresses', 'TargetHostnames', 'ProxyAddress', 'FreeTextUnmasked')
$Script:SelfXAssistAuthNames = @('EntraId', 'Kerberos')
# A plain DNS name in lower case: labels of letters, digits and hyphens, no trailing dot, no wildcard.
$Script:SelfXAssistHostPattern = '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)*\z'
$Script:SelfXAssistGuidPattern = '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\z'

function Stop-SelfXAssistRule {
	# A rule is broken: the reason is the whole message (no value of the file). Caught by Get-SelfXAssistPolicy.
	param([Parameter(Mandatory = $true)][string]$Reason)
	throw [System.InvalidOperationException]::new("SelfXAssist:$Reason")
}

function ConvertTo-SelfXAssistBool {
	# 'True' or 'False' (case is ignored, as for the other settings of SelfX); anything else breaks the rule of the reason.
	param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string]$Reason)
	if ("$Text".Trim() -ieq 'True') { return $true }
	if ("$Text".Trim() -ieq 'False') { return $false }
	Stop-SelfXAssistRule $Reason
}

function ConvertTo-SelfXAssistInt {
	# A whole number written with digits only, in the range.
	param([AllowNull()][string]$Text, [int]$Min, [int]$Max, [Parameter(Mandatory = $true)][string]$Reason)
	$value = "$Text".Trim()
	if ($value -notmatch '^[0-9]{1,5}\z') { Stop-SelfXAssistRule $Reason }
	$number = [int]$value
	if ($number -lt $Min -or $number -gt $Max) { Stop-SelfXAssistRule $Reason }
	return $number
}

function Test-SelfXAssistHostName {
	# A plain DNS name (lower case or upper case letters): not an IP address, no wildcard, no port, no trailing dot.
	param([AllowNull()][string]$HostName)
	$text = "$HostName"
	if ($text.Length -lt 1 -or $text.Length -gt 253) { return $false }
	$address = $null
	if ([System.Net.IPAddress]::TryParse($text, [ref]$address)) { return $false }
	if ($text -match '(^|\.)[0-9]+\z') { return $false }
	return ($text.ToLowerInvariant() -cmatch $Script:SelfXAssistHostPattern)
}

function Get-SelfXAssistUrlHost {
	<#
	.SYNOPSIS
	    Checks Assist_Url and returns its host in lower case, or $null when a rule is broken: absolute https address, no
	    control characters, spaces, backslash, "?", "#" or "%2e", no user name or password, path without "..", at most 300
	    characters, port 443 or 1024 to 65535, the host is a plain DNS name (an IP address is not allowed).
	#>
	param([AllowNull()][string]$Url)
	$text = "$Url"
	if ($text.Length -lt 9 -or $text.Length -gt 300) { return $null }
	if ($text -match '[\x00-\x20\x7F\\<>"?#]') { return $null }
	if ($text -match '(?i)%2e') { return $null }
	if ($text -match '(^|/)\.\.(/|$)') { return $null }
	$uri = $null
	if (-not [Uri]::TryCreate($text, [UriKind]::Absolute, [ref]$uri)) { return $null }
	if ($uri.Scheme -cne 'https') { return $null }
	if ($uri.UserInfo -or $uri.Query -or $uri.Fragment) { return $null }
	if ($uri.Port -ne 443 -and ($uri.Port -lt 1024 -or $uri.Port -gt 65535)) { return $null }
	if ($uri.HostNameType -ne [UriHostNameType]::Dns) { return $null }
	$name = $uri.Host.ToLowerInvariant()
	if (-not (Test-SelfXAssistHostName $name)) { return $null }
	return $name
}

function Get-SelfXAssistList {
	# Comma separated list -> array of trimmed entries. An empty entry ("a,,b") or more than $MaxCount entries breaks the rule.
	param([AllowNull()][string]$Text, [int]$MaxCount, [Parameter(Mandatory = $true)][string]$Reason)
	$value = "$Text".Trim()
	if ($value -eq '') { return , @() }
	$items = @($value.Split(',') | ForEach-Object { $_.Trim() })
	if ($items.Count -gt $MaxCount) { Stop-SelfXAssistRule $Reason }
	foreach ($item in $items) { if ($item -eq '') { Stop-SelfXAssistRule $Reason } }
	return , $items
}

function Read-SelfXAssistXml {
	# Loads the settings text without DTD and without external resources. Throws when it is not well-formed XML.
	param([Parameter(Mandatory = $true)][string]$Text)
	$settings = New-Object System.Xml.XmlReaderSettings
	$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
	$settings.XmlResolver = $null
	$document = New-Object System.Xml.XmlDocument
	$document.XmlResolver = $null
	$reader = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($Text)), $settings)
	try { $document.Load($reader) } finally { $reader.Dispose() }
	return $document
}

function Get-SelfXAssistElementTable {
	# Root element -> hashtable name = text of the known elements. Unknown elements go to $Warnings (name only), a known element
	# twice or one with child elements breaks the rule 'Format'.
	param([Parameter(Mandatory = $true)][System.Xml.XmlElement]$Root, [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Warnings)
	$table = @{}
	foreach ($node in @($Root.ChildNodes)) {
		if ($node.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
		$name = [string]$node.LocalName
		if ($node.NamespaceURI -ne '') { Stop-SelfXAssistRule 'Format' }
		if ($Script:SelfXAssistKnownElements -cnotcontains $name) {
			$shown = ($name -replace '[^A-Za-z0-9_.-]', '?')
			if ($shown.Length -gt 40) { $shown = $shown.Substring(0, 40) }
			$Warnings.Add("Assist_Config.xml: the unknown element $shown is ignored.")
			continue
		}
		if ($table.ContainsKey($name)) { Stop-SelfXAssistRule 'Format' }
		foreach ($child in @($node.ChildNodes)) { if ($child.NodeType -eq [System.Xml.XmlNodeType]::Element) { Stop-SelfXAssistRule 'Format' } }
		$text = [string]$node.InnerText
		if ($text.Length -gt $Script:SelfXAssistMaxElementLength) { Stop-SelfXAssistRule 'Format' }
		$table[$name] = $text
	}
	return $table
}

function Get-SelfXAssistValue {
	# Text of a setting: the default when the element is missing, otherwise the trimmed text (also an empty one).
	param([hashtable]$Table, [string]$Name, [string]$Default)
	if ($Table.ContainsKey($Name)) { return ([string]$Table[$Name]).Trim() }
	return $Default
}

function Get-SelfXAssistPolicy {
	<#
	.SYNOPSIS
	    Reads Assist_Config.xml and checks every value (rules in the description of this file).
	.DESCRIPTION
	    Returns an object with
	      Enabled   $true only when the file is there, switched on and every rule is kept
	      Reason    '' when Enabled, otherwise a short code without values: FileMissing, FileTooLarge, FileInvalid, Format, Disabled,
	                Enabled, DisplayName, Url, AllowedHosts, RequirePrivateNetwork, Auth, EntraTenantId, EntraClientId, EntraScope,
	                EntraInteractive, KerberosTargetName, PinnedCaThumbprints, DataMode, IdentifiedFields, UserMayPseudonymize, PrivacyNotice,
	                IncludeAppNames, ActionSuggestions, SendOutcome, TimeoutSeconds, MaxRequestsPerHour
	      Warnings  texts for the log (no values)
	      Values    the checked settings when Enabled (otherwise $null)
	    A missing file is not an error (older installation): Enabled $false with the reason FileMissing. Nothing throws.
	#>
	[CmdletBinding(DefaultParameterSetName = 'Path')]
	param(
		[Parameter(ParameterSetName = 'Path', Mandatory = $true)][string]$Path,
		[Parameter(ParameterSetName = 'Text', Mandatory = $true)][AllowEmptyString()][string]$Text
	)
	$warnings = New-Object 'System.Collections.Generic.List[string]'
	$off = { param([string]$Reason) [pscustomobject]@{ Enabled = $false; Reason = $Reason; Warnings = @($warnings); Values = $null } }
	try {
		if ($PSCmdlet.ParameterSetName -eq 'Path') {
			if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return (& $off 'FileMissing') }
			$item = Get-Item -LiteralPath $Path -Force
			if ($item.Length -gt $Script:SelfXAssistMaxFileBytes) { return (& $off 'FileTooLarge') }
			$Text = [System.IO.File]::ReadAllText($item.FullName)
			# Check what was read, not only the size seen before (the file could have grown in between).
			if ($Text.Length -gt $Script:SelfXAssistMaxFileBytes) { return (& $off 'FileTooLarge') }
		}
		elseif ($Text.Length -gt $Script:SelfXAssistMaxFileBytes) { return (& $off 'FileTooLarge') }
		try { $document = Read-SelfXAssistXml -Text $Text }
		catch { return (& $off 'FileInvalid') }
		$root = $document.DocumentElement
		if ($null -eq $root -or $root.LocalName -cne 'Assist_Config' -or $root.NamespaceURI -ne '' -or $root.GetAttribute('SchemaVersion') -cne $Script:SelfXAssistSchemaVersion) { return (& $off 'FileInvalid') }
		$table = Get-SelfXAssistElementTable -Root $root -Warnings $warnings

		# TerminalServer_Assist accepts only Off (prepared for later): any other value is Off with a warning.
		$terminal = Get-SelfXAssistValue $table 'TerminalServer_Assist' 'Off'
		if ($terminal -ine 'Off') { $warnings.Add('Assist_Config.xml: TerminalServer_Assist accepts only Off; Off is used.') }

		$enabled = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_Enabled' 'False') 'Enabled'
		if (-not $enabled) { return (& $off 'Disabled') }

		$displayName = Get-SelfXAssistValue $table 'Assist_DisplayName' 'KI-Hilfe (intern)'
		if ($displayName.Length -lt 1 -or $displayName.Length -gt 40 -or $displayName -match '[\x00-\x1F\x7F-\x9F]') { Stop-SelfXAssistRule 'DisplayName' }

		$urlText = Get-SelfXAssistValue $table 'Assist_Url' ''
		$urlHost = Get-SelfXAssistUrlHost $urlText
		if ($null -eq $urlHost) { Stop-SelfXAssistRule 'Url' }

		$allowedRaw = Get-SelfXAssistList (Get-SelfXAssistValue $table 'Assist_AllowedHosts' '') 5 'AllowedHosts'
		$allowed = @($allowedRaw | ForEach-Object { $_.ToLowerInvariant() })
		if ($allowed.Count -lt 1) { Stop-SelfXAssistRule 'AllowedHosts' }
		foreach ($entry in $allowed) { if (-not (Test-SelfXAssistHostName $entry)) { Stop-SelfXAssistRule 'AllowedHosts' } }
		if ($allowed -cnotcontains $urlHost) { Stop-SelfXAssistRule 'AllowedHosts' }

		$privateOnly = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_RequirePrivateNetwork' 'True') 'RequirePrivateNetwork'
		if (-not $privateOnly) { $warnings.Add('Assist_Config.xml: Assist_RequirePrivateNetwork is False: public addresses are allowed. Only for a test.') }

		# The way of signing in: the order is the order of the attempts; NTLM, Negotiate, Basic, None and AD FS do not exist.
		$authItems = Get-SelfXAssistList (Get-SelfXAssistValue $table 'Assist_Auth' 'EntraId,Kerberos') 2 'Auth'
		if (@($authItems).Count -lt 1) { Stop-SelfXAssistRule 'Auth' }
		$auth = New-Object 'System.Collections.Generic.List[string]'
		foreach ($item in $authItems) {
			$canonical = @($Script:SelfXAssistAuthNames | Where-Object { $_ -ieq $item })
			if ($canonical.Count -ne 1 -or $auth.Contains($canonical[0])) { Stop-SelfXAssistRule 'Auth' }
			$auth.Add($canonical[0])
		}

		$entraInteractive = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_EntraInteractive' 'True') 'EntraInteractive'
		$tenant = Get-SelfXAssistValue $table 'Assist_EntraTenantId' ''
		$client = Get-SelfXAssistValue $table 'Assist_EntraClientId' ''
		$scope = Get-SelfXAssistValue $table 'Assist_EntraScope' ''
		if ($auth.Contains('EntraId')) {
			if ($tenant -notmatch $Script:SelfXAssistGuidPattern) { Stop-SelfXAssistRule 'EntraTenantId' }
			if ($client -notmatch $Script:SelfXAssistGuidPattern) { Stop-SelfXAssistRule 'EntraClientId' }
			if ($scope -notmatch '^(api|https)://[A-Za-z0-9.-]{1,253}/[A-Za-z0-9._-]{1,64}\z' -or $scope -imatch '/\.default\z') { Stop-SelfXAssistRule 'EntraScope' }
		}

		$kerberosName = Get-SelfXAssistValue $table 'Assist_KerberosTargetName' ''
		if ($kerberosName -eq '') { $kerberosName = "HTTP/$urlHost" }
		else {
			if ($kerberosName -cnotmatch '^HTTP/[A-Za-z0-9.-]{1,253}\z') { Stop-SelfXAssistRule 'KerberosTargetName' }
			if ($allowed -cnotcontains $kerberosName.Substring(5).ToLowerInvariant()) { Stop-SelfXAssistRule 'KerberosTargetName' }
		}

		$pins = Get-SelfXAssistList (Get-SelfXAssistValue $table 'Assist_PinnedCaThumbprints' '') 10 'PinnedCaThumbprints'
		foreach ($pin in $pins) { if ($pin -notmatch '^[0-9A-Fa-f]{64}\z') { Stop-SelfXAssistRule 'PinnedCaThumbprints' } }

		$dataMode = Get-SelfXAssistValue $table 'Assist_DataMode' 'Pseudonymized'
		if ($dataMode -ieq 'Pseudonymized') { $dataMode = 'Pseudonymized' }
		elseif ($dataMode -ieq 'Identified') { $dataMode = 'Identified' }
		else { Stop-SelfXAssistRule 'DataMode' }
		$fields = New-Object 'System.Collections.Generic.List[string]'
		foreach ($item in (Get-SelfXAssistList (Get-SelfXAssistValue $table 'Assist_IdentifiedFields' 'ComputerName,UserPrincipalName,EntraDeviceId,IntuneDeviceId') 20 'IdentifiedFields')) {
			$canonical = @($Script:SelfXAssistIdentifiedFieldNames | Where-Object { $_ -ieq $item })
			if ($canonical.Count -ne 1) { Stop-SelfXAssistRule 'IdentifiedFields' }
			if (-not $fields.Contains($canonical[0])) { $fields.Add($canonical[0]) }
		}
		$mayPseudonymize = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_UserMayPseudonymize' 'True') 'UserMayPseudonymize'
		$notice = Get-SelfXAssistValue $table 'Assist_PrivacyNotice' ''
		if ($notice.Length -gt 500 -or $notice -match '[\x00-\x1F\x7F-\x9F]') { Stop-SelfXAssistRule 'PrivacyNotice' }
		if ($dataMode -eq 'Identified' -and $notice.Length -lt 20) { Stop-SelfXAssistRule 'PrivacyNotice' }

		$appNames = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_Include_AppNames' 'True') 'IncludeAppNames'
		$suggestions = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_ActionSuggestions' 'True') 'ActionSuggestions'
		$sendOutcome = ConvertTo-SelfXAssistBool (Get-SelfXAssistValue $table 'Assist_SendOutcome' 'True') 'SendOutcome'
		$timeout = ConvertTo-SelfXAssistInt (Get-SelfXAssistValue $table 'Assist_TimeoutSeconds' '60') 10 180 'TimeoutSeconds'
		$perHour = ConvertTo-SelfXAssistInt (Get-SelfXAssistValue $table 'Assist_MaxRequestsPerHour' '10') 1 60 'MaxRequestsPerHour'

		$values = [pscustomobject]@{
			DisplayName          = $displayName
			Url                  = $urlText
			Host                 = $urlHost
			AllowedHosts         = [string[]]$allowed
			RequirePrivateNetwork = $privateOnly
			Auth                 = [string[]]$auth.ToArray()
			EntraTenantId        = $(if ($auth.Contains('EntraId')) { $tenant.ToLowerInvariant() } else { '' })
			EntraClientId        = $(if ($auth.Contains('EntraId')) { $client.ToLowerInvariant() } else { '' })
			EntraScope           = $(if ($auth.Contains('EntraId')) { $scope } else { '' })
			EntraInteractive     = ($entraInteractive -and $auth.Contains('EntraId'))
			KerberosTargetName   = $kerberosName
			PinnedCaThumbprints  = [string[]]@($pins | ForEach-Object { $_.ToUpperInvariant() })
			DataMode             = $dataMode
			IdentifiedFields     = [string[]]$fields.ToArray()
			UserMayPseudonymize  = $mayPseudonymize
			PrivacyNotice        = $notice
			IncludeAppNames      = $appNames
			ActionSuggestions    = $suggestions
			SendOutcome          = $sendOutcome
			TimeoutSeconds       = $timeout
			MaxRequestsPerHour   = $perHour
			TerminalServerAssist = 'Off'
		}
		return [pscustomobject]@{ Enabled = $true; Reason = ''; Warnings = @($warnings); Values = $values }
	}
	catch {
		$message = "$($_.Exception.Message)"
		if ($message -cmatch '^SelfXAssist:([A-Za-z]{1,40})\z') { return (& $off $Matches[1]) }
		# Anything unexpected: off, and no text of the exception (it could carry a value of the file).
		return (& $off 'FileInvalid')
	}
}

function Get-SelfXAiEntryMode {
	# Ai_EntryMode of Tool_Config.xml: Auto (default) or Both; an empty value is Auto, any other value is Auto with a warning in the log.
	param([AllowNull()][string]$Value)
	$text = "$Value".Trim()
	if ($text -eq '' -or $text -ieq 'Auto') { return 'Auto' }
	if ($text -ieq 'Both') { return 'Both' }
	if (Get-Command -Name Write-SelfXLog -CommandType Function -ErrorAction SilentlyContinue) { Write-SelfXLog 'Ai_EntryMode is neither Auto nor Both: Auto is used.' 'Warning' }
	return 'Auto'
}

function Get-SelfXAiAvailability {
	<#
	.SYNOPSIS
	    One place that says whether Copilot Chat or the AI help (Assist) is available on this device.
	.DESCRIPTION
	    Windows 11 (-Mode exactly Client) follows the configuration. Windows Server (mode TerminalServer, or any value that is not
	    exactly Client) is always off with the reason TerminalServer: neither the text for Copilot Chat nor the AI interface is offered
	    there. TerminalServer_Copilot and TerminalServer_Assist accept only Off; any other value is Off with a warning.
	    Copilot: -Enabled and -Url come from Tool_Config.xml (Copilot_Enabled, Copilot_Url); the address is checked by
	    Test-SelfXCopilotUrl (CopilotPrompt.ps1). Assist: -Policy is the result of Get-SelfXAssistPolicy.
	    Returns Feature, Available, Reason ('' when available; TerminalServer, Disabled, Url, or the reason of the policy) and Warnings.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)][ValidateSet('Copilot', 'Assist')][string]$Feature,
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$Mode,
		[AllowNull()][string]$CopilotEnabled = 'False',
		[AllowNull()][string]$CopilotUrl = '',
		[AllowNull()][string]$TerminalServerCopilot = 'Off',
		$Policy = $null
	)
	$warnings = New-Object 'System.Collections.Generic.List[string]'
	$result = { param([bool]$Available, [string]$Reason) [pscustomobject]@{ Feature = $Feature; Available = $Available; Reason = $Reason; Warnings = @($warnings) } }
	$terminalServer = ($Mode -cne 'Client')
	if ($Feature -eq 'Copilot') {
		$setting = "$TerminalServerCopilot".Trim()
		if ($setting -ne '' -and $setting -ine 'Off') { $warnings.Add('TerminalServer_Copilot accepts only Off; Off is used.') }
		if ($terminalServer) { return (& $result $false 'TerminalServer') }
		if ("$CopilotEnabled".Trim() -ine 'True') { return (& $result $false 'Disabled') }
		if (-not (Test-SelfXCopilotUrl "$CopilotUrl".Trim())) { return (& $result $false 'Url') }
		return (& $result $true '')
	}
	# Assist: the warnings of the policy (for example TerminalServer_Assist) go on.
	if ($null -ne $Policy) { foreach ($warning in @($Policy.Warnings)) { $warnings.Add([string]$warning) } }
	if ($terminalServer) { return (& $result $false 'TerminalServer') }
	if ($null -eq $Policy) { return (& $result $false 'FileMissing') }
	if (-not [bool]$Policy.Enabled) { return (& $result $false ([string]$Policy.Reason)) }
	return (& $result $true '')
}
