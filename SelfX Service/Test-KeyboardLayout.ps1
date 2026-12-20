<#
.SYNOPSIS
    Test the action "The keyboard types wrong characters" (SelfX_Keyboard_ResetLayout.ps1, D_Device_KeyboardLayout) without changing a
    language, a keyboard or a setting of this device.
.DESCRIPTION
    The functions of the script are loaded from its source and run with a simulated language list (Get-, Set- and New-WinUserLanguageList),
    a simulated default input method and display language override and a simulated log. Checked are:
      German display language with English (United States) active, already right (also for a default layout of the table: Dutch,
      Indonesian, Kiswahili), only the default input method differs, German (Switzerland) in the list stays, a German entry with a US
      keyboard and English with a German keyboard keep their keyboard, no entry of the language (default from the table), a display
      language without a layout that can be set (Japanese input method editor), a new display language that is not active yet, settings of
      the IT (policy, refused write), a failing write and a read-back that differs (the settings from before are set again), invalid layout
      IDs, the table of default layouts, the log (language tags and layout IDs only), the policy read from a test key below HKCU,
      fixed rules of the source, the catalogue entry (Context User, TerminalServer Show) and BlockedActions; the check of the cmdlets of
      the module International (the same function in the script and in SelfXNative.ps1; a module of the same name in the module path of a
      child process: the script still gets the cmdlet of Windows, the check of the window refuses it); Invoke-SelfXKeyboardSessionLayout
      of SelfXNative.ps1 with a simulated library.
    Nothing of the device is changed: no language list, no keyboard, no input method. The registry is used only below a test key of HKCU;
    the child processes only read the language list and use a module folder in a temporary folder.
.NOTES
    Name    : Test-KeyboardLayout.ps1
    Package : SelfX Service
    Context : Developer / CI (PowerShell 7)
    Version : 3.1.5

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.4    2026-12-10  fubu2k               Initial version; review fixes: target of the entry whatever keyboard it is, already right for a
                                              default of the table, no "set by the IT" when the restore failed, check of the cmdlets,
                                              session layout with a simulated library, length of the explanation
    3.1.5    2026-12-20  fubu2k               The language list is read by its entries (probe and window); a first language without a layout
                                              does not take the layout of the next one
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
Assert-True ($text.Contains("Join-Path `$system 'WindowsPowerShell\v1.0\Modules'") -and $text.Contains("Join-Path `$systemModules 'International\International.psd1'") -and $text.Contains('Import-Module -Name $path -PassThru -ErrorAction Stop')) 'Source: the module International comes from the system folder'
$environmentWrites = @([regex]::Matches($text, '(?m)^[^#\r\n]*SetEnvironmentVariable\(([^\r\n]*)\)\s*$') | ForEach-Object { $_.Groups[1].Value })
Assert-True (@([regex]::Matches($code, 'SetEnvironmentVariable')).Count -eq $environmentWrites.Count) 'Source: every change of the environment stands on a line of its own'
Assert-True ($environmentWrites.Count -eq 1 -and $environmentWrites[0] -match "\A\s*'PSModulePath'" -and $environmentWrites[0] -match 'EnvironmentVariableTarget\]::Process\s*\z') "Source: the only change of the environment is the module path of this process ($($environmentWrites -join ' | '))"
Assert-True ($text.Contains('if (-not (Test-SelfXInternationalCommand -Names $script:SelfXInternationalCommandNames))')) 'Source: the cmdlets are checked after the import'
foreach ($used in @([regex]::Matches($code, '\b(Get|Set|New)-Win[A-Za-z]+') | ForEach-Object Value | Sort-Object -Unique)) {
	Assert-True ($text -match "SelfXInternationalCommandNames = @\([^)]*'$used'") "Source: $used is in the list of checked cmdlets"
}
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
	$global:KeyboardWorld.SetErrorAfterFirst = $false
	$global:KeyboardWorld.OverrideError = $null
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
	if ($global:KeyboardWorld.SetErrorAfterFirst -and @($global:KeyboardWorld.Calls | Where-Object { $_ -like 'Set-List*' }).Count -ge 2) { throw [IO.IOException]::new('broken') }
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
	if ($global:KeyboardWorld.OverrideError -and $InputTip -cne $global:KeyboardWorld.Override) { throw $global:KeyboardWorld.OverrideError }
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

	# The keyboard of the entry of the display language counts, whatever keyboard it is: a German entry with a US keyboard keeps it, and
	# English with a German keyboard (Microsoft's default for English (Germany)) keeps the German keyboard.
	Reset-World @(, @('de-DE', '0407:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 'German entry with a US keyboard first: already right'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'German entry with a US keyboard second: changed'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00000409],en-US[0409:00000409]' 'German entry with a US keyboard second: first, its keyboard stays'
	Reset-World @(@('de-DE', '0407:00000407'), @('en-US', '0409:00000407')) -Display 'en-US'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'English with a German keyboard second: changed'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000407],de-DE[0407:00000407]' 'English with a German keyboard: English first with the German keyboard, no US keyboard'
	Assert-True (@($world.Calls | Where-Object { $_ -like 'New-List*' }).Count -eq 0) 'English with a German keyboard: no layout of the table is added'
	Reset-World @(, @('en-US', '0409:00000407')) -Display 'en-US'
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 'English with a German keyboard first: already right'
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', @('0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}', '0407:00010407')))
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 'German entry whose first input method is no layout ID: changed'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00010407 0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}],en-US[0409:00000409]' 'German entry whose first input method is no layout ID: its first layout ID goes first'

	# A default layout of the table that is already first is already right (Dutch with United States-International, Indonesian and
	# Kiswahili with the US keyboard): nothing is written.
	foreach ($case in @(@('nl-NL', '0413:00020409'), @('id-ID', '0421:00000409'), @('sw-KE', '0441:00000409'))) {
		Reset-World @(@($case[0], $case[1]), @('en-US', '0409:00000409')) -Display $case[0]
		Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 3 "$($case[0]) with its default layout first: already right"
		Assert-True (@($world.Calls | Where-Object { $_ -like 'Set-*' }).Count -eq 0) "$($case[0]) with its default layout first: nothing is written"
		Reset-World @(@('en-US', '0409:00000409'), @($case[0], $case[1])) -Display $case[0]
		Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 0 "$($case[0]) second: changed"
		Assert-Equal (Get-WorldText) "$($case[0])[$($case[1])],en-US[0409:00000409]" "$($case[0]) second: first"
	}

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
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407'))
	$world.SetError = [UnauthorizedAccessException]::new('denied'); $world.SetErrorOnce = $false
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'write refused and the restore refused too: exit 1, never "nothing changed"'

	# The default input method fails after the list was set: the list and the default input method from before are set again.
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -Override '0409:00000409'
	$world.OverrideError = [IO.IOException]::new('broken')
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'default input method fails after the list: exit 1'
	Assert-Equal (Get-WorldText) 'en-US[0409:00000409],de-DE[0407:00000407]' 'default input method fails after the list: the list from before is set again'
	Assert-Equal $world.Override '0409:00000409' 'default input method fails after the list: the default input method from before stays'
	# The default input method is refused after the list was set and the list cannot be set again: the list stays changed, so the result
	# is a failure (1), never "set by the IT, nothing changed" (10).
	Reset-World @(@('en-US', '0409:00000409'), @('de-DE', '0407:00000407')) -Override '0409:00000409'
	$world.OverrideError = [UnauthorizedAccessException]::new('denied'); $world.SetErrorAfterFirst = $true
	Assert-Equal (Invoke-SelfXKeyboardLayoutReset) 1 'default input method refused and the restore of the list fails: exit 1'
	Assert-Equal (Get-WorldText) 'de-DE[0407:00000407],en-US[0409:00000409]' 'default input method refused and the restore of the list fails: the list stays changed (the result says failure)'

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

#------------------------------------------------------------------------------------------------
# Explanation of the action: sentences of at most 14 words in English (catalogue) and German
#------------------------------------------------------------------------------------------------
# The catalogue is read again: the test of BlockedActions above removed the entry from the first copy.
$catalog = New-Object System.Xml.XmlDocument
$catalog.XmlResolver = $null
$reader = [System.Xml.XmlReader]::Create((Join-Path $sources 'Issues_List.xml'), $settings)
try { $catalog.Load($reader) } finally { $reader.Dispose() }
$germanDoc = New-Object System.Xml.XmlDocument
$germanDoc.XmlResolver = $null
$germanReader = [System.Xml.XmlReader]::Create((Join-Path $sources 'Languages\de.xml'), $settings)
try { $germanDoc.Load($germanReader) } finally { $germanReader.Dispose() }
foreach ($explanation in @("$($catalog.SelectSingleNode("//Action[@Id='D_Device_KeyboardLayout']/Explanation").InnerText)", "$($germanDoc.SelectSingleNode("//Action[@Id='D_Device_KeyboardLayout']/Explanation").InnerText)")) {
	Assert-True ([bool]$explanation.Trim()) 'Explanation: the text exists'
	foreach ($sentence in [regex]::Split($explanation.Trim(), '(?<=[.!?])\s+')) {
		Assert-True (@($sentence -split '\s+' | Where-Object { $_ }).Count -le 14) "Explanation: at most 14 words ($sentence)"
	}
}

#------------------------------------------------------------------------------------------------
# Cmdlets of the module International: the same check in the script and in the window
#------------------------------------------------------------------------------------------------
$nativePath = Join-Path $sources 'SelfXNative.ps1'
$nativeTokens = $null; $nativeErrors = $null
$nativeAst = [Management.Automation.Language.Parser]::ParseFile($nativePath, [ref]$nativeTokens, [ref]$nativeErrors)
function Get-TestFunctionText($Tree, [string]$Name) {
	$node = $Tree.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Name }, $true)
	if (-not $node) { return '' }
	return $node.Extent.Text
}
$scriptCheck = Get-TestFunctionText $ast 'Test-SelfXInternationalCommand'
Assert-True ([bool]$scriptCheck -and $scriptCheck -ceq (Get-TestFunctionText $nativeAst 'Test-SelfXInternationalCommand')) 'Test-SelfXInternationalCommand: the same text in the script and in SelfXNative.ps1'
$nativeText = [IO.File]::ReadAllText($nativePath)
Assert-True ($nativeText.Contains("if (-not (Test-SelfXInternationalCommand -Names @('Get-WinUserLanguageList'))) { return 'Failed' }")) 'SelfXNative.ps1: the window checks the cmdlet before it reads the list'
Assert-True ($nativeText.Contains('$first = @(Get-WinUserLanguageList | ForEach-Object { $_ })[0]')) 'SelfXNative.ps1: the window reads the entries of the list, not the list as one object'

# Child processes (each reads only the language list): a module Microsoft.InternationalSettings.Commands of its own first in the module
# path. The script sets the module path of its process before the import and gets the cmdlet of Windows; the window does not change its
# module path, so its check refuses the module of the same name.
$pwshPath = (Get-Process -Id $PID).Path
$international = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::System)) 'WindowsPowerShell\v1.0\Modules\International\International.psd1'
if (-not (Test-Path -LiteralPath $international -PathType Leaf)) {
	Write-Output 'The module International is not on this computer: the checks with child processes are skipped.'
} else {
	$work = Join-Path ([IO.Path]::GetTempPath()) "SelfXKeyboardTest_$([guid]::NewGuid().ToString('N'))"
	$fakeFolder = Join-Path $work 'Modules\Microsoft.InternationalSettings.Commands'
	[void](New-Item -ItemType Directory -Path $fakeFolder)
	try {
		Set-Content -LiteralPath (Join-Path $fakeFolder 'Microsoft.InternationalSettings.Commands.psm1') -Value 'function Get-WinUserLanguageList { [pscustomobject]@{ LanguageTag = "xx-FAKE"; InputMethodTips = @("0409:00000409") } }'
		$functionsText = ((@($functions | Where-Object { $_.Name -in 'Test-SelfXInternationalCommand', 'Import-SelfXInternationalModule' }) | ForEach-Object { $_.Extent.Text }) -join "`n")
		$listText = "`$script:SelfXInternationalCommandNames = @($((@($ast.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -eq '$script:SelfXInternationalCommandNames' })[0].Right.Extent.Text)))"
		$scriptProbe = Join-Path $work 'script-probe.ps1'
		Set-Content -LiteralPath $scriptProbe -Encoding UTF8 -Value ($listText + "`n" + $functionsText + "`n" + @'
try { Import-SelfXInternationalModule; $c = Get-Command Get-WinUserLanguageList; "result=ok type=$($c.CommandType) first=$(@(Get-WinUserLanguageList | ForEach-Object { $_ })[0].LanguageTag -ne 'xx-FAKE')" }
catch { "result=refused type=$($_.Exception.GetType().Name)" }
'@)
		$windowProbe = Join-Path $work 'window-probe.ps1'
		Set-Content -LiteralPath $windowProbe -Encoding UTF8 -Value ($scriptCheck + "`n" + @'
$system = [Environment]::GetFolderPath([Environment+SpecialFolder]::System)
[void](Import-Module -Name (Join-Path $system 'WindowsPowerShell\v1.0\Modules\International\International.psd1') -PassThru -ErrorAction Stop)
"result=$(Test-SelfXInternationalCommand -Names @('Get-WinUserLanguageList'))"
'@)
		$oldModulePath = [Environment]::GetEnvironmentVariable('PSModulePath', [EnvironmentVariableTarget]::Process)
		try {
			$normalWindow = "$(& $pwshPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $windowProbe)".Trim()
			$normalScript = "$(& $pwshPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $scriptProbe)".Trim()
			[Environment]::SetEnvironmentVariable('PSModulePath', ((Join-Path $work 'Modules') + ';' + $oldModulePath), [EnvironmentVariableTarget]::Process)
			$fakeWindow = "$(& $pwshPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $windowProbe)".Trim()
			$fakeScript = "$(& $pwshPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $scriptProbe)".Trim()
		}
		finally { [Environment]::SetEnvironmentVariable('PSModulePath', $oldModulePath, [EnvironmentVariableTarget]::Process) }
		Assert-Equal $normalWindow 'result=True' 'window: the cmdlet of Windows is accepted'
		Assert-Equal $normalScript 'result=ok type=Cmdlet first=True' 'script: the module International is imported and its cmdlet is used'
		Assert-Equal $fakeWindow 'result=False' 'window: a module of the same name first in the module path is refused'
		Assert-Equal $fakeScript 'result=ok type=Cmdlet first=True' 'script: with a module of the same name in the module path the cmdlet of Windows is used'
	}
	finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}

#------------------------------------------------------------------------------------------------
# Layout of the session (Invoke-SelfXKeyboardSessionLayout of SelfXNative.ps1) with a simulated library
#------------------------------------------------------------------------------------------------
foreach ($name in 'Get-SelfXKeyboardSessionLayoutId', 'ConvertTo-SelfXKeyboardSessionResult', 'Invoke-SelfXKeyboardSessionLayout') {
	$definition = Get-TestFunctionText $nativeAst $name
	Assert-True ([bool]$definition) "SelfXNative.ps1: $name exists"
	if ($definition) { . ([scriptblock]::Create($definition)) }
}
foreach ($assignment in @($nativeAst.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -like '$Script:SelfXKeyboardSession*' })) { . ([scriptblock]::Create($assignment.Extent.Text)) }
foreach ($case in @(@(0, 'Activated'), @(1, 'AlreadyActive'), @(2, 'NotForeground'), @(3, 'PerWindow'), @(4, 'Invalid'), @(5, 'NotConfirmed'), @(6, 'Failed'), @(-1, 'Failed'), @($null, 'Failed'), @('0', 'Failed'))) {
	Assert-Equal (ConvertTo-SelfXKeyboardSessionResult $case[0]) $case[1] "session result of '$($case[0])'"
}
& {
	$session = @{ Library = $true; Path = $international; Check = $true; Code = 0; Throw = $false; Ids = New-Object System.Collections.Generic.List[string]; ImportError = $false }
	function Test-SelfXKeyboardSessionLibrary { return $session.Library }
	function Import-Module { param($Name, [switch]$PassThru) if ($session.ImportError) { throw [IO.IOException]::new('x') }; return [pscustomobject]@{ Path = $session.Path } }
	function Test-SelfXInternationalCommand { param([string[]]$Names) return $session.Check }
	function Invoke-SelfXActivateInputLocale { param([IntPtr]$Handle, [string]$LayoutId) $session.Ids.Add($LayoutId); if ($session.Throw) { throw [InvalidOperationException]::new('x') }; return $session.Code }
	$handle = [IntPtr]42
	Reset-World @(@('de-DE', '0407:00000407'), @('en-US', '0409:00000409'))
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle ([IntPtr]::Zero)) 'NoLibrary' 'session: no window handle'
	$session.Library = $false
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'NoLibrary' 'session: library not loaded'
	$session.Library = $true
	foreach ($code in 0..5) {
		$session.Code = $code
		Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) (ConvertTo-SelfXKeyboardSessionResult $code) "session: result $code of the library"
	}
	Assert-Equal (@($session.Ids | Sort-Object -Unique) -join ',') '00000407' 'session: only the first layout of the list is passed (00000407)'
	$session.Code = 9
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Failed' 'session: an unknown result is a failure'
	$session.Code = 0; $session.Throw = $true
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Failed' 'session: an exception of the library is a failure, never thrown'
	$session.Throw = $false; $session.ImportError = $true
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Failed' 'session: a failing import is a failure, never thrown'
	$session.ImportError = $false; $session.Path = Join-Path $env:TEMP 'International.psd1'
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Failed' 'session: a module from another folder is refused'
	$session.Path = $international; $session.Check = $false; $session.Ids.Clear()
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Failed' 'session: a command that is not the cmdlet of Windows is refused'
	Assert-Equal $session.Ids.Count 0 'session: nothing is activated when the cmdlet is refused'
	$session.Check = $true
	foreach ($case in @(@('de-AT', '0C07:00000407'), @('nl-NL', '0413:00020409'), @('en-US', '0409:00000407'), @('ja-JP', '0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}'))) {
		Reset-World @(, @($case[0], $case[1])) -Display 'en-US'
		$session.Ids.Clear()
		Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Other' "session: $($case[1]) cannot be activated this way"
		Assert-Equal $session.Ids.Count 0 "session: nothing is activated for $($case[1])"
	}
	Reset-World @()
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Other' 'session: an empty list'
	# The cmdlet writes the list as one object: the first entry is the first language, not the whole list.
	Reset-World @(@('de-DE', @()), @('en-US', '0409:00000409'))
	$session.Ids.Clear()
	Assert-Equal (Invoke-SelfXKeyboardSessionLayout -Handle $handle) 'Other' 'session: a first language without a layout does not take the layout of the next one'
	Assert-Equal $session.Ids.Count 0 'session: nothing is activated when the first language has no layout'
}
[Globalization.CultureInfo]::CurrentUICulture = $originalCulture

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAILED: $_" }
	Write-Output "Test-KeyboardLayout: $($script:errors.Count) of $script:checks checks failed."
	exit 1
}
Write-Output "Test-KeyboardLayout: $script:checks checks passed."
exit 0
