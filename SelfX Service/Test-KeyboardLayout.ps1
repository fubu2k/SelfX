<#
.SYNOPSIS
    Test the action "The keyboard types wrong characters" (SelfX_Keyboard_ResetLayout.ps1, D_Device_KeyboardLayout) without changing a
    language, a keyboard or a setting of this device.
.DESCRIPTION
    The functions of the script are loaded from its source and run with a simulated language list (Get-, Set- and New-WinUserLanguageList),
    a simulated default input method and display language override and a simulated log. Checked are:
      German display language with English (United States) active, already right, only the default input method differs, German
      (Switzerland) in the list stays, a German entry with a US keyboard, no entry of the language (default from the table), a display
      language without a layout that can be set (Japanese input method editor), a new display language that is not active yet, settings of
      the IT (policy, refused write), a failing write and a read-back that differs (the settings from before are set again), invalid layout
      IDs, the table of default layouts, the log (language tags and layout IDs only), the policy read from a test key below HKCU,
      fixed rules of the source, the catalogue entry (Context User, TerminalServer Show) and BlockedActions.
    Nothing of the device is changed: no language list, no keyboard, no input method. The registry is used only below a test key of HKCU.
.NOTES
    Name    : Test-KeyboardLayout.ps1
    Package : SelfX Service
    Context : Developer / CI (PowerShell 7)
    Version : 3.1.4

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.4    2026-12-10  fubu2k               Initial version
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
$path = Join-Path $sources 'Scripts_to_run\SelfX_Keyboard_ResetLayout.ps1'
$text = [IO.File]::ReadAllText($path)
$tokens = $null; $parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'The script parses'

#------------------------------------------------------------------------------------------------
# Rules of the source (without comments: they name what is not done)
#------------------------------------------------------------------------------------------------
$code = (@($tokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text })) -join ' '
Assert-True ($null -eq $ast.ParamBlock) 'Source: the script has no parameters'
Assert-True ($code -notmatch '(?i)\$args|\$env:|SELFX_CALLER|Invoke-Expression|\biex\b|Add-Type|Assembly\]::Load|Start-Process|SendKeys|PostMessage|SendMessage|Set-ItemProperty|New-ItemProperty|SetValue|reg\.exe') 'Source: nothing from the caller or the environment, no process, no own code, no message to a window, no registry write'
Assert-True ($code -notmatch '(?i)Set-WinUILanguageOverride|Set-WinSystemLocale|Set-Culture|Set-WinHomeLocation|Copy-UserInternationalSettingsToSystem') 'Source: display language, region, regional format and the system stay as they are'
Assert-True ($code -notmatch '(?i)Import-Module\s+International|Import-Module\s+-Name\s+International') 'Source: the module International is never loaded by name'
Assert-True ($text.Contains("Join-Path `$system 'WindowsPowerShell\v1.0\Modules\International\International.psd1'") -and $text.Contains('Import-Module -Name $path -PassThru -ErrorAction Stop')) 'Source: the module International comes from the system folder'
Assert-True ($text -notmatch '(?m)^[^#\r\n]*Write-SelfXLog[^\r\n]*Exception\.Message') 'Source: of an error only its type is logged'
Assert-True ($text -match 'Context\s*:\s*User') 'Source: the header names the user context'

#------------------------------------------------------------------------------------------------
# Functions with a simulated language list
#------------------------------------------------------------------------------------------------
$functions = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Parent.Parent -eq $ast }, $false))
foreach ($definition in $functions) { . ([scriptblock]::Create($definition.Extent.Text)) }
foreach ($assignment in @($ast.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -like '$script:SelfXKeyboard*' })) { . ([scriptblock]::Create($assignment.Extent.Text)) }
Assert-True ($script:SelfXKeyboardDefaults.Count -ge 20) "The table of default layouts is loaded ($($script:SelfXKeyboardDefaults.Count))"

$world = $global:KeyboardWorld = @{}
function Reset-World([object[]]$Entries, [string]$Override = '', [string]$Display = 'de-DE', [string]$UiOverride = '') {
	$global:KeyboardWorld.List = @($Entries | ForEach-Object { , @($_[0], @($_[1])) })
	$global:KeyboardWorld.Override = $Override
	$global:KeyboardWorld.UiOverride = $UiOverride
	$global:KeyboardWorld.SetError = $null
	$global:KeyboardWorld.SetErrorOnce = $false
	$global:KeyboardWorld.ReadBackOther = $false
	$global:KeyboardWorld.Calls = New-Object System.Collections.Generic.List[string]
	$global:KeyboardWorld.Log = New-Object System.Collections.Generic.List[string]
	$global:KeyboardWorld.Managed = $false
	[Globalization.CultureInfo]::CurrentUICulture = [Globalization.CultureInfo]::GetCultureInfo($Display)
}
function ConvertTo-FakeList([object[]]$Entries) {
	$list = [System.Collections.Generic.List[object]]::new()
	foreach ($entry in $Entries) {
		$tips = [System.Collections.Generic.List[string]]::new()
		foreach ($tip in @($entry[1])) { if ("$tip") { $tips.Add("$tip") } }
		$list.Add([pscustomobject]@{ LanguageTag = "$($entry[0])"; InputMethodTips = $tips })
	}
	return , $list
}
function Get-WorldText {
	return (@($global:KeyboardWorld.List | ForEach-Object { "$($_[0])[$(@($_[1]) -join ' ')]" }) -join ',')
}
function Write-SelfXLog { param($Message, $Level) $global:KeyboardWorld.Log.Add("$Level $Message") }
function Import-SelfXInternationalModule { $global:KeyboardWorld.Calls.Add('Import') }
function Get-WinUserLanguageList {
	$list = ConvertTo-FakeList $global:KeyboardWorld.List
	if ($global:KeyboardWorld.ReadBackOther -and @($global:KeyboardWorld.Calls | Where-Object { $_ -like 'Set-List*' }).Count) { $list.Reverse() }
	return , $list
}
function Set-WinUserLanguageList {
	param($LanguageList, [switch]$Force)
	$global:KeyboardWorld.Calls.Add("Set-List force=$([bool]$Force)")
	if ($global:KeyboardWorld.SetError) {
		$failure = $global:KeyboardWorld.SetError
		if ($global:KeyboardWorld.SetErrorOnce) { $global:KeyboardWorld.SetError = $null }
		throw $failure
	}
	$global:KeyboardWorld.List = @($LanguageList | ForEach-Object { , @($_.LanguageTag, @($_.InputMethodTips)) })
}
function New-WinUserLanguageList {
	param([string]$Language)
	$global:KeyboardWorld.Calls.Add("New-List $Language")
	return , (ConvertTo-FakeList @(, @($Language, @('0409:00000409'))))
}
function Get-WinDefaultInputMethodOverride {
	if (-not $global:KeyboardWorld.Override) { return $null }
	return [pscustomobject]@{ InputMethodTip = $global:KeyboardWorld.Override }
}
function Set-WinDefaultInputMethodOverride {
	param([string]$InputTip)
	$global:KeyboardWorld.Calls.Add("Set-Override $InputTip")
	$global:KeyboardWorld.Override = $InputTip
}
function Get-WinUILanguageOverride {
	if (-not $global:KeyboardWorld.UiOverride) { return $null }
	return [Globalization.CultureInfo]::GetCultureInfo($global:KeyboardWorld.UiOverride)
}
# The policy is read from the real registry only in its own test below; the runs use the simulated answer.
$realManaged = ${function:Test-SelfXKeyboardManaged}
function Test-SelfXKeyboardManaged { return $global:KeyboardWorld.Managed }

$originalCulture = [Globalization.CultureInfo]::CurrentUICulture
try {
	# German display language, English (United States) first (Y and Z swapped): German goes first, English stays in the list.
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'de-DE with en-US first: changed'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00000407],en-US[0409:00000409]' 'de-DE with en-US first: German first, English stays'
	Assert-True (@($world.Calls | Where-Object { $_ -like 'Set-Override*' }).Count -eq 0) 'de-DE with en-US first: no default input method was set (none before)'
	Assert-True (@($world.Calls | Where-Object { $_ -eq 'Set-List force=True' }).Count -eq 1) 'de-DE with en-US first: the list is set once, without a question'

	# Already right: nothing is written (exit 3).
	Reset-World @(@('de-DE', '0407:00000407'), @('en-US', '0409:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 'already right: exit 3'
	Assert-True (@($world.Calls | Where-Object { $_ -like 'Set-*' }).Count -eq 0) 'already right: nothing is written'
	Reset-World @(, @('de-DE', '0407:00000407')) -Override '0407:00000407'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 'already right with the same default input method: exit 3'

	# The list is right, but another default input method is set: it is set to the target.
	Reset-World @(@('de-DE', '0407:00000407'), @('en-US', '0409:00000409')) -Override '0409:00000409'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'other default input method: changed'
	Assert-Equal $world.Override '0407:00000407' 'other default input method: set to the German keyboard'

	# German (Switzerland) in the list stays German (Switzerland); no German (Germany) is added.
	Reset-World @(@('en-US', '0409:00000409'), @('de-CH', '0807:00000807'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'de-CH in the list: changed'
	Assert-Equal (Get-WorldText) 'de-CH[0807:00000807],en-US[0409:00000409]' 'de-CH in the list: Swiss German first, nothing added'
	Reset-World @(@('de-CH', '0807:00000807'), @('en-US', '0409:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 'de-CH first: already right'

	# A German entry with only a US keyboard: the German keyboard of the table goes first into that entry, the US keyboard stays.
	Reset-World @(, @('de-DE', '0407:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'German entry with a US keyboard: changed'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00000407 0407:00000409]' 'German entry with a US keyboard: German keyboard first, US keyboard stays'

	# No entry of the display language: a new entry with the layout of the table, first.
	Reset-World @(, @('en-US', '0409:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'no German entry: changed'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00000407 0409:00000409],en-US[0409:00000409]' 'no German entry: German with the default layout first'
	Assert-True ($world.Calls -contains 'New-List de-DE') 'no German entry: the entry is made for the display language'

	# A display language without a layout that can be set (Japanese: input method editor) and an unknown display language: nothing.
	Reset-World @(, @('ja-JP', '0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}')) -Display 'ja-JP'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 11 'Japanese input method editor: exit 11'
	Assert-True (@($world.Calls | Where-Object { $_ -like 'Set-*' -or $_ -like 'New-*' }).Count -eq 0) 'Japanese input method editor: nothing is written'
	Reset-World @(, @('en-US', '0409:00000409')) -Display 'de-LI'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 11 'display language without a table entry and without a layout in the list: exit 11'
	Reset-World @(@('de-LI', '0407:00000407'), @('en-US', '0409:00000409')) -Display 'en-US'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'English display language, German first: changed'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000409],de-LI[0407:00000407]' 'English display language: English first'

	# A new display language is chosen but not active yet (it takes effect at the next sign-in): nothing.
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -UiOverride 'en-US'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 11 'display language change not active yet: exit 11'
	Assert-True (@($world.Calls | Where-Object { $_ -like 'Set-*' }).Count -eq 0) 'display language change not active yet: nothing is written'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -UiOverride 'de-DE'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'chosen display language is the active one: changed'

	# Settings of the IT: the policy (nothing is read or written, the module is not loaded) and a refused write.
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407'))
	$world.Managed = $true
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 10 'policy of the IT: exit 10'
	Assert-Equal ($world.Calls -join ';') '' 'policy of the IT: nothing is loaded, read or written'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407'))
	$world.SetError = [UnauthorizedAccessException]::new('denied SECRET'); $world.SetErrorOnce = $true
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 10 'write refused: exit 10'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000409],de-DE[0407:00000407]' 'write refused: the list from before is set again'

	# A failing write and a read-back that differs: the settings from before are set again, nothing half changed.
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -Override '0409:00000409'
	$world.SetError = [IO.IOException]::new('broken SECRET'); $world.SetErrorOnce = $true
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'failing write: exit 1'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000409],de-DE[0407:00000407]' 'failing write: the list from before is set again'
	Assert-Equal $world.Override '0409:00000409' 'failing write: the default input method from before stays'
	Assert-True (@($world.Calls | Where-Object { $_ -eq 'Set-List force=True' }).Count -eq 2) 'failing write: one try and one restore'
	Assert-True ((@($world.Log) -join "`n") -notmatch 'SECRET') 'failing write: the text of the error is not logged'
	Assert-True ((@($world.Log) -join "`n") -match 'IOException') 'failing write: the type of the error is logged'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -Override '0409:00000409'
	$world.ReadBackOther = $true
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'read-back differs: exit 1'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000409],de-DE[0407:00000407]' 'read-back differs: the list from before is set again'
	Assert-Equal $world.Override '0409:00000409' 'read-back differs: the default input method from before is set again'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407'))
	$world.SetError = [IO.IOException]::new('broken'); $world.SetErrorOnce = $false
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'restore fails too: exit 1'
	Assert-True ((@($world.Log) -join "`n") -match 'could not be set again') 'restore fails too: logged'

	# Invalid layout IDs in the list are never a target; the default of the table is taken instead.
	foreach ($bad in '0407:0000040G', '0407:00000407 ', "0407:00000407`n", '0407:000004070', '407:00000407', ' 0407:00000407', '0407-00000407', '0407:{00000407}') {
		Assert-Equal (Test-SelfXKeyboardTip $bad) $false "invalid layout ID '$($bad -replace "`n", '<LF>')' is refused"
		Reset-World @(, @('de-DE', $bad))
		Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 "invalid layout ID '$($bad -replace "`n", '<LF>')' in the list: the table is used"
		Assert-Equal @($world.List)[0][1][0] '0407:00000407' "invalid layout ID '$($bad -replace "`n", '<LF>')' in the list: the German keyboard is first"
	}
	foreach ($good in '0407:00000407', '0c0a:0000040a', '0413:00020409') { Assert-Equal (Test-SelfXKeyboardTip $good) $true "valid layout ID $good" }

	# The table: every value is a layout ID whose language part is the language of its key (Microsoft: default input profiles).
	foreach ($tag in $script:SelfXKeyboardDefaults.Keys) {
		$tip = $script:SelfXKeyboardDefaults[$tag]
		Assert-True (Test-SelfXKeyboardTip $tip) "table: $tag has a valid layout ID"
		Assert-Equal ([Convert]::ToInt32($tip.Substring(0, 4), 16)) ([Globalization.CultureInfo]::GetCultureInfo($tag).LCID) "table: the language of $tip is $tag"
	}
	foreach ($ime in 'ja-JP', 'ko-KR', 'zh-CN', 'zh-TW', 'vi-VN') { Assert-True (-not $script:SelfXKeyboardDefaults.ContainsKey($ime)) "table: no input method editor for $ime" }

	# Log: language tags and layout IDs only; another text in place of a tag and input method editors only as a number.
	Reset-World @(@('en-US', '0409:00000409'), @('x<y>z', '0407:00000407'), @('ja-JP', '0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}'), @('de-DE', '0407:00000407'))
	[void](Invoke-SelfXKeyboardLayoutReset)
	$logText = @($world.Log) -join "`n"
	Assert-True ($logText -match 'Before: en-US \[0409:00000409\], other \[0407:00000407\], ja-JP \[\+1 other\], de-DE \[0407:00000407\]') "log: tags and layout IDs before ($logText)"
	Assert-True ($logText -match 'After: de-DE \[0407:00000407\]') 'log: tags and layout IDs after'
	Assert-True ($logText -notmatch 'x<y>z|03B5835F') 'log: no other text and no input method editor ID'
}
finally {
	[Globalization.CultureInfo]::CurrentUICulture = $originalCulture
}

#------------------------------------------------------------------------------------------------
# Policy HideLanguageSelection, read from a test key below HKCU (the real function)
#------------------------------------------------------------------------------------------------
$testKeyPath = "Software\SelfXTest\KeyboardPolicy-$PID"
$hkcu = [Microsoft.Win32.Registry]::CurrentUser
try {
	Assert-Equal (& $realManaged -Hives @($hkcu) -KeyPath $testKeyPath) $false 'policy: no key means not set'
	$testKey = $hkcu.CreateSubKey($testKeyPath)
	try {
		Assert-Equal (& $realManaged -Hives @($hkcu) -KeyPath $testKeyPath) $false 'policy: no value means not set'
		$testKey.SetValue('HideLanguageSelection', 0, [Microsoft.Win32.RegistryValueKind]::DWord)
		Assert-Equal (& $realManaged -Hives @($hkcu) -KeyPath $testKeyPath) $false 'policy: 0 means not set'
		$testKey.SetValue('HideLanguageSelection', 1, [Microsoft.Win32.RegistryValueKind]::DWord)
		Assert-Equal (& $realManaged -Hives @($hkcu) -KeyPath $testKeyPath) $true 'policy: 1 means set by the IT'
		$testKey.SetValue('HideLanguageSelection', '0', [Microsoft.Win32.RegistryValueKind]::String)
		Assert-Equal (& $realManaged -Hives @($hkcu) -KeyPath $testKeyPath) $true 'policy: a value of another kind counts as set (nothing is changed)'
	}
	finally { $testKey.Dispose() }
}
finally { $hkcu.DeleteSubKeyTree("Software\SelfXTest\KeyboardPolicy-$PID", $false) }
Assert-True ($text.Contains("'Software\Policies\Microsoft\Control Panel\International'") -and $text.Contains("'HideLanguageSelection'")) 'policy: the script reads HideLanguageSelection of Globalization.admx'

#------------------------------------------------------------------------------------------------
# Catalogue entry and BlockedActions
#------------------------------------------------------------------------------------------------
$catalog = New-Object System.Xml.XmlDocument
$catalog.XmlResolver = $null
$settings = New-Object System.Xml.XmlReaderSettings
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$reader = [System.Xml.XmlReader]::Create((Join-Path $sources 'Issues_List.xml'), $settings)
try { $catalog.Load($reader) } finally { $reader.Dispose() }
$entries = @($catalog.SelectNodes("//Action[Script='SelfX_Keyboard_ResetLayout.ps1']"))
Assert-Equal $entries.Count 1 'catalogue: one entry uses the keyboard script'
$entry = $entries[0]
Assert-Equal $entry.GetAttribute('Id') 'D_Device_KeyboardLayout' 'catalogue: Id'
Assert-Equal "$($entry.Context)".Trim() 'User' 'catalogue: Context User'
Assert-Equal "$($entry.TerminalServer)".Trim() 'Show' 'catalogue: TerminalServer Show (only the own profile)'
Assert-Equal "$($entry.Category)".Trim() 'Device' 'catalogue: Category Device'
Assert-Equal "$($entry.Plain)".Trim() 'Device_KeyboardLayout' 'catalogue: own text group'
foreach ($field in 'OtherSessions', 'TimeoutSeconds', 'Disruptive', 'Post_Action', 'Link', 'Settings') { Assert-True ($null -eq $entry.SelectSingleNode($field)) "catalogue: no $field" }
. (Join-Path $sources 'SelfXPolicy.ps1')
$blocked = [pscustomobject]@{ State = 'Applied'; Values = @{}; Blocked = @('d_device_keyboardlayout'); Problems = @() }
Assert-Equal (Remove-SelfXPolicyBlockedActions -Policy $blocked -Catalog $catalog) 1 'BlockedActions: the Id (any case) removes the action'
Assert-Equal @($catalog.SelectNodes("//Action[Script='SelfX_Keyboard_ResetLayout.ps1']")).Count 0 'BlockedActions: the keyboard action is not offered'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAILED: $_" }
	Write-Output "Test-KeyboardLayout: $($script:errors.Count) of $script:checks checks failed."
	exit 1
}
Write-Output "Test-KeyboardLayout: $script:checks checks passed."
exit 0
