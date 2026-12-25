<#
.SYNOPSIS
    Test of the default of the status icon on a terminal server (R5b, T2): off unless TerminalServer_Tray = On; the client is unchanged.

.DESCRIPTION
    Checks the rule in the three places that start or offer the status icon: Install.ps1 (Run entry "SelfXTray", Test-SelfXTrayWanted),
    the status icon script (exits at the start) and the window (setting and automatic start). The mode comes from Windows: the product type is
    mocked (WinNT = client, ServerNT / LanmanNT / empty = terminal server). Negative cases: wrong spelling, empty value, unknown product type
    (fail closed = terminal server = icon off), Show_Tray_Icon = False (off whatever the other values say). The Run entry is written only
    below a test key in HKCU; nothing else on the device is changed. Context: user (development PC, CI).

.NOTES
    Name    : Test-TrayDefault.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.2.3

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-04  fubu2k  R5b: first version
    1.1.0    2026-12-04  fubu2k  R5b-R: fail closed for an unexpected mode text (empty, client, no mode, unknown)
    1.2.0    2026-12-04  fubu2k  R4-R2: Show_Status_Page False in the status icon like "no device status" (one rule with the window, Client and
                                 terminal server, the page that a double click and a notification open, no status query, no notification)
    1.2.1    2026-12-05  fubu2k  R7: the service is read from all files of Service\SelfXService; a missing file is an error, not skipped
    1.2.2    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    1.2.3    2026-12-25  fubu2k               Files are read through Open-SelfXFileLimited
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -cne $Expected) { $script:errors.Add("$Message (expected '$Expected', got '$Actual')") }
}
function Assert-True($Condition, $Message) { Assert-Equal ([bool]$Condition) $true $Message }

$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXEnvironment.ps1')
$script:productType = 'WinNT'
function Get-SelfXWindowsProductType { $script:productType }

# Only the functions of Install.ps1, never the rest.
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Install.ps1 parses'
foreach ($name in 'Test-SelfXTrayWanted', 'Set-SelfXTrayRunEntry', 'Get-SelfXInstallTimeSettings', 'Compare-SelfXInstallTimeSettings', 'Open-SelfXFileLimited', 'Read-SelfXXmlFile') {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	. ([scriptblock]::Create($definition.Extent.Text))
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-TrayDefault-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$testKey = 'HKCU:\Software\SelfXTrayDefaultTest-' + [guid]::NewGuid().ToString('N')
try {
	# --- Test-SelfXTrayAllowedInMode (window and status icon) ------------------------------------
	foreach ($value in '', 'Off', 'On', 'on', ' On ', 'Yes', 'True', '1', 'OnX', 'Of') {
		$expectedTs = ("$value".Trim() -ieq 'On')
		Assert-Equal (Test-SelfXTrayAllowedInMode 'TerminalServer' $value) $expectedTs "terminal server, value '$value'"
		Assert-Equal (Test-SelfXTrayAllowedInMode 'Client' $value) $true "client, value '$value': unchanged, always allowed"
	}
	Assert-Equal (Test-SelfXTrayAllowedInMode 'TerminalServer' $null) $false 'terminal server, no value: off'
	# R5b-R (R4): only the exact mode Client gets the client rule; any other text, empty or no mode counts as the terminal server (fail closed).
	Assert-Equal (Test-SelfXTrayAllowedInMode '' 'Off') $false 'empty mode is not the client (fail closed)'
	Assert-Equal (Test-SelfXTrayAllowedInMode 'client' 'Off') $false 'wrong spelling of the mode is not the client (fail closed)'
	Assert-Equal (Test-SelfXTrayAllowedInMode $null 'Off') $false 'no mode is not the client (fail closed)'
	Assert-Equal (Test-SelfXTrayAllowedInMode 'Unknown' '') $false 'an unknown mode text without a value: off (fail closed)'
	Assert-Equal (Test-SelfXTrayAllowedInMode 'client' 'On') $true 'an unknown mode text follows the terminal server rule: On allows the icon'

	# The mode value comes from ConvertTo-SelfXEnvironmentMode (only Client or TerminalServer; unknown product types are TerminalServer).
	# The mode of the mocked product type reaches the rule.
	foreach ($case in @(@('WinNT', '', $true), @('WinNT', 'Off', $true), @('ServerNT', '', $false), @('ServerNT', 'Off', $false), @('ServerNT', 'On', $true), @('LanmanNT', 'Off', $false), @('LanmanNT', 'On', $true), @('', 'Off', $false), @('', 'On', $true), @('Unknown', 'Off', $false))) {
		$script:productType = $case[0]
		Assert-Equal (Test-SelfXTrayAllowedInMode (Get-SelfXEnvironmentMode).Mode $case[1]) $case[2] "product type '$($case[0])', TerminalServer_Tray '$($case[1])'"
	}

	# --- Install.ps1 and the shared rule give the same answer ------------------------------------
	foreach ($show in $true, $false) {
		foreach ($value in '', 'Off', 'On', 'on', 'Yes') {
			foreach ($case in @(@('Client', 'Client'), @('Server', 'TerminalServer'))) {
				$tsTray = [bool]("$value".Trim() -ieq 'On')
				$installer = Test-SelfXTrayWanted -ShowTrayIcon $show -TerminalServerTray $tsTray -Kind $case[0]
				$shared = $show -and (Test-SelfXTrayAllowedInMode $case[1] $value)
				Assert-Equal $installer $shared "installer and shared rule agree (Show_Tray_Icon $show, TerminalServer_Tray '$value', $($case[0]))"
			}
		}
	}
	Assert-Equal (Test-SelfXTrayWanted -ShowTrayIcon $true -TerminalServerTray $false -Kind 'Server') $false 'installer: server, default -> no Run entry'
	Assert-Equal (Test-SelfXTrayWanted -ShowTrayIcon $true -TerminalServerTray $true -Kind 'Server') $true 'installer: server, On -> Run entry'
	Assert-Equal (Test-SelfXTrayWanted -ShowTrayIcon $false -TerminalServerTray $true -Kind 'Server') $false 'installer: Show_Tray_Icon False wins over On'
	Assert-Equal (Test-SelfXTrayWanted -ShowTrayIcon $true -TerminalServerTray $false -Kind 'Client') $true 'installer: client unchanged'
	Assert-Equal (Test-SelfXTrayWanted -ShowTrayIcon $true -TerminalServerTray $false -Kind 'client') $false 'installer: wrong spelling of the kind counts as server (fail closed)'

	# --- Tool_Config.xml: default Off, parsing --------------------------------------------------
	$shipped = Read-SelfXXmlFile -Path (Join-Path $sources 'Tool_Config.xml')
	Assert-Equal "$($shipped.GUI_Config.TerminalServer_Tray)".Trim() 'Off' 'Tool_Config.xml: TerminalServer_Tray is Off by default'
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig $shipped).TerminalServer_Tray) $false 'settings: default Off -> $false'
	function New-Config([string]$Fragment) { $xml = New-Object System.Xml.XmlDocument; $xml.LoadXml("<GUI_Config>$Fragment</GUI_Config>"); return $xml }
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig (New-Config '')).TerminalServer_Tray) $false 'settings: element missing -> $false'
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig (New-Config '<TerminalServer_Tray>On</TerminalServer_Tray>')).TerminalServer_Tray) $true 'settings: On -> $true'
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig (New-Config '<TerminalServer_Tray> on </TerminalServer_Tray>')).TerminalServer_Tray) $true 'settings: " on " -> $true'
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig (New-Config '<TerminalServer_Tray>Yes</TerminalServer_Tray>')).TerminalServer_Tray) $false 'settings: Yes -> $false'
	Assert-Equal ((Get-SelfXInstallTimeSettings -ToolConfig (New-Config '<TerminalServer_Tray></TerminalServer_Tray>')).TerminalServer_Tray) $false 'settings: empty -> $false'
	# A change of the setting counts as an install-time change (a configuration-only update must not apply it silently).
	$offFile = Join-Path $temp 'Off.xml'; $onFile = Join-Path $temp 'On.xml'
	[IO.File]::WriteAllText($offFile, '<GUI_Config><TerminalServer_Tray>Off</TerminalServer_Tray></GUI_Config>')
	[IO.File]::WriteAllText($onFile, '<GUI_Config><TerminalServer_Tray>On</TerminalServer_Tray></GUI_Config>')
	Assert-Equal ((@(Compare-SelfXInstallTimeSettings -InstalledFile $offFile -PackageFile $onFile)) -join ',') 'TerminalServer_Tray' 'configuration-only update: the change is reported as an install-time setting'
	Assert-Equal @(Compare-SelfXInstallTimeSettings -InstalledFile $offFile -PackageFile $offFile).Count 0 'configuration-only update: no change, no difference'

	# --- Run entry (test key below HKCU) --------------------------------------------------------
	[void](New-Item -Path $testKey -Force)
	$exe = 'C:\Program Files\SelfXService\App\SelfX.exe'
	foreach ($case in @(@('Server', $true, $false, $false), @('Server', $true, $true, $true), @('Server', $false, $true, $false), @('Client', $true, $false, $true), @('Client', $false, $false, $false))) {
		$kind = $case[0]; $show = $case[1]; $tsTray = $case[2]; $expected = $case[3]
		Remove-ItemProperty -Path $testKey -Name 'SelfXTray' -ErrorAction SilentlyContinue
		Set-SelfXTrayRunEntry -LauncherExe $exe -ShowTrayIcon (Test-SelfXTrayWanted -ShowTrayIcon $show -TerminalServerTray $tsTray -Kind $kind) -RunKey $testKey
		$value = (Get-ItemProperty -Path $testKey -ErrorAction Stop).SelfXTray
		Assert-Equal ($null -ne $value) $expected "Run entry ($kind, TerminalServer_Tray $tsTray, Show_Tray_Icon $show)"
		if ($expected) { Assert-Equal $value "`"$exe`" /tray" "Run entry value ($kind): the launcher with /tray" }
	}
	# An entry of an earlier version is removed when the icon is off.
	Set-ItemProperty -Path $testKey -Name 'SelfXTray' -Value 'old'
	Set-SelfXTrayRunEntry -LauncherExe $exe -ShowTrayIcon (Test-SelfXTrayWanted -ShowTrayIcon $true -TerminalServerTray $false -Kind 'Server') -RunKey $testKey
	Assert-Equal ($null -eq (Get-ItemProperty -Path $testKey).SelfXTray) $true 'server update without the setting: the old Run entry is removed'

	# --- The three places use the one rule -------------------------------------------------------
	$tray = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
	Assert-True ($tray -match "Test-SelfXTrayAllowedInMode\s+\(Get-SelfXEnvironmentMode\)\.Mode\s+\(Get-TrayConfig\s+'TerminalServer_Tray'") 'SelfX_Tray.ps1: the start checks the rule'
	Assert-True ($tray.IndexOf('Test-SelfXTrayAllowedInMode') -lt $tray.IndexOf('Add-Type -AssemblyName System.Windows.Forms')) 'SelfX_Tray.ps1: the check comes before the icon is created'
	$window = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
	Assert-True ($window -match '\$Show_Tray_Setting\s*=.*Test-SelfXTrayAllowedInMode \$Global:SelfX_Environment\.Mode \(Get-SelfXText "TerminalServer_Tray"') 'Self_X.ps1: the window offers and starts the icon only by the rule'
	$install = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
	Assert-Equal ([regex]::Matches($install, 'Set-SelfXTrayRunEntry -LauncherExe').Count -ge 2) $true 'Install.ps1: both Run entry writers exist'
	foreach ($m in [regex]::Matches($install, 'Set-SelfXTrayRunEntry -LauncherExe[^\r\n]*')) {
		Assert-True ($m.Value -match 'Test-SelfXTrayWanted|-ShowTrayIcon \$TrayWanted\b') "Install.ps1: a Run entry is only written with the result of Test-SelfXTrayWanted ($($m.Value.Substring(0, [Math]::Min(60, $m.Value.Length))))"
	}
	# The client of the service is not part of this change: the tray host and the pipe code do not mention the setting.
	# R7: the service is all .cs files of Service\SelfXService. A file of the list that is missing is an error, never skipped.
	$clientFiles = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | ForEach-Object { 'Service\SelfXService\' + $_.Name }) + 'Service\SelfXLauncher.cs'
	Assert-True ($clientFiles.Count -gt 2) 'the parts of the service are found'
	foreach ($rel in $clientFiles) {
		$p = Join-Path $PSScriptRoot $rel
		Assert-True (Test-Path -LiteralPath $p -PathType Leaf) "$rel exists"
		if (Test-Path -LiteralPath $p) { Assert-True (-not [IO.File]::ReadAllText($p).Contains('TerminalServer_Tray')) "$rel does not know the setting (the client and the pipe are unchanged)" }
	}
} finally {
	if (Test-Path -LiteralPath $testKey) { Remove-Item -LiteralPath $testKey -Recurse -Force -ErrorAction SilentlyContinue }
	try { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue } catch { }
}
# R4-R2 (3): the device status is shown only when the view allows it (TerminalServer_Health) and Show_Status_Page is True. One rule for
# the window and the status icon (Test-SelfXStatusPageShown); without it the icon opens the start page and asks for no status.
$hasStatusRule = [bool](Get-Command Test-SelfXStatusPageShown -ErrorAction SilentlyContinue)
Assert-True $hasStatusRule 'R4-R2: Test-SelfXStatusPageShown exists'
if ($hasStatusRule) {
	$client = Get-SelfXViewScope -Mode 'Client' -HealthAccess 'Everyone' -IsAdmin $false
	$tsOff = Get-SelfXViewScope -Mode 'TerminalServer' -HealthAccess (ConvertTo-SelfXHealthAccess 'TerminalServer' 'Off') -IsAdmin $true
	$tsAdmin = Get-SelfXViewScope -Mode 'TerminalServer' -HealthAccess (ConvertTo-SelfXHealthAccess 'TerminalServer' 'AdminOnly') -IsAdmin $true
	foreach ($case in @(@($client, 'True', $true), @($client, 'False', $false), @($client, 'false', $false), @($client, '', $true), @($tsOff, 'True', $false), @($tsOff, 'False', $false), @($tsAdmin, 'True', $true), @($tsAdmin, 'False', $false))) {
		Assert-Equal (Test-SelfXStatusPageShown -View $case[0] -ShowStatusPage $case[1]) $case[2] "R4-R2: status shown with health $($case[0].Health) and Show_Status_Page '$($case[1])'"
	}
	Assert-Equal (Get-SelfXStatusOpenPage -StatusShown $true) 'Status' 'R4-R2: with the device status a click opens the page Status'
	Assert-Equal (Get-SelfXStatusOpenPage -StatusShown $false) '' 'R4-R2: without the device status a click opens the start page'
}
$trayAll = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
$guiAll = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
Assert-True ($trayAll.Contains('$Global:Tray_StatusShown = Test-SelfXStatusPageShown -View $Global:Tray_View -ShowStatusPage (Get-TrayConfig ''Show_Status_Page'' ''True'')') -and $guiAll.Contains('If(-not (Test-SelfXStatusPageShown -View $Global:SelfX_View -ShowStatusPage (Get-SelfXText "Show_Status_Page" "True"))) { $Nav_Status.Visibility = ''Collapsed'' }')) 'R4-R2: the window and the status icon use the same rule for the device status'
Assert-True (-not ($trayAll -match '\$Global:Tray_View\.Health') -and ([regex]::Matches($trayAll, 'Open-SelfX ''Status''')).Count -eq 0 -and ([regex]::Matches($trayAll, 'Open-SelfX \$Global:Tray_OpenPage')).Count -ge 4) 'R4-R2: the status icon decides with Tray_StatusShown only and opens the page of Get-SelfXStatusOpenPage (double click, notification, menu)'
Assert-True ($trayAll.Contains('If($Global:Tray_Job -or -not $Global:Tray_StatusShown) { return }')) 'R4-R2: without the device status the icon asks for no status (and so shows no notification about problems)'
Assert-True ($guiAll.Contains('If(($Name -eq ''Status'') -and ($Nav_Status.Visibility -ne ''Visible'')) { $Name = ''Troubleshooting'' }')) 'R4-R2: the window shows the start page for -Page Status while the page is hidden'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
