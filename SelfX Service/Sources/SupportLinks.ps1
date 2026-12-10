<#
.SYNOPSIS
    Checks the links of the help dialog.

.DESCRIPTION
    Pure functions, nothing is read from or changed on the device. The links come from Tool_Config.xml (only
    administrators can change it) and are opened with the rights of the user. They are checked anyway, so that a typing
    mistake or a wrong value cannot open something else than a web page or a plain mail address:
      - https only (no http, no file:, no other scheme), no user name or password in the link, no white space or control
        characters, at most 2000 characters;
      - mailto: only with one plain address (no list, no ?cc= or &body= parameters), checked with Test-SelfXTicketAddress
        (TicketMail.ps1 must be loaded).
    Everything else gives $null.

    Support agent (Support_Agent): the value is only the ID of an agent in Microsoft 365 Copilot. SelfX builds the link itself
    (https, fixed host, the ID as the last part of the path, no query, no fragment). Form of the ID and of the address: Microsoft
    Learn, "Work IQ A2A quickstart", section "Agent discovery". Learn shows the address as the place where the ID is found.

    Catalogue links (Context Link in Issues_List.xml): the catalogue names a key of Tool_Config.xml (Link_<Name>), the
    address comes from that key. Resolve-SelfXCatalogLink accepts only such a key and only an https address; an empty
    value or "Off" switches the action off.

.NOTES
    Name    : SupportLinks.ps1
    Package : SelfX Service
    Context : Dot-sourced by Self_X.ps1 (user context); also loaded by Test-SupportLinks.ps1
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Get-SelfXProviderSettings (publisher of the package: "Provided by" in the help and about windows);
                                              a name with characters that change the reading direction or separate lines is not shown
    3.1.0    2026-11-29  fubu2k               Comment only: UserName.ps1 (greeting with the first name) is removed
    3.1.1    2026-12-07  fubu2k               F3: no Teams chat any more (msteams: is refused); support agent: Test-SelfXAgentId, Get-SelfXSupportAgent,
                                              Test-SelfXSupportAgentUri
    3.1.2    2026-12-10  fubu2k               F11 review: Get-SelfXSafeUri refuses an address with an invisible, formatting or control character
                                              or a space of another kind (\p{Cf}, \p{Z}, \p{Cc}, for example U+00A0, U+200B, U+202E, U+2066), also
                                              in the host, where .NET keeps some of them unescaped; applies to every link of SelfX
#>

function Test-SelfXAgentId {
	# $true for the ID of an agent: <letter>_<value 1>.<value 2>. Each value has 1 to 64 ASCII letters, digits or hyphens and starts with a
	# letter or a digit. The values have no meaning for SelfX and stay as they are (also capital and small letters). The package wizard
	# has the same rule (AgentIdPattern in tools\Wizard\SelfXWizard.ps1; Test-SelfXPackageWizard.ps1 compares both).
	param($Value)
	return ("$Value" -cmatch '^[A-Za-z]_[A-Za-z0-9][A-Za-z0-9-]{0,63}\.[A-Za-z0-9][A-Za-z0-9-]{0,63}\z')
}

function Test-SelfXSupportAgentUri {
	# $true only for the link that Get-SelfXSupportAgent builds: the fixed address and one agent ID, nothing after it.
	param($Uri)
	$prefix = 'https://m365.cloud.microsoft/chat/agent/'
	$text = "$Uri"
	if (-not $text.StartsWith($prefix, [StringComparison]::Ordinal)) { return $false }
	return (Test-SelfXAgentId $text.Substring($prefix.Length))
}

function Get-SelfXSupportAgent {
	# Support agent of the help window (Support_Agent of Tool_Config.xml; a policy can only set Off). State: Ok (Uri is set), Off (empty
	# or Off), Invalid (not the ID of an agent) or TerminalServer (the agent is offered only in the mode Client, like Copilot Chat; any
	# other mode, also an unknown one, counts as a terminal server). Without Ok the help window has no row and no button.
	param([AllowNull()][AllowEmptyString()][string]$Mode, $Value)
	$text = "$Value".Trim()
	if (-not $text -or $text -ieq 'Off') { return [pscustomobject]@{ Uri = $null; State = 'Off' } }
	if ($Mode -cne 'Client') { return [pscustomobject]@{ Uri = $null; State = 'TerminalServer' } }
	if (-not (Test-SelfXAgentId $text)) { return [pscustomobject]@{ Uri = $null; State = 'Invalid' } }
	return [pscustomobject]@{ Uri = ('https://m365.cloud.microsoft/chat/agent/' + $text); State = 'Ok' }
}

function Get-SelfXSafeUri {
	# Returns the link (https links in normal form) when it is allowed, otherwise $null.
	param($Uri)
	$text = "$Uri".Trim()
	if (-not $text -or $text.Length -gt 2000) { return $null }
	if ($text -match '[\x00-\x20\x7F]') { return $null }
	# Invisible, formatting and direction characters and spaces of another kind (for example U+00A0, U+200B, U+202E, U+2066) make an
	# address look like another one; in the host .NET keeps some of them unescaped. A real address never needs them.
	if ($text -match '[\p{Cf}\p{Z}\p{Cc}]') { return $null }
	if ($text -match '^(?i:https):') {
		$parsed = $null
		if (-not [uri]::TryCreate($text, [UriKind]::Absolute, [ref]$parsed)) { return $null }
		if ($parsed.Scheme -cne 'https' -or [string]::IsNullOrEmpty($parsed.Host) -or $parsed.UserInfo) { return $null }
		return $parsed.AbsoluteUri
	}
	if ($text -match '^(?i:mailto):(?<address>[^?&]+)\z') {
		if (Test-SelfXTicketAddress $Matches['address']) { return $text }
		return $null
	}
	return $null
}

function ConvertTo-SelfXSupportWebUri {
	# The website of the help dialog: https only. Returns the link or $null.
	param($Value)
	$safe = Get-SelfXSafeUri $Value
	if ($safe -and $safe -cmatch '^https://') { return $safe }
	return $null
}

function Resolve-SelfXCatalogLink {
	# Address of a catalogue action with Context Link. Key = name of the setting in Tool_Config.xml (Link_<Name>),
	# Value = its value. State: Ok (Uri is set), Off (empty or "Off": the action is not shown), Invalid (not an https
	# address), BadKey (the key is not of the form Link_<letters and digits>).
	param($Key, $Value)
	if ("$Key" -cnotmatch '^Link_[A-Za-z0-9]{1,40}$') { return [pscustomobject]@{ Uri = $null; State = 'BadKey' } }
	$text = "$Value".Trim()
	if (-not $text -or $text -ieq 'Off') { return [pscustomobject]@{ Uri = $null; State = 'Off' } }
	$uri = ConvertTo-SelfXSupportWebUri $text
	if (-not $uri) { return [pscustomobject]@{ Uri = $null; State = 'Invalid' } }
	return [pscustomobject]@{ Uri = $uri; State = 'Ok' }
}

function Get-SelfXWikiSettings {
	# Settings of the optional wiki button: Enabled, Url and Name come from Tool_Config.xml (Wiki_Enabled, Wiki_Url,
	# Wiki_Name). Result: Available ($true only when the button is on and the address is a valid https address), Uri (checked
	# address), Name (text for the button, no control characters, at most 40 characters; empty = use the localized text) and
	# Warnings (what was ignored or shortened, for the log).
	param($Enabled, $Url, $Name)
	$warnings = New-Object System.Collections.Generic.List[string]
	$result = [pscustomobject]@{ Available = $false; Uri = $null; Name = ''; Warnings = $warnings }
	if ("$Enabled".Trim() -cne 'True') { return $result }
	$uri = ConvertTo-SelfXSupportWebUri $Url
	if (-not $uri) { $warnings.Add('Wiki_Url is not a valid https address: the wiki button is not shown.'); return $result }
	$text = ("$Name" -replace '[\x00-\x1F\x7F]', ' ').Trim()
	if ($text.Length -gt 40) { $text = $text.Substring(0, 40).Trim(); $warnings.Add('Wiki_Name is longer than 40 characters and was shortened.') }
	$result.Available = $true
	$result.Uri = $uri
	$result.Name = $text
	return $result
}

function Get-SelfXProviderSettings {
	# Publisher of the package (Provider_Name, Provider_Url of Tool_Config.xml) for the line "Provided by {0}" in the help and about windows.
	# Name: no control characters and no characters that change the reading direction, at most 60 characters; such a name is not shown (a typing mistake or a manipulated
	# file must not change the layout), a longer name is shortened. Url: optional, https only (ConvertTo-SelfXSupportWebUri); an invalid
	# address is ignored, the name stays. Result: Available (a name is set), Name, Uri ($null without a valid address) and Warnings (for the log).
	param($Name, $Url)
	$warnings = New-Object System.Collections.Generic.List[string]
	$result = [pscustomobject]@{ Available = $false; Name = ''; Uri = $null; Warnings = $warnings }
	$text = "$Name".Trim()
	$address = "$Url".Trim()
	if (-not $text) {
		if ($address) { $warnings.Add('Provider_Url is ignored: Provider_Name is empty.') }
		return $result
	}
	# Control characters, marks and embeddings that change the reading direction, line separators (same set as TicketMail.ps1).
	if ($text -match '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069\uFEFF]') { $warnings.Add('Provider_Name contains control or text direction characters: the publisher is not shown.'); return $result }
	if ($text.Length -gt 60) { $text = $text.Substring(0, 60).Trim(); $warnings.Add('Provider_Name is longer than 60 characters and was shortened.') }
	$result.Available = $true
	$result.Name = $text
	if ($address) {
		$uri = ConvertTo-SelfXSupportWebUri $address
		if ($uri) { $result.Uri = $uri } else { $warnings.Add('Provider_Url is not a valid https address: the publisher is shown without a link.') }
	}
	return $result
}
