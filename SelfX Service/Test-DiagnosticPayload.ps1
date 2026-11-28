<#
.SYNOPSIS
    Tests the payload of the on-premises AI interface (Sources\DiagnosticPayload.ps1): data modes Pseudonymized and
    Identified, secret filter, device blocks, history from the fixed log lines, offered actions, JSON and size limit,
    and that the Copilot Chat text is unchanged.

.DESCRIPTION
    Pure functions only. The history lines are written to and read from a temporary folder; nothing on the device is
    changed and nothing is sent. All names, addresses and identifiers in this test are invented examples.
    Runs in PowerShell 7 and in Windows PowerShell 5.1.

.NOTES
    Name    : Test-DiagnosticPayload.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
function Assert-Throws([scriptblock]$Block, $Message) {
	$threw = $false
	try { $null = & $Block } catch { $threw = $true }
	Assert-Equal $threw $true $Message
}
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'CopilotPrompt.ps1')
. (Join-Path $sources 'CopilotFacts.ps1')
. (Join-Path $sources 'DiagnosticPayload.ps1')
. (Join-Path $sources 'SelfXLog.ps1')

function Get-Json($Payload) { ConvertTo-SelfXDiagnosticJson -Payload $Payload }
function Get-Keys($Object) { if ($Object -is [System.Collections.IDictionary]) { return (@($Object.Keys) -join ',') } return (@($Object.PSObject.Properties.Name) -join ',') }
function Get-Sha256Hex([string]$Text) {
	$sha = [Security.Cryptography.SHA256]::Create()
	try { return (-join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)) | ForEach-Object { $_.ToString('x2') })) } finally { $sha.Dispose() }
}

# --- fixed sample (the same values froze the Copilot text of main, see the end of the test) -------------------------
$goldenContext = @{ ComputerName = 'PC-ANNA-01'; UserName = 'abeispiel'; DomainName = @('contoso.example', 'CONTOSO') }
$goldenFacts = @{
	WindowsEdition = 'Windows 11 Enterprise'; WindowsVersion = '25H2'; WindowsBuild = '26200.1234'
	SelfXVersion = '3.1.0'; Language = 'de'; UptimeDays = 6
	Disks = @(@{ Drive = 'C:'; UsedPercent = 71; FreeGB = 68 })
	Status = @(
		@{ Name = 'Defender'; State = 'OK'; Detail = 'Signature version 1.2.3; Antivirus=True; RealTime=True; SignatureAgeDays=0' }
		@{ Name = 'Applications'; State = 'Error'; Detail = 'Monitoring Agent (error 0x87D1041C) from fs01.contoso.example' }
		@{ Name = 'Compliance'; State = 'Pending'; Detail = 'Source dc01.contoso.example not reachable at 10.1.2.3 for anna.beispiel@contoso.example' }
	)
	Connection = @('LAN', 'VPN'); Proxy = 'Script'
}
$goldenDescription = 'Teams startet nicht auf PC-ANNA-01, Pfad C:\Users\abeispiel\AppData, Server \\fs01\teams, MAC AA:BB:CC:DD:EE:FF, ID 123e4567-e89b-12d3-a456-426614174000, Mail anna.beispiel@contoso.example, IP 192.168.10.20.'

function New-HealthItem([string]$Id, [string]$Status, [string]$Detail, [string]$Name = '', $Apps = @()) {
	[pscustomobject]@{ HealthId = $Id; HealthName = $Name; Status = $Status; Detail = $Detail; Apps = @($Apps) }
}
$healthItems = @(
	(New-HealthItem 'Defender' 'OK' 'Signature version 1.2.3; last update 06.11.2026; Product=4.18; Engine=1.1; Service=True; Antivirus=True; RealTime=True; SignatureAgeDays=0; Mode=Normal')
	(New-HealthItem 'BitLocker' 'OK' 'C:: Protection=On; Encryption=FullyEncrypted' 'C:')
	(New-HealthItem 'Applications' 'Error' '1 of 3 app(s) could not be installed: Monitoring Agent (0x87D1041C), source fs01.contoso.example.' '' @(
		[pscustomobject]@{ Id = '33333333-3333-3333-3333-333333333333'; Name = 'Monitoring Agent'; Problem = 'Failed'; Code = '0x87D1041C' }
		[pscustomobject]@{ Id = '44444444-4444-4444-4444-444444444444'; Name = 'Viewer'; Problem = 'Stalled'; Code = '' }
		[pscustomobject]@{ Id = '55555555-5555-5555-5555-555555555555'; Name = 'No Code'; Problem = 'Failed'; Code = '' }))
	(New-HealthItem 'Updates' 'Pending' '2 update(s) to install (last scan 06.11.2026): 2026-11 Cumulative Update (KB5132061); Definition Update (KB2267602)')
	(New-HealthItem 'PendingReboot' 'Error' 'Restart required: Windows Update.')
	(New-HealthItem 'Compliance' 'Error' 'Not met: Firewall (off: Public); Secure Boot (off); TPM (not readable: access denied). Status in Intune: see Company Portal.')
	(New-HealthItem 'Disk' 'OK' 'Free space on C: 68 GB for abeispiel at 10.1.2.3 via dc01.contoso.example')
	(New-HealthItem 'bad id with spaces' 'Error' 'x')
)
$payloadFacts = $goldenFacts.Clone()
$payloadFacts.Internet = $true
$payloadFacts.Targets = @(@{ DnsMs = 12; ConnectMs = 30; Lost = 0; Samples = 3 })
$identity = @{
	ComputerName = 'PC-ANNA-01'; UserPrincipalName = 'anna.beispiel@contoso.example'
	EntraDeviceId = '11111111-1111-1111-1111-111111111111'; IntuneDeviceId = '22222222-2222-2222-2222-222222222222'
	SerialNumber = 'SN-4711'; ProxyAddress = 'proxy.contoso.example:8080'; TargetHostnames = @('intranet.contoso.example')
	NetworkAddresses = @{ Addresses = @('192.168.10.20', 'not an ip'); Gateways = @('192.168.10.1'); DnsServers = @('10.1.2.3') }
}
$nowUtc = [datetime]::new(2026, 11, 28, 12, 0, 0, [DateTimeKind]::Utc)
$common = @{
	Description = $goldenDescription; Trigger = 'Help'; Facts = $payloadFacts; HealthItems = $healthItems
	HealthCollectedAt = $nowUtc.AddMinutes(-30); Context = $goldenContext; Identity = $identity
	OfferedActionIds = @('Teams_ClearCache', 'Teams_Reset'); CatalogVersion = '2.4.15'; SelfXVersion = '3.1.0'; Locale = 'de'
	RequestId = '6f1d2c3a-6b0e-4c1e-9a55-1b2f3c4d5e6f'; NowUtc = $nowUtc
}
$personal = @('PC-ANNA-01', 'abeispiel', 'anna.beispiel', 'contoso', '192.168.10.20', '192.168.10.1', '10.1.2.3', 'AA:BB:CC', 'aa:bb:cc', '123e4567',
	'fs01', 'SN-4711', '11111111-1111', '22222222-2222', '33333333', 'intranet.', 'proxy.')

# --- Pseudonymized ---------------------------------------------------------------------------------------------------
$pseudo = New-SelfXDiagnosticPayload -DataMode Pseudonymized @common
$pseudoJson = Get-Json $pseudo
foreach ($value in $personal) { Assert-Equal ($pseudoJson.ToLowerInvariant().Contains($value.ToLowerInvariant())) $false "pseudonymized: '$value' does not appear" }
Assert-Equal (Get-Keys $pseudo) 'schemaVersion,requestId,client,dataMode,identity,problem,device,history,catalog' 'pseudonymized: top-level keys in the fixed order'
Assert-Equal $pseudo.dataMode 'Pseudonymized' 'pseudonymized: dataMode is the given mode'
Assert-Equal ($null -eq $pseudo.identity) $true 'pseudonymized: identity is null'
Assert-Equal ($pseudoJson -like '*"identity":null*') $true 'pseudonymized: identity is null in the JSON'
Assert-Equal $pseudo.problem.description 'Teams startet nicht auf <device>, Pfad C:\Users\<user>\AppData, Server <share> MAC <mac>, ID <id>, Mail <email>, IP <ip>.' 'pseudonymized: description with the placeholders of the Copilot cleaning'
Assert-Equal (Get-Keys $pseudo.client) 'product,version,locale,audience' 'client: keys in order'
Assert-Equal "$($pseudo.client.product)/$($pseudo.client.version)/$($pseudo.client.locale)/$($pseudo.client.audience)" 'SelfX/3.1.0/de/User' 'client: values'
Assert-Equal (Get-Keys $pseudo.device) 'windows,uptimeDays,disks,health,security,network,apps,updates' 'device: all blocks in the fixed order'
Assert-Equal "$($pseudo.device.windows.edition)|$($pseudo.device.windows.version)|$($pseudo.device.windows.build)" 'Enterprise|25H2|26200.1234' 'device: windows'
Assert-Equal $pseudo.device.uptimeDays 6 'device: uptime'
Assert-Equal "$($pseudo.device.disks[0].drive) $($pseudo.device.disks[0].usedPercent) $($pseudo.device.disks[0].freeGb)" 'C 71 68' 'device: disk'
Assert-Equal @($pseudo.device.health).Count 7 'device: health rows with a valid check ID only'
Assert-Equal (@($pseudo.device.health | Where-Object { $_.check -eq 'Disk' })[0].detail) 'Free space on C: 68 GB for <user> at <ip> via <server 2>' 'device: health detail cleaned (same placeholder map as the apps row)'
$security = $pseudo.device.security
Assert-Equal "$($security.defender)|$($security.signatureAgeDays)|$($security.bitLocker)|$($security.firewall)|$($security.secureBoot)|$($security.tpm)" 'On|0|On|Off|Off|Unknown' 'device: security from the status rows (not readable stays Unknown)'
$network = $pseudo.device.network
Assert-Equal "$($network.connection)|$($network.vpn)|$($network.internet)|$($network.proxy)|$($network.targets[0].name)|$($network.targets[0].dnsMs)" 'LAN|True|True|Script|Target 1|12' 'device: network with neutral target names'
Assert-Equal @($pseudo.device.apps).Count 2 'device: apps with an error code or a stalled download only'
Assert-Equal "$($pseudo.device.apps[0].name)|$($pseudo.device.apps[0].errorCode)|$($pseudo.device.apps[1].errorCode)" 'Monitoring Agent|0x87D1041C|Stalled' 'device: apps'
Assert-Equal ((@($pseudo.device.updates.pending) -join ',') + "|$($pseudo.device.updates.rebootPending)") 'KB5132061,KB2267602|True' 'device: updates from the status row'
Assert-Equal ($pseudoJson -like '*"__type"*' -or $pseudoJson -like '*PSTypeName*' -or $pseudoJson -like '*"Keys"*') $false 'json: no type information'
$parsed = $pseudoJson | ConvertFrom-Json
Assert-Equal $parsed.schemaVersion 1 'json: parses, schemaVersion 1'
$bytes = ConvertTo-SelfXDiagnosticJson -Payload $pseudo -AsUtf8Bytes
Assert-Equal $bytes[0] 123 'json: UTF-8 bytes without byte order mark'
Assert-Equal ([Text.Encoding]::UTF8.GetString($bytes)) $pseudoJson 'json: bytes are the UTF-8 form of the text'
Assert-Equal "$(@($pseudo.catalog.offeredActionIds) -join ',')|$($pseudo.catalog.version)" 'Teams_ClearCache,Teams_Reset|2.4.15' 'catalog'

# App names can be left out (the error code stays, the detail of the apps row is dropped).
$noNames = New-SelfXDiagnosticPayload -DataMode Pseudonymized -IncludeAppNames $false @common
Assert-Equal ((Get-Json $noNames) -like '*Monitoring Agent*') $false 'apps: names left out on request'
Assert-Equal $noNames.device.apps[0].errorCode '0x87D1041C' 'apps: error code stays without the name'

# --- Identified ------------------------------------------------------------------------------------------------------
$two = New-SelfXDiagnosticPayload -DataMode Identified -IdentifiedFields ComputerName, UserPrincipalName @common
Assert-Equal $two.dataMode 'Identified' 'identified: dataMode is the given mode'
Assert-Equal (Get-Keys $two.identity) 'computerName,userPrincipalName' 'identified: exactly the selected fields'
Assert-Equal "$($two.identity.computerName)|$($two.identity.userPrincipalName)" 'PC-ANNA-01|anna.beispiel@contoso.example' 'identified: plain values'
# Outside identity everything stays pseudonymized.
$rest = [ordered]@{}
foreach ($key in $two.Keys) { if ($key -ne 'identity') { $rest[$key] = $two[$key] } }
$restJson = Get-Json $rest
foreach ($value in $personal) { Assert-Equal ($restJson.ToLowerInvariant().Contains($value.ToLowerInvariant())) $false "identified (2 fields): '$value' only in identity" }

$allFields = @('ComputerName', 'UserPrincipalName', 'EntraDeviceId', 'IntuneDeviceId', 'SerialNumber', 'NetworkAddresses', 'TargetHostnames', 'ProxyAddress', 'FreeTextUnmasked')
$all = New-SelfXDiagnosticPayload -DataMode Identified -IdentifiedFields $allFields @common
Assert-Equal (Get-Keys $all.identity) 'computerName,userPrincipalName,entraDeviceId,intuneDeviceId,serialNumber,networkAddresses,proxyAddress' 'identified: all identity fields'
Assert-Equal (@($all.identity.networkAddresses.addresses) -join ',') '192.168.10.20' 'identified: invalid addresses are dropped'
Assert-Equal $all.device.network.targets[0].name 'intranet.contoso.example' 'identified: target host name with TargetHostnames'
Assert-Equal ($all.problem.description -like '*PC-ANNA-01*anna.beispiel@contoso.example*') $true 'identified: description in plain text with FreeTextUnmasked'
Assert-Equal (@($all.device.health | Where-Object { $_.check -eq 'Disk' })[0].detail) 'Free space on C: 68 GB for <user> at <ip> via <server 2>' 'identified: health details stay pseudonymized'
# The same input in the mode Pseudonymized (switch of the user) carries none of these values.
$back = New-SelfXDiagnosticPayload -DataMode Pseudonymized -IdentifiedFields $allFields @common
$backJson = Get-Json $back
foreach ($value in $personal) { Assert-Equal ($backJson.ToLowerInvariant().Contains($value.ToLowerInvariant())) $false "same input pseudonymized: '$value' does not appear" }
Assert-Equal ($null -eq $back.identity) $true 'same input pseudonymized: identity null'
Assert-Equal $back.device.network.targets[0].name 'Target 1' 'same input pseudonymized: neutral target name'

Assert-Throws { New-SelfXDiagnosticPayload -DataMode Identified -IdentifiedFields 'ComputerName', 'Password' @common } 'identified: unknown field name is an error'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Pseudonymized -IdentifiedFields 'MacAddress' @common } 'identified fields: unknown name is an error also with Pseudonymized'
$noValues = $common.Clone(); $noValues.Identity = @{ ComputerName = 'bad name!' }
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Identified -IdentifiedFields ComputerName @noValues } 'identified: no valid identity value is an error'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Other -Trigger Help } 'data mode: unknown value is an error'
# A proxy address with user name or password is never sent.
foreach ($proxy in @('http://anna:Geheim123@proxy.contoso.example:8080', 'anna@proxy.contoso.example:8080')) {
	$proxyCommon = $common.Clone(); $proxyCommon.Identity = @{ ComputerName = 'PC-ANNA-01'; ProxyAddress = $proxy }
	$p = New-SelfXDiagnosticPayload -DataMode Identified -IdentifiedFields ComputerName, ProxyAddress @proxyCommon
	Assert-Equal "$(Get-Keys $p.identity)|$((Get-Json $p).Contains('Geheim123'))" 'computerName|False' "identified: proxy address '$proxy' with '@' is left out"
}

# --- problem and device blocks ---------------------------------------------------------------------------------------
$failed = $common.Clone(); $failed.Trigger = 'FailedAction'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Pseudonymized @failed } 'trigger FailedAction: ID is required'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Pseudonymized -FailedActionId 'bad id' @failed } 'trigger FailedAction: invalid ID is an error'
$fa = New-SelfXDiagnosticPayload -DataMode Pseudonymized -FailedActionId 'Teams_ClearCache' @failed
Assert-Equal "$(Get-Keys $fa.problem)|$($fa.problem.failedActionId)" 'trigger,failedActionId,description|Teams_ClearCache' 'trigger FailedAction: failedActionId set'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Pseudonymized -DeviceBlocks 'network', 'browserHistory' @common } 'device blocks: unknown name is an error'
$none = New-SelfXDiagnosticPayload -DataMode Pseudonymized -DeviceBlocks @() @common
Assert-Equal (Get-Keys $none) 'schemaVersion,requestId,client,dataMode,identity,problem,history,catalog' 'device blocks: empty list = no device object'
$some = New-SelfXDiagnosticPayload -DataMode Pseudonymized -DeviceBlocks 'network', 'windows', 'network' @common
Assert-Equal (Get-Keys $some.device) 'windows,network' 'device blocks: only the named blocks, in the fixed order'
Assert-Throws { New-SelfXDiagnosticPayload -DataMode Pseudonymized -RequestId 'not-a-guid' -Trigger Help } 'request ID: not a GUID is an error'
$fresh = New-SelfXDiagnosticPayload -DataMode Pseudonymized -Trigger Help
Assert-Equal ($fresh.requestId -match '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$') $true 'request ID: new GUID by default'
Assert-Equal "$($fresh.client.version)|$($fresh.catalog.version)|$($fresh.client.locale)" '0.0.0|0.0|en' 'client: invalid or missing versions are neutral values'

# --- secret filter (both modes) --------------------------------------------------------------------------------------
$jwt = 'eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.c2lnbmF0dXJlLXZhbHVl'
$base64 = 'QmFzZTY0U2VjcmV0S2V5VmFsdWUxMjM0NTY3ODkwYWJjZGVmZ2hpams='
$hex = 'a3f5c7e9b1d3f5a7c9e1b3d5f7a9c1e3b5d7f9a1c3e5b7d9f1a3c5e7b9d1f3a5'
$secretText = "Token $jwt; password=Geheim123; pwd: Sommer2026; Authorization: Bearer abc.def.ghi; -----BEGIN PRIVATE KEY----- MIIEvQIBADANBgkqhkiG9w0 -----END PRIVATE KEY----- key $base64 hash $hex db Server=sql01;User ID=app;Password=Pa55w0rd;"
$secretText += ' legacy Password=Pa55 w0rd2; end'
$secretValues = @($jwt, 'Geheim123', 'Sommer2026', 'abc.def.ghi', 'MIIEvQIBADANBgkqhkiG9w0', $base64, $hex, 'Pa55w0rd', 'Pa55', 'w0rd2')
$secretCommon = $common.Clone()
$secretCommon.Description = $secretText
$secretCommon.HealthItems = @((New-HealthItem 'Compliance' 'Error' "Agent failed with token=$hex and apikey=XyZ123secret"))
foreach ($mode in @(@('Pseudonymized', @()), @('Identified', @('FreeTextUnmasked', 'ComputerName')))) {
	$p = New-SelfXDiagnosticPayload -DataMode $mode[0] -IdentifiedFields $mode[1] @secretCommon
	$json = Get-Json $p
	foreach ($secret in $secretValues + @('XyZ123secret')) { Assert-Equal ($json.Contains($secret)) $false "secrets ($($mode[0])): '$($secret.Substring(0, [Math]::Min(12, $secret.Length)))' removed" }
	Assert-Equal ($p.problem.description -like '*<secret>*') $true "secrets ($($mode[0])): replaced by <secret>"
	Assert-Equal ($p.problem.description -like '*password=<secret>*') $true "secrets ($($mode[0])): the key name stays"
	Assert-Equal ($p.problem.description -like '*Password=<secret>; end*') $true "secrets ($($mode[0])): an unquoted value with a space is replaced up to ';'"
}
# Copilot Chat gets the same filter; GUIDs and SIDs keep their own placeholder.
$copilotSecret = New-SelfXCopilotPrompt -Description $secretText -Context $goldenContext
foreach ($secret in $secretValues) { Assert-Equal ($copilotSecret.Contains($secret)) $false "copilot secrets: '$($secret.Substring(0, [Math]::Min(12, $secret.Length)))' removed" }
Assert-Equal (ConvertTo-SelfXCopilotText -Value 'sid S-1-5-21-1111111111-2222222222-3333333333-1001 id 123e4567-e89b-12d3-a456-426614174000' -Context $goldenContext) 'sid <id> id <id>' 'copilot: SID and GUID keep <id> (not <secret>)'
Assert-Equal (ConvertTo-SelfXCopilotText -Value 'build 10.0.26200.1234 KB5132061 0x87D1041C Microsoft.WindowsStore_8wekyb3d8bbwe' -Context @{}) 'build 10.0.26200.1234 KB5132061 0x87D1041C Microsoft.WindowsStore_8wekyb3d8bbwe' 'copilot: versions, KB numbers and package names stay'

# A long run without a digit stays, and the filter is fast for long texts.
Assert-Equal (Remove-SelfXLongTokens ('abcdefghij' * 5)) ('abcdefghij' * 5) 'long tokens: a run without a digit stays'
$watch = [Diagnostics.Stopwatch]::StartNew()
$null = ConvertTo-SelfXCopilotText -Value (('a' * 7999) + '1') -MaxLength 2000 -Context $goldenContext
Assert-Equal ($watch.Elapsed.TotalSeconds -lt 2) $true "long tokens: an 8000-character run is cleaned quickly ($([int]$watch.Elapsed.TotalMilliseconds) ms)"

# Control and direction characters (also C1) are removed in both modes.
$controlCommon = $common.Clone()
$controlCommon.Description = "a$([char]0x202E)b$([char]0x0085)c$([char]0x200F)d`te"
foreach ($mode in @(@('Pseudonymized', @()), @('Identified', @('FreeTextUnmasked', 'ComputerName')))) {
	$p = New-SelfXDiagnosticPayload -DataMode $mode[0] -IdentifiedFields $mode[1] @controlCommon
	Assert-Equal ($p.problem.description -match '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]') $false "control characters ($($mode[0])): removed"
}

# --- size limit ------------------------------------------------------------------------------------------------------
$big = $common.Clone()
$big.Description = (1..400 | ForEach-Object { "Wort$_" }) -join ' '
$big.HealthItems = @(1..60 | ForEach-Object { New-HealthItem "Check_$_" 'Error' (('detail text ' * 40) + " server$_.contoso.example") })
$big.OfferedActionIds = @(1..150 | ForEach-Object { 'Action_{0:D3}_{1}' -f $_, ('x' * 50) })
$bigPayload = New-SelfXDiagnosticPayload -DataMode Pseudonymized @big
$bigBytes = ConvertTo-SelfXDiagnosticJson -Payload $bigPayload -AsUtf8Bytes
Assert-Equal ($bigBytes.Length -le 16384) $true "size: at most 16 KB ($($bigBytes.Length) bytes)"
Assert-Equal @($bigPayload.catalog.offeredActionIds).Count 100 'size: at most 100 offered actions'
Assert-Equal ($bigPayload.problem.description.Length -lt 2000) $true 'size: description shortened to fit'
Assert-Equal @($bigPayload.history.healthIssues).Count 5 'history: at most 5 health issues'

# --- offered actions -------------------------------------------------------------------------------------------------
$actions = @(1..120 | ForEach-Object { [pscustomobject]@{ Id = "A_$_"; Name = "Action $_" } }) + @([pscustomobject]@{ Id = 'A_1'; Name = 'Duplicate' }, [pscustomobject]@{ Id = 'bad id'; Name = 'x' }, [pscustomobject]@{ Id = ''; Name = 'y' })
$offered = @(Get-SelfXOfferedActionIds -Actions (@($actions[120..122]) + $actions))
Assert-Equal $offered.Count 100 'offered: at most 100'
Assert-Equal ($offered -contains 'bad id') $false 'offered: invalid IDs are left out'
Assert-Equal @($offered | Select-Object -Unique).Count $offered.Count 'offered: unique'

# --- history from the fixed log lines --------------------------------------------------------------------------------
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$temp = Join-Path ([IO.Path]::GetTempPath()) ('selfx-diag-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
	$now = [datetime]::new(2026, 11, 28, 12, 0, 0, [DateTimeKind]::Local)
	function Format-LogLine([datetime]$Time, [string]$Text) { '{0} | {1,-7} | {2,6} | {3}' -f $Time.ToString('yyyy-MM-dd HH:mm:ss.fff'), 'Info', 4242, $Text }
	$today = New-Object System.Collections.Generic.List[string]
	for ($i = 1; $i -le 12; $i++) { $today.Add((Format-LogLine $now.AddMinutes(-10 * $i) "ACTION-RESULT v1 sid=$sid id=A_$i result=Failed exit=$i origin=User")) }
	$today.Add((Format-LogLine $now.AddMinutes(-5) 'ACTION-RESULT v1 sid=S-1-5-21-1-2-3-1001 id=A_99 result=Success exit=0 origin=User'))
	$today.Add((Format-LogLine $now.AddMinutes(-6) "ACTION-RESULT v1 sid=$sid id=A_98 result=Success exit=0 origin=User free text"))
	$today.Add((Format-LogLine $now.AddMinutes(-7) "User action finished: SelfX_Teams.ps1, exit code 0."))
	$today.Add((Format-LogLine $now.AddMinutes(-8) "ACTION-RESULT v1 sid=$sid id=A_97 result=Success exit=0 origin=AiSuggestion"))
	$today.Add((Format-LogLine $now.AddMinutes(5) "ACTION-RESULT v1 sid=$sid id=A_96 result=Success exit=0 origin=User"))
	[IO.File]::WriteAllLines((Join-Path $temp 'SelfX_2026-11-28.log'), $today.ToArray())
	[IO.File]::WriteAllLines((Join-Path $temp 'SelfX_2026-11-20.log'), @((Format-LogLine $now.AddDays(-8) "ACTION-RESULT v1 sid=$sid id=A_95 result=Success exit=0 origin=User")))
	[IO.File]::WriteAllLines((Join-Path $temp 'SelfX_2026-11-21.log'), @((Format-LogLine $now.AddDays(-7).AddMinutes(-1) "ACTION-RESULT v1 sid=$sid id=A_94 result=Success exit=0 origin=User")))
	[IO.File]::WriteAllLines((Join-Path $temp 'SelfX_Tray_2026-11-28.log'), @((Format-LogLine $now.AddMinutes(-1) "ACTION-RESULT v1 sid=$sid id=A_93 result=Success exit=0 origin=User")))
	$records = @(Read-SelfXActionRecords -LogFolder $temp -Sid $sid -Now $now)
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_99') $false 'history: lines of another SID are not taken over'
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_98') $false 'history: a line with extra text is ignored'
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_95') $false 'history: older than 7 days (file) is ignored'
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_94') $false 'history: older than 7 days (time) is ignored'
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_93') $false 'history: only the log of the window is read'
	Assert-Equal (@($records | ForEach-Object { $_.ActionId }) -contains 'A_96') $false 'history: a time in the future is ignored'
	Assert-Equal $records.Count 13 'history: all valid lines of this user'
	Assert-Equal "$($records[0].ActionId)|$($records[0].Origin)|$($records[0].MinutesAgo)" 'A_97|AiSuggestion|8' 'history: newest first, with origin'

	$catalog = @(1..20 | ForEach-Object { [pscustomobject]@{ Id = "A_$_"; Name = "Action $_" } }) + @([pscustomobject]@{ Id = 'A_97'; Name = 'Suggested action' })
	$recent = @(Get-SelfXRecentActions -Actions $catalog -LogFolder $temp -Sid $sid -Now $now)
	Assert-Equal $recent.Count 10 'recent actions: at most 10'
	Assert-Equal "$($recent[0].Name)|$($recent[1].Name)|$($recent[1].Result)|$($recent[1].ExitCode)|$($recent[1].MinutesAgo)" 'Suggested action|Action 1|Failed|1|10' 'recent actions: names from the catalogue, newest first'
	$recentSmall = @(Get-SelfXRecentActions -Actions @([pscustomobject]@{ Id = 'A_2'; Name = 'Only this' }) -Records $records)
	Assert-Equal "$($recentSmall.Count)|$($recentSmall[0].Name)" '1|Only this' 'recent actions: IDs that the catalogue does not list are left out'

	$histCommon = $common.Clone(); $histCommon.RecentActions = $recent
	$hist = New-SelfXDiagnosticPayload -DataMode Pseudonymized @histCommon
	Assert-Equal @($hist.history.actions).Count 10 'payload history: 10 actions'
	Assert-Equal (Get-Keys $hist.history.actions[1]) 'actionId,result,exitCode,minutesAgo,origin' 'payload history: fixed fields in order'
	Assert-Equal "$($hist.history.actions[0].actionId)|$($hist.history.actions[0].origin)" 'A_97|AiSuggestion' 'payload history: origin'
	Assert-Equal ((Get-Json $hist) -like '*Action 1*') $false 'payload history: no names in the payload'
	Assert-Equal (Get-Keys $hist.history.healthIssues[0]) 'check,status,minutesAgo' 'payload health issues: fixed fields'
	Assert-Equal "$($hist.history.healthIssues[0].check)|$($hist.history.healthIssues[0].status)|$($hist.history.healthIssues[0].minutesAgo)" 'Applications|Error|30' 'payload health issues: errors first, minutes since the collection'
	Assert-Equal (@($hist.history.healthIssues | ForEach-Object { $_.check }) -join ',') 'Applications,PendingReboot,Compliance,Updates' 'payload health issues: one per check, OK rows left out'
	$oldCommon = $common.Clone(); $oldCommon.HealthCollectedAt = $nowUtc.AddDays(-8)
	Assert-Equal @((New-SelfXDiagnosticPayload -DataMode Pseudonymized @oldCommon).history.healthIssues).Count 0 'payload health issues: a collection older than 7 days is left out'

	# Write-SelfXActionRecord writes the line that Read-SelfXActionRecords reads (real Write-SelfXLog, temporary folder).
	$writeFolder = Join-Path $temp 'write'
	[void][IO.Directory]::CreateDirectory($writeFolder)
	$Script:SelfXLogState = [pscustomobject]@{ Folder = $writeFolder; Component = 'SelfX'; User = 'test'; Sid = $sid }
	Write-SelfXActionRecord -ActionId 'Teams_ClearCache' -Result Success -ExitCode 0
	Write-SelfXActionRecord -ActionId 'Teams_Reset' -Result (ConvertTo-SelfXActionRecordResult 'Busy')
	Write-SelfXActionRecord -ActionId 'bad id; injected' -Result Success -ExitCode 0
	Write-SelfXActionRecord -ActionId 'Teams_Reset' -Result Failed -ExitCode 'x'
	$Script:SelfXLogState = $null
	$written = @(Read-SelfXActionRecords -LogFolder $writeFolder -Sid $sid -Now ([datetime]::Now.AddSeconds(1)))
	Assert-Equal $written.Count 3 'record: valid records are written and read back, an invalid ID writes nothing'
	Assert-Equal (@($written | ForEach-Object { "$($_.ActionId):$($_.Result):$($_.ExitCode)" } | Sort-Object) -join ',') 'Teams_ClearCache:Success:0,Teams_Reset:Cancelled:,Teams_Reset:Failed:' 'record: fields'
	Assert-Equal "$(ConvertTo-SelfXActionRecordResult 'Failed')|$(ConvertTo-SelfXActionRecordResult 'Timeout')|$(ConvertTo-SelfXActionRecordResult 'OtherSessions')" 'Failed|Failed|Cancelled' 'record: results of the service'
	Assert-Equal @(Read-SelfXActionRecords -LogFolder (Join-Path $temp 'missing') -Sid $sid).Count 0 'record: missing folder = no history'
} finally {
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- identity collection reads nothing without fields ----------------------------------------------------------------
Assert-Equal (Get-SelfXDiagnosticIdentity -Fields @()).Count 0 'identity: no field = nothing is read'
Assert-Equal (Get-Keys ([pscustomobject](Get-SelfXDiagnosticIdentity -Fields @('ComputerName')))) 'ComputerName' 'identity: only the requested field'

# --- Copilot Chat text is unchanged (SHA256 of the text of main for the fixed sample) -------------------------------
$expected = @{
	'User/de' = 'd167c594243f701974f2c57ffa75eaff86ea5dd63c8e14c72d06fa5683f9760e'
	'Admin/en' = '2449269dd85579d2cb9936adf31b70b447c732e42993ad67a234e7e166d110a3'
	'User/en' = '60a5a80bb16da2dad89c7cf76c4fafb7db0d42356b57b3a9a314ae4c1eeebe4b'
}
foreach ($case in @(@('User', 'de'), @('Admin', 'en'), @('User', 'en'))) {
	$prompt = New-SelfXCopilotPrompt -Facts $goldenFacts -Description $goldenDescription -Context $goldenContext -Audience $case[0] -Language $case[1]
	Assert-Equal (Get-Sha256Hex $prompt) $expected["$($case[0])/$($case[1])"] "copilot: text unchanged ($($case[0])/$($case[1]))"
}

# --- contract: the payloads match docs\schemas\selfx_analyze_v1.input.json (PowerShell 7.4 or newer, Test-Json) ------
$schemaFile = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\schemas\selfx_analyze_v1.input.json'
if ($PSVersionTable.PSVersion -ge [version]'7.4' -and (Test-Path -LiteralPath $schemaFile -PathType Leaf)) {
	$schemaCases = @(@('pseudonymized', $pseudo), @('identified (all fields)', $all), @('identified (two fields)', $two), @('no app names', $noNames),
		@('failed action', $fa), @('no device', $none), @('size limit', $bigPayload), @('history', $hist))
	foreach ($case in $schemaCases) {
		$valid = $false
		try { $valid = Test-Json -Json (Get-Json $case[1]) -SchemaFile $schemaFile -ErrorAction Stop } catch { $script:errors.Add("schema ($($case[0])): $($_.Exception.Message)") }
		Assert-Equal $valid $true "schema: payload '$($case[0])' matches selfx_analyze_v1.input.json"
	}
} else {
	Write-Output 'Schema check skipped (needs PowerShell 7.4 or newer and docs\schemas).'
}

# --- the file builds data only; the window loads it and writes the history line --------------------------------------
$code = [IO.File]::ReadAllText((Join-Path $sources 'DiagnosticPayload.ps1'))
foreach ($pattern in 'Invoke-WebRequest', 'Invoke-RestMethod', 'Net\.Sockets', 'HttpClient', 'WebClient', 'Invoke-Expression', '\biex\b', 'Add-Type', 'Start-Process',
	'Set-Clipboard', 'Get-Clipboard', 'Set-Content', 'Out-File', 'Set-ItemProperty', 'New-Item', 'Remove-Item', 'SelfX\.Service', 'NamedPipe') {
	Assert-Equal ($code -match $pattern) $false "DiagnosticPayload.ps1 does not use $pattern"
}
Assert-Equal ($code -match '[^\x00-\x7F]') $false 'DiagnosticPayload.ps1 is plain ASCII'
$ui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
Assert-Equal ($ui -match [regex]::Escape('. "$Current_Folder\DiagnosticPayload.ps1"')) $true 'window: loads DiagnosticPayload.ps1'
Assert-Equal ([regex]::Matches($ui, 'Write-SelfXActionRecord ').Count) 3 'window: history line for user actions (end, start failure) and service actions'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "Test-DiagnosticPayload: all $($script:checks) checks passed."
exit 0
