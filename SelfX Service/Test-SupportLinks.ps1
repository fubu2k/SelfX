<#
.SYNOPSIS
    Tests the check of the links of the help dialog (Sources\SupportLinks.ps1).

.DESCRIPTION
    Pure functions, nothing is read from or changed on the device. Checked: https only, no user name in the link, no
    white space or control characters, mailto only with one plain address, everything else refused (also msteams:).
    Support agent: only an agent ID, link built by SelfX, off by default, never on a terminal server. Also checks in the sources that the link functions are used and that no program is started by a bare
    name in Self_X.ps1.

.NOTES
    Name    : Test-SupportLinks.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Tests for Get-SelfXProviderSettings (publisher: name and https address).
    3.1.1    2026-12-07  fubu2k               F3: no Teams chat (msteams: refused); support agent (valid and invalid IDs, injection, off, terminal server).
    3.1.2    2026-12-10  fubu2k               F11: Link_OutOfOffice (empty, Off, https of Exchange Online and of an own server, http, file:, javascript:, user@, spaces, very long; delivered empty).
                                              Review: data:, ms-settings:, UNC and //host refused; an invisible, formatting or control character or a
                                              space of another kind (U+00A0, U+202E, U+200B, U+2066 and others) in path or host is refused for every
                                              link; a host with Cyrillic letters is accepted (recorded).
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ("$Actual" -cne "$Expected") { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
. (Join-Path $PSScriptRoot 'Sources\TicketMail.ps1')
. (Join-Path $PSScriptRoot 'Sources\SupportLinks.ps1')
. (Join-Path $PSScriptRoot 'Sources\SelfXEnvironment.ps1')

# --- https ----------------------------------------------------------------------------------------
Assert-Equal (Get-SelfXSafeUri 'https://support.example.com/help?id=1') 'https://support.example.com/help?id=1' 'https: normal link is kept'
Assert-Equal (Get-SelfXSafeUri '  https://support.example.com  ') 'https://support.example.com/' 'https: spaces around are trimmed, host gets its slash'
Assert-Equal (Get-SelfXSafeUri 'HTTPS://Support.Example.com/A') 'https://support.example.com/A' 'https: scheme and host in lower case'
Assert-Equal (Get-SelfXSafeUri 'http://support.example.com') '' 'http is refused'
Assert-Equal (Get-SelfXSafeUri 'ftp://support.example.com') '' 'ftp is refused'
Assert-Equal (Get-SelfXSafeUri 'file:///C:/Windows/System32/cmd.exe') '' 'file: is refused'
Assert-Equal (Get-SelfXSafeUri 'ms-settings:network') '' 'other schemes are refused'
Assert-Equal (Get-SelfXSafeUri 'C:\Windows\System32\cmd.exe') '' 'a path is refused'
Assert-Equal (Get-SelfXSafeUri '\\server\share\x.exe') '' 'a UNC path is refused'
Assert-Equal (Get-SelfXSafeUri 'https://user:secret@support.example.com') '' 'user name and password in the link are refused'
Assert-Equal (Get-SelfXSafeUri 'https://user@support.example.com') '' 'user name in the link is refused'
Assert-Equal (Get-SelfXSafeUri 'https://') '' 'https without host is refused'
Assert-Equal (Get-SelfXSafeUri "https://support.example.com/a b") '' 'white space in the link is refused'
Assert-Equal (Get-SelfXSafeUri "https://support.example.com/a`r`nHost: x") '' 'line break in the link is refused'
Assert-Equal (Get-SelfXSafeUri ("https://support.example.com/" + ('a' * 2100))) '' 'a link over 2000 characters is refused'
Assert-Equal (Get-SelfXSafeUri $null) '' 'null is refused'
Assert-Equal (Get-SelfXSafeUri '') '' 'empty is refused'

# --- mailto ---------------------------------------------------------------------------------------
Assert-Equal (Get-SelfXSafeUri 'mailto:support@example.com') 'mailto:support@example.com' 'mailto: one plain address'
Assert-Equal (Get-SelfXSafeUri 'mailto:support@example.com?cc=boss@example.com') '' 'mailto: parameters are refused'
Assert-Equal (Get-SelfXSafeUri 'mailto:support@example.com&body=x') '' 'mailto: & is refused'
Assert-Equal (Get-SelfXSafeUri 'mailto:a@example.com,b@example.com') '' 'mailto: a list is refused'
Assert-Equal (Get-SelfXSafeUri 'mailto:a@example.com;b@example.com') '' 'mailto: a semicolon list is refused'
Assert-Equal (Get-SelfXSafeUri 'mailto:') '' 'mailto: without address is refused'
Assert-Equal (Get-SelfXSafeUri 'mailto:Name <a@example.com>') '' 'mailto: a display name is refused'

# --- no Teams chat ----------------------------------------------------------------------------------
foreach ($bad in 'msteams:/l/chat/0/0?users=helpdesk%40example.com', 'msteams:/l/chat/0/0?users=a@example.com', 'msteams:/l/chat/0/0?users=28:1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d', 'msteams://teams.microsoft.com/l/chat/0/0', 'MSTEAMS:/l/chat/0/0?users=a', 'msteams:') {
	Assert-Equal (Get-SelfXSafeUri $bad) '' "msteams: '$bad' is refused"
}

# --- support agent ----------------------------------------------------------------------------------
$agentId = 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD'
$agentLink = "https://m365.cloud.microsoft/chat/agent/$agentId"
$agent = Get-SelfXSupportAgent -Mode 'Client' -Value $agentId
Assert-Equal "$($agent.State)|$($agent.Uri)" "Ok|$agentLink" 'agent: a valid ID gives the link (capital and small letters stay)'
Assert-Equal (Get-SelfXSupportAgent -Mode 'Client' -Value "  $agentId  ").Uri $agentLink 'agent: spaces around are trimmed'
Assert-Equal "$(Get-SelfXSafeUri $agentLink)|$(Test-SelfXSupportAgentUri $agentLink)" "$agentLink|True" 'agent: the link is unchanged by the general check'
$agentUri = [uri]$agentLink
Assert-Equal "$($agentUri.Scheme)|$($agentUri.Host)|$($agentUri.Query)|$($agentUri.Fragment)|$($agentUri.UserInfo)|$($agentUri.AbsolutePath)" "https|m365.cloud.microsoft||||/chat/agent/$agentId" 'agent: https, fixed host, the ID as the last part of the path, no query, no fragment'
foreach ($good in 'T_support-desk.declarativeAgent', 'a_1.2', ('P_' + ('a' * 64) + '.' + ('b' * 64))) { Assert-Equal (Test-SelfXAgentId $good) $true "agent: '$good' has the form of an ID" }
foreach ($off in $null, '', '   ', 'Off', 'off') {
	$agent = Get-SelfXSupportAgent -Mode 'Client' -Value $off
	Assert-Equal "$($agent.State)|$($agent.Uri)" 'Off|' "agent: '$off' is off"
}
$badIds = @('helpdesk@example.com', 'https://teams.microsoft.com/l/chat/0/0?users=a@example.com', 'msteams:/l/chat/0/0?users=a', '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d', $agentLink, "https://example.com/$agentId",
	'P_1', 'P_.2', 'P_1.', 'P_1.2.3', 'P1.2', '_1.2', '1_1.2', 'PP_1.2', 'P_-1.2', 'P_1.-2', 'P__1.2', ('P_' + ('a' * 65) + '.b'), ('P_a.' + ('b' * 65)),
	"$agentId/", "$agentId/..", "../$agentId", 'P_..', 'P_../x.y', 'P_a/b.c', 'P_a\b.c', "$agentId`?q=x", "$agentId&q=x", "$agentId#x", "$agentId%0A", 'P_a%2F.b', "$agentId`n", "$agentId`r`nx", "x`n$agentId", "$agentId x", 'P_a b.c', 'javascript:alert(1)', 'P_javascript:x.y',
	"{$agentId}", "($agentId)", "<$agentId>", "'$agentId'", "`"$agentId`"", "$agentId@example.com", "$agentId,$agentId", "$agentId;calc",
	('P_' + [char]0x0661 + '.2'), ('P_' + [char]0xFF11 + '.2'), ('P_' + [char]0x00E4 + '.2'), ([string][char]0x202E + $agentId), ('P_1' + [char]0x3002 + '2'), ([string][char]0x0420 + '_1.2'), 'True', 'On', 'C:\Windows\System32\cmd.exe')
foreach ($bad in $badIds) {
	$shown = $bad -replace '[\r\n]', '~'
	Assert-Equal (Test-SelfXAgentId $bad) $false "agent: '$shown' is no ID"
	# Spaces and line breaks around the value are trimmed before the check.
	if ($bad -cne $bad.Trim()) { continue }
	$agent = Get-SelfXSupportAgent -Mode 'Client' -Value $bad
	Assert-Equal "$($agent.State)|$($agent.Uri)" 'Invalid|' "agent: '$shown' gives no link"
}
foreach ($bad in '', $null, "$agentLink/", "$agentLink`?q=x", "$agentLink#x", "http://m365.cloud.microsoft/chat/agent/$agentId", "https://m365.cloud.microsoft.example.com/chat/agent/$agentId", "https://example.com/chat/agent/$agentId", "https://user@m365.cloud.microsoft/chat/agent/$agentId", 'https://m365.cloud.microsoft/chat/agent/', 'https://m365.cloud.microsoft/chat/') {
	Assert-Equal (Test-SelfXSupportAgentUri $bad) $false "agent: '$bad' is not the link of SelfX"
}
# Terminal server: the mode comes from the product type of Windows (mock). No row, for nobody; unreadable data count as a terminal server.
foreach ($case in @(@('WinNT', 'Ok'), @('ServerNT', 'TerminalServer'), @('LanmanNT', 'TerminalServer'), @('', 'TerminalServer'))) {
	$script:productType = $case[0]
	function Get-SelfXWindowsProductType { return $script:productType }
	$agent = Get-SelfXSupportAgent -Mode (Get-SelfXEnvironmentMode).Mode -Value $agentId
	Assert-Equal "$($agent.State)|$([bool]$agent.Uri)" "$($case[1])|$($case[1] -ceq 'Ok')" "agent: product type '$($case[0])' = $($case[1])"
}
foreach ($mode in '', $null, 'client', 'CLIENT', 'Other') { Assert-Equal (Get-SelfXSupportAgent -Mode $mode -Value $agentId).State 'TerminalServer' "agent: mode '$mode' is not exactly Client = not offered" }

# --- website ----------------------------------------------------------------------------------------
Assert-Equal (ConvertTo-SelfXSupportWebUri 'https://support.example.com') 'https://support.example.com/' 'website: https accepted'
Assert-Equal (ConvertTo-SelfXSupportWebUri 'http://support.example.com') '' 'website: http refused'
Assert-Equal (ConvertTo-SelfXSupportWebUri 'mailto:support@example.com') '' 'website: mailto refused'
Assert-Equal (ConvertTo-SelfXSupportWebUri 'msteams:/l/chat/0/0?users=a%40example.com') '' 'website: msteams refused'

# --- links of catalogue actions (Context Link) ---------------------------------------------------------------
function Get-LinkState($Key, $Value) { (Resolve-SelfXCatalogLink -Key $Key -Value $Value).State }
Assert-Equal (Resolve-SelfXCatalogLink -Key 'Link_PasswordReset' -Value 'https://passwordreset.microsoftonline.com/').Uri 'https://passwordreset.microsoftonline.com/' 'catalogue link: https address is returned'
Assert-Equal (Get-LinkState 'Link_PasswordReset' 'https://passwordreset.microsoftonline.com/') 'Ok' 'catalogue link: state Ok'
Assert-Equal (Get-LinkState 'Link_SecurityInfo' '  https://mysignins.microsoft.com/security-info  ') 'Ok' 'catalogue link: spaces around are trimmed'
Assert-Equal (Get-LinkState 'Link_PasswordReset' '') 'Off' 'catalogue link: empty value switches the action off'
Assert-Equal (Get-LinkState 'Link_PasswordReset' $null) 'Off' 'catalogue link: missing value switches the action off'
Assert-Equal (Get-LinkState 'Link_PasswordReset' 'off') 'Off' 'catalogue link: Off (any case) switches the action off'
foreach ($bad in 'http://passwordreset.microsoftonline.com/', 'file:///C:/Windows/System32/cmd.exe', 'ms-settings:network', 'mailto:a@b.de', 'msteams:/l/chat/0/0?users=a%40example.com', 'https://user:pw@example.com/', 'https://example.com/a b', 'javascript:alert(1)', 'C:\\Windows\\System32\\cmd.exe', '\\\\server\\share') {
	Assert-Equal (Get-LinkState 'Link_PasswordReset' $bad) 'Invalid' "catalogue link: '$bad' is refused"
	Assert-Equal ([bool](Resolve-SelfXCatalogLink -Key 'Link_PasswordReset' -Value $bad).Uri) $false "catalogue link: '$bad' gives no address"
}
foreach ($badKey in '', 'PasswordReset', 'Link_', 'Link_a b', 'Link_a;b', 'link_PasswordReset', 'Support_Website', 'Copilot_Url', '..\\Link_A', ('Link_' + ('a' * 41))) {
	Assert-Equal (Get-LinkState $badKey 'https://example.com/') 'BadKey' "catalogue link: key '$badKey' is refused"
}
Assert-Equal (Get-LinkState ('Link_' + ('a' * 40)) 'https://example.com/') 'Ok' 'catalogue link: key with 40 characters is accepted'

# F11: the out-of-office link goes the same way. Empty or Off hides the action; only an https address without a user name is opened.
$oooKey = 'Link_OutOfOffice'
Assert-Equal (Get-LinkState $oooKey '') 'Off' 'out of office: empty = not shown'
Assert-Equal (Get-LinkState $oooKey '   ') 'Off' 'out of office: only spaces = not shown'
Assert-Equal (Get-LinkState $oooKey $null) 'Off' 'out of office: missing = not shown'
Assert-Equal (Get-LinkState $oooKey 'Off') 'Off' 'out of office: Off = not shown'
Assert-Equal (Get-LinkState $oooKey 'OFF') 'Off' 'out of office: OFF = not shown'
Assert-Equal (Resolve-SelfXCatalogLink -Key $oooKey -Value 'https://outlook.example.com/mail/options/mail/automaticReplies').Uri 'https://outlook.example.com/mail/options/mail/automaticReplies' 'out of office: https address is opened as it is'
Assert-Equal (Resolve-SelfXCatalogLink -Key $oooKey -Value '  https://mail.example.com/owa/  ').Uri 'https://mail.example.com/owa/' 'out of office: own Exchange server, spaces around are trimmed'
Assert-Equal (Resolve-SelfXCatalogLink -Key $oooKey -Value 'https://mail.example.com/owa/#path=/options/automaticreply').State 'Ok' 'out of office: an address with a fragment is accepted'
foreach ($bad in 'http://mail.example.com/owa/', 'file:///C:/Windows/System32/cmd.exe', 'file://server/share/x.html', 'javascript:alert(1)', 'JavaScript:alert(document.cookie)',
		'https://user@mail.example.com/owa/', 'https://user:pw@mail.example.com/owa/', 'https://mail.example.com/o wa/', "https://mail.example.com/owa/`tx", "https://mail.example.com/owa/`r`nx",
		('https://mail.example.com/' + ('a' * 2100)), 'mailto:a@example.com', 'ms-outlook:', 'outlook.exe /c ipm.note', 'mail.example.com/owa', 'https://') {
	Assert-Equal (Get-LinkState $oooKey $bad) 'Invalid' "out of office: '$($bad.Substring(0, [Math]::Min(60, $bad.Length)))' is refused"
	Assert-Equal ([bool](Resolve-SelfXCatalogLink -Key $oooKey -Value $bad).Uri) $false "out of office: '$($bad.Substring(0, [Math]::Min(60, $bad.Length)))' gives no address"
}
foreach ($bad in 'data:text/html,<b>x</b>', 'ms-settings:network', '\\server\share', '//server/share') {
	Assert-Equal (Get-LinkState $oooKey $bad) 'Invalid' "out of office: '$bad' is refused"
	Assert-Equal ([bool](Resolve-SelfXCatalogLink -Key $oooKey -Value $bad).Uri) $false "out of office: '$bad' gives no address"
}
# Invisible, formatting and direction characters and spaces of another kind make an address look like another one; in the host .NET keeps
# some of them unescaped. Get-SelfXSafeUri refuses them anywhere in the address, for every link of SelfX.
foreach ($code in 0x00A0, 0x202E, 0x200B, 0x2066, 0x00AD, 0x2028, 0x3000, 0x0085, 0xFEFF) {
	$name = 'U+{0:X4}' -f $code
	$char = [string][char]$code
	foreach ($value in @(('https://mail.example.com/o' + $char + 'wa/'), ('https://mail' + $char + '.example.com/owa/'), ('https://mail.example.com/owa/?x=' + $char + '1'))) {
		Assert-Equal (Get-LinkState $oooKey $value) 'Invalid' "out of office: $name in the address is refused"
		Assert-Equal ([bool](Resolve-SelfXCatalogLink -Key $oooKey -Value $value).Uri) $false "out of office: $name gives no address"
	}
	Assert-Equal (Get-SelfXSafeUri ('https://support' + $char + '.example.com/')) '' "every link: $name in the host is refused"
	Assert-Equal (ConvertTo-SelfXSupportWebUri ('https://wiki.example.com/' + $char + 'start')) '' "website and wiki: $name in the path is refused"
	Assert-Equal (Get-SelfXSafeUri ('mailto:support' + $char + '@example.com')) '' "mailto: $name in the address is refused"
}
# A host with a letter of another alphabet (Cyrillic a) is a valid https address and is accepted; the docs tell administrators to check
# every address before they deploy it.
$lookAlike = 'https://m' + [char]0x0430 + 'il.example.com/owa/'
Assert-Equal (Get-LinkState $oooKey $lookAlike) 'Ok' 'out of office: a host with a Cyrillic letter is accepted (recorded, see Configuration.md)'
$xmlSettings = New-Object System.Xml.XmlReaderSettings
$xmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$xmlSettings.XmlResolver = $null
$toolXml = New-Object System.Xml.XmlDocument
$xmlReader = [System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'Sources\Tool_Config.xml'), $xmlSettings)
try { $toolXml.Load($xmlReader) } finally { $xmlReader.Dispose() }
$oooNode = $toolXml.SelectSingleNode('/GUI_Config/Link_OutOfOffice')
Assert-Equal ($null -ne $oooNode) $true 'out of office: Tool_Config.xml has the element Link_OutOfOffice'
Assert-Equal "$($oooNode.InnerText)" '' 'out of office: Tool_Config.xml delivers it empty'
Assert-Equal (Get-LinkState $oooKey "$($oooNode.InnerText)") 'Off' 'out of office: the delivered value hides the action'

# --- the sources use the checks and start no program by a bare name ----------------------------------------
$gui = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Self_X.ps1'))
Assert-Equal ($gui.Contains('. "$Current_Folder\SupportLinks.ps1"')) $true 'Self_X.ps1 loads SupportLinks.ps1'
Assert-Equal ($gui.Contains('Start-Process $Safe_Uri')) $true 'Open-SelfXUri opens only the checked link'
Assert-Equal ($gui.Contains('Start-Process $Uri')) $false 'Open-SelfXUri does not open an unchecked link'
Assert-Equal ($gui.Contains('Start-Process $Link.Uri')) $true 'a link action opens only the address that Resolve-SelfXCatalogLink returned'
Assert-Equal ($gui -match 'Start-Process\s+\$rowObj') $false 'a link action never opens a value of the catalogue row directly'
Assert-Equal ($gui -match '"mailto:\$Support_Mail"') $false 'the mailto link is not built from the unchecked Support_Mail'
$guiCode = [regex]::Replace($gui, '(?s)^\W*<#.*?#>', '')
$linksCode = [regex]::Replace([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\SupportLinks.ps1')), '(?s)^\W*<#.*?#>', '')
Assert-Equal (($guiCode + $linksCode) -match '(?i)msteams|teams\.microsoft|l/chat/0') $false 'no Teams chat link in the window and in SupportLinks.ps1'
Assert-Equal "$([regex]::Matches($guiCode, 'Get-SelfXText "Support_Teams"').Count)|$([regex]::Matches($guiCode, 'Support_Teams').Count)" '1|2' 'Support_Teams is read once, only for the warning'
$oldSetting = [regex]::Match($guiCode, '(?m)^If\(Get-SelfXText "Support_Teams" ""\) \{ Write-SelfXLog ''(?<text>[^'']*)'' ''Warning'' \}')
Assert-Equal "$($oldSetting.Success)|$($oldSetting.Groups['text'].Value.Contains('$'))" 'True|False' 'Support_Teams: one warning at the start (top level of the script), fixed text without the value'
$agentLine = '$Support_Agent = Get-SelfXSupportAgent -Mode $Global:SelfX_Environment.Mode -Value (Get-SelfXText "Support_Agent" "")'
Assert-Equal ([regex]::Matches($guiCode, 'Get-SelfXText "Support_Agent"').Count) 1 'Support_Agent is read once'
Assert-Equal ($guiCode.Contains($agentLine)) $true 'Support_Agent is checked with the mode of Windows'
$toolConfig = New-Object System.Xml.XmlDocument
$toolConfig.XmlResolver = $null
$toolConfig.Load((Join-Path $PSScriptRoot 'Sources\Tool_Config.xml'))
Assert-Equal "$($toolConfig.SelectNodes('/GUI_Config/Support_Agent').Count)|$($toolConfig.SelectSingleNode('/GUI_Config/Support_Agent').InnerText)|$($toolConfig.SelectNodes('/GUI_Config/Support_Teams').Count)" '1||0' 'Tool_Config.xml: the support agent is off by default, Support_Teams is gone'
Assert-Equal ($gui -match '\^https\?://') $false 'http:// is not accepted for Support_Website'
Assert-Equal ($gui -match 'Start-Process\s+"explorer\.exe"') $false 'Self_X.ps1 starts Explorer with its full path'
Assert-Equal ($gui -match '/c MdmDiagnosticsTool\.exe') $false 'the MDM diagnostics start with the full path of the tool'
Assert-Equal ($gui -match '& explorer\.exe') $false 'the MDM diagnostics open Explorer with its full path'
foreach ($name in 'SelfX_Outlook_Reboot.ps1', 'SelfX_Outlook_TeamsAddIn.ps1', 'SelfX_Word_Reboot.ps1') {
	$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot "Sources\Scripts_to_run\$name"))
	Assert-Equal ($text -match "Start-Process -FilePath '[A-Za-z]+\.exe'") $false "$name does not start the program by a bare name"
}
# Wiki button settings
$w = Get-SelfXWikiSettings -Enabled 'True' -Url 'https://wiki.contoso.example/start' -Name '  Contoso Wiki  '
Assert-Equal $w.Available $true 'wiki: valid https address is available'
Assert-Equal $w.Uri 'https://wiki.contoso.example/start' 'wiki: address is kept'
Assert-Equal $w.Name 'Contoso Wiki' 'wiki: name is trimmed'
Assert-Equal (Get-SelfXWikiSettings -Enabled 'False' -Url 'https://wiki.contoso.example' -Name '').Available $false 'wiki: off by default value'
Assert-Equal (Get-SelfXWikiSettings -Enabled '' -Url 'https://wiki.contoso.example' -Name '').Available $false 'wiki: empty switch is off'
Assert-Equal (Get-SelfXWikiSettings -Enabled 'true' -Url 'https://wiki.contoso.example' -Name '').Available $false 'wiki: only exact True switches it on'
foreach ($badUrl in '', 'http://wiki.contoso.example', 'javascript:alert(1)', 'file:///C:/x', '\\server\share', 'https://user:pw@wiki.contoso.example', 'wiki.contoso.example', "https://wiki.contoso.example/`r`nx", ('https://wiki.contoso.example/' + ('a' * 2000))) {
	$bad = Get-SelfXWikiSettings -Enabled 'True' -Url $badUrl -Name 'x'
	Assert-Equal $bad.Available $false "wiki: rejects '$($badUrl.Substring(0, [Math]::Min(30, $badUrl.Length)))'"
	Assert-Equal ($bad.Warnings.Count -ge 1) $true 'wiki: invalid address gives a warning'
}
$long = Get-SelfXWikiSettings -Enabled 'True' -Url 'https://wiki.contoso.example' -Name ('N' * 60)
Assert-Equal $long.Name.Length 40 'wiki: name is shortened to 40 characters'
Assert-Equal ($long.Warnings.Count -eq 1) $true 'wiki: shortened name gives a warning'
Assert-Equal (Get-SelfXWikiSettings -Enabled 'True' -Url 'https://wiki.contoso.example' -Name "A`tB`0C").Name 'A B C' 'wiki: control characters become spaces'
Assert-Equal (Get-SelfXWikiSettings -Enabled 'True' -Url 'https://wiki.contoso.example' -Name $null).Name '' 'wiki: no name means localized text'

# Publisher ("Provided by"): name without control characters, at most 60 characters; address https only
$p = Get-SelfXProviderSettings -Name '  Contoso IT  ' -Url ' https://IT.Contoso.example/help '
Assert-Equal "$($p.Available)|$($p.Name)|$($p.Uri)|$($p.Warnings.Count)" 'True|Contoso IT|https://it.contoso.example/help|0' 'provider: name trimmed, address checked and normalized'
$p = Get-SelfXProviderSettings -Name '' -Url ''
Assert-Equal "$($p.Available)|$($p.Warnings.Count)" 'False|0' 'provider: empty = not shown, no warning'
$p = Get-SelfXProviderSettings -Name $null -Url 'https://it.contoso.example'
Assert-Equal "$($p.Available)|$($p.Uri)|$($p.Warnings.Count)" 'False||1' 'provider: an address without a name is ignored with a warning'
foreach ($badName in @("Contoso`r`nIT", "Contoso`tIT", "Contoso$([char]0)IT", "Contoso$([char]0x7F)", "Contoso$([char]0x202E)TI", "IT$([char]0x2066)x$([char]0x2069)", "A$([char]0x200F)B", "A$([char]0x2028)B", "A$([char]0x061C)B", "A$([char]0xFEFF)B", "A$([char]0x85)B")) {
	$p = Get-SelfXProviderSettings -Name $badName -Url 'https://it.contoso.example'
	Assert-Equal "$($p.Available)|$($p.Name)|$($p.Uri)|$($p.Warnings.Count)" 'False|||1' 'provider: a name with control or text direction characters is not shown'
}
$p = Get-SelfXProviderSettings -Name ('N' * 61) -Url ''
Assert-Equal "$($p.Available)|$($p.Name.Length)|$($p.Warnings.Count)" 'True|60|1' 'provider: a long name is shortened to 60 characters with a warning'
$rtlName = -join @(0x0634, 0x0631, 0x0643, 0x0629 | ForEach-Object { [char]$_ })
$p = Get-SelfXProviderSettings -Name $rtlName -Url ''
Assert-Equal "$($p.Available)|$($p.Name -ceq $rtlName)" 'True|True' 'provider: a right-to-left name without direction characters is shown'
$p = Get-SelfXProviderSettings -Name '<Contoso> & {0}' -Url ''
Assert-Equal $p.Name '<Contoso> & {0}' 'provider: markup characters stay text (shown only as TextBlock.Text)'
foreach ($badUrl in @('http://it.contoso.example', 'file:///C:/Windows/System32/cmd.exe', 'mailto:it@contoso.example', 'msteams:/l/chat/0/0?users=a%40b.c', 'https://user:pw@it.contoso.example', 'javascript:alert(1)', '\\server\share', 'C:\Windows\notepad.exe')) {
	$p = Get-SelfXProviderSettings -Name 'Contoso IT' -Url $badUrl
	Assert-Equal "$($p.Available)|$($p.Uri)|$($p.Warnings.Count)" 'True||1' "provider: '$badUrl' is refused, the name stays"
}

$self = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\SupportLinks.ps1'))
foreach ($pattern in 'Start-Process', 'Invoke-Expression', '\biex\b', 'Set-ItemProperty', 'New-Item', 'Out-File', 'Set-Content', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Get-ItemProperty') {
	Assert-Equal ($self -match $pattern) $false "SupportLinks.ps1 does not use $pattern"
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
