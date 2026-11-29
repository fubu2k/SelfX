<#
.SYNOPSIS
    Tests SelfX.Assist.exe (Service\SelfXAssist.cs), the MCP client of the on-premises AI interface: builds the test program
    Service\Projects\SelfXAssistTests from the real project files and runs its checks, then compares the configuration check of the
    helper with Get-SelfXAssistPolicy (Sources\AssistPolicy.ps1) for the same texts as Test-AssistConfig.ps1.

.DESCRIPTION
    The checks of the test program cover: arguments and the window handle, Windows 11 (also newer builds), the configuration file,
    the payload (data mode against the configuration, unknown fields, size), tools and input schema (highest known version, device
    blocks, size, depth, external $ref), the answer (aiGenerated, answerSource, sources, generator, actions, texts), the follow-up
    questions, the network rules (private addresses, allowed hosts, no proxy, no redirect, TLS, response limit), Kerberos (package
    Kerberos only, mutual authentication, no NTLM token, no switch after 401), the throttle, the event fields and a call through
    the real MCP SDK against a gateway stand-in in the innermost HTTP handler. Nothing is sent over a network, no loopback address
    is used and nothing on the device is changed (the temporary build folder is removed).

    The second part writes every configuration text into a temporary file, lets the test program check each one with the C#
    rules and compares Enabled, Reason, the number of warnings and the checked values with Get-SelfXAssistPolicy.

    Needs the .NET SDK 10 (like Test-ServicePipe.ps1) and nuget.org for the packages (NuGet.config of the repository). Runs in
    PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-AssistClient.ps1

.NOTES
    Name    : Test-AssistClient.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 3.1.0
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (step 28c).
    3.1.0    2026-11-29  fubu2k               Source checks: the DLL search is restricted as the first step of Main, no further DLL folder, no startup hooks.
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}

$repository = Split-Path -Parent $PSScriptRoot
$sources = Join-Path $PSScriptRoot 'Sources'
$project = Join-Path $PSScriptRoot 'Service\Projects\SelfXAssistTests\SelfXAssistTests.csproj'
$output = Join-Path ([IO.Path]::GetTempPath()) ('SelfXAssistTests_' + [guid]::NewGuid().ToString('N'))
$casesFile = Join-Path ([IO.Path]::GetTempPath()) ('SelfXAssistCases_' + [guid]::NewGuid().ToString('N') + '.json')

# --- source checks (no build needed) -----------------------------------------------------------------------------------
$code = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXAssist.cs'))
Assert-Equal ([regex]::Matches($code, 'Package\s*=\s*"(?!Kerberos")').Count) 0 'source: no Package value other than "Kerberos"'
Assert-Equal ([regex]::IsMatch($code, 'PackageName\s*=\s*"Kerberos"')) $true 'source: the package of the security context is Kerberos'
Assert-Equal ([regex]::IsMatch($code, '"Negotiate"\s*\)|Package\s*=\s*"Negotiate"|Package\s*=\s*"NTLM"|"NTLM"\s*,', 'IgnoreCase')) $false 'source: Negotiate or NTLM is never a package value'
Assert-Equal ([regex]::IsMatch($code, 'UseDefaultCredentials|CredentialCache\.DefaultCredentials', 'IgnoreCase')) $false 'source: no default credentials in the HTTP handler'
Assert-Equal ($code.Contains('CredentialCache.DefaultNetworkCredentials')) $true 'source: Kerberos uses the ticket of the signed-in user'
Assert-Equal ([regex]::IsMatch($code, 'AllowAutoRedirect\s*=\s*false')) $true 'source: no redirect'
Assert-Equal ([regex]::IsMatch($code, 'UseProxy\s*=\s*false')) $true 'source: no proxy'
Assert-Equal ([regex]::IsMatch($code, 'Process\.Start\(|ProcessStartInfo|"cmd\.exe|"(pwsh|powershell)(\.exe)?"', 'IgnoreCase')) $false 'source: the helper starts no process'
Assert-Equal ([regex]::IsMatch($code, 'Environment\.GetEnvironmentVariable')) $false 'source: no environment variable decides anything'
Assert-Equal ([regex]::IsMatch($code, 'Registry\.|RegistryKey')) $false 'source: no registry value decides anything'
Assert-Equal ([regex]::IsMatch($code, 'DtdProcessing\s*=\s*DtdProcessing\.Prohibit')) $true 'source: XML without DTD'
Assert-Equal ([regex]::IsMatch($code, '127\.0\.0\.1|"localhost"|IPAddress\.Loopback')) $false 'source: no loopback address in the helper'
Assert-Equal ($code.Contains('PrimaryHandlerForTest')) $true 'source: the gateway stand-in of the tests is an internal field'
Assert-Equal ([regex]::IsMatch($code, 'InternalsVisibleTo\("SelfX\.Assist\.Tests"\)')) $true 'source: internals only for the test program'
Assert-Equal ([regex]::IsMatch($code, 'Console\.Write|Console\.Error')) $false 'source: no text output apart from the answer (no technical details for the window)'
$helperProject = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\Projects\SelfXAssist\SelfXAssist.csproj'))
Assert-Equal ([regex]::IsMatch($helperProject, '<SelfContained>true</SelfContained>')) $true 'project: self-contained like the service'
Assert-Equal ([regex]::IsMatch($helperProject, '<TargetFramework>net10\.0-windows</TargetFramework>')) $true 'project: .NET 10 like the service'
Assert-Equal ([regex]::IsMatch($helperProject, '<RestoreLockedMode>true</RestoreLockedMode>')) $true 'project: restore in locked mode'
Assert-Equal ([regex]::IsMatch($helperProject, 'PackageReference Include="ModelContextProtocol\.Core" Version="2\.4\.0"')) $true 'project: MCP SDK with a fixed version'
Assert-Equal (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Service\Projects\SelfXAssist\packages.lock.json') -PathType Leaf) $true 'project: lock file is checked in'
Assert-Equal ([regex]::IsMatch($helperProject, '<StartupHookSupport>false</StartupHookSupport>')) $true 'project: no startup hooks'
$main = [regex]::Match($code, 'static int Main\(string\[\] args\)\s*\{\s*(?:// [^\r\n]*\s*)*(?<first>[^\r\n]+)')
Assert-Equal $main.Groups['first'].Value.Trim() 'if (!AssistDllSearch.Restrict()) return (int)AssistExit.Unavailable;' 'source: the DLL search is restricted as the first step of Main (fail closed)'
Assert-Equal ([regex]::IsMatch($code, 'Directories\s*=\s*LoadLibrarySearchApplicationDir\s*\|\s*LoadLibrarySearchSystem32;')) $true 'source: DLL search = program folder and System32 only'
Assert-Equal ([regex]::IsMatch($code, 'SetDllDirectory|AddDllDirectory|LOAD_LIBRARY_SEARCH_USER_DIRS|LoadLibrarySearchUserDirs')) $false 'source: no further DLL folder is added'

# --- build and run the test program -------------------------------------------------------------------------------------
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_NOLOGO = '1'
try {
	Push-Location -LiteralPath $repository
	try { $log = @(& dotnet build $project -c Release -o $output --nologo -v q "-p:RestoreConfigFile=$(Join-Path $repository 'NuGet.config')" 2>&1); $buildCode = $LASTEXITCODE }
	finally { Pop-Location }
	if ($buildCode -ne 0) { throw ("dotnet build of the tests failed:`n" + (($log | Select-Object -Last 20) -join "`n")) }
	$testExe = Join-Path $output 'SelfX.Assist.Tests.exe'
	$env:SELFX_TEST_REPOSITORY = $repository
	$lines = @(& $testExe 2>&1)
	$testCode = $LASTEXITCODE
	$summary = @($lines | Where-Object { "$_" -match '^checks=' }) | Select-Object -Last 1
	foreach ($line in @($lines | Where-Object { "$_" -match '^FAIL ' })) { $script:errors.Add("C#: $line") }
	Assert-Equal $testCode 0 "C# checks ($summary)"
	Assert-Equal ("$summary" -match '^checks=([0-9]+)' -and [int]$Matches[1] -gt 250) $true 'C# checks ran'

	# --- the same configuration rules in C# and in PowerShell ---------------------------------------------------------------
	. (Join-Path $sources 'CopilotPrompt.ps1')
	. (Join-Path $sources 'DiagnosticPayload.ps1')
	. (Join-Path $sources 'AssistPolicy.ps1')
	$tenant = '00000000-0000-0000-0000-000000000000'
	$client = '11111111-1111-1111-1111-111111111111'
	$scope = 'api://22222222-2222-2222-2222-222222222222/Assist.Use'
	$pin = ('AB' * 32)
	$notice = 'Die Daten bleiben im internen Netz und werden nicht weitergegeben.'
	# Same generator as Test-AssistConfig.ps1.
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
	$cases = New-Object 'System.Collections.Generic.List[System.Collections.Generic.Dictionary[string,string]]'
	function Add-Case([string]$Name, [string]$Text) {
		$case = New-Object 'System.Collections.Generic.Dictionary[string,string]'
		$case['name'] = $Name
		$case['text'] = $Text
		$cases.Add($case)
	}
	Add-Case 'valid' (Get-AssistXml)
	$delivered = [IO.File]::ReadAllText((Join-Path $sources 'Assist_Config.xml'))
	Add-Case 'delivered' $delivered
	Add-Case 'delivered on' ($delivered -replace '<Assist_Enabled>False</Assist_Enabled>', '<Assist_Enabled>True</Assist_Enabled>')
	Add-Case 'delivered kerberos' ($delivered -replace '<Assist_Enabled>False</Assist_Enabled>', '<Assist_Enabled>True</Assist_Enabled>' -replace '<Assist_Auth>EntraId,Kerberos</Assist_Auth>', '<Assist_Auth>Kerberos</Assist_Auth>')
	Add-Case 'not xml' 'not xml'
	Add-Case 'empty' ''
	Add-Case 'root' (Get-AssistXml -Root 'Other_Config')
	Add-Case 'schema 2' (Get-AssistXml -Schema '2')
	Add-Case 'root namespace' '<Assist_Config xmlns="urn:x" SchemaVersion="1"><Assist_Enabled>True</Assist_Enabled></Assist_Config>'
	Add-Case 'element namespace' '<Assist_Config SchemaVersion="1"><x:Assist_Enabled xmlns:x="urn:x">True</x:Assist_Enabled></Assist_Config>'
	Add-Case 'dtd' '<?xml version="1.0"?><!DOCTYPE Assist_Config [<!ENTITY x "y">]><Assist_Config SchemaVersion="1"><Assist_Enabled>True</Assist_Enabled></Assist_Config>'
	Add-Case 'twice' (Get-AssistXml -Extra '<Assist_Enabled>False</Assist_Enabled>')
	Add-Case 'child' (Get-AssistXml -Extra '<Assist_TimeoutSeconds><a/></Assist_TimeoutSeconds>')
	Add-Case 'long element' (Get-AssistXml -Set @{ Assist_DisplayName = ('x' * 2001) })
	Add-Case 'too large' (Get-AssistXml -Set @{ Assist_PrivacyNotice = ('x' * 70000) })
	Add-Case 'unknown elements' (Get-AssistXml -Extra '<Assist_ShowAiLabel>False</Assist_ShowAiLabel><Assist_Evil>x</Assist_Evil>')
	foreach ($value in @('False', 'yes', '', 'true')) { Add-Case "enabled $value" (Get-AssistXml -Set @{ Assist_Enabled = $value }) }
	Add-Case 'enabled missing' (Get-AssistXml -Remove @('Assist_Enabled'))
	foreach ($url in @('http://assist.contoso.example/mcp', 'ftp://assist.contoso.example/mcp', 'https://user:secret@assist.contoso.example/mcp', 'https://user@assist.contoso.example/mcp',
			'https://assist.contoso.example/mcp?token=abc', 'https://assist.contoso.example/mcp#frag', 'https://10.1.2.3/mcp', 'https://[fd00::1]/mcp', 'https://assist.contoso.example:80/mcp',
			'https://assist.contoso.example:1023/mcp', 'https://assist.contoso.example:65536/mcp', 'https://assist.contoso.example/a/../mcp', 'https://assist.contoso.example/%2e%2e/mcp',
			'https://assist.contoso.example\mcp', 'https://assist.contoso.example/m cp', 'https://*.contoso.example/mcp', 'assist.contoso.example/mcp', '/mcp', '',
			'https://assist.contoso.example:8443/mcp', 'https://assist.contoso.example:443/mcp', 'https://ASSIST.Contoso.Example/mcp', 'HTTPS://assist.contoso.example/mcp',
			'https://assist.contoso.example./mcp', 'https://assist.contoso.example/%2E/mcp', ('https://assist.contoso.example/' + ('a' * 300)))) {
		Add-Case "url $url" (Get-AssistXml -Set @{ Assist_Url = $url; Assist_AllowedHosts = 'assist.contoso.example,10.1.2.3' })
		Add-Case "url only $url" (Get-AssistXml -Set @{ Assist_Url = $url })
	}
	foreach ($hosts in @('', 'other.contoso.example', '*.contoso.example', 'assist.contoso.example,*', 'assist.contoso.example,,b.contoso.example', 'assist.contoso.example,10.1.2.3',
			'assist.contoso.example:443', 'a1.contoso.example,a2.contoso.example,a3.contoso.example,a4.contoso.example,a5.contoso.example,assist.contoso.example',
			'a1.contoso.example, ASSIST.contoso.example ,a3.contoso.example', 'assist.contoso.example,xn--bcher-kva.example', 'assist.contoso.example,-bad.example')) {
		Add-Case "hosts $hosts" (Get-AssistXml -Set @{ Assist_AllowedHosts = $hosts })
	}
	Add-Case 'hosts missing' (Get-AssistXml -Remove @('Assist_AllowedHosts'))
	foreach ($value in @('False', 'maybe')) { Add-Case "private $value" (Get-AssistXml -Set @{ Assist_RequirePrivateNetwork = $value }) }
	foreach ($auth in @('Negotiate', 'Ntlm', 'NTLM', 'Basic', 'None', 'Adfs', 'ADFS', '', 'Kerberos,Ntlm', 'EntraId,Negotiate', 'EntraId,EntraId', 'Kerberos,Kerberos', 'EntraId,Kerberos,EntraId',
			'EntraId,,Kerberos', 'EntraId;Kerberos', 'Certificate', 'EntraId', 'Kerberos', 'EntraId,Kerberos', 'Kerberos,EntraId', 'entraid, kerberos')) {
		Add-Case "auth $auth" (Get-AssistXml -Set @{ Assist_Auth = $auth })
	}
	Add-Case 'auth missing' (Get-AssistXml -Remove @('Assist_Auth'))
	Add-Case 'no ids' (Get-AssistXml -Remove @('Assist_EntraTenantId', 'Assist_EntraClientId', 'Assist_EntraScope'))
	Add-Case 'kerberos no ids' (Get-AssistXml -Set @{ Assist_Auth = 'Kerberos' } -Remove @('Assist_EntraTenantId', 'Assist_EntraClientId', 'Assist_EntraScope'))
	foreach ($value in @('common', 'organizations', 'consumers', '', 'not-a-guid', '00000000-0000-0000-0000-00000000000', '{00000000-0000-0000-0000-000000000000}', 'contoso.onmicrosoft.com', " $($tenant.ToUpperInvariant()) ")) {
		Add-Case "tenant $value" (Get-AssistXml -Set @{ Assist_EntraTenantId = $value })
	}
	foreach ($value in @('', 'not-a-guid', 'common', '11111111-1111-1111-1111-11111111111')) { Add-Case "client $value" (Get-AssistXml -Set @{ Assist_EntraClientId = $value }) }
	foreach ($value in @('', 'api://22222222-2222-2222-2222-222222222222/.default', 'https://assist.contoso.example/.default', 'api://22222222-2222-2222-2222-222222222222/', 'api://22222222-2222-2222-2222-222222222222',
			'http://assist.contoso.example/Assist.Use', 'ftp://x/y', 'Assist.Use', 'api://x/Assist.Use Assist.Read', 'api://x/Assist.Use,Assist.Read', 'api://x/a/b', 'https://assist.contoso.example/Assist.Use?x=1',
			'https://assist.contoso.example/Assist.Use', 'API://x/Assist.Use', 'api://x/.DEFAULT')) {
		Add-Case "scope $value" (Get-AssistXml -Set @{ Assist_EntraScope = $value })
	}
	foreach ($value in @('yes', '', '1', 'False', 'True')) { Add-Case "interactive $value" (Get-AssistXml -Set @{ Assist_EntraInteractive = $value }) }
	foreach ($value in @('HTTP/assist.contoso.example', 'HTTP/other.contoso.example', 'http/assist.contoso.example', 'HOST/assist.contoso.example', 'HTTP/', 'HTTP/*', 'HTTP/assist.contoso.example:443',
			'HTTP/assist.contoso.example/x', 'assist.contoso.example', 'HTTP/10.1.2.3', 'HTTP/assist.contoso.example@CONTOSO.EXAMPLE', 'HTTP/ASSIST.contoso.example')) {
		Add-Case "kerberos name $value" (Get-AssistXml -Set @{ Assist_KerberosTargetName = $value })
	}
	Add-Case 'kerberos other host' (Get-AssistXml -Set @{ Assist_AllowedHosts = 'assist.contoso.example,gw.contoso.example'; Assist_KerberosTargetName = 'HTTP/gw.contoso.example' })
	foreach ($value in @($pin, "$pin,$($pin.ToLowerInvariant())", $pin.ToLowerInvariant(), 'abc', ('AB' * 31), ('AB' * 33), ('ZZ' * 32), "$pin,", ((1..11 | ForEach-Object { $pin }) -join ','))) {
		Add-Case "pins $($value.Length)" (Get-AssistXml -Set @{ Assist_PinnedCaThumbprints = $value })
	}
	foreach ($value in @('Anonymous', '', 'Identified', 'identified')) { Add-Case "mode $value" (Get-AssistXml -Set @{ Assist_DataMode = $value }) }
	Add-Case 'identified short notice' (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = 'zu kurz' })
	Add-Case 'identified long notice' (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = ('x' * 501) })
	Add-Case 'identified line break' (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = "$notice`nzweite Zeile" })
	Add-Case 'identified notice' (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice })
	Add-Case 'identified lower' (Get-AssistXml -Set @{ Assist_DataMode = 'identified'; Assist_PrivacyNotice = $notice })
	Add-Case 'pseudonymized notice' (Get-AssistXml -Set @{ Assist_PrivacyNotice = $notice })
	foreach ($value in @('SerialNumber,ComputerName,ComputerName', 'Password', 'ComputerName,Token', 'ComputerName,,SerialNumber', '*', 'All', ((1..21 | ForEach-Object { 'ComputerName' }) -join ','), 'computername, SERIALNUMBER') + @($Script:SelfXAssistIdentifiedFieldNames)) {
		Add-Case "fields $value" (Get-AssistXml -Set @{ Assist_DataMode = 'Identified'; Assist_PrivacyNotice = $notice; Assist_IdentifiedFields = $value })
	}
	foreach ($name in @('Assist_UserMayPseudonymize', 'Assist_Include_AppNames', 'Assist_ActionSuggestions', 'Assist_SendOutcome')) {
		foreach ($value in @('yes', '', '2', 'False', 'TRUE')) { Add-Case "$name $value" (Get-AssistXml -Set @{ $name = $value }) }
	}
	foreach ($value in @('9', '181', '0', '-1', '60.5', 'abc', '', '999999', '1e2', ' ', '10', '60', '180', '0060')) { Add-Case "timeout $value" (Get-AssistXml -Set @{ Assist_TimeoutSeconds = $value }) }
	foreach ($value in @('0', '61', '-5', '1.5', 'x', '', '1', '60')) { Add-Case "per hour $value" (Get-AssistXml -Set @{ Assist_MaxRequestsPerHour = $value }) }
	foreach ($value in @('', ('x' * 41), 'KI-Hilfe', "KI`tHilfe")) { Add-Case "display $($value.Length)" (Get-AssistXml -Set @{ Assist_DisplayName = $value }) }
	foreach ($value in @('On', 'Off', 'off', '')) {
		Add-Case "terminal $value" (Get-AssistXml -Extra "<TerminalServer_Assist>$value</TerminalServer_Assist>")
		Add-Case "terminal off $value" (Get-AssistXml -Extra "<TerminalServer_Assist>$value</TerminalServer_Assist>" -Set @{ Assist_Enabled = 'False' })
	}

	$json = [System.Text.Json.JsonSerializer]::Serialize([object]$cases, $cases.GetType(), [System.Text.Json.JsonSerializerOptions]::new())
	[IO.File]::WriteAllText($casesFile, $json, [Text.UTF8Encoding]::new($false))
	$resultText = (& $testExe --policy $casesFile) -join ''
	Assert-Equal $LASTEXITCODE 0 'policy mode of the test program ran'
	$results = @($resultText | ConvertFrom-Json)
	Assert-Equal $results.Count $cases.Count 'policy mode: one result per text'
	for ($i = 0; $i -lt [Math]::Min($results.Count, $cases.Count); $i++) {
		$case = $cases[$i]
		$cs = $results[$i]
		$ps = Get-SelfXAssistPolicy -Text $case['text']
		Assert-Equal $cs.enabled $ps.Enabled "same rules ($($case['name'])): Enabled"
		Assert-Equal $cs.reason $ps.Reason "same rules ($($case['name'])): Reason"
		Assert-Equal $cs.warnings @($ps.Warnings).Count "same rules ($($case['name'])): number of warnings"
		if ($ps.Enabled) {
			$v = $ps.Values
			$expected = @($v.DisplayName, $v.Host, ($v.AllowedHosts -join ','), "$($v.RequirePrivateNetwork)", ($v.Auth -join ','), $v.EntraTenantId, $v.EntraClientId, $v.EntraScope,
				"$($v.EntraInteractive)", $v.KerberosTargetName, ($v.PinnedCaThumbprints -join ','), $v.DataMode, ($v.IdentifiedFields -join ','), "$($v.UserMayPseudonymize)",
				$v.PrivacyNotice, "$($v.IncludeAppNames)", "$($v.ActionSuggestions)", "$($v.SendOutcome)", "$($v.TimeoutSeconds)", "$($v.MaxRequestsPerHour)") -join '|'
			Assert-Equal $cs.values $expected "same rules ($($case['name'])): values"
		}
	}
	Assert-Equal ($cases.Count -gt 200) $true "same rules: $($cases.Count) texts compared"
}
finally {
	Remove-Item -LiteralPath $output -Recurse -Force -ErrorAction SilentlyContinue
	Remove-Item -LiteralPath $casesFile -Force -ErrorAction SilentlyContinue
	# dotnet leaves obj and bin next to the project files; they are not needed.
	foreach ($folder in @('SelfXAssist', 'SelfXAssistTests')) {
		foreach ($name in 'obj', 'bin') { Remove-Item -LiteralPath (Join-Path $PSScriptRoot "Service\Projects\$folder\$name") -Recurse -Force -ErrorAction SilentlyContinue }
	}
}

if ($script:errors.Count -gt 0) {
	$script:errors | Select-Object -First 60 | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }
	Write-Host "Test-AssistClient: $($script:errors.Count) of $script:checks checks failed." -ForegroundColor Red
	exit 1
}
Write-Host "Test-AssistClient: all $script:checks checks passed." -ForegroundColor Green
exit 0
