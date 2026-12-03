<#
.SYNOPSIS
    Test of the user and script log (SelfXLog.ps1, Write-SelfXLog): one message is one entry, whatever the text contains.

.DESCRIPTION
    Writes messages with every control character, the Unicode separators U+2028 and U+2029, U+0085, ESC, line breaks (LF,
    CRLF, CR alone), a faked log line and very long lines through Write-SelfXLog and reads the log file back. A viewer may
    show each of these characters as a line break, so the file is split at all of them. Checks: a message never starts an
    entry of its own, a line break keeps one break and the next line is indented, every other control character becomes
    "?" (as in SelfXService.log, CleanLogText), nothing is cut. Also checks ConvertTo-SelfXLogText, the one function the
    window, the status icon and all scripts share through Write-SelfXLog. Everything is written into a temporary folder
    (LOCALAPPDATA points there too); nothing on the device is changed. Context: user (development PC, CI).

.NOTES
    Name    : Test-LogSingleLine.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.0.2

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-03  fubu2k  First version (B39)
    1.0.1    2026-12-03  fubu2k  B39 review: status text through the log; reason for plain ASCII
    1.0.2    2026-12-03  fubu2k  C13: status text replaces U+009B by a space (not kept as a control character); expected log text adjusted, no C1 character in the file
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Show([string]$Text) {
	return [regex]::Replace($Text, '[^\x20-\x7E]', [Text.RegularExpressions.MatchEvaluator] { param($m) '\u{0:X4}' -f [int][char]$m.Value.Substring(0, 1) })
}
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -cne $Expected) {
		$shownActual = Show ([string]$Actual)
		$shownExpected = Show ([string]$Expected)
		if ($shownActual.Length -gt 200) { $shownActual = $shownActual.Substring(0, 200) + '...' }
		if ($shownExpected.Length -gt 200) { $shownExpected = $shownExpected.Substring(0, 200) + '...' }
		$script:errors.Add("$Message (expected '$shownExpected', got '$shownActual')")
	}
}

$indent = ' ' * 49
$entryPattern = '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3} \| (Info|Warning|Error)\s* \|\s+\d+ \| '
# Everything a viewer or a tool can show as the end of a line.
$breakPattern = '\r\n|[\r\n\f\v\u0085\u2028\u2029]'
$esc = [string][char]0x1B
$fake = '2099-01-01 00:00:00.000 | Error   |      1 | forged entry'

# Lines of the current log file, split at everything above. The final CRLF leaves an empty last part: dropped.
$script:consumed = @{}
$script:written = @{}
function Get-LogText {
	return [IO.File]::ReadAllText((Get-SelfXLogPath), [Text.Encoding]::UTF8)
}
function Get-LogView {
	$parts = @([regex]::Split((Get-LogText), $breakPattern))
	if ($parts.Count -gt 0 -and $parts[$parts.Count - 1] -eq '') { $parts = @($parts[0..($parts.Count - 2)]) }
	return $parts
}
# Writes one message and returns the lines it added: the message of the entry first, then the following lines as they are.
function Write-AndRead([string]$Message, [string]$Level = 'Info') {
	$path = Get-SelfXLogPath
	if (-not $script:consumed.ContainsKey($path)) { $script:consumed[$path] = @(Get-LogView).Count; $script:written[$path] = 1 }
	Write-SelfXLog $Message $Level
	$script:written[$path]++
	$view = @(Get-LogView)
	$added = @($view[$script:consumed[$path]..($view.Count - 1)])
	$script:consumed[$path] = $view.Count
	if ($added.Count -eq 0 -or $added[0] -notmatch $entryPattern) { return @('<no entry line>') + $added }
	$added[0] = $added[0] -replace $entryPattern, ''
	return $added
}
function Test-Message([string]$Name, [string]$Message, [string[]]$Expected) {
	$added = @(Write-AndRead $Message)
	Assert-Equal ($added -join '<LINE>') ($Expected -join '<LINE>') $Name
}

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLogLine-' + [guid]::NewGuid().ToString('N'))
$savedLocalAppData = $env:LOCALAPPDATA
$savedRunId = $env:SELFX_RUN_ID
try {
	New-Item -ItemType Directory -Path (Join-Path $root 'Logs\Users') -Force | Out-Null
	# A user log falls back to %LOCALAPPDATA%\SelfX\Logs when Logs\Users\<SID> cannot be used; keep even that inside the test folder.
	$env:LOCALAPPDATA = Join-Path $root 'LocalAppData'
	Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue
	. (Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1')
	$noConfig = Join-Path $root 'none.xml'
	Initialize-SelfXLog -Component 'LineTest' -DataRoot $root -ConfigPath $noConfig -Mode User
	$userLog = Get-SelfXLogPath
	# SelfXLog.ps1 stays plain ASCII: the pattern needs \u escapes, because an editor can put U+2028 and U+2029 in as literal characters,
	# and Windows PowerShell 5.1 (a test run there, a later caller) reads a file without a byte order mark as ANSI.
	$logBytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1'))
	Assert-Equal @($logBytes | Where-Object { $_ -gt 127 }).Count 0 'SelfXLog.ps1 is plain ASCII'
	Assert-Equal ($userLog -and $userLog.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) $true 'the log file is in the test folder'

	# 1. Every control character, DEL, every C1 character (U+0085 too) and U+2028 / U+2029 become "?". Only the tab stays,
	#    and the line breaks are handled in 2.
	$codes = @(0..0x1F | Where-Object { $_ -notin 9, 10, 13 }) + 0x7F + @(0x80..0x9F) + 0x2028 + 0x2029
	foreach ($code in $codes) {
		Test-Message ('control character U+{0:X4}' -f $code) ('a' + [char]$code + 'b') @('a?b')
	}
	Test-Message 'tab' "a`tb" @("a`tb")
	Test-Message 'ESC sequence of a terminal' ($esc + '[31mred' + $esc + '[0m') @('?[31mred?[0m')
	Test-Message 'operating system command with BEL' ($esc + ']0;title' + [char]7) @('?]0;title?')
	Test-Message 'only control characters' ([string][char]0x2028 + [char]0x2029 + [char]0x85 + $esc) @('????')

	# 2. A line break stays one break and the next line is indented. CR alone and CRLF count as one break each.
	Test-Message 'LF' "one`ntwo" @('one', ($indent + 'two'))
	Test-Message 'CRLF' "one`r`ntwo" @('one', ($indent + 'two'))
	Test-Message 'CR alone' "one`rtwo" @('one', ($indent + 'two'))
	Test-Message 'CR alone at the end' "one`r" @('one', $indent)
	Test-Message 'LF at the end' "end`n" @('end', $indent)
	Test-Message 'LF at the start' "`nstart" @('', ($indent + 'start'))
	Test-Message 'two CRLF in a row' "one`r`n`r`nthree" @('one', $indent, ($indent + 'three'))
	Test-Message 'LF and CR (two breaks)' "one`n`rtwo" @('one', $indent, ($indent + 'two'))
	Test-Message 'breaks and separators mixed' ("x`ny`r" + [char]0x2028 + "z`r`nw") @('x', ($indent + 'y'), ($indent + '?z'), ($indent + 'w'))
	Test-Message 'leading spaces of a continuation line stay' "one`n   two" @('one', ($indent + '   two'))

	# 3. A faked log line never starts an entry: after a break it is indented, after a character that is not a break it is part of the text.
	Test-Message 'faked line after LF' ("first`n" + $fake) @('first', ($indent + $fake))
	Test-Message 'faked line after CRLF' ("first`r`n" + $fake) @('first', ($indent + $fake))
	Test-Message 'faked line after CR alone' ("first`r" + $fake) @('first', ($indent + $fake))
	Test-Message 'faked line after U+2028' ('first' + [char]0x2028 + $fake) @('first?' + $fake)
	Test-Message 'faked line after U+2029' ('first' + [char]0x2029 + $fake) @('first?' + $fake)
	Test-Message 'faked line after U+0085' ('first' + [char]0x85 + $fake) @('first?' + $fake)
	Test-Message 'faked line after form feed' ("first`f" + $fake) @('first?' + $fake)
	Test-Message 'faked line after vertical tab' ("first`v" + $fake) @('first?' + $fake)
	Test-Message 'faked line after ESC' ("first$esc" + $fake) @('first?' + $fake)

	# 4. Level and empty text.
	Test-Message 'empty text' '' @('')
	Assert-Equal (@(Write-AndRead ('w' + [char]0x2028 + 'x') 'Warning') -join '<LINE>') 'w?x' 'warning level, U+2028'
	Assert-Equal (@(Write-AndRead "e`nf" 'Error') -join '<LINE>') ('e<LINE>' + $indent + 'f') 'error level, LF'

	# 5. Long lines are not cut and stay one entry.
	$long = 'x' * 20000
	Test-Message 'long line' $long @($long)
	Test-Message 'long line with ESC at the end' ($long + $esc + 'y') @($long + '?y')
	Test-Message 'very long line with U+2028 in the middle' (('y' * 50000) + [char]0x2028 + ('z' * 50000)) @(('y' * 50000) + '?' + ('z' * 50000))
	Test-Message 'long line with breaks every 1000 characters' ((('k' * 1000) + "`r`n") * 5 + 'end') (@('k' * 1000) + @(1..4 | ForEach-Object { $indent + ('k' * 1000) }) + @($indent + 'end'))

	# 6. The shared function itself.
	if (-not (Get-Command -Name ConvertTo-SelfXLogText -CommandType Function -ErrorAction SilentlyContinue)) { $script:errors.Add('ConvertTo-SelfXLogText is not defined in SelfXLog.ps1') }
	else {
		Assert-Equal (ConvertTo-SelfXLogText $null) '' 'function: $null'
		Assert-Equal (ConvertTo-SelfXLogText '') '' 'function: empty'
		Assert-Equal (ConvertTo-SelfXLogText ('plain text, umlauts: ' + [string][char]0xE4)) ('plain text, umlauts: ' + [string][char]0xE4) 'function: plain text is unchanged'
		Assert-Equal (ConvertTo-SelfXLogText "a`nb") ("a`r`n" + $indent + 'b') 'function: LF'
		Assert-Equal (ConvertTo-SelfXLogText ("a" + [char]0x2028 + "b")) 'a?b' 'function: U+2028'
	}

	# 6b. The status text of the window (ConvertTo-SelfXStatusMessage, SystemInfo.ps1) goes through Write-SelfXLog. That function keeps the
	#     C1 characters (U+0080-U+009F) and the line and paragraph separators by a space; the log function
	#     catches the rest. The result is one entry without U+009B (CSI) and without a faked line.
	. (Join-Path $PSScriptRoot 'Sources\SystemInfo.ps1')
	if (-not (Get-Command -Name ConvertTo-SelfXStatusMessage -CommandType Function -ErrorAction SilentlyContinue)) { $script:errors.Add('ConvertTo-SelfXStatusMessage is not defined in SystemInfo.ps1') }
	else {
		$statusText = 'failed ' + [char]0x9B + '31m' + [char]0x2028 + $fake + ' in C:\Users\someone\folder'
		$statusMessage = ConvertTo-SelfXStatusMessage $statusText
		Test-Message 'status text with U+009B, U+2028 and a faked line, through the log' $statusMessage @('failed  31m ' + $fake + ' in <path>')
		Assert-Equal ([regex]::IsMatch((Get-LogText), '[\u0080-\u009F\u2028\u2029]')) $false 'the log file has no C1 character and no separator after the status text'
	}

	# 7. In a log of the machine folder the run ID stands once, before the cleaned text.
	$env:SELFX_RUN_ID = 'ABCDEFG2'
	Initialize-SelfXLog -Component 'LineTestSys' -DataRoot $root -ConfigPath $noConfig -Mode System
	$machineLog = Get-SelfXLogPath
	Assert-Equal ($machineLog -ne $userLog -and $machineLog.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) $true 'the machine log is in the test folder'
	Test-Message 'run ID and U+2028' ('a' + [char]0x2028 + 'b') @('[Run ABCDEFG2] a?b')
	Test-Message 'run ID and LF' "a`nb" @('[Run ABCDEFG2] a', ($indent + 'b'))
	Test-Message 'run ID and a faked line' ("a`n" + $fake) @('[Run ABCDEFG2] a', ($indent + $fake))

	# 8. The files as a whole: no unsafe character, only CRLF breaks, every line is an entry or an indented continuation,
	#    one entry for every message written (the start line included), no faked entry.
	foreach ($path in @($userLog, $machineLog)) {
		$text = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
		$name = Split-Path -Leaf $path
		Assert-Equal ([regex]::IsMatch($text, '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F\u2028\u2029]')) $false "$name has no control character besides CR and LF"
		Assert-Equal ([regex]::IsMatch($text, '\r(?!\n)|(?<!\r)\n')) $false "$name has only CRLF line breaks"
		$view = @([regex]::Split($text, $breakPattern))
		$view = @($view[0..($view.Count - 2)])
		$entries = @($view | Where-Object { $_ -match $entryPattern })
		$others = @($view | Where-Object { $_ -notmatch $entryPattern -and -not $_.StartsWith($indent) })
		Assert-Equal $others.Count 0 "$name has only entries and indented continuation lines"
		Assert-Equal $entries.Count $script:written[$path] "$name has one entry for every message ($($script:written[$path]))"
		Assert-Equal @($view | Where-Object { $_.StartsWith('2099-') }).Count 0 "$name has no faked entry"
	}
}
finally {
	if ($null -eq $savedRunId) { Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue } else { $env:SELFX_RUN_ID = $savedRunId }
	$env:LOCALAPPDATA = $savedLocalAppData
	$Script:SelfXLogState = $null
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
