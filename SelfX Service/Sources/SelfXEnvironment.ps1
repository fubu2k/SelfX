<#
.SYNOPSIS
    Mode of SelfX (Client or TerminalServer, from Windows) and the TerminalServer classification of actions and repairs.

.DESCRIPTION
    Shared by the window (Self_X.ps1), the status icon (SelfX_Tray.ps1) and the health collection (HealthStatus.ps1, run as
    SYSTEM by the service). Dot-sourcing defines functions only.
    The mode comes from Windows, never from a setting: ProductType WinNT (Windows 11) = Client; ServerNT (Windows Server, also
    Windows Enterprise multi-session) and LanmanNT (domain controller) = TerminalServer; a value that cannot be read or is unknown =
    TerminalServer, marked as not valid so that the caller can log it (fail closed). The value is
    HKLM\SYSTEM\CurrentControlSet\Control\ProductOptions\ProductType, which every user can read; the service reads the same product
    type with RtlGetVersion. An Environment_Mode element in Tool_Config.xml (earlier build) is ignored.
    With TerminalServer only entries classified Show are offered (<TerminalServer>Show</TerminalServer> in Issues_List.xml,
    TerminalServer="Show" in Health_Config.xml); a missing or any other value is Hide. With Client everything is offered.
    The service (SelfXService.cs) applies the same rules to RUN, because the window is no security boundary.

.NOTES
    Name    : SelfXEnvironment.ps1
    Package : SelfX Service
    Context : User (window, status icon) and System (health collection)
    Version : 3.1.7

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Initial version (Environment_Mode, classification Show or Hide)
    3.1.0    2026-11-28  fubu2k               TerminalServer_Health (Off or AdminOnly) and the view of a user: device status, rows of the class Server,
                                              kinds of connection (ConvertTo-SelfXHealthAccess, Test-SelfXElevatedAdministrator, Get-SelfXViewScope)
    3.1.0    2026-11-28  fubu2k               The mode comes from the product type of Windows (Get-SelfXWindowsProductType); Environment_Mode of
                                              Tool_Config.xml is no longer read
    3.1.0    2026-11-29  fubu2k               Repairs that only open a fixed page of the Settings app (Remediation Settings in Health_Config.xml):
                                              fixed list of pages (Get-SelfXSettingsUri), classified under the key ms-settings:<page>
    3.1.1    2026-12-04  fubu2k               R8b: Test-SelfXEntryInEnvironment (catalogue element Environment; an entry for a terminal server is never offered on a client)
    3.1.2    2026-12-04  fubu2k               R8b-R: Get-SelfXSendLogsTooltipKey (tooltip of "Send logs to support" on a terminal server)
    3.1.3    2026-12-04  fubu2k               R5b: Test-SelfXTrayAllowedInMode (TerminalServer_Tray: the status icon is off on a terminal server unless it is On),
                                              Get-SelfXUserLogOrder (where the user log goes: Local first on a terminal server, Users first on a client)
    3.1.4    2026-12-04  fubu2k               R5b-R: fail closed for an unexpected mode text: only the exact mode Client gets the client rule in
                                              Test-SelfXShownInEnvironment, ConvertTo-SelfXHealthAccess, Test-SelfXTrayAllowedInMode, Get-SelfXUserLogOrder
                                              and Test-SelfXRemediationOffered; any other text, empty or no mode is treated as TerminalServer
    3.1.5    2026-12-04  fubu2k               R4-R2: Test-SelfXStatusPageShown (one rule for the window and the status icon: device status only when the
                                              view allows it and Show_Status_Page is True) and Get-SelfXStatusOpenPage (page of a click on the icon)
    3.1.6    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.7    2026-12-09  fubu2k               Settings pages: second fixed list of pages for catalogue actions with Context Settings (Get-SelfXCatalogSettingsUri);
                                              the list of the device status stays windowsupdate-action only; both lists compare ordinal
                                              (Test-SelfXSettingsPageListed): -cin ignored invisible characters such as a zero width space
#>

function ConvertTo-SelfXEnvironmentMode {
	# Product type of Windows -> Mode = 'Client' or 'TerminalServer'. Only WinNT (case is ignored) is Client. ServerNT and LanmanNT are
	# TerminalServer; an empty or unknown value is TerminalServer with Valid = $false (fail closed).
	param([AllowNull()][AllowEmptyString()][string]$ProductType)
	$text = "$ProductType".Trim()
	if ($text -ieq 'WinNT') { return [pscustomobject]@{ Mode = 'Client'; Valid = $true } }
	return [pscustomobject]@{ Mode = 'TerminalServer'; Valid = ($text -ieq 'ServerNT' -or $text -ieq 'LanmanNT') }
}

function Get-SelfXWindowsProductType {
	# ProductType of the running Windows (WinNT, ServerNT or LanmanNT); '' when it cannot be read.
	try { return [string](Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions' -Name ProductType -ErrorAction Stop).ProductType }
	catch { return '' }
}

function Read-SelfXEnvironmentXml {
	# Reads an XML settings file without DTD and without resolving external resources. Throws when it cannot be read.
	param([Parameter(Mandatory = $true)][string]$Path)
	$settings = New-Object System.Xml.XmlReaderSettings
	$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
	$settings.XmlResolver = $null
	$document = New-Object System.Xml.XmlDocument
	$document.XmlResolver = $null
	$reader = [System.Xml.XmlReader]::Create($Path, $settings)
	try { $document.Load($reader) } finally { $reader.Dispose() }
	return $document
}

function Get-SelfXEnvironmentMode {
	# The mode of this Windows (see ConvertTo-SelfXEnvironmentMode). No parameter: nothing a user writes can change it.
	return ConvertTo-SelfXEnvironmentMode (Get-SelfXWindowsProductType)
}

function Test-SelfXShownInEnvironment {
	# $true when an entry with this classification is offered in the mode: always with Client, only Show (exact) with TerminalServer.
	# Only the exact mode Client is the client; any other text, empty or no mode is treated as TerminalServer (fail closed).
	param([string]$Mode, [AllowNull()][AllowEmptyString()][string]$Classification)
	if ($Mode -ceq 'Client') { return $true }
	return ("$Classification".Trim() -ceq 'Show')
}

function Get-SelfXSendLogsTooltipKey {
    # Tooltip of "Send logs to support" (tile of the system information and button of the navigation): the text of the session report
    # only on a terminal server with the user action of the own session, otherwise the text of the device report.
    param([string]$Mode, $Action)
    if (($Mode -ceq 'TerminalServer') -and $Action -and (([string]$Action.Post_Action).Trim() -ceq 'MailSessionReport')) { return 'Tooltip_SendSessionLogs' }
    return 'Tooltip_SendLogs'
}

function Test-SelfXEntryInEnvironment {
	# $true when an entry with this Environment element is offered in the mode. No element = every mode. TerminalServer (exact, case
	# sensitive) = only the mode TerminalServer; any other value is never offered (fail closed). Client never offers an entry with an Environment.
	param([string]$Mode, [AllowNull()][AllowEmptyString()][string]$Environment)
	$value = "$Environment".Trim()
	if (-not $value) { return $true }
	return ($value -ceq 'TerminalServer' -and $Mode -ceq 'TerminalServer')
}

function ConvertTo-SelfXHealthAccess {
	# Who gets the device status (the same rule as the service): Everyone with Client; with TerminalServer AdminOnly only for exactly
	# that value (case is ignored), otherwise Off (default, empty, any other value). A mode other than exactly Client is TerminalServer.
	param([string]$Mode, [AllowNull()][AllowEmptyString()][string]$Value)
	if ($Mode -ceq 'Client') { return 'Everyone' }
	if ("$Value".Trim() -ieq 'AdminOnly') { return 'AdminOnly' }
	return 'Off'
}

function Test-SelfXTrayAllowedInMode {
	# R5b (T2): may the status icon run? Always with Client. With TerminalServer only when TerminalServer_Tray is exactly On (case is
	# ignored); empty, missing or any other value = no. Show_Tray_Icon is checked by the caller, as before. The same rule as Install.ps1
	# (Test-SelfXTrayWanted), which cannot load this file. A mode other than exactly Client is TerminalServer (fail closed).
	param([string]$Mode, [AllowNull()][AllowEmptyString()][string]$Value)
	if ($Mode -ceq 'Client') { return $true }
	return ("$Value".Trim() -ieq 'On')
}

function Get-SelfXUserLogOrder {
	# R5b (T6): the places of the user log, in the order they are tried by the writer (SelfXLog.ps1) and read by the reports: 'Local' =
	# %LOCALAPPDATA%\SelfX\Logs of the user, 'Users' = ProgramData\SelfXService\Logs\Users\<SID>. On a terminal server the log goes to the profile
	# (Local first; Users is only the fallback), so a profile solution takes it along. On a client Users is first and Local the fallback,
	# as before. The one place that decides the order; Mode comes from Windows when it is empty. A mode text that is set but is not exactly
	# Client is the terminal server (fail closed).
	param([string]$Mode = '')
	if (-not $Mode) { $Mode = [string](Get-SelfXEnvironmentMode).Mode }
	if ($Mode -ceq 'Client') { return @('Users', 'Local') }
	return @('Local', 'Users')
}

function Test-SelfXElevatedAdministrator {
	# True when this process runs with the elevated token of a member of Administrators (S-1-5-32-544). The filtered token of an
	# administrator without elevation (UAC) is false, as in the service.
	try {
		$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
		return $principal.IsInRole((New-Object Security.Principal.SecurityIdentifier('S-1-5-32-544')))
	} catch { return $false }
}

function Get-SelfXViewScope {
	# What the window, the status icon, the ticket and the text for Copilot show to this user:
	#   TerminalServer = the kinds of connection (LAN, Wi-Fi, mobile, VPN) are left out (they do not matter on a terminal server);
	#   ServerRows     = rows of the class Server (device, Windows, management, addresses): always with Client, with TerminalServer only
	#                    for elevated administrators;
	#   Health         = device status: Everyone, or AdminOnly and an elevated administrator. The service checks this on its own.
	param([string]$Mode, [string]$HealthAccess, [bool]$IsAdmin)
	$terminalServer = $Mode -ceq 'TerminalServer'
	return [pscustomobject]@{
		TerminalServer = $terminalServer
		ServerRows     = (-not $terminalServer) -or $IsAdmin
		Health         = ($HealthAccess -ceq 'Everyone') -or ($HealthAccess -ceq 'AdminOnly' -and $IsAdmin)
	}
}

function Test-SelfXStatusPageShown {
	# $true when the device status is shown: the view allows it (Health of Get-SelfXViewScope) and Show_Status_Page is True (case
	# ignored; empty = not set = True). The window hides the page Device status, the status icon shows no status, no status menu lines
	# and no notifications about problems, and asks the service for no status.
	param([object]$View, [AllowNull()][AllowEmptyString()][string]$ShowStatusPage)
	if ($null -eq $View -or -not [bool]$View.Health) { return $false }
	$value = "$ShowStatusPage".Trim()
	return (-not $value) -or ($value -ieq 'True')
}

function Get-SelfXStatusOpenPage {
	# Page that a double click or a click on a notification of the status icon opens: Status with the device status, else '' (the
	# start page of the window).
	param([bool]$StatusShown)
	if ($StatusShown) { return 'Status' }
	return ''
}

# Pages of the Settings app that a repair may open (Remediation Settings in Health_Config.xml). Fixed list in the code: the
# configuration only chooses one of them, it can never name another address, protocol or program.
$script:SelfXSettingsPages = @('windowsupdate-action')

function Test-SelfXSettingsPageListed {
	# True when the page is exactly (ordinal: same characters, same case) one of the list. -cin would compare with the rules of a culture,
	# which ignore invisible characters such as a zero width space; such a name must never count as a page of the list.
	param([AllowNull()][AllowEmptyString()][string]$Page, [string[]]$List)
	foreach ($entry in $List) { if ([string]::Equals("$Page", $entry, [StringComparison]::Ordinal)) { return $true } }
	return $false
}

function Get-SelfXSettingsUri {
	# Page of the fixed list -> 'ms-settings:<page>'; any other value (also another case, spaces, invisible characters or a full
	# address) -> ''.
	param([AllowNull()][AllowEmptyString()][string]$Page)
	if (Test-SelfXSettingsPageListed -Page $Page -List $script:SelfXSettingsPages) { return "ms-settings:$Page" }
	return ''
}

# Pages of the Settings app that a catalogue action may open (Context Settings, field Settings in Issues_List.xml). A list of its own:
# the repairs of the device status keep theirs. Every page is in the ms-settings: list of Microsoft Learn for Windows 11 and not marked
# deprecated. The catalogue is configuration: it only chooses one of these names, never an address, a protocol, a parameter or a program.
$script:SelfXCatalogSettingsPages = @('privacy-microphone', 'privacy-webcam', 'bluetooth', 'printers', 'display', 'signinoptions')

function Get-SelfXCatalogSettingsUri {
	# Page of the fixed list of the catalogue -> 'ms-settings:<page>'; any other value (another case, spaces, invisible characters, a
	# full address, a parameter, a page of the device status) -> ''.
	param([AllowNull()][AllowEmptyString()][string]$Page)
	if (Test-SelfXSettingsPageListed -Page $Page -List $script:SelfXCatalogSettingsPages) { return "ms-settings:$Page" }
	return ''
}

function Get-SelfXRemediationClassification {
	# Script name (lower case) -> $true when every remediation of Health_Config.xml with this Script is classified Show.
	# A repair that opens a page of the Settings app (attribute Settings) has the key ms-settings:<page>.
	# An unreadable file gives an empty table: with TerminalServer no repair is then offered.
	param([Parameter(Mandatory = $true)][string]$HealthConfigPath)
	$table = @{}
	try { $document = Read-SelfXEnvironmentXml -Path $HealthConfigPath }
	catch { return $table }
	foreach ($remediation in @($document.SelectNodes('/HealthConfig/Remediations/Remediation'))) {
		$key = "$($remediation.GetAttribute('Script'))".Trim().ToLowerInvariant()
		if (-not $key) { $key = (Get-SelfXSettingsUri $remediation.GetAttribute('Settings')).ToLowerInvariant() }
		if (-not $key) { continue }
		$shown = Test-SelfXShownInEnvironment 'TerminalServer' $remediation.GetAttribute('TerminalServer')
		if ($table.ContainsKey($key)) { $table[$key] = $table[$key] -and $shown } else { $table[$key] = $shown }
	}
	return $table
}

function Test-SelfXRemediationOffered {
	# $true when the repair with this Script is offered in the mode (Client: always; TerminalServer: only when classified Show). A mode
	# other than exactly Client is TerminalServer (fail closed).
	param([string]$Mode, [string]$Script, [hashtable]$Classification)
	if ($Mode -ceq 'Client') { return $true }
	$key = "$Script".Trim().ToLowerInvariant()
	return [bool]($Classification -and $Classification.ContainsKey($key) -and $Classification[$key])
}
