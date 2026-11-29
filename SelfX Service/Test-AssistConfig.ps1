<#
.SYNOPSIS
    Tests Sources\AssistPolicy.ps1 and Sources\Assist_Config.xml: every rule of the on-premises AI interface settings
    (positive and negative), the availability of Copilot Chat and of the AI help on Windows 11 and on a terminal server,
    and Ai_EntryMode.

.DESCRIPTION
    Pure functions only. The settings come from text in memory or from the delivered file; nothing on the device is changed
    and nothing is sent. All addresses and IDs are invented examples (example.com style, zeros and ones).
    Runs in PowerShell 7 and in Windows PowerShell 5.1.

.NOTES
    Name    : Test-AssistConfig.ps1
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
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'CopilotPrompt.ps1')
. (Join-Path $sources 'DiagnosticPayload.ps1')
. (Join-Path $sources 'AssistPolicy.ps1')

$tenant = '00000000-0000-0000-0000-000000000000'
$client = '11111111-1111-1111-1111-111111111111'
$scope = 'api://22222222-2222-2222-2222-222222222222/Assist.Use'
$pin = ('AB' * 32)

# Valid settings; -Set replaces or adds a value, -Remove deletes an element, -Extra adds raw XML before the end.
function Get-AssistXml([hashtable]$Set = @{}, [string[]]$Remove = @(), [string]$Extra = '', [string]$Root = 'Assist_Config', [string]$Schema = '1') {
	$values = [ordered]@{
		Assist_Enabled = 'True'; Assist_Url = 'https://assist.contoso.example/mcp'; Assist_AllowedHosts = 'assist.contoso.example'
		Assist_Auth = 'EntraId,Kerberos'; Assist_EntraTenantId = $tenant; Assist_EntraClientId = $client; Assist_EntraScope = $scope
	}
	foreach ($key in $Set.Keys) { $values[$key] = $Set[$key] }
	foreach ($key in $Remove) { $values.Remove($key) }
	$body = ($values.Keys | ForEach-Object { "<$_>$([Security.SecurityElement]::Escape([string]$values[$_]))</$_>" }) -join ''
	return "<?xml version=`"1.0`" encoding=`"utf-8`"?><$Root SchemaVersion=`"$Schema`">$body$Extra</$Root>"
}
function Get-Policy([string]$Text) { Get-SelfXAssistPolicy -Text $Text }
function Assert-Off([string]$Text, [string]$Reason, [string]$Message) {
	$policy = Get-Policy $Text
	Assert-Equal $policy.Enabled $false "$Message (off)"
	Assert-Equal $policy.Reason $Reason "$Message (reason)"
	Assert-Equal ($null -eq $policy.Values) $true "$Message (no values)"
}

# --- a valid file ---------------------------------------------------------------------------------------------------
$ok = Get-Policy (Get-AssistXml)
Assert-Equal $ok.Enabled $true 'valid: enabled'
Assert-Equal $ok.Reason '' 'valid: no reason'
Assert-Equal ($ok.Values.Auth -join ',') 'EntraId,Kerberos' 'valid: default order EntraId,Kerberos'
Assert-Equal $ok.Values.Host 'assist.contoso.example' 'valid: host'
Assert-Equal $ok.Values.KerberosTargetName 'HTTP/assist.contoso.example' 'valid: empty Kerberos name = HTTP/<host>'
Assert-Equal $ok.Values.DataMode 'Pseudonymized' 'valid: default data mode'
Assert-Equal $ok.Values.EntraInteractive $true 'valid: default EntraInteractive'
Assert-Equal $ok.Values.UserMayPseudonymize $true 'valid: default UserMayPseudonymize'
Assert-Equal $ok.Values.RequirePrivateNetwork $true 'valid: default RequirePrivateNetwork'
Assert-Equal $ok.Values.TimeoutSeconds 60 'valid: default timeout'
Assert-Equal $ok.Values.MaxRequestsPerHour 10 'valid: default requests per hour'
Assert-Equal $ok.Values.TerminalServerAssist 'Off' 'valid: terminal server is Off'
Assert-Equal @($ok.Warnings).Count 0 'valid: no warning'

# --- the delivered file -------------------------------------------------------------------------------------------
$delivered = Get-SelfXAssistPolicy -Path (Join-Path $sources 'Assist_Config.xml')
Assert-Equal $delivered.Enabled $false 'delivered file: off'
Assert-Equal $delivered.Reason 'Disabled' 'delivered file: reason Disabled'
Assert-Equal @($delivered.Warnings).Count 0 'delivered file: no warning (no unknown element)'
$deliveredText = [IO.File]::ReadAllText((Join-Path $sources 'Assist_Config.xml'))
$deliveredOn = Get-Policy ($deliveredText -replace '<Assist_Enabled>False</Assist_Enabled>', '<Assist_Enabled>True</Assist_Enabled>')
Assert-Equal $deliveredOn.Enabled $false 'delivered file switched on without Entra IDs: off'
Assert-Equal $deliveredOn.Reason 'EntraTenantId' 'delivered file switched on without Entra IDs: reason EntraTenantId'
$deliveredKerberos = Get-Policy ($deliveredText -replace '<Assist_Enabled>False</Assist_Enabled>', '<Assist_Enabled>True</Assist_Enabled>' -replace '<Assist_Auth>EntraId,Kerberos</Assist_Auth>', '<Assist_Auth>Kerberos</Assist_Auth>')
Assert-Equal $deliveredKerberos.Enabled $true 'delivered file with Kerberos only: valid (placeholder host contoso.com)'
$missing = Get-SelfXAssistPolicy -Path (Join-Path ([IO.Path]::GetTempPath()) ('selfx-missing-' + [guid]::NewGuid().ToString('N') + '.xml'))
Assert-Equal $missing.Enabled $false 'missing file: off'
Assert-Equal $missing.Reason 'FileMissing' 'missing file: reason'
Assert-Equal @($delivered.Warnings).Count 0 'delivered file: no warnings'

# --- the file itself --------------------------------------------------------------------------------------------
Assert-Off 'not xml' 'FileInvalid' 'text that is not XML'
Assert-Off '' 'FileInvalid' 'empty text'
Assert-Off (Get-AssistXml -Root 'Other_Config') 'FileInvalid' 'wrong root element'
Assert-Off (Get-AssistXml -Schema '2') 'FileInvalid' 'wrong SchemaVersion'
Assert-Off ('<Assist_Config xmlns="urn:x" SchemaVersion="1"><Assist_Enabled>True</Assist_Enabled></Assist_Config>') 'FileInvalid' 'root element in a namespace is refused'
Assert-Off ('<Assist_Config SchemaVersion="1"><x:Assist_Enabled xmlns:x="urn:x">True</x:Assist_Enabled></Assist_Config>') 'Format' 'a setting element in a namespace is refused'
Assert-Off ('<?xml version="1.0"?><!DOCTYPE Assist_Config [<!ENTITY x "y">]><Assist_Config SchemaVersion="1"><Assist_Enabled>True</Assist_Enabled></Assist_Config>') 'FileInvalid' 'DTD is refused'
Assert-Off (Get-AssistXml -Extra '<Assist_Enabled>False</Assist_Enabled>') 'Format' 'element twice'
Assert-Off (Get-AssistXml -Set @{ Assist_DisplayName = 'x' } -Extra '<Assist_DisplayName>y</Assist_DisplayName>') 'Format' 'display name twice'
Assert-Off (Get-AssistXml -Extra '<Assist_TimeoutSeconds><a/></Assist_TimeoutSeconds>') 'Format' 'child element in a setting'
Assert-Off (Get-AssistXml -Set @{ Assist_DisplayName = ('x' * 2001) }) 'Format' 'element longer than 2000 characters'
Assert-Off (Get-AssistXml -Set @{ Assist_PrivacyNotice = ('x' * 70000) }) 'FileTooLarge' 'file larger than 64 KB'

# --- unknown element: warning, ignored ---------------------------------------------------------------------------
$unknown = Get-Policy (Get-AssistXml -Extra '<Assist_ShowAiLabel>False</Assist_ShowAiLabel><Assist_Evil>x</Assist_Evil>')
Assert-Equal $unknown.Enabled $true 'unknown elements: still valid'
Assert-Equal @($unknown.Warnings).Count 2 'unknown elements: one warning each'
Assert-Equal (($unknown.Warnings -join ' ') -match 'Assist_ShowAiLabel') $true 'unknown element for the AI label: named in the warning, ignored'
Assert-Equal ($null -eq ($unknown.Values.PSObject.Properties['ShowAiLabel'])) $true 'there is no value that switches the AI label off'
Assert-Equal @($Script:SelfXAssistKnownElements | Where-Object { $_ -match 'Label|Source' }).Count 0 'known elements: nothing for the AI label or the source line'

# --- Assist_Enabled ---------------------------------------------------------------------------------------------
Assert-Off (Get-AssistXml -Set @{ Assist_Enabled = 'False' }) 'Disabled' 'Assist_Enabled False'
Assert-Off (Get-AssistXml -Remove @('Assist_Enabled')) 'Disabled' 'Assist_Enabled missing = off'
Assert-Off (Get-AssistXml -Set @{ Assist_Enabled = 'yes' }) 'Enabled' 'Assist_Enabled not True or False'
Assert-Off (Get-AssistXml -Set @{ Assist_Enabled = '' }) 'Enabled' 'Assist_Enabled empty'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_Enabled = 'true' })).Enabled $true 'Assist_Enabled in lower case'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_Enabled = 'False'; Assist_Url = 'http://x' })).Reason 'Disabled' 'off: the other values are not checked'

# --- Assist_Url ------------------------------------------------------------------------------------------------
$badUrls = [ordered]@{
	'http://assist.contoso.example/mcp'                  = 'http instead of https'
	'ftp://assist.contoso.example/mcp'                   = 'other scheme'
	'https://user:secret@assist.contoso.example/mcp'     = 'credentials in the address'
	'https://user@assist.contoso.example/mcp'            = 'user name in the address'
	'https://assist.contoso.example/mcp?token=abc'       = 'query in the address'
	'https://assist.contoso.example/mcp#frag'            = 'fragment in the address'
	'https://10.1.2.3/mcp'                               = 'IPv4 address as host'
	'https://[fd00::1]/mcp'                              = 'IPv6 address as host'
	'https://assist.contoso.example:80/mcp'              = 'port 80'
	'https://assist.contoso.example:1023/mcp'            = 'port below 1024'
	'https://assist.contoso.example:65536/mcp'           = 'port above 65535'
	'https://assist.contoso.example/a/../mcp'            = '".." in the path'
	'https://assist.contoso.example/%2e%2e/mcp'          = 'encoded ".." in the path'
	'https://assist.contoso.example\mcp'                 = 'backslash'
	'https://assist.contoso.example/m cp'                = 'space'
	'https://*.contoso.example/mcp'                      = 'wildcard host'
	'assist.contoso.example/mcp'                         = 'no scheme'
	'/mcp'                                               = 'relative address'
	''                                                   = 'empty address'
}
foreach ($url in $badUrls.Keys) {
	$text = Get-AssistXml -Set @{ Assist_Url = $url; Assist_AllowedHosts = 'assist.contoso.example,10.1.2.3' }
	Assert-Off $text 'Url' "Assist_Url: $($badUrls[$url])"
}
Assert-Off (Get-AssistXml -Set @{ Assist_Url = ('https://assist.contoso.example/' + ('a' * 300)) }) 'Url' 'Assist_Url longer than 300 characters'
Assert-Off (Get-AssistXml -Remove @('Assist_Url')) 'Url' 'Assist_Url missing'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_Url = 'https://assist.contoso.example:8443/mcp' })).Enabled $true 'port 8443 is allowed'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_Url = 'https://assist.contoso.example:443/mcp' })).Enabled $true 'port 443 is allowed'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_Url = 'https://ASSIST.Contoso.Example/mcp' })).Values.Host 'assist.contoso.example' 'host is written in lower case'

# --- Assist_AllowedHosts ---------------------------------------------------------------------------------------------
Assert-Off (Get-AssistXml -Remove @('Assist_AllowedHosts')) 'AllowedHosts' 'AllowedHosts missing'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = '' }) 'AllowedHosts' 'AllowedHosts empty'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'other.contoso.example' }) 'AllowedHosts' 'host of the address is not in the list'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = '*.contoso.example' }) 'AllowedHosts' 'wildcard in the list'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example,*' }) 'AllowedHosts' 'only a wildcard'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example,,b.contoso.example' }) 'AllowedHosts' 'empty entry in the list'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example,10.1.2.3' }) 'AllowedHosts' 'IP address in the list'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example:443' }) 'AllowedHosts' 'port in the list'
Assert-Off (Get-AssistXml -Set @{ Assist_AllowedHosts = 'a1.contoso.example,a2.contoso.example,a3.contoso.example,a4.contoso.example,a5.contoso.example,assist.contoso.example' }) 'AllowedHosts' 'more than five hosts'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_AllowedHosts = 'a1.contoso.example, ASSIST.contoso.example ,a3.contoso.example' })).Enabled $true 'list with spaces and upper case'
Assert-Equal @((Get-Policy (Get-AssistXml)).Values.AllowedHosts).Count 1 'valid: one allowed host'

# --- Assist_RequirePrivateNetwork -------------------------------------------------------------------------------------
$public = Get-Policy (Get-AssistXml -Set @{ Assist_RequirePrivateNetwork = 'False' })
Assert-Equal $public.Enabled $true 'RequirePrivateNetwork False: allowed'
Assert-Equal (@($public.Warnings) -join ' ' -match 'RequirePrivateNetwork') $true 'RequirePrivateNetwork False: warning'
Assert-Off (Get-AssistXml -Set @{ Assist_RequirePrivateNetwork = 'maybe' }) 'RequirePrivateNetwork' 'RequirePrivateNetwork invalid'

# --- Assist_Auth ---------------------------------------------------------------------------------------------------
foreach ($auth in @('Negotiate', 'Ntlm', 'NTLM', 'Basic', 'None', 'Adfs', 'ADFS', '', 'Kerberos,Ntlm', 'EntraId,Negotiate', 'EntraId,EntraId', 'Kerberos,Kerberos', 'EntraId,Kerberos,EntraId', 'EntraId,,Kerberos', 'EntraId;Kerberos', 'Certificate')) {
	Assert-Off (Get-AssistXml -Set @{ Assist_Auth = $auth }) 'Auth' "Assist_Auth '$auth'"
}
$authCases = [ordered]@{ 'EntraId' = 'EntraId'; 'Kerberos' = 'Kerberos'; 'EntraId,Kerberos' = 'EntraId,Kerberos'; 'Kerberos,EntraId' = 'Kerberos,EntraId'; 'entraid, kerberos' = 'EntraId,Kerberos' }
foreach ($auth in $authCases.Keys) {
	$policy = Get-Policy (Get-AssistXml -Set @{ Assist_Auth = $auth })
	Assert-Equal $policy.Enabled $true "Assist_Auth '$auth' is valid"
	Assert-Equal ($policy.Values.Auth -join ',') $authCases[$auth] "Assist_Auth '$auth': order is kept, names are written the same way"
}
$default = Get-Policy (Get-AssistXml -Remove @('Assist_Auth'))
Assert-Equal ($default.Values.Auth -join ',') 'EntraId,Kerberos' 'Assist_Auth missing: default EntraId,Kerberos'
$noIds = Get-Policy (Get-AssistXml -Remove @('Assist_EntraTenantId', 'Assist_EntraClientId', 'Assist_EntraScope'))
Assert-Equal $noIds.Enabled $false 'default EntraId,Kerberos without Entra IDs: off'
Assert-Equal $noIds.Reason 'EntraTenantId' 'default EntraId,Kerberos without Entra IDs: reason'
$kerberosOnly = Get-Policy (Get-AssistXml -Set @{ Assist_Auth = 'Kerberos' } -Remove @('Assist_EntraTenantId', 'Assist_EntraClientId', 'Assist_EntraScope'))
Assert-Equal $kerberosOnly.Enabled $true 'Kerberos only: no Entra IDs needed'
Assert-Equal $kerberosOnly.Values.EntraTenantId '' 'Kerberos only: no tenant in the values'
Assert-Equal $kerberosOnly.Values.EntraInteractive $false 'Kerberos only: EntraInteractive is false in the values'

# --- Entra ID values ---------------------------------------------------------------------------------------------
foreach ($value in @('common', 'organizations', 'consumers', '', 'not-a-guid', '00000000-0000-0000-0000-00000000000', '{00000000-0000-0000-0000-000000000000}', 'contoso.onmicrosoft.com')) {
	Assert-Off (Get-AssistXml -Set @{ Assist_EntraTenantId = $value }) 'EntraTenantId' "tenant '$value'"
}
foreach ($value in @('', 'not-a-guid', 'common', '11111111-1111-1111-1111-11111111111')) {
	Assert-Off (Get-AssistXml -Set @{ Assist_EntraClientId = $value }) 'EntraClientId' "client '$value'"
}
$badScopes = @('', 'api://22222222-2222-2222-2222-222222222222/.default', 'https://assist.contoso.example/.default', 'api://22222222-2222-2222-2222-222222222222/', 'api://22222222-2222-2222-2222-222222222222',
	'http://assist.contoso.example/Assist.Use', 'ftp://x/y', 'Assist.Use', 'api://x/Assist.Use Assist.Read', 'api://x/Assist.Use,Assist.Read', 'api://x/a/b', 'https://assist.contoso.example/Assist.Use?x=1')
foreach ($value in $badScopes) { Assert-Off (Get-AssistXml -Set @{ Assist_EntraScope = $value }) 'EntraScope' "scope '$value'" }
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_EntraScope = 'https://assist.contoso.example/Assist.Use' })).Enabled $true 'scope with https is valid'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_EntraTenantId = " $($tenant.ToUpperInvariant()) " })).Values.EntraTenantId $tenant 'tenant is trimmed and written in lower case'
foreach ($value in @('yes', '', '1')) { Assert-Off (Get-AssistXml -Set @{ Assist_EntraInteractive = $value }) 'EntraInteractive' "EntraInteractive '$value'" }
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_EntraInteractive = 'False' })).Values.EntraInteractive $false 'EntraInteractive False'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_EntraInteractive = 'True' })).Values.EntraInteractive $true 'EntraInteractive True'

# --- Assist_KerberosTargetName -------------------------------------------------------------------------------------
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_KerberosTargetName = 'HTTP/assist.contoso.example' })).Values.KerberosTargetName 'HTTP/assist.contoso.example' 'Kerberos name with the host of the address'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example,gw.contoso.example'; Assist_KerberosTargetName = 'HTTP/gw.contoso.example' })).Enabled $true 'Kerberos name with another host of the list'
foreach ($value in @('HTTP/other.contoso.example', 'http/assist.contoso.example', 'HOST/assist.contoso.example', 'HTTP/', 'HTTP/*', 'HTTP/assist.contoso.example:443', 'HTTP/assist.contoso.example/x', 'assist.contoso.example', 'HTTP/10.1.2.3', 'HTTP/assist.contoso.example@CONTOSO.EXAMPLE')) {
	Assert-Off (Get-AssistXml -Set @{ Assist_KerberosTargetName = $value }) 'KerberosTargetName' "Kerberos name '$value'"
}

# --- Assist_PinnedCaThumbprints ------------------------------------------------------------------------------------
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_PinnedCaThumbprints = $pin })).Enabled $true 'one pinned fingerprint'
Assert-Equal @((Get-Policy (Get-AssistXml -Set @{ Assist_PinnedCaThumbprints = "$pin,$($pin.ToLowerInvariant())" })).Values.PinnedCaThumbprints).Count 2 'two pinned fingerprints'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_PinnedCaThumbprints = $pin.ToLowerInvariant() })).Values.PinnedCaThumbprints[0] $pin 'fingerprint is written in upper case'
foreach ($value in @('abc', ('AB' * 31), ('AB' * 33), ('ZZ' * 32), "$pin,", ((1..11 | ForEach-Object { $pin }) -join ','))) {
	Assert-Off (Get-AssistXml -Set @{ Assist_PinnedCaThumbprints = $value }) 'PinnedCaThumbprints' "fingerprint list '$($value.Substring(0, [Math]::Min(12, $value.Length)))'"
}

# --- data mode -----------------------------------------------------------------------------------------------------
$notice = 'Die Daten bleiben im internen Netz und werden nicht weitergegeben.'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Anonymous' }) 'DataMode' 'data mode unknown'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = '' }) 'DataMode' 'data mode empty'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Identified' }) 'PrivacyNotice' 'Identified without PrivacyNotice'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = 'zu kurz' }) 'PrivacyNotice' 'Identified with a notice shorter than 20 characters'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = ('x' * 501) }) 'PrivacyNotice' 'notice longer than 500 characters'
Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = "$notice`nzweite Zeile" }) 'PrivacyNotice' 'notice with a line break'
$identified = Get-Policy (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice })
Assert-Equal $identified.Enabled $true 'Identified with a notice: valid'
Assert-Equal $identified.Values.DataMode 'Identified' 'Identified: data mode'
Assert-Equal ($identified.Values.IdentifiedFields -join ',') 'ComputerName,UserPrincipalName,EntraDeviceId,IntuneDeviceId' 'Identified: default field list'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_DataMode = 'identified'; Assist_PrivacyNotice = $notice })).Values.DataMode 'Identified' 'data mode in lower case'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_PrivacyNotice = $notice })).Values.DataMode 'Pseudonymized' 'notice with Pseudonymized: fine'
Assert-Off (Get-AssistXml -Set @{ Assist_PrivacyNotice = "bad`0text" }) 'FileInvalid' 'control character in the notice is not even XML'
# fields
Assert-Equal ((Get-Policy (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice; Assist_IdentifiedFields = 'SerialNumber,ComputerName,ComputerName' })).Values.IdentifiedFields -join ',') 'SerialNumber,ComputerName' 'fields: order kept, duplicate removed'
foreach ($value in @('Password', 'ComputerName,Token', 'ComputerName,,SerialNumber', '*', 'All', ((1..21 | ForEach-Object { 'ComputerName' }) -join ','))) {
	Assert-Off (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice; Assist_IdentifiedFields = $value }) 'IdentifiedFields' "field list '$($value.Substring(0, [Math]::Min(20, $value.Length)))'"
}
foreach ($field in $Script:SelfXAssistIdentifiedFieldNames) {
	Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice; Assist_IdentifiedFields = $field })).Enabled $true "field $field is allowed"
}
Assert-Equal (($Script:SelfXAssistIdentifiedFieldNames | Sort-Object) -join ',') ((@($Script:SelfXDiagnosticIdentifiedFieldNames) | Sort-Object) -join ',') 'field list equals the list of DiagnosticPayload.ps1'
# UserMayPseudonymize and the other switches
foreach ($name in @('Assist_UserMayPseudonymize', 'Assist_Include_AppNames', 'Assist_ActionSuggestions', 'Assist_SendOutcome')) {
	$reason = $name -replace '^Assist_', '' -replace '_', ''
	foreach ($value in @('yes', '', '2')) { Assert-Off (Get-AssistXml -Set @{ $name = $value }) $reason "$name '$value'" }
	Assert-Equal (Get-Policy (Get-AssistXml -Set @{ $name = 'False' })).Enabled $true "$name False is valid"
}
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_UserMayPseudonymize = 'False' })).Values.UserMayPseudonymize $false 'UserMayPseudonymize False'

# --- numbers -----------------------------------------------------------------------------------------------------
foreach ($value in @('9', '181', '0', '-1', '60.5', 'abc', '', '999999', '1e2', ' ')) { Assert-Off (Get-AssistXml -Set @{ Assist_TimeoutSeconds = $value }) 'TimeoutSeconds' "timeout '$value'" }
foreach ($value in @('10', '60', '180')) { Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_TimeoutSeconds = $value })).Values.TimeoutSeconds ([int]$value) "timeout $value" }
foreach ($value in @('0', '61', '-5', '1.5', 'x', '')) { Assert-Off (Get-AssistXml -Set @{ Assist_MaxRequestsPerHour = $value }) 'MaxRequestsPerHour' "requests per hour '$value'" }
foreach ($value in @('1', '60')) { Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_MaxRequestsPerHour = $value })).Values.MaxRequestsPerHour ([int]$value) "requests per hour $value" }

# --- display name --------------------------------------------------------------------------------------------------
Assert-Off (Get-AssistXml -Set @{ Assist_DisplayName = '' }) 'DisplayName' 'display name empty'
Assert-Off (Get-AssistXml -Set @{ Assist_DisplayName = ('x' * 41) }) 'DisplayName' 'display name longer than 40 characters'
Assert-Equal (Get-Policy (Get-AssistXml -Set @{ Assist_DisplayName = 'KI-Hilfe' })).Values.DisplayName 'KI-Hilfe' 'display name'

# --- TerminalServer_Assist --------------------------------------------------------------------------------------------
$terminalOn = Get-Policy (Get-AssistXml -Extra '<TerminalServer_Assist>On</TerminalServer_Assist>')
Assert-Equal $terminalOn.Enabled $true 'TerminalServer_Assist On: the settings stay valid'
Assert-Equal $terminalOn.Values.TerminalServerAssist 'Off' 'TerminalServer_Assist On: value is Off'
Assert-Equal (@($terminalOn.Warnings) -join ' ' -match 'TerminalServer_Assist') $true 'TerminalServer_Assist On: warning'
Assert-Equal @((Get-Policy (Get-AssistXml -Extra '<TerminalServer_Assist>Off</TerminalServer_Assist>')).Warnings).Count 0 'TerminalServer_Assist Off: no warning'
Assert-Equal (@((Get-Policy (Get-AssistXml -Extra '<TerminalServer_Assist>On</TerminalServer_Assist>' -Set @{ Assist_Enabled = 'False' })).Warnings) -join ' ' -match 'TerminalServer_Assist') $true 'TerminalServer_Assist On: warning also when the interface is off'

# --- availability of the AI help ------------------------------------------------------------------------------------
$assistOn = Get-Policy (Get-AssistXml)
$a = Get-SelfXAiAvailability -Feature Assist -Mode 'Client' -Policy $assistOn
Assert-Equal $a.Available $true 'Assist on Windows 11 with a valid configuration: available'
Assert-Equal $a.Reason '' 'Assist on Windows 11: no reason'
$a = Get-SelfXAiAvailability -Feature Assist -Mode 'TerminalServer' -Policy $assistOn
Assert-Equal $a.Available $false 'Assist on a terminal server despite Assist_Enabled True: off'
Assert-Equal $a.Reason 'TerminalServer' 'Assist on a terminal server: reason TerminalServer'
foreach ($mode in @('', 'client', 'Server', 'Unknown', 'CLIENT')) {
	Assert-Equal (Get-SelfXAiAvailability -Feature Assist -Mode $mode -Policy $assistOn).Available $false "Assist with mode '$mode' (not exactly Client): off"
}
$a = Get-SelfXAiAvailability -Feature Assist -Mode 'Client' -Policy (Get-Policy (Get-AssistXml -Set @{ Assist_Url = 'http://x' }))
Assert-Equal $a.Available $false 'Assist with an invalid configuration: off'
Assert-Equal $a.Reason 'Url' 'Assist with an invalid configuration: reason of the policy'
Assert-Equal (Get-SelfXAiAvailability -Feature Assist -Mode 'Client' -Policy (Get-Policy (Get-AssistXml -Set @{ Assist_Enabled = 'False' }))).Reason 'Disabled' 'Assist switched off: reason Disabled'
Assert-Equal (Get-SelfXAiAvailability -Feature Assist -Mode 'Client').Available $false 'Assist without a policy: off'
$a = Get-SelfXAiAvailability -Feature Assist -Mode 'Client' -Policy $terminalOn
Assert-Equal (@($a.Warnings) -join ' ' -match 'TerminalServer_Assist') $true 'warning of the policy is handed on'
$a = Get-SelfXAiAvailability -Feature Assist -Mode 'TerminalServer' -Policy $terminalOn
Assert-Equal $a.Available $false 'TerminalServer_Assist = On on a terminal server: off'
Assert-Equal (@($a.Warnings) -join ' ' -match 'TerminalServer_Assist') $true 'TerminalServer_Assist = On on a terminal server: warning'

# --- availability of Copilot Chat -----------------------------------------------------------------------------------
$c = Get-SelfXAiAvailability -Feature Copilot -Mode 'Client' -CopilotEnabled 'True' -CopilotUrl 'https://copilot.cloud.microsoft'
Assert-Equal $c.Available $true 'Copilot on Windows 11, enabled, valid address: available'
Assert-Equal (Get-SelfXAiAvailability -Feature Copilot -Mode 'Client' -CopilotEnabled 'False' -CopilotUrl 'https://copilot.cloud.microsoft').Reason 'Disabled' 'Copilot not enabled: reason Disabled'
Assert-Equal (Get-SelfXAiAvailability -Feature Copilot -Mode 'Client' -CopilotEnabled 'True' -CopilotUrl 'http://copilot.example').Reason 'Url' 'Copilot with an address that is not https: reason Url'
Assert-Equal (Get-SelfXAiAvailability -Feature Copilot -Mode 'Client' -CopilotEnabled 'True' -CopilotUrl '').Available $false 'Copilot with an empty address: off'
$c = Get-SelfXAiAvailability -Feature Copilot -Mode 'TerminalServer' -CopilotEnabled 'True' -CopilotUrl 'https://copilot.cloud.microsoft'
Assert-Equal $c.Available $false 'Copilot on a terminal server despite Copilot_Enabled True: off'
Assert-Equal $c.Reason 'TerminalServer' 'Copilot on a terminal server: reason TerminalServer'
Assert-Equal @($c.Warnings).Count 0 'Copilot on a terminal server with TerminalServer_Copilot Off: no warning'
$c = Get-SelfXAiAvailability -Feature Copilot -Mode 'TerminalServer' -CopilotEnabled 'True' -CopilotUrl 'https://copilot.cloud.microsoft' -TerminalServerCopilot 'On'
Assert-Equal $c.Available $false 'TerminalServer_Copilot = On on a terminal server: off'
Assert-Equal (@($c.Warnings) -join ' ' -match 'TerminalServer_Copilot') $true 'TerminalServer_Copilot = On: warning'
$c = Get-SelfXAiAvailability -Feature Copilot -Mode 'Client' -CopilotEnabled 'True' -CopilotUrl 'https://copilot.cloud.microsoft' -TerminalServerCopilot 'Show'
Assert-Equal $c.Available $true 'TerminalServer_Copilot has no effect on Windows 11'
Assert-Equal (@($c.Warnings) -join ' ' -match 'TerminalServer_Copilot') $true 'TerminalServer_Copilot = Show: warning also on Windows 11'
Assert-Equal (Get-SelfXAiAvailability -Feature Copilot -Mode '' -CopilotEnabled 'True' -CopilotUrl 'https://copilot.cloud.microsoft').Available $false 'Copilot with an unknown mode: off'

# --- Ai_EntryMode ------------------------------------------------------------------------------------------------
Assert-Equal (Get-SelfXAiEntryMode 'Auto') 'Auto' 'Ai_EntryMode Auto'
Assert-Equal (Get-SelfXAiEntryMode 'Both') 'Both' 'Ai_EntryMode Both'
Assert-Equal (Get-SelfXAiEntryMode 'both') 'Both' 'Ai_EntryMode in lower case'
Assert-Equal (Get-SelfXAiEntryMode '') 'Auto' 'Ai_EntryMode empty = Auto'
Assert-Equal (Get-SelfXAiEntryMode $null) 'Auto' 'Ai_EntryMode missing = Auto'
foreach ($value in @('None', 'Copilot', 'Assist', 'All', 'Auto,Both', '1')) { Assert-Equal (Get-SelfXAiEntryMode $value) 'Auto' "Ai_EntryMode '$value' = Auto" }
$logged = New-Object System.Collections.Generic.List[string]
function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $logged.Add("$Level|$Message") }
$null = Get-SelfXAiEntryMode 'Nonsense'
Assert-Equal ($logged | Where-Object { $_ -like 'Warning|*' }).Count 1 'Ai_EntryMode invalid: one warning in the log'
Assert-Equal (($logged -join ' ') -match 'Nonsense') $false 'Ai_EntryMode invalid: the value is not written to the log'
$logged.Clear()
$null = Get-SelfXAiEntryMode 'Both'
Assert-Equal $logged.Count 0 'Ai_EntryMode valid: no log line'

# --- no value in the reason --------------------------------------------------------------------------------------
$secret = 'https://user:Sup3rS3cret@assist.contoso.example/mcp?token=Sup3rS3cret'
$policy = Get-Policy (Get-AssistXml -Set @{ Assist_Url = $secret })
Assert-Equal (($policy.Reason + ' ' + ($policy.Warnings -join ' ')) -match 'Sup3rS3cret|contoso') $false 'reason and warnings carry no value of the file'

# --- the delivered Tool_Config.xml -------------------------------------------------------------------------------------
$tool = [IO.File]::ReadAllText((Join-Path $sources 'Tool_Config.xml'))
Assert-Equal ($tool -match '<Ai_EntryMode>Auto</Ai_EntryMode>') $true 'Tool_Config.xml: Ai_EntryMode is Auto by default'
Assert-Equal ($tool -match '<TerminalServer_Copilot>Off</TerminalServer_Copilot>') $true 'Tool_Config.xml: TerminalServer_Copilot is Off'
Assert-Equal ($tool -match '<Assist_|AiLabel') $false 'Tool_Config.xml: no setting of the AI interface besides Ai_EntryMode'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Host "FAIL: $_" -ForegroundColor Red }
	Write-Host "$($script:errors.Count) of $($script:checks) checks failed." -ForegroundColor Red
	exit 1
}
Write-Host "Test-AssistConfig: $($script:checks) checks passed."
exit 0
