<#
.SYNOPSIS
    Test of remote help in the window (Self_X.ps1): Get-SelfXRemoteHelpPath, Test-SelfXQuickAssistPackage, Get-SelfXRemoteHelpOffer
    (tile and row of the help window, TerminalServer_RemoteHelp) and Start-SelfXRemoteHelp (the one way to start it).

.DESCRIPTION
    Uses temporary files and mocks; starts no program and changes nothing on the device. Context: user.
    The mode is set by a mock of Get-SelfXWindowsProductType (SelfXEnvironment.ps1), because the CI runs on Windows Server.

.NOTES
    Name    : Test-RemoteHelp.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.2.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-11-23  fubu2k               Initial version (Get-SelfXRemoteHelpPath)
    1.1.0    2026-11-30  fubu2k               Offer of the tile and the help window (Client, terminal server with TerminalServer_RemoteHelp
                                              missing, Off, On and invalid values), Quick Assist as file or Store app, one start function,
                                              path with spaces, static checks, Tool_Config.xml and the documentation
    1.2.0    2026-11-30  fubu2k               An unknown or empty tool starts nothing (one warning, value not logged); the mock of Get-AppxPackage
                                              checks name, -AllUsers and -ErrorAction; static: one Get-AppxPackage call with the fixed name
    1.2.1    2026-12-25  fubu2k               Stand-ins for the elevation check of links (Open-SelfXUriUnelevated, Test-SelfXElevatedOverDesktop)
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -ne $Expected) { $script:errors.Add("$Message (expected '$Expected', got '$Actual')") }
}
$guiPath = Join-Path $PSScriptRoot 'Sources\Self_X.ps1'
$parseErrors = $null
$guiAst = [Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$null, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Self_X.ps1 parses'
function Get-FunctionText($Name) {
	$definition = $guiAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "Self_X.ps1 defines $Name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	return $definition.Extent.Text
}
# Dot-sourced here (script scope), not inside a function, so the functions stay visible.
. ([scriptblock]::Create((Get-FunctionText 'Get-SelfXRemoteHelpPath')))
. ([scriptblock]::Create((Get-FunctionText 'Test-SelfXQuickAssistPackage')))
. ([scriptblock]::Create((Get-FunctionText 'Get-SelfXRemoteHelpOffer')))
. ([scriptblock]::Create((Get-FunctionText 'Start-SelfXRemoteHelp')))
. (Join-Path $PSScriptRoot 'Sources\SelfXEnvironment.ps1')

# Mocks: log, product type of Windows.
$script:log = New-Object System.Collections.Generic.List[string]
function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $script:log.Add("$Level|$Message") }
$script:productType = 'WinNT'
function Get-SelfXWindowsProductType { return $script:productType }
function Get-ModeOf([string]$ProductType) { $script:productType = $ProductType; return (Get-SelfXEnvironmentMode).Mode }

# --- Get-SelfXRemoteHelpPath -----------------------------------------------------------------------------------------------------
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXRemoteHelpTest_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
	$signed = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	$unsigned = Join-Path $temp 'RemoteHelp.exe'
	[IO.File]::WriteAllText($unsigned, 'not a program')
	$folder = Join-Path $temp 'Folder.exe'
	New-Item -ItemType Directory -Path $folder | Out-Null

	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path (Join-Path $temp 'missing.exe'))) $true 'a missing file is not Remote Help'
	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path $unsigned)) $true 'an unsigned file is not Remote Help'
	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path $folder)) $true 'a folder is not Remote Help'
	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path $signed)) $true 'a file with another signer is not Remote Help (default signer pattern)'
	Assert-Equal ((Get-SelfXRemoteHelpPath -Path $signed -SubjectPattern '*')) $signed 'a validly signed file with a matching signer is accepted'
	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path $signed -SubjectPattern 'CN=Nobody,*')) $true 'a signer that does not match is refused'
	# A folder and file name with spaces (like "Remote Help\RemoteHelp.exe"): the full path comes back as one value.
	$spaced = Join-Path $temp 'Remote Help'
	New-Item -ItemType Directory -Path $spaced | Out-Null
	$spacedExe = Join-Path $spaced 'Remote Help Copy.exe'
	Copy-Item -LiteralPath $signed -Destination $spacedExe
	Assert-Equal (Get-SelfXRemoteHelpPath -Path $spacedExe -SubjectPattern '*') $spacedExe 'a signed file in a path with spaces is returned whole'
	$spacedUnsigned = Join-Path $spaced 'Remote Help.exe'
	[IO.File]::WriteAllText($spacedUnsigned, 'not a program')
	Assert-Equal ($null -eq (Get-SelfXRemoteHelpPath -Path $spacedUnsigned -SubjectPattern '*')) $true 'an unsigned file in a path with spaces is not Remote Help'
}
finally {
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- Test-SelfXQuickAssistPackage (Get-AppxPackage mocked) ------------------------------------------------------------------------
$script:appx = @()
$script:appxThrows = $false
$script:appxNames = New-Object System.Collections.Generic.List[string]
function Get-AppxPackage { param([string]$Name, $ErrorAction, [switch]$AllUsers) $script:appxNames.Add("$Name|$AllUsers|$ErrorAction"); if ($script:appxThrows) { throw [System.UnauthorizedAccessException]::new('denied') }; return $script:appx }
$script:appx = @([pscustomobject]@{ PackageFamilyName = 'MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe'; Status = 'Ok' })
Assert-Equal (Test-SelfXQuickAssistPackage) $true 'Quick Assist: the Store app of Microsoft is found'
$script:appx = @([pscustomobject]@{ PackageFamilyName = 'MicrosoftCorporationII.QuickAssist_abcdefghijklm'; Status = 'Ok' })
Assert-Equal (Test-SelfXQuickAssistPackage) $false 'Quick Assist: a package with the same name of another publisher does not count'
$script:appx = @([pscustomobject]@{ PackageFamilyName = 'MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe'; Status = 'Modified' })
Assert-Equal (Test-SelfXQuickAssistPackage) $false 'Quick Assist: a package that is not in order does not count'
$script:appx = @()
Assert-Equal (Test-SelfXQuickAssistPackage) $false 'Quick Assist: no package'
$script:appxThrows = $true
$script:log.Clear()
Assert-Equal (Test-SelfXQuickAssistPackage) $false 'Quick Assist: packages that cannot be read count as not installed'
Assert-Equal (@($script:log | Where-Object { $_ -like 'Warning|*UnauthorizedAccessException*' }).Count) 1 'Quick Assist: a log line with the type of the error only'
$script:appxThrows = $false
Assert-Equal (@($script:appxNames | Where-Object { $_ -cne 'MicrosoftCorporationII.QuickAssist|False|Stop' }).Count) 0 'Quick Assist: Get-AppxPackage is asked only for the fixed name, for the signed-in user, with ErrorAction Stop'
Assert-Equal ($script:appxNames.Count -gt 0) $true 'Quick Assist: the mock of Get-AppxPackage was called'
Remove-Item Function:\Get-AppxPackage

# --- Get-SelfXRemoteHelpOffer -----------------------------------------------------------------------------------------------------
$rh = 'C:\Program Files\Remote Help\RemoteHelp.exe'
$never = { throw 'the probe must not run here' }
$yes = { $true }
$no = { $false }
$offer = { param($Mode, $Show, $Setting, $Path, $Exe, $Package) Get-SelfXRemoteHelpOffer -Mode $Mode -ShowTools $Show -Setting $Setting -RemoteHelpPath $Path -QuickAssistExe $Exe -QuickAssistPackage $Package }
$state = { param($o) "$($o.Visible)|$($o.Tool)|$($o.Path)|$($o.Reason)" }
$warnings = { param($o) @($o.Logs | Where-Object { $_.Level -ceq 'Warning' }).Count }

$client = Get-ModeOf 'WinNT'
Assert-Equal $client 'Client' 'mock: Windows 11 (WinNT) is the mode Client'
foreach ($setting in $null, '', 'Off', 'On', 'Yes', 'C:\Windows\System32\cmd.exe') {
	Assert-Equal (& $state (& $offer $client $true $setting $rh $never $never)) "True|RemoteHelp|$rh|" "Client, TerminalServer_RemoteHelp '$setting': Remote Help as before"
	Assert-Equal (& $state (& $offer $client $true $setting '' $never $never)) 'True|QuickAssist||' "Client, TerminalServer_RemoteHelp '$setting': Quick Assist as before, without checking it"
	Assert-Equal (& $state (& $offer $client $false $setting $rh $never $never)) 'False|||Tools' "Client, TerminalServer_RemoteHelp '$setting': no tile and no row without Show_SystemInfo_Intune_Actions"
}
Assert-Equal (& $warnings (& $offer $client $true 'Yes' '' $never $never)) 1 'Client: an invalid value is still reported (no effect on Windows 11)'
Assert-Equal (& $warnings (& $offer $client $true 'On' '' $never $never)) 0 'Client: On gives no warning'

foreach ($productType in 'ServerNT', 'LanmanNT', '', 'Unknown') {
	$server = Get-ModeOf $productType
	Assert-Equal $server 'TerminalServer' "mock: product type '$productType' is the mode TerminalServer"
	foreach ($setting in $null, '', '   ', 'Off', 'off', 'OFF') {
		$o = & $offer $server $true $setting $rh $never $never
		Assert-Equal (& $state $o) 'False|||Setting' "Terminal server ($productType), TerminalServer_RemoteHelp '$setting': no tile, no row"
		Assert-Equal (& $warnings $o) 0 "Terminal server ($productType), TerminalServer_RemoteHelp '$setting': no warning"
		Assert-Equal (@($o.Logs | Where-Object { $_.Level -ceq 'Info' }).Count) 1 "Terminal server ($productType), TerminalServer_RemoteHelp '$setting': one log line"
	}
	foreach ($setting in 'Yes', 'True', '1', 'Onn', 'On;Off', 'C:\Program Files\Remote Help\RemoteHelp.exe', '..\..\Windows\System32\cmd.exe', '\\server\share\x.exe', "On`nOff", 'ms-quick-assist:') {
		$o = & $offer $server $true $setting $rh $never $never
		Assert-Equal (& $state $o) 'False|||Setting' "Terminal server ($productType), invalid TerminalServer_RemoteHelp '$setting': no tile, no row"
		Assert-Equal (& $warnings $o) 1 "Terminal server ($productType), invalid TerminalServer_RemoteHelp '$setting': one warning"
		Assert-Equal (@($o.Logs | Where-Object { $_.Text.Contains($setting) -and $setting.Length -gt 3 }).Count) 0 "Terminal server ($productType), invalid TerminalServer_RemoteHelp '$setting': the value is not in the log"
	}
	foreach ($setting in 'On', 'on', ' ON ') {
		Assert-Equal (& $state (& $offer $server $true $setting $rh $never $never)) "True|RemoteHelp|$rh|" "Terminal server ($productType), On '$setting', Remote Help installed: tile and row with Remote Help (Quick Assist is not checked)"
		Assert-Equal (& $state (& $offer $server $true $setting '' $yes $never)) 'True|QuickAssist||' "Terminal server ($productType), On, quickassist.exe there: Quick Assist"
		Assert-Equal (& $state (& $offer $server $true $setting '' $no $yes)) 'True|QuickAssist||' "Terminal server ($productType), On, Store app of Quick Assist: Quick Assist"
		$o = & $offer $server $true $setting '' $no $no
		Assert-Equal (& $state $o) 'False|||NotInstalled' "Terminal server ($productType), On, neither installed: no tile, no row"
		Assert-Equal "$(& $warnings $o)|$(@($o.Logs | Where-Object { $_.Level -ceq 'Info' }).Count)" '0|1' "Terminal server ($productType), On, neither installed: one log line, no warning"
		$o = & $offer $server $true $setting '' $never $never
		Assert-Equal "$(& $state $o)|$(& $warnings $o)" 'False|||NotInstalled|1' "Terminal server ($productType), On, the check fails: nothing shown, a warning"
		Assert-Equal (& $state (& $offer $server $false $setting $rh $never $never)) 'False|||Tools' "Terminal server ($productType), On without Show_SystemInfo_Intune_Actions: no tile, no row"
	}
}
# The row of the help window follows the tile: both use Tool of this one result, and Tool is empty whenever nothing is shown.
foreach ($o in @((& $offer 'TerminalServer' $true 'Off' $rh $never $never), (& $offer 'TerminalServer' $true 'On' '' $no $no), (& $offer 'Client' $false 'On' $rh $never $never))) {
	Assert-Equal "$($o.Visible)|$($o.Tool)|$($o.Path)" 'False||' 'hidden offer: no tool and no path (no row in the help window)'
}

# --- Start-SelfXRemoteHelp (Start-Process and Test-Path mocked) -------------------------------------------------------------------
$script:started = New-Object System.Collections.Generic.List[object]
function Start-Process { param([string]$FilePath, [object[]]$ArgumentList) $script:started.Add([pscustomobject]@{ FilePath = $FilePath; Arguments = $(if ($null -eq $ArgumentList) { 0 } else { @($ArgumentList).Count }) }) }
# The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
function Open-SelfXUriUnelevated { return $false }
function Test-SelfXElevatedOverDesktop { return $false }
$script:exeThere = $false
function Test-Path { param([string]$LiteralPath, [string]$PathType) return $script:exeThere }
$system = [Environment]::GetFolderPath('System')
Start-SelfXRemoteHelp -Offer ([pscustomobject]@{ Visible = $true; Tool = 'RemoteHelp'; Path = $rh })
Assert-Equal "$($script:started.Count)|$($script:started[0].FilePath)|$($script:started[0].Arguments)" "1|$rh|0" 'start: the checked Remote Help file as one path with spaces, no argument'
$script:started.Clear(); $script:exeThere = $true
Start-SelfXRemoteHelp -Offer ([pscustomobject]@{ Visible = $true; Tool = 'QuickAssist'; Path = '' })
Assert-Equal "$($script:started.Count)|$($script:started[0].FilePath)|$($script:started[0].Arguments)" "1|$(Join-Path $system 'quickassist.exe')|0" 'start: quickassist.exe of the System32 folder, no argument'
$script:started.Clear(); $script:exeThere = $false
Start-SelfXRemoteHelp -Offer ([pscustomobject]@{ Visible = $true; Tool = 'QuickAssist'; Path = 'C:\Users\Public\evil.exe' })
Assert-Equal "$($script:started.Count)|$($script:started[0].FilePath)|$($script:started[0].Arguments)" '1|ms-quick-assist:|0' 'start: without the file the fixed address of the Store app; a path in the offer is not used for Quick Assist'
foreach ($hidden in @($null, ([pscustomobject]@{ Visible = $false; Tool = ''; Path = '' }), ([pscustomobject]@{ Visible = $false; Tool = 'RemoteHelp'; Path = $rh }))) {
	$script:started.Clear(); $script:log.Clear()
	Start-SelfXRemoteHelp -Offer $hidden
	Assert-Equal "$($script:started.Count)|$(@($script:log | Where-Object { $_ -like 'Warning|*' }).Count)" '0|1' 'start: nothing starts when remote help is not offered (log line)'
}
foreach ($tool in 'Other', '', 'quickassist', 'QUICKASSIST', 'remotehelp', 'ms-quick-assist:', 'C:\x.exe') {
	$script:started.Clear(); $script:log.Clear(); $script:exeThere = $true
	Start-SelfXRemoteHelp -Offer ([pscustomobject]@{ Visible = $true; Tool = $tool; Path = 'C:\x.exe' })
	Assert-Equal "$($script:started.Count)|$(@($script:log | Where-Object { $_ -like 'Warning|*' }).Count)" '0|1' "start: the unknown tool '$tool' starts nothing (one warning)"
	Assert-Equal (@($script:log | Where-Object { $tool.Length -gt 3 -and $_.Contains($tool) }).Count) 0 "start: the unknown tool '$tool' is not in the log"
}
$script:exeThere = $false
Remove-Item Function:\Start-Process, Function:\Test-Path

# --- Static checks: one start function, one offer for the tile and the help window --------------------------------------------------
$guiText = [IO.File]::ReadAllText($guiPath)
$startText = Get-FunctionText 'Start-SelfXRemoteHelp'
$offerText = Get-FunctionText 'Get-SelfXRemoteHelpOffer'
$strings = @($guiAst.FindAll({ param($n) $n -is [Management.Automation.Language.StringConstantExpressionAst] -and $n.Value -match 'quickassist\.exe|quick-assist' }, $true))
$inside = { param($node, $name) $f = $guiAst.Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $name }.GetNewClosure(), $true); $node.Extent.StartOffset -ge $f.Extent.StartOffset -and $node.Extent.EndOffset -le $f.Extent.EndOffset }
Assert-Equal (@($strings | Where-Object { -not (& $inside $_ 'Start-SelfXRemoteHelp') -and -not (& $inside $_ 'Get-SelfXRemoteHelpOffer') }).Count) 0 'static: Quick Assist is only named in Start-SelfXRemoteHelp and in the check of the offer'
Assert-Equal ($offerText.Contains('quick-assist')) $false 'static: the offer never starts anything (no address of Quick Assist)'
Assert-Equal ($guiText.Contains('$Global:RemoteHelp_Path')) $false 'static: no second variable with the path of Remote Help'
$calls = @($guiAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Start-SelfXRemoteHelp' }, $true))
Assert-Equal $calls.Count 2 'static: Start-SelfXRemoteHelp is called twice (tile and help window), no other start handler'
Assert-Equal ($guiText.Contains('$SysInfo_QuickAssist.Add_Click({ Invoke-SysInfoAction { Start-SelfXRemoteHelp } })')) $true 'static: the tile starts through Start-SelfXRemoteHelp'
Assert-Equal ([regex]::Matches($guiText, '\$SysInfo_QuickAssist\.Add_Click').Count) 1 'static: the tile has one click handler'
$starts = @($guiAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Start-Process' -and $n.Extent.Text -match 'RemoteHelp|QuickAssist|quick-assist' }, $true))
Assert-Equal (@($starts | Where-Object { -not (& $inside $_ 'Start-SelfXRemoteHelp') }).Count) 0 'static: no Start-Process for remote help outside Start-SelfXRemoteHelp'
Assert-Equal ($guiText.Contains('$Global:SelfX_RemoteHelp = Get-SelfXRemoteHelpOffer -Mode $Global:SelfX_Environment.Mode -ShowTools ((Get-SelfXText "Show_SystemInfo_Intune_Actions" "True") -eq ''True'')') -and $guiText.Contains('-Setting (Get-SelfXText "TerminalServer_RemoteHelp" "") -RemoteHelpPath (Get-SelfXRemoteHelpPath)')) $true 'static: one offer from the mode of Windows, the tools switch, the setting and the checked file'
Assert-Equal ($guiText.Contains("If(-not `$Global:SelfX_RemoteHelp.Visible) { `$SysInfo_QuickAssist.Visibility = 'Collapsed' }")) $true 'static: the tile is hidden when the offer is not visible'
Assert-Equal ($guiText.Contains('-RemoteTool $Global:SelfX_RemoteHelp.Tool')) $true 'static: the help window takes the tool of the same offer'
Assert-Equal ($guiText.Contains("foreach(`$Line in `$Global:SelfX_RemoteHelp.Logs) { Write-SelfXLog `$Line.Text `$Line.Level }")) $true 'static: the log lines of the offer are written'

# Get-AppxPackage: one call, in Test-SelfXQuickAssistPackage, with exactly -Name 'MicrosoftCorporationII.QuickAssist' -ErrorAction Stop.
$appxCalls = @($guiAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Get-AppxPackage' }, $true))
Assert-Equal $appxCalls.Count 1 'static: one call of Get-AppxPackage in Self_X.ps1'
if ($appxCalls.Count -eq 1) {
	$appxCall = $appxCalls[0]
	Assert-Equal (& $inside $appxCall 'Test-SelfXQuickAssistPackage') $true 'static: Get-AppxPackage is called only in Test-SelfXQuickAssistPackage'
	$parameters = @($appxCall.CommandElements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] } | ForEach-Object { $_.ParameterName })
	Assert-Equal (($parameters | Sort-Object) -join ',') 'ErrorAction,Name' 'static: Get-AppxPackage has only -Name and -ErrorAction (no -AllUsers)'
	$elements = @($appxCall.CommandElements)
	$nameAt = [array]::FindIndex($elements, [Predicate[object]]{ param($e) $e -is [Management.Automation.Language.CommandParameterAst] -and $e.ParameterName -eq 'Name' })
	$stopAt = [array]::FindIndex($elements, [Predicate[object]]{ param($e) $e -is [Management.Automation.Language.CommandParameterAst] -and $e.ParameterName -eq 'ErrorAction' })
	Assert-Equal "$($elements[$nameAt + 1].Value)|$($elements[$stopAt + 1].Value)" 'MicrosoftCorporationII.QuickAssist|Stop' 'static: the fixed package name and -ErrorAction Stop'
}
Assert-Equal ($guiText -match '-AllUsers') $false 'static: no -AllUsers in Self_X.ps1'

# --- Delivered configuration and documentation ---------------------------------------------------------------------------------------
$settings = New-Object System.Xml.XmlReaderSettings
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$settings.XmlResolver = $null
$reader = [System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'Sources\Tool_Config.xml'), $settings)
try { $toolConfig = New-Object System.Xml.XmlDocument; $toolConfig.Load($reader) } finally { $reader.Dispose() }
Assert-Equal "$($toolConfig.SelectSingleNode('/GUI_Config/TerminalServer_RemoteHelp').InnerText)" 'Off' 'Tool_Config.xml: TerminalServer_RemoteHelp is Off'
foreach ($doc in 'docs\Configuration.md', 'docs\de\Configuration.md') {
	$docText = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) $doc))
	Assert-Equal ($docText -match '\| `TerminalServer_RemoteHelp` \| `Off` \|') $true "$($doc): TerminalServer_RemoteHelp in the table with the default Off"
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
