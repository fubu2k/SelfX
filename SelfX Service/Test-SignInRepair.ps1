<#
.SYNOPSIS
    Test the action "Teams, Outlook or OneDrive keep asking you to sign in" (SelfX_Account_RepairSignIn.ps1, D_Account_SignInPrompts)
    without registering a package or changing a sign-in of this device.
.DESCRIPTION
    The functions of the script are loaded from its source and run with simulated output of dsregcmd.exe, simulated cmdlets of the module
    Appx and a simulated log. Checked are:
      the three fields of dsregcmd (joined, not joined, missing, broken, damaged or doubled lines, invalid time), the state of the token
      (fresh, old, missing, unknown, the limit of four hours, a time in the future), the time of the hint (test key below HKCU: written,
      read, expired, in the future, damaged, removed), every path of the repair (hint first, repair at the second start, fresh token,
      missing or damaged package, failing registration, package not in order afterwards, missing manifest, hint that cannot be saved),
      the parameters of the registration, the log (no account, no tenant, no output of dsregcmd), fixed rules of the source, the
      check of the cmdlets, the catalogue entry and the texts in all language files.
    Nothing of the device is changed: no package, no sign-in. The registry is used only below a test key of HKCU.
.NOTES
    Name    : Test-SignInRepair.ps1
    Package : SelfX Service
    Context : Developer / CI (PowerShell 7)
    Version : 3.1.7

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.7    2026-12-28  fubu2k               Initial version
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, [string]$Message) {
	$script:checks++
	if ("$Actual" -cne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Assert-True([bool]$Condition, [string]$Message) { Assert-Equal $Condition $true $Message }

$sources = Join-Path $PSScriptRoot 'Sources'
$text = [IO.File]::ReadAllText((Join-Path $sources 'Scripts_to_run\SelfX_Account_RepairSignIn.ps1'))
$tokens = $null; $parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'The script parses'

#------------------------------------------------------------------------------------------------
# Rules of the source (without comments: they name what is not done)
#------------------------------------------------------------------------------------------------
$code = (@($tokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text })) -join ' '
Assert-True ($null -eq $ast.ParamBlock) 'Source: the script has no parameters'
Assert-True ($code -notmatch '(?i)\$args|\$env:|SELFX_CALLER|Invoke-Expression|\biex\b|Add-Type|Start-Process|reg\.exe') 'Source: nothing from the caller, no environment variable, no code from text'
Assert-True ($code -notmatch '(?i)/leave|/join|/forcerecovery|/refreshprt|certutil|DeleteHelloContainer|Remove-AppxPackage|Reset-AppxPackage|AllUsers') 'Source: the device registration, Windows Hello and other users are never touched'
Assert-True ($code -notmatch '(?i)Import-Module\s+(-Name\s+)?Appx') 'Source: the module Appx is never loaded by name'
Assert-Equal @([regex]::Matches($code, 'ArgumentList')).Count 1 'Source: dsregcmd.exe gets one argument'
Assert-True ($text.Contains("ArgumentList.Add('/status')")) 'Source: dsregcmd.exe is only asked for its state'
Assert-Equal @([regex]::Matches($code, 'SetEnvironmentVariable')).Count 1 'Source: only the module path of the process changes'
Assert-True ($text -notmatch '(?m)^[^#\r\n]*Write-SelfXLog[^\r\n]*Exception\.Message') 'Source: of an error only its type is logged'
Assert-True ($text -match 'Context\s*:\s*User') 'Source: the header names the user context'

#------------------------------------------------------------------------------------------------
# Functions with simulated Windows parts
#------------------------------------------------------------------------------------------------
foreach ($definition in @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Parent.Parent -eq $ast }, $false))) { . ([scriptblock]::Create($definition.Extent.Text)) }
foreach ($assignment in @($ast.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -like '$script:SelfX*' })) { . ([scriptblock]::Create($assignment.Extent.Text)) }

# The real check of the cmdlets, before the stand-ins: it accepts the cmdlets of Windows and refuses a function of the same name.
Import-SelfXAppxModule
Assert-True (Test-SelfXAppxCommand -Names 'Get-AppxPackage', 'Add-AppxPackage') 'Cmdlets: the module Appx of the system folder is accepted'
& {
	function Add-AppxPackage { throw 'must not run' }
	Assert-Equal (Test-SelfXAppxCommand -Names 'Get-AppxPackage', 'Add-AppxPackage') $false 'Cmdlets: a function named Add-AppxPackage is refused'
}
Assert-Equal (Test-SelfXAppxCommand -Names 'Add-NoSuchAppxCommand') $false 'Cmdlets: a missing command is refused'

$now = [datetime]::new(2026, 12, 28, 12, 0, 0, [DateTimeKind]::Utc)
function Get-DsregSample([string]$Joined = 'YES', [string]$Token = 'YES', [string]$Updated = '2026-12-28 11:00:00.000 UTC') {
	return @('', '+----------------------------------------------------------------------+', '| Device State                                                         |', '+----------------------------------------------------------------------+', '',
		"             AzureAdJoined : $Joined", '              DomainJoined : NO', '               Device Name : PC-SECRET', '                TenantName : Contoso-SECRET', '',
		"                AzureAdPrt : $Token", $(if ($Updated) { "      AzureAdPrtUpdateTime : $Updated" }), '      AzureAdPrtExpiryTime : 2027-01-11 11:00:00.000 UTC', '             Executing Account Name : user-SECRET@example.com') -join "`r`n"
}

# Fields
$status = ConvertFrom-SelfXDsregText (Get-DsregSample)
Assert-Equal "$($status.Joined)/$($status.Token)/$($status.UpdatedUtc.ToString('o'))" 'True/True/2026-12-28T11:00:00.0000000Z' 'Fields: joined, token, time in UTC'
$status = ConvertFrom-SelfXDsregText (Get-DsregSample -Joined 'NO' -Token 'NO' -Updated '')
Assert-Equal "$($status.Joined)/$($status.Token)/$($status.UpdatedUtc)" 'False/False/' 'Fields: not joined, no token, no time'
foreach ($bad in $null, '', 'AzureAdJoined', 'AzureAdJoined : MAYBE', 'AzureAdJoined : yes', 'XAzureAdJoined : YES', 'azureadjoined : YES') {
	Assert-True ($null -eq (ConvertFrom-SelfXDsregText $bad).Joined) "Fields: '$bad' gives no state"
}
Assert-Equal (ConvertFrom-SelfXDsregText "AzureAdJoined : NO`nAzureAdJoined : YES").Joined $false 'Fields: the first line of a name counts'
foreach ($bad in '2026-12-28 11:00:00.000', '28.12.2026 11:00:00.000 UTC', 'now', '2026-13-28 11:00:00.000 UTC') {
	Assert-True ($null -eq (ConvertFrom-SelfXDsregText (Get-DsregSample -Updated $bad)).UpdatedUtc) "Fields: the time '$bad' is not used"
}

# State of the token
foreach ($case in @(@($true, 0, 'Fresh'), @($true, 3.9, 'Fresh'), @($true, 4, 'Fresh'), @($true, 4.01, 'Old'), @($true, 400, 'Old'), @($true, -0.1, 'Fresh'), @($true, -2, 'Unknown'), @($true, $null, 'Unknown'),
		@($false, 1, 'Missing'), @($false, $null, 'Missing'), @($null, 1, 'Unknown'))) {
	$updated = $(if ($null -ne $case[1]) { $now.AddHours(-$case[1]) } else { $null })
	Assert-Equal (Get-SelfXTokenState -Status ([pscustomobject]@{ Token = $case[0]; UpdatedUtc = $updated }) -NowUtc $now) $case[2] "Token: '$($case[0])', $($case[1]) hours old"
}

$testKey = 'Software\SelfXTest_' + [guid]::NewGuid().ToString('N')
$script:SelfXSignInKey = $testKey
$world = @{}
function Reset-World([string]$Dsreg = (Get-DsregSample), [bool]$PackageOk = $true, [string]$Hint = '') {
	$world.Dsreg = $Dsreg; $world.PackageOk = $PackageOk; $world.AfterOk = $true; $world.Error = $null; $world.Manifest = 'C:\Windows\SystemApps\x\AppxManifest.xml'
	$world.Added = New-Object System.Collections.Generic.List[string]; $world.Log = New-Object System.Collections.Generic.List[string]
	[Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($testKey, $false)
	if ($Hint) { $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($testKey); $key.SetValue('SignInLockHintUtc', $Hint); $key.Dispose() }
}
function Get-Hint { $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($testKey); if ($null -eq $key) { return '' }; try { return "$($key.GetValue('SignInLockHintUtc', ''))" } finally { $key.Dispose() } }
function Write-SelfXLog { param($Message, $Level) $world.Log.Add("$Level $Message") }
function Get-SelfXDsregText { return $world.Dsreg }
function Import-SelfXAppxModule { }
function Get-AppxPackage {
	[CmdletBinding()] param([string]$Name)
	$ok = $(if ($world.Added.Count) { $world.AfterOk } else { $world.PackageOk })
	return @([pscustomobject]@{ PackageFamilyName = 'Microsoft.AAD.BrokerPlugin_other'; Status = 'Ok' }, [pscustomobject]@{ PackageFamilyName = 'Microsoft.AAD.BrokerPlugin_cw5n1h2txyewy'; Status = $(if ($ok) { 'Ok' } else { 'Modified' }) })
}
function Add-AppxPackage {
	[CmdletBinding()] param([string]$Register, [switch]$DisableDevelopmentMode, [switch]$ForceApplicationShutdown)
	$world.Added.Add("$Register|$DisableDevelopmentMode|$ForceApplicationShutdown")
	if ($world.Error) { throw $world.Error }
}
$realManifest = ${function:Get-SelfXBrokerManifest}
function Get-SelfXBrokerManifest { return $world.Manifest }

try {
	# Time of the hint
	foreach ($case in @(@('', 'None'), @('2026-12-28T11:59:01Z', 'New'), @('2026-12-28T12:00:00Z', 'New'), @('2026-12-28T11:59:00Z', 'Done'), @('2026-12-28T00:00:00Z', 'Done'), @('2026-12-27T23:59:00Z', 'None'), @('2026-12-28T12:01:00Z', 'None'), @('28.12.2026', 'None'), @('2026-12-28T11:59:00', 'None'))) {
		Reset-World -Hint $case[0]
		Assert-Equal (Get-SelfXLockHint -NowUtc $now -KeyPath $testKey) $case[1] "Hint: '$($case[0])'"
	}
	Reset-World
	Assert-Equal (Set-SelfXLockHint -NowUtc $now -KeyPath $testKey) $true 'Hint: saved'
	Assert-Equal (Get-Hint) '2026-12-28T12:00:00Z' 'Hint: time in UTC in the fixed form'
	Assert-Equal (Get-SelfXLockHint -NowUtc $now.AddHours(1) -KeyPath $testKey) 'Done' 'Hint: read back'
	Assert-Equal (Set-SelfXLockHint -Clear -KeyPath $testKey) $true 'Hint: removed'
	Assert-Equal (Get-Hint) '' 'Hint: gone'

	# Whole run: dsregcmd text, package in order, hint, exit code, registrations, hint afterwards
	$recent = '2026-12-28T11:00:00Z'
	$fresh = Get-DsregSample
	$old = Get-DsregSample -Updated '2026-12-27 11:00:00.000 UTC'
	$missing = Get-DsregSample -Token 'NO' -Updated ''
	$noTime = Get-DsregSample -Updated ''
	$notJoined = Get-DsregSample -Joined 'NO' -Token 'NO' -Updated ''
	foreach ($case in @(
			@('not joined', $notJoined, $true, '', 3, 0, ''), @('not joined, package damaged', $notJoined, $false, '', 3, 0, ''),
			@('no output', '', $true, '', 1, 0, ''), @('fresh token', $fresh, $true, '', 0, 1, ''), @('fresh token after the hint', $fresh, $true, $recent, 0, 1, ''),
			@('old token', $old, $true, '', 10, 0, '2026-12-28T12:00:00Z'), @('old token after the hint', $old, $true, $recent, 11, 1, ''), @('old token, second start at once', $old, $true, '2026-12-28T11:59:30Z', 10, 0, '2026-12-28T11:59:30Z'),
			@('old token, hint of the day before', $old, $true, '2026-12-27T11:00:00Z', 10, 0, '2026-12-28T12:00:00Z'),
			@('missing token', $missing, $true, '', 10, 0, '2026-12-28T12:00:00Z'), @('missing token after the hint', $missing, $true, $recent, 11, 1, ''),
			@('unknown age', $noTime, $true, '', 10, 0, '2026-12-28T12:00:00Z'), @('old token, package damaged', $old, $false, '', 11, 1, ''), @('fresh token, package damaged', $fresh, $false, '', 0, 1, ''))) {
		Reset-World -Dsreg $case[1] -PackageOk $case[2] -Hint $case[3]
		Assert-Equal (Invoke-SelfXSignInRepair -NowUtc $now) $case[4] "Run: $($case[0]): exit code"
		Assert-Equal $world.Added.Count $case[5] "Run: $($case[0]): registrations"
		Assert-Equal (Get-Hint) $case[6] "Run: $($case[0]): time of the hint"
		Assert-True (($world.Log -join "`n") -notmatch 'SECRET|Contoso|example\.com') "Run: $($case[0]): the log names no account, tenant or device"
	}
	Reset-World -Dsreg $fresh
	[void](Invoke-SelfXSignInRepair -NowUtc $now)
	Assert-Equal ($world.Added -join ';') "$($world.Manifest)|True|True" 'Registration: manifest of Windows, no development mode, closes an open sign-in window'

	# Failures: exit 1, the hint stays, the message of the error is not logged
	Reset-World -Dsreg $old -Hint $recent
	$world.Error = [IO.IOException]::new('SECRET text')
	Assert-Equal (Invoke-SelfXSignInRepair -NowUtc $now) 1 'Failure: the registration fails'
	Assert-Equal (Get-Hint) $recent 'Failure: the time of the hint stays, the next start repairs again'
	Assert-True (($world.Log -join "`n") -match 'IOException, 0x[0-9A-F]{8}' -and ($world.Log -join "`n") -notmatch 'SECRET') 'Failure: type and HRESULT in the log, not the message'
	Reset-World -Dsreg $fresh
	$world.AfterOk = $false
	Assert-Equal (Invoke-SelfXSignInRepair -NowUtc $now) 1 'Failure: the package is not in order afterwards'
	Reset-World -Dsreg $fresh
	$world.Manifest = ''
	Assert-Equal "$(Invoke-SelfXSignInRepair -NowUtc $now)/$($world.Added.Count)" '1/0' 'Failure: no manifest, nothing registered'
	& {
		function Set-SelfXLockHint { param([datetime]$NowUtc, [switch]$Clear, [string]$KeyPath) return $false }
		Reset-World -Dsreg $old
		Assert-Equal "$(Invoke-SelfXSignInRepair -NowUtc $now)/$($world.Added.Count)" '11/1' 'The hint cannot be saved: the repair runs at once (no endless request to lock the PC)'
	}
}
finally { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($testKey, $false) }

$manifestPath = & $realManifest
Assert-True ($manifestPath -eq '' -or $manifestPath -ieq (Join-Path ([Environment]::GetFolderPath('Windows')) 'SystemApps\Microsoft.AAD.BrokerPlugin_cw5n1h2txyewy\AppxManifest.xml')) 'Manifest: only the fixed path in the Windows folder'

#------------------------------------------------------------------------------------------------
# Catalogue, window and texts
#------------------------------------------------------------------------------------------------
$catalog = [xml][IO.File]::ReadAllText((Join-Path $sources 'Issues_List.xml'))
$entries = @($catalog.SelectNodes('//Action') | Where-Object { "$($_.Script)".Trim() -ceq 'SelfX_Account_RepairSignIn.ps1' })
Assert-Equal $entries.Count 1 'Catalogue: one entry uses the script'
$entry = $entries[0]
Assert-Equal "$($entry.Id)/$($entry.Context)/$($entry.TerminalServer)/$($entry.Requires)/$($entry.Plain)" 'D_Account_SignInPrompts/User/Hide/EntraJoined/Account_SignInRepair' 'Catalogue: user context, not on a terminal server, only joined devices'
$gui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
Assert-True ($gui.Contains("`$Global:SelfX_SignInRepairScript = 'SelfX_Account_RepairSignIn.ps1'") -and $gui.Contains("ElseIf(`$Script_Name -ceq `$Global:SelfX_SignInRepairScript) { 'SignInRepair' }")) 'Window: knows the script by its fixed name'
Assert-True ($gui.Contains('[SelfX.SelfXNative]::GetEntraJoinState()')) 'Window: the state of the device comes from SelfXNative.dll'
$languages = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
Assert-Equal $languages.Count 24 'Texts: 24 language files'
foreach ($file in $languages) {
	$doc = [xml][IO.File]::ReadAllText($file.FullName)
	$hint = "$($doc.SelfX_Language.UI.SignIn_Lock_Text)"
	Assert-True ($hint.Contains('Windows+L') -and $hint.Contains('Windows')) "$($file.BaseName): the hint names Windows+L"
	$group = $doc.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='Account_SignInRepair']")
	foreach ($field in 'What', 'Why', 'Keeps', 'Loses', 'Duration', 'Running', 'Success', 'Failure', 'NotNeeded', 'Yes') { Assert-True ($null -ne $group -and "$($group.$field)".Trim()) "$($file.BaseName): Account_SignInRepair has the text $field" }
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAILED: $_" }
	Write-Output "Test-SignInRepair: $($script:errors.Count) of $script:checks checks failed."
	exit 1
}
Write-Output "Test-SignInRepair: $script:checks checks passed."
exit 0
