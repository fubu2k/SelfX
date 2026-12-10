<#
.SYNOPSIS
    Set the keyboard of the signed-in user back to the layout of the Windows display language (for example Y and Z swapped).

.DESCRIPTION
    Runs non-interactively in the context of the signed-in user (no administrator rights, no SelfX service). No parameters: nothing
    from the caller is used. Only the language list and the default input method of the own profile (HKCU) change; other users and
    other sessions are not touched.
      1. Settings of the IT: when the policy "Hide the select language group options" (HideLanguageSelection, group policy or Intune
         ADMX_Globalization, user or computer) is on or cannot be read, nothing is changed (exit 10).
      2. Display language: the user UI language of Windows (CultureInfo.CurrentUICulture, which .NET takes from
         GetUserDefaultUILanguage: the language of the user, else the preferred language of the system, else the install language).
         Region and regional format are not used. When a new display language is chosen but not active yet (Get-WinUILanguageOverride
         differs), nothing is changed (exit 11).
      3. Target layout: the first layout of the first entry of the language list that belongs to the display language (same primary
         language, so German (Switzerland) stays German (Switzerland)), whatever keyboard it is: English with a German keyboard stays a
         German keyboard. Without such an entry or layout, the default layout of the display language from the fixed table below
         (Microsoft: "Default input profiles (input locales) in Windows"). Input method editors (Japanese, Korean, Chinese, Vietnamese) are
         not used: the target is always of the form 0407:00000407 and is checked strictly. Without a target nothing is changed (exit 11).
      4. Already right (the language of the target is first in the list, the target is its first layout and no other default input
         method is set; also for a target from the table): nothing is changed (exit 3).
      5. Otherwise: the language goes to the first place of the list and the target to the first place of its layouts. Layouts of other
         languages stay in the list. A default input method of the user that differs is set to the target. Then both are read back; when
         a step fails or the result differs, the list and the default input method from before are set again (exit 1, also when that
         fails: the log says so).
    The window then activates the target in the running session, where Windows documents it (Invoke-SelfXKeyboardSessionLayout in
    SelfXNative.ps1); this script does not.
    The module International is loaded from the system folder only (never by name), with the module path of this process set to the
    folders of PowerShell 7 and Windows first: its part Microsoft.InternationalSettings.Commands is loaded by name. Every command that is
    used must then be the cmdlet of Windows (Test-SelfXInternationalCommand), else nothing is read or changed (exit 1). Logs to the user log of SelfX (SelfXLog.ps1): language
    tags and layout IDs before and after, nothing typed, no window title, of an error only its type.
    Exit 0 = changed; 3 = already right; 10 = set by the IT, nothing changed; 11 = no display language or no layout that can be set,
    nothing changed; 1 = failure (the settings from before are set again when possible).

.NOTES
    Name    : SelfX_Keyboard_ResetLayout.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.4

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.4    2026-12-10  fubu2k               Initial version
#>

$ErrorActionPreference = 'Stop'
# Logging (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.GetType().Name)" Error; Write-Output 'Keyboard: exit 1'; exit 1 }

# A layout ID (input profile) as Windows writes it: language (4 hexadecimal digits), a colon and the keyboard (8 hexadecimal digits).
$script:SelfXKeyboardTipPattern = '\A[0-9A-Fa-f]{4}:[0-9A-Fa-f]{8}\z'
# A language tag as it may appear in the log.
$script:SelfXKeyboardTagPattern = '\A[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,3}\z'
# Default layout of a display language when the list of the user has none for it. Source: Microsoft Learn, "Default input profiles
# (input locales) in Windows" (https://learn.microsoft.com/windows-hardware/manufacture/desktop/default-input-locales-for-windows-language-packs),
# first input profile of the language. Only keyboards (no input method editors); keyed by the exact language tag.
$script:SelfXKeyboardDefaults = @{
	'ar-SA' = '0401:00000401'; 'bn-BD' = '0845:00000445'; 'bn-IN' = '0445:00020445'; 'de-AT' = '0C07:00000407'; 'de-CH' = '0807:00000807'
	'de-DE' = '0407:00000407'; 'en-GB' = '0809:00000809'; 'en-US' = '0409:00000409'; 'es-ES' = '0C0A:0000040A'; 'es-MX' = '080A:0000080A'
	'fa-IR' = '0429:00000429'; 'fr-FR' = '040C:0000040C'; 'hi-IN' = '0439:00010439'; 'id-ID' = '0421:00000409'; 'it-IT' = '0410:00000410'
	'nl-NL' = '0413:00020409'; 'pl-PL' = '0415:00000415'; 'pt-BR' = '0416:00000416'; 'pt-PT' = '0816:00000816'; 'ru-RU' = '0419:00000419'
	'sw-KE' = '0441:00000409'; 'th-TH' = '041E:0000041E'; 'tr-TR' = '041F:0000041F'; 'uk-UA' = '0422:00020422'; 'ur-PK' = '0420:00000420'
}
# Commands of the module International that this script uses; each must be the cmdlet of Windows after the import.
$script:SelfXInternationalCommandNames = @('Get-WinUserLanguageList', 'Set-WinUserLanguageList', 'New-WinUserLanguageList', 'Get-WinDefaultInputMethodOverride', 'Set-WinDefaultInputMethodOverride', 'Get-WinUILanguageOverride')
# Policy "Hide the select language group options" (Globalization.admx, HideLanguageSelection). Microsoft documents it as a user policy;
# the same value below HKLM is read too, so a value written there also stops the action.
$script:SelfXKeyboardPolicyKey = 'Software\Policies\Microsoft\Control Panel\International'
$script:SelfXKeyboardPolicyValue = 'HideLanguageSelection'

function Test-SelfXKeyboardTip {
	# True only for a layout ID of the form 0407:00000407.
	param([AllowNull()][AllowEmptyString()][string]$Tip)
	return ([bool]$Tip -and $Tip -cmatch $script:SelfXKeyboardTipPattern)
}

function Get-SelfXKeyboardPrimaryLanguage {
	# Primary language (low 10 bits of a language ID) of a culture or of the language part of a layout ID; -1 when there is none
	# (custom or unknown locale, invalid text).
	param([AllowNull()]$Culture, [AllowNull()][AllowEmptyString()][string]$HexId)
	$id = -1
	if ($null -ne $Culture) {
		try { $id = ([Globalization.CultureInfo]$Culture).LCID } catch { return -1 }
	} elseif ($HexId -cmatch '\A[0-9A-Fa-f]{4}\z') {
		$id = [Convert]::ToInt32($HexId, 16)
	}
	# LOCALE_CUSTOM_UNSPECIFIED, LOCALE_CUSTOM_DEFAULT, LOCALE_CUSTOM_UI_DEFAULT, LOCALE_INVARIANT and LOCALE_NEUTRAL: no language.
	if ($id -le 0 -or $id -in @(0x1000, 0x0C00, 0x1400, 0x007F)) { return -1 }
	return ($id -band 0x3FF)
}

function Get-SelfXKeyboardKeyboardPrimary {
	# Primary language of the keyboard part of a layout ID (its low word), -1 for anything else.
	param([AllowNull()][AllowEmptyString()][string]$Tip)
	if (-not (Test-SelfXKeyboardTip $Tip)) { return -1 }
	return (Get-SelfXKeyboardPrimaryLanguage -HexId $Tip.Substring(9, 4))
}

function Test-SelfXKeyboardManaged {
	# True when the IT set the language settings (HideLanguageSelection is not 0 for the user or the computer) or when the policy
	# cannot be read: then nothing is changed. Hives and KeyPath are parameters for the tests only (a test key below HKCU); the script
	# passes nothing.
	param(
		[Microsoft.Win32.RegistryKey[]]$Hives = @([Microsoft.Win32.Registry]::CurrentUser, [Microsoft.Win32.Registry]::LocalMachine),
		[string]$KeyPath = $script:SelfXKeyboardPolicyKey
	)
	foreach ($hive in $Hives) {
		try {
			$key = $hive.OpenSubKey($KeyPath, $false)
			if ($null -eq $key) { continue }
			try { $value = $key.GetValue($script:SelfXKeyboardPolicyValue, $null) } finally { $key.Dispose() }
		} catch { return $true }
		if ($null -eq $value) { continue }
		if ($value -isnot [int] -or $value -ne 0) { return $true }
	}
	return $false
}

function Test-SelfXInternationalCommand {
	# True only when every name of $Names runs the cmdlet of Windows: command type Cmdlet of the module International, implemented in an
	# assembly of the global assembly cache of Windows. A function, an alias or a script module of the same name (for example a module
	# Microsoft.InternationalSettings.Commands in a module folder of the user, which the manifest of International loads by name) is refused.
	# The same function is in SelfX_Keyboard_ResetLayout.ps1 and SelfXNative.ps1 (Test-KeyboardLayout.ps1 compares both).
	param([Parameter(Mandatory = $true)][string[]]$Names)
	$assemblies = (Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)) 'Microsoft.NET\assembly') + '\'
	foreach ($name in $Names) {
		$command = Get-Command -Name $name -ErrorAction SilentlyContinue
		if (@($command).Count -ne 1 -or $command.CommandType -ne [Management.Automation.CommandTypes]::Cmdlet -or "$($command.ModuleName)" -cne 'International') { return $false }
		$location = "$($command.ImplementingType.Assembly.Location)"
		if (-not $location.StartsWith($assemblies, [StringComparison]::OrdinalIgnoreCase)) { return $false }
	}
	return $true
}

function Import-SelfXInternationalModule {
	# The module International of Windows, from the system folder only. Its manifest loads Microsoft.InternationalSettings.Commands by name,
	# so the module path of this process is set to the folders of PowerShell 7 and Windows first (a module folder of the user could hold a
	# module of that name). It is natively compatible with PowerShell 7 (no compatibility session); a module from another place, or a
	# command that is not the cmdlet of Windows, is refused.
	$system = [Environment]::GetFolderPath([Environment+SpecialFolder]::System)
	$systemModules = Join-Path $system 'WindowsPowerShell\v1.0\Modules'
	[Environment]::SetEnvironmentVariable('PSModulePath', ((Join-Path $PSHOME 'Modules') + ';' + $systemModules), [EnvironmentVariableTarget]::Process)
	$path = Join-Path $systemModules 'International\International.psd1'
	if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw [IO.FileNotFoundException]::new('The module International is missing.') }
	$module = Import-Module -Name $path -PassThru -ErrorAction Stop
	if (-not $module -or -not ("$($module.Path)".StartsWith((Join-Path $system 'WindowsPowerShell\'), [StringComparison]::OrdinalIgnoreCase))) {
		throw [InvalidOperationException]::new('The module International was not loaded from the system folder.')
	}
	if (-not (Test-SelfXInternationalCommand -Names $script:SelfXInternationalCommandNames)) {
		throw [InvalidOperationException]::new('A command of the module International is not the cmdlet of Windows.')
	}
}

function Get-SelfXKeyboardDisplayLanguage {
	# The display language of the user as it is active now, or $null when it cannot be used: no language, or a new display language
	# is chosen but not active yet (it takes effect after the next sign-in).
	$current = [Globalization.CultureInfo]::CurrentUICulture
	if (-not $current -or -not $current.Name -or (Get-SelfXKeyboardPrimaryLanguage -Culture $current) -lt 0) { return $null }
	$override = Get-WinUILanguageOverride
	if ($override -and "$($override.Name)" -and "$($override.Name)" -ne $current.Name) {
		Write-SelfXLog "Display language $($current.Name) is active, $($override.Name) is chosen for the next sign-in; nothing is changed." Warning
		return $null
	}
	return $current
}

function Find-SelfXKeyboardTarget {
	# Target layout for the display language: the first valid layout of the first entry of the list that belongs to the display language
	# (same primary language), whatever keyboard it is (English with a German keyboard keeps the German keyboard); else the default from
	# the table. Returns Tip, Index (place of the language in the list, -1 = none), FromList and Tag (language of the list entry, or the
	# display language when the list has none), or $null.
	param([Parameter(Mandatory = $true)][Globalization.CultureInfo]$Display, [AllowNull()]$List)
	$primary = Get-SelfXKeyboardPrimaryLanguage -Culture $Display
	if ($primary -lt 0) { return $null }
	$entries = @($List)
	for ($i = 0; $i -lt $entries.Count; $i++) {
		$tag = "$($entries[$i].LanguageTag)"
		$culture = $null
		try { $culture = [Globalization.CultureInfo]::GetCultureInfo($tag) } catch { continue }
		if ((Get-SelfXKeyboardPrimaryLanguage -Culture $culture) -ne $primary) { continue }
		foreach ($tip in @($entries[$i].InputMethodTips)) {
			if (Test-SelfXKeyboardTip "$tip") {
				return [pscustomobject]@{ Tip = "$tip"; Index = $i; FromList = $true; Tag = $tag }
			}
		}
	}
	$default = $script:SelfXKeyboardDefaults[$Display.Name]
	if (-not (Test-SelfXKeyboardTip $default)) { return $null }
	# The table belongs to the display language itself: its layout goes into that language of the list, or into a new entry.
	$index = -1
	for ($i = 0; $i -lt $entries.Count; $i++) { if ("$($entries[$i].LanguageTag)" -ceq $Display.Name) { $index = $i; break } }
	return [pscustomobject]@{ Tip = $default; Index = $index; FromList = $false; Tag = $Display.Name }
}

function Test-SelfXKeyboardAlreadyRight {
	# The language of the target is first, the target is its first layout and no other default input method is set. Also for a target
	# from the table (Dutch with the United States-International keyboard is first in its own entry).
	param([Parameter(Mandatory = $true)]$Target, [AllowNull()]$List, [AllowNull()][AllowEmptyString()][string]$Override)
	if ($Target.Index -ne 0) { return $false }
	$first = @(@($List)[0].InputMethodTips)
	if (-not $first.Count -or "$($first[0])" -cne $Target.Tip) { return $false }
	return (-not $Override -or $Override -ieq $Target.Tip)
}

function Get-SelfXKeyboardLogText {
	# Language tags and layout IDs of a list for the log; other input methods (input method editors) only as a number.
	param([AllowNull()]$List)
	$parts = foreach ($entry in @($List)) {
		$tag = "$($entry.LanguageTag)"
		if ($tag -notmatch $script:SelfXKeyboardTagPattern) { $tag = 'other' }
		$tips = @($entry.InputMethodTips | Where-Object { Test-SelfXKeyboardTip "$_" } | ForEach-Object { "$_".ToUpperInvariant() })
		$others = @($entry.InputMethodTips).Count - $tips.Count
		"$tag [" + ($tips -join ' ') + $(if ($others -gt 0) { "$(if ($tips.Count) { ' ' })+$others other" }) + ']'
	}
	return (@($parts) -join ', ')
}

function Get-SelfXKeyboardOverride {
	# The default input method of the user (Set-WinDefaultInputMethodOverride) or '' when none is set.
	$value = Get-WinDefaultInputMethodOverride
	if ($null -eq $value) { return '' }
	$tip = "$($value.InputMethodTip)"
	if (-not $tip) { $tip = "$value" }
	return $tip.Trim()
}

function Set-SelfXKeyboardList {
	# Changes the list in place: the language of the target to the first place, the target to the first place of its layouts.
	# Nothing is removed.
	param([Parameter(Mandatory = $true)]$Target, [Parameter(Mandatory = $true)]$List)
	if ($Target.Index -ge 0) {
		$entry = $List[$Target.Index]
		$List.RemoveAt($Target.Index)
	} else {
		$entry = (New-WinUserLanguageList -Language $Target.Tag)[0]
	}
	$tips = $entry.InputMethodTips
	for ($i = $tips.Count - 1; $i -ge 0; $i--) { if ("$($tips[$i])" -ieq $Target.Tip) { $tips.RemoveAt($i) } }
	$tips.Insert(0, $Target.Tip)
	$List.Insert(0, $entry)
}

function Invoke-SelfXKeyboardLayoutReset {
	if (Test-SelfXKeyboardManaged) { Write-SelfXLog 'The language settings are set by the IT (HideLanguageSelection); nothing is changed.' Warning; return 10 }
	Import-SelfXInternationalModule
	$display = Get-SelfXKeyboardDisplayLanguage
	if (-not $display) { Write-SelfXLog 'No display language that can be used; nothing is changed.' Warning; return 11 }
	$before = Get-WinUserLanguageList
	$overrideBefore = Get-SelfXKeyboardOverride
	Write-SelfXLog "Display language $($display.Name). Before: $(Get-SelfXKeyboardLogText $before); default input method $(if (Test-SelfXKeyboardTip $overrideBefore) { $overrideBefore.ToUpperInvariant() } elseif ($overrideBefore) { 'other' } else { 'none' })."
	$target = Find-SelfXKeyboardTarget -Display $display -List $before
	if (-not $target -or -not (Test-SelfXKeyboardTip $target.Tip)) { Write-SelfXLog "No keyboard layout for $($display.Name) that can be set; nothing is changed." Warning; return 11 }
	$target.Tip = $target.Tip.ToUpperInvariant()
	Write-SelfXLog "Target layout $($target.Tip) ($(if ($target.FromList) { 'from the list' } else { 'default of the language' }))."
	if (Test-SelfXKeyboardAlreadyRight -Target $target -List $before -Override $overrideBefore) { Write-SelfXLog 'The keyboard is already set to the display language.'; return 3 }

	$setOverride = [bool]$overrideBefore -and ($overrideBefore -ine $target.Tip)
	try {
		# A second copy is changed; the first one stays as it was, to set it again when something fails.
		$work = Get-WinUserLanguageList
		Set-SelfXKeyboardList -Target $target -List $work
		Set-WinUserLanguageList -LanguageList $work -Force -ErrorAction Stop
		if ($setOverride) { Set-WinDefaultInputMethodOverride -InputTip $target.Tip -ErrorAction Stop }
		$after = Get-WinUserLanguageList
		$overrideAfter = Get-SelfXKeyboardOverride
		$firstTips = @(@($after)[0].InputMethodTips)
		if (-not $firstTips.Count -or "$($firstTips[0])" -ine $target.Tip -or ($overrideAfter -and $overrideAfter -ine $target.Tip)) {
			throw [InvalidOperationException]::new('The keyboard settings read back differ from the target.')
		}
	} catch {
		$errorType = $_.Exception.GetType().Name
		$managed = $_.Exception -is [UnauthorizedAccessException] -or $_.Exception.GetBaseException() -is [UnauthorizedAccessException]
		$restored = $false
		try {
			Set-WinUserLanguageList -LanguageList $before -Force -ErrorAction Stop
			if ($setOverride) { Set-WinDefaultInputMethodOverride -InputTip $overrideBefore -ErrorAction Stop }
			$restored = $true
			Write-SelfXLog "The keyboard could not be changed ($errorType); the settings from before are set again." Error
		} catch {
			Write-SelfXLog "The keyboard could not be changed ($errorType) and the settings from before could not be set again ($($_.Exception.GetType().Name))." Error
		}
		# "Set by the IT" says that nothing changed: only when the settings from before are back.
		if ($managed -and $restored) { return 10 }
		return 1
	}
	Write-SelfXLog "After: $(Get-SelfXKeyboardLogText $after); default input method $(if (Test-SelfXKeyboardTip $overrideAfter) { $overrideAfter.ToUpperInvariant() } elseif ($overrideAfter) { 'other' } else { 'none' })."
	return 0
}

$SelfXExitCode = Invoke-SelfXKeyboardLayoutReset
Write-Output "Keyboard: exit $SelfXExitCode"
exit $SelfXExitCode
