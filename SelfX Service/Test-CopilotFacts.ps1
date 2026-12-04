<#
.SYNOPSIS
    Tests the collection of the facts for Copilot Chat (Sources\CopilotFacts.ps1), the configuration keys and the
    hand-over in the window (static checks of Self_X.ps1).

.DESCRIPTION
    Reads only local values (registry, drives, files of the package) and changes nothing. All names, addresses and
    identifiers in this test are invented examples.

.NOTES
    Name    : Test-CopilotFacts.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Environment_Mode TerminalServer: no facts of the server for normal users, no kinds of connection
    3.1.0    2026-11-28  fubu2k               The source checks of the dialog start at Set-SelfXCopilotStep (the dialog now has helper functions; step 27a)
    3.1.0    2026-11-29  fubu2k               Availability of Copilot Chat (Get-SelfXCopilotAvailability, from Test-AssistConfig.ps1, which was removed with the
                                              on-premises AI interface); Tool_Config.xml without Ai_EntryMode and Assist settings
    3.1.1    2026-12-02  fubu2k               Windows name from product type and build, status rows without "C::", texts of step 1 and the explanation (B29, B28, B49)
    3.1.1    2026-12-02  fubu2k               Windows name from Win32_OperatingSystem.Caption (ConvertTo-SelfXWindowsName of SystemInfo.ps1), one source, no
                                              ProductName; detail texts of the status rows are passed on as the check writes them (A4-R)
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXEnvironment.ps1')
. (Join-Path $sources 'CopilotPrompt.ps1')
. (Join-Path $sources 'CopilotFacts.ps1')

# --- Status rows from the health items of the window ---------------------------------------------------------
$items = @(
	[pscustomobject]@{ Category = 'Health'; Property = 'Defender'; Value = 'OK - Signatures current'; Status = 'OK'; HealthId = 'Defender'; HealthName = ''; Detail = 'Signatures current' },
	[pscustomobject]@{ Category = 'Health'; Property = 'Disk'; Value = 'Error - 96 % used'; Status = 'Error'; HealthId = 'Disk'; HealthName = 'C:'; Detail = '96 % used' },
	[pscustomobject]@{ Category = 'Health'; Property = 'Sync'; Value = 'Error - contact to mail.fabrikam.example failed'; Status = 'error'; HealthId = 'IntuneSync'; HealthName = ''; Detail = 'contact to mail.fabrikam.example failed' },
	[pscustomobject]@{ Category = 'Health'; Property = 'Odd'; Value = 'x'; Status = 'Strange'; HealthId = 'Odd'; HealthName = ''; Detail = 'x' },
	[pscustomobject]@{ Category = 'Health'; Property = 'Bad id'; Value = 'x'; Status = 'OK'; HealthId = 'bad id; rm'; HealthName = ''; Detail = 'x' },
	[pscustomobject]@{ Category = 'Device'; Property = 'Computer name'; Value = 'PC-ANNA-01'; Status = '' },
	[pscustomobject]@{ Category = 'User'; Property = 'User name'; Value = 'anna.beispiel'; Status = ''; HealthId = ''; HealthName = ''; Detail = '' }
)
$rows = @(ConvertTo-SelfXCopilotStatusRows -HealthItems $items)
Assert-Equal $rows.Count 4 'status rows: items without a valid check id are skipped (information items, bad id, empty id)'
Assert-Equal $rows[0].Name 'Defender' 'status rows: name is the technical id'
Assert-Equal $rows[1].Name 'Disk (C:)' 'status rows: name with the check name'
Assert-Equal ($rows[2].State -ceq 'Error') $true 'status rows: state is normalised (error -> Error)'
Assert-Equal $rows[3].State 'Unknown' 'status rows: an unknown state becomes Unknown'
Assert-Equal @(ConvertTo-SelfXCopilotStatusRows -HealthItems @()).Count 0 'status rows: empty input'
Assert-Equal @(ConvertTo-SelfXCopilotStatusRows -HealthItems @($null)).Count 0 'status rows: null item'
$many = @(1..60 | ForEach-Object { [pscustomobject]@{ Status = 'OK'; HealthId = "Check$_"; HealthName = ''; Detail = '' } })
Assert-Equal @(ConvertTo-SelfXCopilotStatusRows -HealthItems $many).Count 40 'status rows: at most 40 rows'

# --- Company apps without app names ----------------------------------------------------------------------------
$appItems = @([pscustomobject]@{ Category = 'Health'; Property = 'Apps'; Value = 'x'; Status = 'Error'; HealthId = 'Applications'; HealthName = ''; Detail = '1 of 3 app(s) could not be installed: Contoso Teams Plugin (error 0x87D1041C).' })
$withNames = @(ConvertTo-SelfXCopilotStatusRows -HealthItems $appItems -IncludeAppNames $true)
$withoutNames = @(ConvertTo-SelfXCopilotStatusRows -HealthItems $appItems -IncludeAppNames $false)
Assert-Equal ($withNames[0].Detail -like '*Contoso Teams Plugin*') $true 'apps row: details with app names by default'
Assert-Equal $withoutNames.Count 1 'apps row: the row stays without app names'
Assert-Equal $withoutNames[0].State 'Error' 'apps row: the state stays without app names'
Assert-Equal $withoutNames[0].Detail '' 'apps row: no details (app names) with Copilot_Include_AppNames = False'
$otherItems = @([pscustomobject]@{ Status = 'Error'; HealthId = 'Disk'; HealthName = 'C:'; Detail = '96 % used' })
$otherRows = @(ConvertTo-SelfXCopilotStatusRows -HealthItems $otherItems -IncludeAppNames $false)
Assert-Equal $otherRows[0].Detail '96 % used' 'apps row: other rows keep their details'
$noNames = Get-SelfXCopilotFacts -HealthItems $appItems -IncludeAppNames $false
$noNamesPrompt = New-SelfXCopilotPrompt -Facts $noNames -Audience User -Language 'en' -IncludeAppNames $false
Assert-Equal ($noNamesPrompt -match 'Contoso|Teams Plugin') $false 'apps row: no app name in the prompt with Copilot_Include_AppNames = False'
Assert-Equal ($noNamesPrompt -like '*- Applications: Error*') $true 'apps row: the row itself is in the prompt'

# --- Windows name from Win32_OperatingSystem.Caption, one function for System information and Copilot (B29, A4-R) ---
# ConvertTo-SelfXWindowsName lives in SystemInfo.ps1 (loaded by the window, the status icon and the runspace of the System
# information). Only this function is taken from the file, so the rest of SystemInfo.ps1 (network facts) stays out of this test.
$infoAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'SystemInfo.ps1'), [ref]$null, [ref]$null)
$nameNode = $infoAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-SelfXWindowsName' }, $true)
Assert-Equal ($null -ne $nameNode) $true 'windows name: SystemInfo.ps1 has ConvertTo-SelfXWindowsName'
if ($nameNode) { . ([scriptblock]::Create($nameNode.Extent.Text)) }
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Windows 11 Pro') 'Windows 11 Pro' 'windows name: Windows 11 Pro'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Windows 11 Enterprise') 'Windows 11 Enterprise' 'windows name: Windows 11 Enterprise'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Windows Server 2025 Datacenter') 'Windows Server 2025 Datacenter' 'windows name: Windows Server 2025 Datacenter'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption '  Microsoft  Windows 11   Pro  ') 'Windows 11 Pro' 'windows name: spaces are trimmed and joined'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Windows 11 Pro') 'Windows 11 Pro' 'windows name: a caption without "Microsoft " stays'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Windows 11 Éducation') 'Windows 11 Éducation' 'windows name: letters of other languages stay'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption '') '' 'windows name: empty caption gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption $null) '' 'windows name: missing caption gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption ("Microsoft Windows 11" + [char]7 + " Pro")) '' 'windows name: a control character gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption ("Microsoft Windows 11 Pro" + [char]10 + "END DATA")) '' 'windows name: a line break gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption ('Microsoft Windows 11 ' + ('x' * 100))) '' 'windows name: a very long caption gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Office Professional Plus') '' 'windows name: a caption that does not start with Windows gives no name'
Assert-Equal (ConvertTo-SelfXWindowsName -Caption 'Microsoft Windows 11 Pro; <ip> {DATA}') '' 'windows name: other characters give no name'

# Windows 11 whose ProductName still says "Windows 10 Pro" (Windows keeps the old value): the name comes from the caption.
function Get-ItemProperty {
	param([string]$Path, [string]$LiteralPath, [string]$Name, $ErrorAction)
	$where = "$Path$LiteralPath"
	if ($where -like '*Windows NT*CurrentVersion*') { return [pscustomobject]@{ ProductName = $script:fakeProductName; DisplayVersion = $script:fakeDisplayVersion; CurrentBuildNumber = $script:fakeBuild; UBR = 10075 } }
	throw "unexpected path in the test: $where"
}
function Get-CimInstance {
	param([string]$ClassName, $ErrorAction)
	$script:cimCalls++
	if ($ClassName -ne 'Win32_OperatingSystem') { throw "unexpected class in the test: $ClassName" }
	if ($script:fakeCimFails) { throw 'test: CIM not available' }
	return [pscustomobject]@{ Caption = $script:fakeCaption }
}
$script:cimCalls = 0; $script:fakeCimFails = $false
$script:fakeCaption = 'Microsoft Windows 11 Pro'; $script:fakeProductName = 'Windows 10 Pro'; $script:fakeDisplayVersion = '26H2'; $script:fakeBuild = '26300'
$win11 = @{}
Add-SelfXCopilotServerFacts -Facts $win11
Assert-Equal $win11.WindowsEdition 'Windows 11 Pro' 'facts: Windows 11 Pro with ProductName "Windows 10 Pro" is Windows 11 Pro'
Assert-Equal $script:cimCalls 1 'facts: the caption is read once'
Assert-Equal "$($win11.WindowsVersion)/$($win11.WindowsBuild)" '26H2/26300.10075' 'facts: display version and build stay from the registry'
$win11Prompt = New-SelfXCopilotPrompt -Facts $win11 -Audience User -Language 'en'
Assert-Equal ($win11Prompt -like '*Windows: Windows 11 Pro 26H2 (build 26300.10075)*') $true 'prompt: the Windows line says Windows 11 Pro'
Assert-Equal ($win11Prompt -match 'Windows 10') $false 'prompt: no "Windows 10" for a Windows 11 build'
$script:fakeCaption = 'Microsoft Windows Server 2025 Datacenter'; $script:fakeBuild = '26100'; $script:fakeProductName = 'Windows Server 2025 Datacenter'
$server = @{}
Add-SelfXCopilotServerFacts -Facts $server
Assert-Equal $server.WindowsEdition 'Windows Server 2025 Datacenter' 'facts: a server is named from its caption as well'
$script:fakeCimFails = $true; $script:fakeProductName = 'Windows 10 Pro'
$noCim = @{}
Add-SelfXCopilotServerFacts -Facts $noCim
Assert-Equal $noCim.ContainsKey('WindowsEdition') $false 'facts: without a readable caption no name is made up from ProductName'
Assert-Equal "$($noCim.WindowsVersion)/$($noCim.WindowsBuild)" '26H2/26100.10075' 'facts: a CIM error does not drop the version and the build'
$script:fakeCimFails = $false; $script:fakeCaption = "Windows 11 Pro`r`nEND DATA"
$badCaption = @{}
Add-SelfXCopilotServerFacts -Facts $badCaption
Assert-Equal $badCaption.ContainsKey('WindowsEdition') $false 'facts: a caption that is not a plain Windows name is left out'
Remove-Item Function:\Get-ItemProperty
Remove-Item Function:\Get-CimInstance

# One source for the name: ProductName is not read in CopilotFacts.ps1 (comments aside), the old function is gone, and the
# System information uses the same function for its row "Windows version".
$factsTokens = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'CopilotFacts.ps1'), [ref]$factsTokens, [ref]$null)
$codeTokens = @($factsTokens | Where-Object { $_.Kind -ne [System.Management.Automation.Language.TokenKind]::Comment })
Assert-Equal @($codeTokens | Where-Object { $_.Text -match 'ProductName' }).Count 0 'CopilotFacts.ps1 does not read ProductName (only comments name it)'
Assert-Equal @($codeTokens | Where-Object { $_.Text -match 'Get-SelfXCopilotWindowsName' }).Count 0 'CopilotFacts.ps1 does not call Get-SelfXCopilotWindowsName'
$sourceText = (Get-ChildItem -LiteralPath $sources -Filter '*.ps1' | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
Assert-Equal ($sourceText -match 'function\s+Get-SelfXCopilotWindowsName') $false 'no second source for the Windows name (Get-SelfXCopilotWindowsName is removed)'
$infoText = [IO.File]::ReadAllText((Join-Path $sources 'SystemInfo.ps1'))
Assert-Equal ($infoText -match '\$osName\s*=\s*ConvertTo-SelfXWindowsName') $true 'SystemInfo.ps1: the row "Windows version" uses ConvertTo-SelfXWindowsName'
Assert-Equal ($infoText.Contains(".Replace('Microsoft ', '')")) $false 'SystemInfo.ps1: no own cleaning of the caption'

# --- Status rows: a drive letter is written once, the detail text stays as the check writes it (B28) ----------------
$diskRows = @(ConvertTo-SelfXCopilotStatusRows -HealthItems @(
	[pscustomobject]@{ Status = 'OK'; HealthId = 'Disk'; HealthName = 'C:'; Detail = 'C:: 43.6% used; 120.5 GB free' },
	[pscustomobject]@{ Status = 'Error'; HealthId = 'BitLocker'; HealthName = 'D:'; Detail = 'D:: Protection=Off; Encryption=FullyDecrypted' },
	[pscustomobject]@{ Status = 'OK'; HealthId = 'Defender'; HealthName = ''; Detail = 'Signature version 1.463.553.0; last update 2026-12-01' },
	[pscustomobject]@{ Status = 'OK'; HealthId = 'SearchIndex'; HealthName = ''; Detail = 'Index healthy (0.4 GB); last check 2026-12-01' }))
Assert-Equal $diskRows[0].Detail 'C: 43.6% used; 120.5 GB free' 'status rows: "C::" becomes "C:"'
Assert-Equal $diskRows[1].Detail 'D: Protection=Off; Encryption=FullyDecrypted' 'status rows: "D::" becomes "D:"'
Assert-Equal $diskRows[2].Detail 'Signature version 1.463.553.0; last update 2026-12-01' 'status rows: a version number is not changed'
Assert-Equal $diskRows[3].Detail 'Index healthy (0.4 GB); last check 2026-12-01' 'status rows: a detail text is passed on as the check writes it (only "C::" is fixed)'
$diskPrompt = New-SelfXCopilotPrompt -Facts @{ Status = $diskRows } -Audience User -Language 'en'
Assert-Equal ($diskPrompt -like '*- Disk (C:): OK - C: 43.6% used; 120.5 GB free*') $true 'prompt: disk line without "C::" and without <ip>'
Assert-Equal ($diskPrompt -like '*version 1.463.553.0*') $true 'prompt: the Defender version stays'
Assert-Equal ($diskPrompt -match '<ip>') $false 'prompt: no <ip> in the status lines'

# --- Network facts -----------------------------------------------------------------------------------------------
$net = ConvertTo-SelfXCopilotNetworkFacts -Connections ([pscustomobject]@{ Lan = $true; WiFi = $false; Wwan = $false }) -Vpn $true -ProxySettings ([pscustomobject]@{ ProxyEnable = 1; ProxyServer = 'proxy.fabrikam.example:8080'; AutoConfigURL = '' })
Assert-Equal (($net.Connection -join ',') -ceq 'LAN,VPN') $true 'network: LAN and VPN'
Assert-Equal ($net.Proxy -ceq 'Manual') $true 'network: manual proxy'
$net2 = ConvertTo-SelfXCopilotNetworkFacts -Connections ([pscustomobject]@{ Lan = $false; WiFi = $true; Wwan = $true }) -Vpn $false -ProxySettings ([pscustomobject]@{ ProxyEnable = 0; ProxyServer = 'x:1'; AutoConfigURL = 'https://pac.fabrikam.example/proxy.pac' })
Assert-Equal (($net2.Connection -join ',') -ceq 'Wi-Fi,Mobile') $true 'network: Wi-Fi and mobile'
Assert-Equal ($net2.Proxy -ceq 'Script') $true 'network: proxy script'
$net3 = ConvertTo-SelfXCopilotNetworkFacts -Connections ([pscustomobject]@{ Lan = $false; WiFi = $false; Wwan = $false }) -Vpn $false -ProxySettings ([pscustomobject]@{ ProxyEnable = 0; ProxyServer = ''; AutoConfigURL = '' })
Assert-Equal ($net3.ContainsKey('Connection')) $false 'network: no connection kinds when nothing is connected'
Assert-Equal ($net3.Proxy -ceq 'None') $true 'network: no proxy'
$net4 = ConvertTo-SelfXCopilotNetworkFacts -Connections $null -Vpn $false -ProxySettings $null
Assert-Equal ($net4.ContainsKey('Proxy')) $false 'network: unreadable proxy settings are left out'
$netPrompt = New-SelfXCopilotPrompt -Facts $net -Audience User -Language 'en'
Assert-Equal ($netPrompt -like '*Network: LAN + VPN, proxy manual*') $true 'network: line in the prompt'
# V1: VLAN IDs are passed on as numbers from 1 to 4094 only (sorted, without duplicates, at most 8); no tag, no fact.
Assert-Equal ($net.ContainsKey('VlanId')) $false 'network: no VLAN ID fact without a tag'
$net5 = ConvertTo-SelfXCopilotNetworkFacts -Connections ([pscustomobject]@{ Lan = $true; WiFi = $false; Wwan = $false }) -Vpn $false -ProxySettings $null -VlanIds @(20, 10, 20, 0, 4095, -3, 9999)
Assert-Equal ((@($net5.VlanId) -join ',') -ceq '10,20') $true 'network: VLAN IDs sorted, without duplicates and without values outside 1 to 4094'
Assert-Equal ($net5.VlanId -is [int[]]) $true 'network: VLAN IDs are integers'
$net6 = ConvertTo-SelfXCopilotNetworkFacts -Connections $null -Vpn $false -ProxySettings $null -VlanIds @(1..20)
Assert-Equal @($net6.VlanId).Count 8 'network: at most 8 VLAN IDs'
$vlanPrompt = New-SelfXCopilotPrompt -Facts $net5 -Audience User -Language 'en'
Assert-Equal ($vlanPrompt -like '*Network: LAN, VLAN 10, 20*') $true 'network: VLAN IDs in the network line of the prompt'
$vlanOnly = New-SelfXCopilotPrompt -Facts @{ VlanId = @(42) } -Audience User -Language 'en'
Assert-Equal ($vlanOnly -like '*Network: VLAN 42*') $true 'network: a VLAN ID alone makes the network line'
$vlanBad = New-SelfXCopilotPrompt -Facts @{ VlanId = @('10.0.0.1', '12 34', '0x10', '5000', '-1', '1e2', "7`n8", $null, '', '007x') } -Audience User -Language 'en'
Assert-Equal ($vlanBad -match 'VLAN|<ip>|10\.0\.0\.1|Network:') $false 'network: nothing but whole numbers from 1 to 4094 passes as a VLAN ID'
Assert-Equal ((New-SelfXCopilotPrompt -Facts @{ VlanId = @('0042', 7) } -Audience User -Language 'en') -like '*Network: VLAN 7, 42*') $true 'network: a number with leading zeros is the number'
Assert-Equal ($vlanPrompt -match '<ip>|<secret>|<mac>') $false 'network: the privacy rules leave a VLAN ID alone'
Assert-Equal ($netPrompt -match 'fabrikam|8080') $false 'network: no proxy address in the prompt'

# --- Facts ---------------------------------------------------------------------------------------------------
$facts = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de'
$allowed = @('WindowsEdition', 'WindowsVersion', 'WindowsBuild', 'SelfXVersion', 'Language', 'UptimeDays', 'Disks', 'Status', 'Connection', 'Proxy', 'VlanId')
$unknown = @($facts.Keys | Where-Object { $_ -notin $allowed })
Assert-Equal $unknown.Count 0 'facts: only keys of the positive list'
Assert-Equal $facts.SelfXVersion '2.8.10' 'facts: SelfX version'
Assert-Equal $facts.Language 'de' 'facts: language'
Assert-Equal @($facts.Status).Count 4 'facts: status rows'
foreach ($disk in @($facts.Disks)) {
	Assert-Equal ("$($disk.Drive)" -match '^[A-Z]:$') $true "facts: drive '$($disk.Drive)' is a drive letter only"
	Assert-Equal (($disk.UsedPercent -ge 0) -and ($disk.UsedPercent -le 100)) $true 'facts: percent used between 0 and 100'
}
if ($facts.ContainsKey('UptimeDays')) { Assert-Equal ($facts.UptimeDays -ge 0) $true 'facts: uptime is not negative' }
# Environment_Mode TerminalServer: a normal user gets no facts of the server; the kinds of connection are left out for everyone.
$serverKeys = @('WindowsEdition', 'WindowsVersion', 'WindowsBuild', 'UptimeDays', 'Disks', 'Status', 'Connection', 'VlanId')
$tsUser = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de' -TerminalServer $true -ServerFacts $false
Assert-Equal @($tsUser.Keys | Where-Object { $_ -in $serverKeys }).Count 0 'TerminalServer, normal user: no facts of the server and no kinds of connection'
Assert-Equal "$($tsUser.SelfXVersion)/$($tsUser.Language)" '2.8.10/de' 'TerminalServer, normal user: SelfX version and language stay'
$tsAdmin = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de' -TerminalServer $true -ServerFacts $true
Assert-Equal "$($tsAdmin.ContainsKey('Connection'))/$(@($tsAdmin.Status).Count)" 'False/4' 'TerminalServer, administrator: status rows stay, no kinds of connection'
# V1: the VLAN IDs of the adapters that are up (adapters mocked, the real Get-SelfXVlanIds); a fact of the class Server.
& {
	. (Join-Path $sources 'SelfXNetwork.ps1')
	function Invoke-SelfXSafe { param([scriptblock]$ScriptBlock) try { & $ScriptBlock } catch { $null } }
	function Get-SelfXNetAdapters { @([pscustomobject]@{ Status = 'Up'; VlanID = 20 }, [pscustomobject]@{ Status = 'Up'; VlanID = 10 }, [pscustomobject]@{ Status = 'Disconnected'; VlanID = 30 }) }
	function Get-SelfXConnectionTypes { param($Adapters, $GatewayIndexes) [pscustomobject]@{ Lan = $true; WiFi = $false; Wwan = $false } }
	function Get-SelfXGatewayInterfaceIndexes { @() }
	function Test-SelfXVpnConnection { $false }
	$vlanClient = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de'
	Assert-Equal ((@($vlanClient.VlanId) -join ',') -ceq '10,20') $true 'facts: VLAN IDs of the adapters that are up (client)'
	Assert-Equal (($vlanClient.Connection -join ',') -ceq 'LAN') $true 'facts: the kinds of connection stay next to the VLAN IDs'
	$vlanTsUser = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de' -TerminalServer $true -ServerFacts $false
	Assert-Equal ($vlanTsUser.ContainsKey('VlanId')) $false 'facts: terminal server, normal user: no VLAN ID'
	$vlanTsAdmin = Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de' -TerminalServer $true -ServerFacts $true
	Assert-Equal "$($vlanTsAdmin.ContainsKey('VlanId'))/$($vlanTsAdmin.ContainsKey('Connection'))" 'True/False' 'facts: terminal server, administrator: VLAN ID, but no kinds of connection'
	function Get-SelfXNetAdapters { throw 'Mock: CIM class cannot be read' }
	Assert-Equal ((Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de').ContainsKey('VlanId')) $false 'facts: adapters that cannot be read give no VLAN ID'
	function Get-SelfXNetAdapters { @([pscustomobject]@{ Status = 'Up'; VlanID = $null }, [pscustomobject]@{ Status = 'Up'; VlanID = 0 }) }
	Assert-Equal ((Get-SelfXCopilotFacts -HealthItems $items -SelfXVersion '2.8.10' -Language 'de').ContainsKey('VlanId')) $false 'facts: no tag gives no VLAN ID'
}

# --- Facts to prompt (end to end) -----------------------------------------------------------------------------
$context = @{ ComputerName = 'PC-ANNA-01'; UserName = 'anna.beispiel'; DomainName = @('CONTOSO', 'contoso.example') }
$prompt = New-SelfXCopilotPrompt -Facts $facts -Description 'Teams hakt, mein Laptop PC-ANNA-01 ist langsam. anna.beispiel@contoso.example' -Context $context -Audience User -Language 'de'
Assert-Equal ($prompt -match 'fabrikam') $false 'prompt: host name of a status detail is replaced'
Assert-Equal ($prompt -match 'anna|PC-ANNA') $false 'prompt: user and device names are replaced'
Assert-Equal ($prompt -like '*- Defender: OK*') $true 'prompt: status row is present'
Assert-Equal ($prompt -like '*- IntuneSync: Error*') $true 'prompt: error status row is present'
Assert-Equal ($prompt.Length -le 6000) $true 'prompt: length limit'

# --- Configuration -------------------------------------------------------------------------------------------
[xml]$config = [IO.File]::ReadAllText((Join-Path $sources 'Tool_Config.xml'))
Assert-Equal "$($config.GUI_Config.Copilot_Enabled)" 'False' 'config: Copilot_Enabled is off by default'
Assert-Equal "$($config.GUI_Config.Copilot_Url)" 'https://copilot.cloud.microsoft' 'config: default address'
Assert-Equal (Test-SelfXCopilotUrl "$($config.GUI_Config.Copilot_Url)") $true 'config: default address passes the address check'
Assert-Equal "$($config.GUI_Config.Copilot_Audience)" 'User' 'config: audience User by default'
Assert-Equal "$($config.GUI_Config.Copilot_Include_AppNames)" 'True' 'config: app names are included by default'

# --- Texts in all language files -----------------------------------------------------------------------------
$keys = @('Copilot_Row_Label', 'Copilot_Row_Text', 'Copilot_Button', 'Copilot_Window_Title', 'Copilot_Intro_Text', 'Copilot_Description_Label', 'Copilot_Preview_Label', 'Copilot_Preview_Button', 'Copilot_Target_Text', 'Copilot_Open_Button', 'Copilot_Opened_Text', 'Copilot_Error_Text', 'Copilot_Warning_Text')
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml') {
	[xml]$lang = [IO.File]::ReadAllText($file.FullName)
	foreach ($key in $keys) {
		$node = $lang.SelectSingleNode("//UI/$key")
		Assert-Equal (($null -ne $node) -and (-not [string]::IsNullOrWhiteSpace($node.InnerText))) $true "language $($file.BaseName): text $key exists"
		if ($key -in @('Copilot_Target_Text', 'Copilot_Error_Text') -and $node) { Assert-Equal ($node.InnerText -match '\{0\}') $true "language $($file.BaseName): $key keeps the placeholder {0}" }
	}
}

# Step 1 and the explanation promise only what the code replaces (B49). Free names are not replaced, so the text must not say so.
foreach ($pair in @(@('de', 'Namen, E-Mail-Adressen und Netzwerkadressen|Namen und Adressen werden'), @('en', 'Names, e-mail addresses and network addresses|Names and addresses are replaced'))) {
	[xml]$stepLang = [IO.File]::ReadAllText((Join-Path $sources "Languages\$($pair[0]).xml"))
	foreach ($key in @('Copilot_Intro_Text', 'Copilot_Guide_What_Text')) {
		$stepText = $stepLang.SelectSingleNode("//UI/$key").InnerText
		Assert-Equal ($stepText -match $pair[1]) $false "language $($pair[0]): $key does not promise that names are replaced"
	}
	$intro = $stepLang.SelectSingleNode('//UI/Copilot_Intro_Text').InnerText
	Assert-Equal ($intro -match '(?i)(E-Mail|e-mail)') $true "language $($pair[0]): Copilot_Intro_Text names the e-mail addresses"
	Assert-Equal ($intro -match '(?i)(Freigabe|share)') $true "language $($pair[0]): Copilot_Intro_Text names the shares"
	$warn = $stepLang.SelectSingleNode('//UI/Copilot_Warning_Text').InnerText
	Assert-Equal ($warn -match '(?i)(Namen|names)') $true "language $($pair[0]): the warning to write no names stays"
}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml') {
	[xml]$lang = [IO.File]::ReadAllText($file.FullName)
	foreach ($key in @('Copilot_Intro_Text', 'Copilot_Guide_What_Text')) {
		Assert-Equal ($null -ne $lang.SelectSingleNode("//UI/$key")) $true "language $($file.BaseName): $key exists"
	}
}

$ui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))

# --- Prompt texts in the language files ------------------------------------------------------------------------
# The built-in text is the fallback; the language file is shown and used first. Both must say the same.
function ConvertTo-PromptNormal([string]$Text) { return ((($Text -split '\r?\n' | ForEach-Object { $_.Trim() }) -join "`n").Trim()) }
foreach ($pair in @(@('en', 'en'), @('de', 'de'))) {
	[xml]$promptLang = [IO.File]::ReadAllText((Join-Path $sources "Languages\$($pair[0]).xml"))
	foreach ($audience in @('User', 'Admin')) {
		$node = $promptLang.SelectSingleNode("//UI/Copilot_Prompt_$audience")
		Assert-Equal ($null -ne $node) $true "language $($pair[0]): Copilot_Prompt_$audience exists"
		if ($null -eq $node) { continue }
		$fileText = ConvertTo-PromptNormal $node.InnerText
		Assert-Equal ([regex]::Matches($fileText, '\{DATA\}').Count) 1 "language $($pair[0]): Copilot_Prompt_$audience contains {DATA} once"
		Assert-Equal ($fileText -like '*BEGIN DATA*END DATA*') $true "language $($pair[0]): Copilot_Prompt_$audience names the data block markers"
		Assert-Equal ($fileText.Length -le 3000) $true "language $($pair[0]): Copilot_Prompt_$audience has at most 3000 characters"
		if ($pair[0] -ceq 'en') { Assert-Equal ($fileText -like '*Answer in the language of the problem description*') $true "language $($pair[0]): Copilot_Prompt_$audience asks for the answer language" }
		Assert-Equal ($fileText -ceq (ConvertTo-PromptNormal (Get-SelfXCopilotTemplate -Audience $audience -Language $pair[1]))) $true "language $($pair[0]): Copilot_Prompt_$audience equals the built-in fallback text"
	}
}
Assert-Equal ($ui -match 'Get-SelfXString \$\(If\(\$Copilot_Audience -eq ''Admin''\) \{ ''Copilot_Prompt_Admin'' \} Else \{ ''Copilot_Prompt_User'' \}\)') $true 'window: the prompt text comes from the language file by audience'
Assert-Equal ($ui -match 'New-SelfXCopilotPrompt [^\r\n]*-Template \$Template') $true 'window: the text is passed to the prompt builder'

# --- Static checks: nothing is sent, only the configured address is opened -------------------------------------
$factsCode = [IO.File]::ReadAllText((Join-Path $sources 'CopilotFacts.ps1'))
foreach ($pattern in @('Start-Process', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Invoke-Expression', 'Set-Content', 'Out-File', 'Add-Content', 'Set-Clipboard', 'New-Object System.Net')) {
	Assert-Equal ($factsCode -match [regex]::Escape($pattern)) $false "CopilotFacts.ps1 does not use $pattern"
}
$start = $ui.IndexOf('Function Set-SelfXCopilotStep')
$end = $ui.IndexOf('Function Show-SelfXHelpDialog')
Assert-Equal (($start -ge 0) -and ($end -gt $start)) $true 'window: Copilot dialog found'
if (($start -ge 0) -and ($end -gt $start)) {
	$dialog = $ui.Substring($start, $end - $start)
	$starts = [regex]::Matches($dialog, 'Start-Process\s+(\S+)')
	Assert-Equal $starts.Count 1 'window: the Copilot dialog starts exactly one process'
	Assert-Equal $starts[0].Groups[1].Value '$Copilot_Url' 'window: it opens only the address from the configuration'
	Assert-Equal ($dialog -match 'Test-SelfXCopilotUrl \$Copilot_Url\)') $true 'window: the address is checked again before it is opened'
	foreach ($pattern in @('Invoke-WebRequest', 'Invoke-RestMethod', 'Invoke-Expression', 'Send-MailMessage', 'Write-SelfXLog "[^"]*\$Text')) {
		Assert-Equal ($dialog -match $pattern) $false "window: the Copilot dialog does not use $pattern (no text in the log)"
	}
}
Assert-Equal ($ui -match 'Get-SelfXCopilotFacts [^\r\n]*-IncludeAppNames \$Copilot_AppNames') $true 'window: the setting Copilot_Include_AppNames is passed to the facts'
Assert-Equal ($ui -match 'Get-SelfXCopilotFacts [^\r\n]*-TerminalServer \(\[bool\]\$Global:SelfX_View\.TerminalServer\) -ServerFacts \(\[bool\]\$Global:SelfX_View\.ServerRows\)') $true 'window: the view of the user is passed to the facts'
Assert-Equal ($ui -match "FindName\('CopilotWarning'\)\.Text = Get-SelfXString 'Copilot_Warning_Text'") $true 'window: the note for the user is shown'
Assert-Equal ($ui -match 'Get-SelfXCopilotAvailability -Mode \$Global:SelfX_Environment\.Mode -Enabled \(Get-SelfXText "Copilot_Enabled" "False"\) -Url \$Copilot_Url') $true 'window: the button needs Copilot_Enabled, a valid address and the Client mode (Get-SelfXCopilotAvailability)'
Assert-Equal ($ui.Substring($ui.IndexOf('#>')) -match 'AssistPolicy|DiagnosticPayload|Assist_Config|Ai_EntryMode|SelfX\.Assist') $false 'window: no part of the on-premises AI interface is loaded or read'

# --- availability of Copilot Chat (Get-SelfXCopilotAvailability) -----------------------------------------------------
$c = Get-SelfXCopilotAvailability -Mode 'Client' -Enabled 'True' -Url 'https://copilot.cloud.microsoft'
Assert-Equal $c.Available $true 'availability: Windows 11, enabled, valid address = available'
Assert-Equal $c.Reason '' 'availability: no reason when available'
Assert-Equal (Get-SelfXCopilotAvailability -Mode 'Client' -Enabled 'False' -Url 'https://copilot.cloud.microsoft').Reason 'Disabled' 'availability: not enabled = reason Disabled'
Assert-Equal (Get-SelfXCopilotAvailability -Mode 'Client' -Enabled 'True' -Url 'http://copilot.example').Reason 'Url' 'availability: address not https = reason Url'
Assert-Equal (Get-SelfXCopilotAvailability -Mode 'Client' -Enabled 'True' -Url '').Available $false 'availability: empty address = off'
$c = Get-SelfXCopilotAvailability -Mode 'TerminalServer' -Enabled 'True' -Url 'https://copilot.cloud.microsoft'
Assert-Equal $c.Available $false 'availability: terminal server despite Copilot_Enabled True = off'
Assert-Equal $c.Reason 'TerminalServer' 'availability: terminal server = reason TerminalServer'
Assert-Equal @($c.Warnings).Count 0 'availability: terminal server with TerminalServer_Copilot Off = no warning'
$c = Get-SelfXCopilotAvailability -Mode 'TerminalServer' -Enabled 'True' -Url 'https://copilot.cloud.microsoft' -TerminalServerCopilot 'On'
Assert-Equal $c.Available $false 'availability: TerminalServer_Copilot = On on a terminal server = off'
Assert-Equal (@($c.Warnings) -join ' ' -match 'TerminalServer_Copilot') $true 'availability: TerminalServer_Copilot = On = warning'
$c = Get-SelfXCopilotAvailability -Mode 'Client' -Enabled 'True' -Url 'https://copilot.cloud.microsoft' -TerminalServerCopilot 'Show'
Assert-Equal $c.Available $true 'availability: TerminalServer_Copilot has no effect on Windows 11'
Assert-Equal (@($c.Warnings) -join ' ' -match 'TerminalServer_Copilot') $true 'availability: TerminalServer_Copilot = Show = warning also on Windows 11'
foreach ($mode in @('', 'client', 'CLIENT', 'Client ', 'Unknown')) {
	Assert-Equal (Get-SelfXCopilotAvailability -Mode $mode -Enabled 'True' -Url 'https://copilot.cloud.microsoft').Available $false "availability: mode '$mode' (not exactly Client) = off"
}

# --- the delivered Tool_Config.xml -------------------------------------------------------------------------------------
$tool = [IO.File]::ReadAllText((Join-Path $sources 'Tool_Config.xml'))
Assert-Equal ($tool -match '<TerminalServer_Copilot>Off</TerminalServer_Copilot>') $true 'Tool_Config.xml: TerminalServer_Copilot is Off'
Assert-Equal ($tool -match '<Ai_EntryMode|<Assist_|AiLabel') $false 'Tool_Config.xml: no setting of the on-premises AI interface'
Assert-Equal (Test-Path -LiteralPath (Join-Path $sources 'Assist_Config.xml')) $false 'Sources: no Assist_Config.xml'

if ($script:errors.Count) {
	foreach ($e in $script:errors) { [Console]::Out.WriteLine("FAIL: $e") }
	[Console]::Out.WriteLine("Test-CopilotFacts: $($script:errors.Count) of $($script:checks) checks failed.")
	exit 1
}
[Console]::Out.WriteLine("Test-CopilotFacts: all $($script:checks) checks passed.")
