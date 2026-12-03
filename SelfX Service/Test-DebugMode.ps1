<#
.SYNOPSIS
    Test of the debug mode on the side of the scripts (R1): level Debug of Write-SelfXLog, Set-SelfXVerbosePreference and the static
    rules.

.DESCRIPTION
    Checks with SelfXLog.ps1 in a temporary folder (LOCALAPPDATA points there too; nothing on the device is changed):
      - The level Debug is written only while debug logging is on; Info, Warning and Error are unchanged.
      - Machine folder: on only with SELFX_DEBUG = 1 exactly (the value of the service); another value is off. The value of the
        start is kept for the whole run.
      - User log: the level Debug is always off; SELFX_DEBUG has no effect there (set from outside, like SELFX_RUN_ID in C1).
      - A Debug message is cleaned like every message (ConvertTo-SelfXLogText, C7).
      - Set-SelfXVerbosePreference sets $VerbosePreference of the caller: Continue while on, SilentlyContinue while off.
      - Static (PowerShell parser): no installed script uses Start-Transcript; no installed script sets $VerbosePreference itself;
        nothing in the repository writes or reads a user switch for detailed logging (it is not part of this change).
    The logger tests read the file through Get-SelfXLogPath (lesson of C1: on an elevated CI runner the log goes to the machine
    folder of the test root, not to a fixed path). Context: user (development PC, CI).

.NOTES
    Name    : Test-DebugMode.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.1.0

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-03  fubu2k  First version (R1)
    1.1.0    2026-12-03  fubu2k  R1-R: without the user switch (window, texts, HKCU); the user log never writes the level Debug
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-True([bool]$Condition, [string]$Message) {
	$script:checks++
	if (-not $Condition) { $script:errors.Add($Message) }
}

$sources = Join-Path $PSScriptRoot 'Sources'
$repository = Split-Path -Parent $PSScriptRoot
$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDebugMode-' + [guid]::NewGuid().ToString('N'))
$saved = @{ LOCALAPPDATA = $env:LOCALAPPDATA; SELFX_DEBUG = $env:SELFX_DEBUG; SELFX_RUN_ID = $env:SELFX_RUN_ID }
function Get-LogText { $path = Get-SelfXLogPath; if (-not $path -or -not (Test-Path -LiteralPath $path)) { return '' }; return [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) }
# Writes one Debug and one Info message with a fresh marker and tells which of them reached the log.
function Test-DebugWritten {
	$marker = [guid]::NewGuid().ToString('N')
	Write-SelfXLog "debug $marker" 'Debug'
	Write-SelfXLog "info $marker"
	$text = Get-LogText
	return [pscustomobject]@{ Debug = $text.Contains("debug $marker"); Info = $text.Contains("info $marker") }
}

try {
	New-Item -ItemType Directory -Path (Join-Path $root 'Logs\Users') -Force | Out-Null
	$env:LOCALAPPDATA = Join-Path $root 'LocalAppData'
	Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue
	Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue
	. (Join-Path $sources 'SelfXLog.ps1')
	$noConfig = Join-Path $root 'none.xml'
	$logBytes = [IO.File]::ReadAllBytes((Join-Path $sources 'SelfXLog.ps1'))
	Assert-True (@($logBytes | Where-Object { $_ -gt 127 }).Count -eq 0) 'SelfXLog.ps1 stays plain ASCII'
	Assert-True ((Get-Command Write-SelfXLog).Parameters['Level'].Attributes.ValidValues -contains 'Debug') 'Write-SelfXLog has the level Debug'

	# 1. User log: never the level Debug, also with SELFX_DEBUG=1 set from outside.
	foreach ($value in @($null, '1')) {
		if ($null -eq $value) { Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue } else { $env:SELFX_DEBUG = $value }
		Initialize-SelfXLog -Component 'DebugUser' -DataRoot $root -ConfigPath $noConfig -Mode User
		$path = Get-SelfXLogPath
		Assert-True ($path -and $path.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) "the user log is in the test folder ($path)"
		$written = Test-DebugWritten
		Assert-True ((-not $written.Debug) -and $written.Info) "user log $(if ($value) { 'with SELFX_DEBUG=1 set from outside' } else { 'without SELFX_DEBUG' }): no level Debug, Info as before"
		$VerbosePreference = 'Inquire'
		Set-SelfXVerbosePreference
		Assert-True ($VerbosePreference -eq 'SilentlyContinue') "user log: Set-SelfXVerbosePreference gives SilentlyContinue (got $VerbosePreference)"
		$VerbosePreference = 'SilentlyContinue'
	}
	Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue

	# 2. Machine folder: only SELFX_DEBUG = 1 of the service.
	foreach ($case in @(@($null, $false, 'without SELFX_DEBUG'), @('0', $false, 'SELFX_DEBUG=0'), @('true', $false, 'SELFX_DEBUG=true'), @(' 1', $false, 'SELFX_DEBUG with a space'), @('1', $true, 'SELFX_DEBUG=1'))) {
		if ($null -eq $case[0]) { Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue } else { $env:SELFX_DEBUG = $case[0] }
		Initialize-SelfXLog -Component 'DebugSystem' -DataRoot $root -ConfigPath $noConfig -Mode System
		$path = Get-SelfXLogPath
		Assert-True ($path -and $path.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) "the machine log is in the test folder ($path)"
		$written = Test-DebugWritten
		Assert-True (($written.Debug -eq $case[1]) -and $written.Info) "machine folder, $($case[2]): the level Debug is $(if ($case[1]) { 'written' } else { 'not written' })"
		$VerbosePreference = 'Inquire'
		Set-SelfXVerbosePreference
		$expected = $(if ($case[1]) { 'Continue' } else { 'SilentlyContinue' })
		Assert-True ($VerbosePreference -eq $expected) "machine folder, $($case[2]): Set-SelfXVerbosePreference gives $expected (got $VerbosePreference)"
		$VerbosePreference = 'SilentlyContinue'
	}

	# 3. The value of the start counts for the whole run; a Debug message is cleaned like every message.
	$env:SELFX_DEBUG = '1'
	Initialize-SelfXLog -Component 'DebugSystem' -DataRoot $root -ConfigPath $noConfig -Mode System
	Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue
	Assert-True (Test-DebugWritten).Debug 'machine folder: the value of the start is kept for the whole run (the service decides it per run)'
	$marker = [guid]::NewGuid().ToString('N')
	Write-SelfXLog ("dbg $marker`r`nsecond line" + [char]0x2028 + ([char]0x1B) + '[31m') 'Debug'
	Assert-True ((Get-LogText) -match ('\| Debug   \|\s+\d+ \| dbg ' + $marker + '\r\n {49}second line\?\?\[31m')) 'a Debug message is cleaned like every message (C7) and marked Debug'

	# 4. Static rules through the parser of PowerShell: only real commands and assignments count, not a word in a comment or a text.
	$installed = @(Get-ChildItem -LiteralPath $sources -Recurse -File -Include '*.ps1', '*.psm1')
	Assert-True ($installed.Count -gt 30) "the installed scripts are found ($($installed.Count))"
	$transcript = New-Object System.Collections.Generic.List[string]
	$verbose = New-Object System.Collections.Generic.List[string]
	foreach ($file in $installed) {
		$tokens = $null; $parseErrors = $null
		$ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
		if (@($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Start-Transcript' }, $true)).Count -gt 0) { $transcript.Add($file.Name) }
		if ($file.Name -eq 'SelfXLog.ps1') { continue }
		$assignments = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and $node.Left.VariablePath.UserPath -match '^(global:|script:|local:)?VerbosePreference$' }, $true))
		$setVariable = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -in 'Set-Variable', 'New-Variable' -and $node.Extent.Text -match 'VerbosePreference' }, $true))
		if ($assignments.Count + $setVariable.Count -gt 0) { $verbose.Add($file.Name) }
	}
	Assert-True ($transcript.Count -eq 0) "no installed script uses Start-Transcript ($($transcript -join ', '))"
	Assert-True ($verbose.Count -eq 0) "no installed script sets `$VerbosePreference itself, only through Set-SelfXVerbosePreference ($($verbose -join ', '))"
	$probe = [System.Management.Automation.Language.Parser]::ParseInput("Start-Transcript -Path x`n`$VerbosePreference = 'Continue'", [ref]$null, [ref]$null)
	Assert-True (@($probe.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Start-Transcript' }, $true)).Count -eq 1 -and @($probe.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left.VariablePath.UserPath -eq 'VerbosePreference' }, $true)).Count -eq 1) 'the static check finds Start-Transcript and an assignment of $VerbosePreference'
	$logText = [IO.File]::ReadAllText((Join-Path $sources 'SelfXLog.ps1'))
	Assert-True ($logText -match "if \(\`$system\) \{ \`$debug = \(\[Environment\]::GetEnvironmentVariable\('SELFX_DEBUG', 'Process'\) -ceq '1'\) \}") 'SelfXLog.ps1 reads SELFX_DEBUG only for the machine folder and only the exact value 1'
	# The user switch is not part of this change: no file of the package, the docs or the tests names it.
	$switchHits = New-Object System.Collections.Generic.List[string]
	foreach ($file in @(Get-ChildItem -LiteralPath $repository -Recurse -File -Include '*.ps1', '*.xml', '*.md', '*.cs' | Where-Object { $_.FullName -notmatch '[\\/](\.git|build|Bin)[\\/]' -and $_.Name -ne 'Test-DebugMode.ps1' })) {
		$text = [IO.File]::ReadAllText($file.FullName)
		if ($text -match 'VerboseLogUntilUtc|Settings_Verbose|VerboseSwitch|Get-SelfXUserVerboseUntil') { $switchHits.Add($file.Name) }
	}
	Assert-True ($switchHits.Count -eq 0) "no file names the user switch for detailed logging ($($switchHits -join ', '))"
}
finally {
	foreach ($name in $saved.Keys) {
		if ($null -eq $saved[$name]) { Remove-Item "Env:\$name" -ErrorAction SilentlyContinue } else { Set-Item "Env:\$name" -Value $saved[$name] }
	}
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
