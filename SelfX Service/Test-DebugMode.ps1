<#
.SYNOPSIS
    Test of the debug mode on the side of the scripts and the window (R1): level Debug of Write-SelfXLog, the user switch
    "Detailed logging (24 hours)", Set-SelfXVerbosePreference and the static rules.

.DESCRIPTION
    Checks with SelfXLog.ps1 in a temporary folder (LOCALAPPDATA points there too, the user switch is read from a test key below
    HKCU\Software that the test removes again; nothing on the device is changed):
      - The level Debug is written only while debug logging is on; Info, Warning and Error are unchanged.
      - Machine folder: on only with SELFX_DEBUG = 1 exactly (the value of the service); another value is off. The value is kept for
        the whole run.
      - User log: SELFX_DEBUG has no effect (set from outside, like SELFX_RUN_ID in C1); on only with the user switch: a text
        (REG_SZ) in the form yyyy-MM-ddTHH:mm:ssZ, in the future and at most 24 hours ahead. In the past, too far ahead, no date,
        another type: off. The end during an open window is noticed (read again at most every 60 seconds).
      - A Debug message is cleaned like every message (ConvertTo-SelfXLogText, C7).
      - Set-SelfXVerbosePreference sets $VerbosePreference of the caller: Continue while on, SilentlyContinue while off.
      - Static: no installed script uses Start-Transcript; no installed script sets $VerbosePreference itself; the window writes the
        switch only to HKCU (no HKLM, no Diagnostics, no Logs\Runs, no pipe command); the switch has a name for screen readers; the
        three texts are in all 24 language files.
      - Lines of the level Debug (user switch): one per request to the service with only fixed words, the script of RUN, the exit code
        of DONE and the duration; never a value of HEALTH, an app ID or the text of an answer; nothing while the switch is off. The
        window writes the change of a page and the answer of an action at the level Debug.
      - A runspace like those of the window and the status icon (logger and client, no log of its own) writes into the user log that
        the process shared; a log of the machine folder is never shared.
    The logger tests read the file through Get-SelfXLogPath (lesson of C1: on an elevated CI runner the log goes to the machine
    folder of the test root, not to a fixed path). Context: user (development PC, CI).

.NOTES
    Name    : Test-DebugMode.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.2.2

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-03  fubu2k  First version (R1)
    1.1.0    2026-12-03  fubu2k  R1-R: without the user switch (window, texts, HKCU); the user log never writes the level Debug
    1.2.0    2026-12-03  fubu2k  R1 user switch again, with lines of the level Debug: requests to the service (Write-SelfXServiceDebug),
                                 change of a page and answer of an action in the window
    1.2.1    2026-12-03  fubu2k  Review: a request without an answer is 'none'; a runspace writes into the shared user log, a machine log is
                                 never shared
    1.2.2    2026-12-04  fubu2k  R4: the runspaces of the window and of the status icon get SelfXPolicy.ps1 before the logger
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-True([bool]$Condition, [string]$Message) {
	$script:checks++
	if (-not $Condition) { $script:errors.Add($Message) }
}

$sources = Join-Path $PSScriptRoot 'Sources'
$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDebugMode-' + [guid]::NewGuid().ToString('N'))
$testKeyName = 'Software\SelfXDebugModeTest_' + [guid]::NewGuid().ToString('N')
$testKey = 'HKCU:\' + $testKeyName
$saved = @{ LOCALAPPDATA = $env:LOCALAPPDATA; SELFX_DEBUG = $env:SELFX_DEBUG; SELFX_RUN_ID = $env:SELFX_RUN_ID }
$format = "yyyy-MM-dd'T'HH:mm:ss'Z'"
function Set-UserSwitch($Value, [Microsoft.Win32.RegistryValueKind]$Kind = [Microsoft.Win32.RegistryValueKind]::String) {
	$hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Default)
	try {
		$key = $hkcu.CreateSubKey($testKeyName)
		try {
			if ($key.GetValueNames() -contains 'VerboseLogUntilUtc') { $key.DeleteValue('VerboseLogUntilUtc') }
			if ($null -ne $Value) { $key.SetValue('VerboseLogUntilUtc', $Value, $Kind) }
		} finally { $key.Dispose() }
	} finally { $hkcu.Dispose() }
}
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
	# The user switch is read from the test key (the default HKCU\Software\SelfX of the user is never touched).
	$Script:SelfXUserVerboseKey = $testKey
	$noConfig = Join-Path $root 'none.xml'
	$logBytes = [IO.File]::ReadAllBytes((Join-Path $sources 'SelfXLog.ps1'))
	Assert-True (@($logBytes | Where-Object { $_ -gt 127 }).Count -eq 0) 'SelfXLog.ps1 stays plain ASCII'
	Assert-True ((Get-Command Write-SelfXLog).Parameters['Level'].Attributes.ValidValues -contains 'Debug') 'Write-SelfXLog has the level Debug'

	# 1. User log without the switch: no Debug; SELFX_DEBUG from outside has no effect.
	$env:SELFX_DEBUG = '1'
	Initialize-SelfXLog -Component 'DebugUser' -DataRoot $root -ConfigPath $noConfig -Mode User
	$path = Get-SelfXLogPath
	Assert-True ($path -and $path.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) "the user log is in the test folder ($path)"
	$written = Test-DebugWritten
	Assert-True ((-not $written.Debug) -and $written.Info) 'user log: SELFX_DEBUG=1 set from outside does not switch on the level Debug'
	Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue

	# 2. The user switch: valid values switch on, invalid ones are off.
	$now = [datetime]::UtcNow
	$cases = [ordered]@{
		'in 23 hours'              = @($now.AddHours(23).ToString($format, [Globalization.CultureInfo]::InvariantCulture), 'String', $true)
		'in 24 hours'              = @($now.AddHours(24).ToString($format, [Globalization.CultureInfo]::InvariantCulture), 'String', $true)
		'in the past'              = @($now.AddMinutes(-5).ToString($format, [Globalization.CultureInfo]::InvariantCulture), 'String', $false)
		'more than 24 hours ahead' = @($now.AddHours(30).ToString($format, [Globalization.CultureInfo]::InvariantCulture), 'String', $false)
		'no date'                  = @('tomorrow', 'String', $false)
		'local time without Z'     = @($now.AddHours(2).ToString('yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture), 'String', $false)
		'a number (DWORD)'         = @(1, 'DWord', $false)
		'an expandable text'       = @($now.AddHours(2).ToString($format, [Globalization.CultureInfo]::InvariantCulture), 'ExpandString', $false)
	}
	foreach ($case in $cases.Keys) {
		Set-UserSwitch $cases[$case][0] ([Microsoft.Win32.RegistryValueKind]$cases[$case][1])
		$until = Get-SelfXUserVerboseUntil
		Assert-True (($null -ne $until) -eq $cases[$case][2]) "user switch $case is $(if ($cases[$case][2]) { 'on' } else { 'off' })"
	}
	Set-UserSwitch $null
	Assert-True ($null -eq (Get-SelfXUserVerboseUntil)) 'user switch: no value is off'

	# 3. Switched on and off while the log is open: the change counts after the next reading (forced here as after 60 seconds).
	Set-UserSwitch ($now.AddHours(24).ToString($format, [Globalization.CultureInfo]::InvariantCulture))
	Initialize-SelfXLog -Component 'DebugUser' -DataRoot $root -ConfigPath $noConfig -Mode User
	$written = Test-DebugWritten
	Assert-True ($written.Debug -and $written.Info) 'user log with the switch on: the level Debug is written'
	$marker = [guid]::NewGuid().ToString('N')
	Write-SelfXLog ("dbg $marker`r`nsecond line" + [char]0x2028 + ([char]0x1B) + '[31m') 'Debug'
	$text = Get-LogText
	Assert-True ($text -match ('\| Debug   \|\s+\d+ \| dbg ' + $marker + '\r\n {49}second line\?\?\[31m')) 'a Debug message is cleaned like every message (C7) and marked Debug'
	Set-UserSwitch $null
	$written = Test-DebugWritten
	Assert-True $written.Debug 'user log: the state is kept until it is read again (at most 60 seconds)'
	$Script:SelfXLogState.DebugChecked = [datetime]::UtcNow.AddSeconds(-61)
	$written = Test-DebugWritten
	Assert-True ((-not $written.Debug) -and $written.Info) 'user log: the end of the switch is noticed after 60 seconds (also in a window that stays open)'

	# 4. Set-SelfXVerbosePreference: the only way for a script to set $VerbosePreference.
	$VerbosePreference = 'Inquire'
	Set-SelfXVerbosePreference
	Assert-True ($VerbosePreference -eq 'SilentlyContinue') "Set-SelfXVerbosePreference: SilentlyContinue while off (got $VerbosePreference)"
	Set-UserSwitch ($now.AddHours(1).ToString($format, [Globalization.CultureInfo]::InvariantCulture))
	$Script:SelfXLogState.DebugChecked = [datetime]::MinValue
	Set-SelfXVerbosePreference
	Assert-True ($VerbosePreference -eq 'Continue') "Set-SelfXVerbosePreference: Continue while on (got $VerbosePreference)"
	$VerbosePreference = 'SilentlyContinue'
	Set-UserSwitch $null

	# 5. Machine folder: only SELFX_DEBUG = 1 of the service; the user switch does not count there; the value stays for the run.
	foreach ($case in @(@($null, $false, 'without SELFX_DEBUG'), @('0', $false, 'SELFX_DEBUG=0'), @('true', $false, 'SELFX_DEBUG=true'), @(' 1', $false, 'SELFX_DEBUG with a space'), @('1', $true, 'SELFX_DEBUG=1'))) {
		if ($null -eq $case[0]) { Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue } else { $env:SELFX_DEBUG = $case[0] }
		Set-UserSwitch ($now.AddHours(1).ToString($format, [Globalization.CultureInfo]::InvariantCulture))
		Initialize-SelfXLog -Component 'DebugSystem' -DataRoot $root -ConfigPath $noConfig -Mode System
		$path = Get-SelfXLogPath
		Assert-True ($path -and $path.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) "the machine log is in the test folder ($path)"
		$written = Test-DebugWritten
		Assert-True (($written.Debug -eq $case[1]) -and $written.Info) "machine folder, $($case[2]): the level Debug is $(if ($case[1]) { 'written' } else { 'not written (the user switch does not count)' })"
	}
	$env:SELFX_DEBUG = '1'
	Initialize-SelfXLog -Component 'DebugSystem' -DataRoot $root -ConfigPath $noConfig -Mode System
	Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue
	$Script:SelfXLogState.DebugChecked = [datetime]::UtcNow.AddHours(-1)
	Assert-True (Test-DebugWritten).Debug 'machine folder: the value of the start is kept for the whole run (the service decides per run)'
	Set-UserSwitch $null

	# 6. Static rules over the installed scripts.
	$installed = @(Get-ChildItem -LiteralPath $sources -Recurse -File -Include '*.ps1', '*.psm1')
	Assert-True ($installed.Count -gt 30) "the installed scripts are found ($($installed.Count))"
	# Through the parser of PowerShell: only real commands and assignments count, not a word in a comment or a text.
	$transcript = New-Object System.Collections.Generic.List[string]
	$verbose = New-Object System.Collections.Generic.List[string]
	foreach ($file in $installed) {
		$tokens = $null; $parseErrors = $null
		$ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
		$commands = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Start-Transcript' }, $true))
		if ($commands.Count -gt 0) { $transcript.Add($file.Name) }
		if ($file.Name -eq 'SelfXLog.ps1') { continue }
		$assignments = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and $node.Left.VariablePath.UserPath -match '^(global:|script:|local:)?VerbosePreference$' }, $true))
		$setVariable = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -in 'Set-Variable', 'New-Variable' -and $node.Extent.Text -match 'VerbosePreference' }, $true))
		if ($assignments.Count + $setVariable.Count -gt 0) { $verbose.Add($file.Name) }
	}
	Assert-True ($transcript.Count -eq 0) "no installed script uses Start-Transcript ($($transcript -join ', '))"
	Assert-True ($verbose.Count -eq 0) "no installed script sets `$VerbosePreference itself, only through Set-SelfXVerbosePreference ($($verbose -join ', '))"
	# The check itself finds both forms (a test of the test).
	$probe = [System.Management.Automation.Language.Parser]::ParseInput("Start-Transcript -Path x`n`$VerbosePreference = 'Continue'", [ref]$null, [ref]$null)
	Assert-True (@($probe.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Start-Transcript' }, $true)).Count -eq 1 -and @($probe.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left.VariablePath.UserPath -eq 'VerbosePreference' }, $true)).Count -eq 1) 'the static check finds Start-Transcript and an assignment of $VerbosePreference'
	$logText = [IO.File]::ReadAllText((Join-Path $sources 'SelfXLog.ps1'))
	Assert-True ($logText -match "if \(\`$system\) \{ \`$debug = \(\[Environment\]::GetEnvironmentVariable\('SELFX_DEBUG', 'Process'\) -ceq '1'\) \}") 'SelfXLog.ps1 reads SELFX_DEBUG only for the machine folder and only the exact value 1'

	# 7. The window: the switch writes only HKCU, has a name for screen readers and its texts.
	$gui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
	$guiStart = $gui.IndexOf('Function Set-SelfXUserVerbose')
	$guiEnd = $gui.IndexOf('Function Show-SelfXSettingsDialog')
	$guiPart = if ($guiStart -ge 0 -and $guiEnd -gt $guiStart) { $gui.Substring($guiStart, $guiEnd - $guiStart) } else { '' }
	Assert-True ($guiPart.Length -gt 0) 'the window has Set-SelfXUserVerbose and Update-SelfXVerboseHint'
	Assert-True ($guiPart -notmatch '(?i)HKLM|LocalMachine|Diagnostics|Logs\\Runs|Invoke-SelfXService|Send-SelfX|pipe') 'the user switch never writes HKLM, the diagnostics key, Logs\Runs or a pipe request'
	Assert-True ($guiPart.Contains('Set-SelfXUserSetting $Script:SelfXUserVerboseValue $Until') -and $guiPart.Contains('Remove-SelfXUserSetting $Script:SelfXUserVerboseValue')) 'the user switch writes and removes only VerboseLogUntilUtc in HKCU\Software\SelfX'
	Assert-True ($gui.Contains('<CheckBox Name="VerboseSwitch" Style="{StaticResource Switch}" AutomationProperties.Name="{Binding Text, ElementName=VerboseLabel}">')) 'the switch has a name for screen readers (its visible text, A7)'
	Assert-True ($gui -notmatch 'Show_Verbose_Setting|TerminalServer[^\r\n]*VerbosePanel') 'the switch is offered on clients and terminal servers alike'
	$languages = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
	Assert-True ($languages.Count -eq 24) "24 language files ($($languages.Count))"
	foreach ($file in $languages) {
		[xml]$xml = [IO.File]::ReadAllText($file.FullName)
		foreach ($key in 'Settings_Verbose_Text', 'Settings_Verbose_Hint', 'Settings_Verbose_Until') {
			$node = $xml.SelectSingleNode("//$key")
			Assert-True ($null -ne $node -and $node.InnerText.Trim().Length -gt 0) "$($file.Name) has the text $key"
		}
		$until = $xml.SelectSingleNode('//Settings_Verbose_Until')
		Assert-True ($null -ne $until -and $until.InnerText.Contains('{0}')) "$($file.Name): Settings_Verbose_Until keeps the placeholder {0}"
		$hint = $xml.SelectSingleNode('//Settings_Verbose_Hint')
		Assert-True ($null -ne $hint -and $hint.InnerText -match '24|۲۴|২৪') "$($file.Name): the hint names the 24 hours"
	}
	# Form of address (C6): German informal, Polish informal, French, Spanish, Italian, Russian and Turkish polite.
	$address = @{ 'de.xml' = '\b(deine|dein|dich)\b'; 'fr.xml' = '\bvos?\b'; 'es.xml' = '\bsu(s)?\b'; 'it.xml' = '\bSuo|\bSuoi\b|\bLe\b'; 'ru.xml' = 'ваш'; 'tr.xml' = 'nız|niz'; 'pl.xml' = 'Twoich|Twój|Cię' }
	foreach ($name in $address.Keys) {
		[xml]$xml = [IO.File]::ReadAllText((Join-Path $sources "Languages\$name"))
		Assert-True ($xml.SelectSingleNode('//Settings_Verbose_Hint').InnerText -cmatch $address[$name]) "$name uses the form of address of C6 in the hint"
	}

	# 8. Lines of the level Debug of the requests to the service (SelfXServiceClient.ps1): only with the switch on, only fixed words and
	#    checked values.
	. (Join-Path $sources 'SelfXServiceClient.ps1')
	Set-UserSwitch $null
	Initialize-SelfXLog -Component 'DebugClient' -DataRoot $root -ConfigPath $noConfig -Mode User
	$before = (Get-LogText).Length
	Write-SelfXServiceDebug -Request 'PING' -Response 'PONG 1.3.0' -Milliseconds 5
	Assert-True ((Get-LogText).Length -eq $before) 'request lines: nothing while the switch is off'
	Set-UserSwitch ($now.AddHours(1).ToString($format, [Globalization.CultureInfo]::InvariantCulture))
	Initialize-SelfXLog -Component 'DebugClient' -DataRoot $root -ConfigPath $noConfig -Mode User
	$appId = [guid]::NewGuid().ToString()
	$secret = 'SECRET' + [guid]::NewGuid().ToString('N')
	$healthName = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($secret))
	$requests = @(
		@{ Request = 'PING'; Response = 'PONG 1.3.0'; Failure = ''; Expected = 'Service request PING: answer PONG (5 ms).' }
		@{ Request = 'RUN SelfX_Device_SyncTime.ps1'; Response = 'DONE 3 7F3AK2QM'; Failure = ''; Expected = 'Service request RUN SelfX_Device_SyncTime.ps1: answer DONE 3 (5 ms).' }
		@{ Request = 'RUN ..\x.ps1'; Response = 'ERROR Invalid script'; Failure = ''; Expected = 'Service request RUN: answer ERROR (5 ms).' }
		@{ Request = "HEALTH Disk $healthName"; Response = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('{"x":"' + $secret + '"}')); Failure = ''; Expected = 'Service request HEALTH: answer HEALTH (5 ms).' }
		@{ Request = "APPRETRY $appId"; Response = 'ERROR Unknown app'; Failure = ''; Expected = 'Service request APPRETRY: answer ERROR Unknown app (5 ms).' }
		@{ Request = 'STATUS'; Response = 'UNAVAILABLE TerminalServer'; Failure = ''; Expected = 'Service request STATUS: answer UNAVAILABLE (5 ms).' }
		@{ Request = "FOO $secret"; Response = "$secret text"; Failure = ''; Expected = 'Service request other: answer other (5 ms).' }
		@{ Request = 'STATUS'; Response = $null; Failure = 'TimeoutException'; Expected = 'Service request STATUS: answer none, TimeoutException (5 ms).' }
		@{ Request = 'PING'; Response = $null; Failure = ''; Expected = 'Service request PING: answer none (5 ms).' }
	)
	foreach ($case in $requests) {
		Write-SelfXServiceDebug -Request $case.Request -Response $case.Response -Failure $case.Failure -Milliseconds 5
		$clientLog = Get-LogText
		Assert-True ($clientLog.Contains('| Debug   |') -and $clientLog.Contains($case.Expected)) "request line: $($case.Expected)"
	}
	$clientLog = Get-LogText
	Assert-True ((-not $clientLog.Contains($secret)) -and (-not $clientLog.Contains($healthName)) -and (-not $clientLog.Contains($appId))) 'request lines: no value of HEALTH, no app ID, no text of an answer or a request'
	Set-UserSwitch $null
	$clientText = [IO.File]::ReadAllText((Join-Path $sources 'SelfXServiceClient.ps1'))
	Assert-True ($clientText -match '(?s)finally \{\s*\$pipe\.Dispose\(\)\s*Write-SelfXServiceDebug -Request \$Request -Response \$response -Failure \$failure -Milliseconds \$watch\.ElapsedMilliseconds') 'Invoke-SelfXServiceRequest writes the line for every request, also a failed one'
	Assert-True ($gui.Contains('Write-SelfXLog "Page: $Shown -> $Name." Debug')) 'the window writes the change of a page at the level Debug'
	Assert-True ($gui.Contains("Write-SelfXLog (""Action '{0}': answer {1}, exit code {2}, phase {3} -> {4}, {5}."" -f ")) 'the window writes the answer of an action at the level Debug'

	# 9. A runspace like those of the window and the status icon (logger and client as text, no log of its own) writes into the user log
	#    that this process shared; a log of the machine folder is never shared.
	Set-UserSwitch ($now.AddHours(1).ToString($format, [Globalization.CultureInfo]::InvariantCulture))
	[AppDomain]::CurrentDomain.SetData('SelfX.UserLogState', $null)
	Initialize-SelfXLog -Component 'DebugShared' -DataRoot $root -ConfigPath $noConfig -Mode System
	Assert-True ($null -eq [AppDomain]::CurrentDomain.GetData('SelfX.UserLogState')) 'a log of the machine folder is not shared in the process'
	Initialize-SelfXLog -Component 'DebugShared' -DataRoot $root -ConfigPath $noConfig -Mode User
	Assert-True ([object]::ReferenceEquals([AppDomain]::CurrentDomain.GetData('SelfX.UserLogState'), $Script:SelfXLogState)) 'a user log is shared in the process'
	$jobScript = [IO.File]::ReadAllText((Join-Path $sources 'SelfXLog.ps1')) + "`r`n" + [IO.File]::ReadAllText((Join-Path $sources 'SelfXServiceClient.ps1'))
	$runspace = [runspacefactory]::CreateRunspace()
	$runspace.Open()
	try {
		$shell = [powershell]::Create()
		$shell.Runspace = $runspace
		# The switch of the test key also counts in the runspace (the default key of the user is never read).
		[void]$shell.AddScript($jobScript).AddStatement().AddScript("`$Script:SelfXUserVerboseKey = '$testKey'; Write-SelfXServiceDebug -Request 'STATUS' -Response 'STATUS OK' -Milliseconds 7")
		[void]$shell.Invoke()
		Assert-True ($shell.Streams.Error.Count -eq 0) "the runspace runs without an error ($(@($shell.Streams.Error) -join '; '))"
		$shell.Dispose()
	}
	finally { $runspace.Dispose() }
	Assert-True ((Get-LogText).Contains('Service request STATUS: answer STATUS (7 ms).')) 'a runspace without a log of its own writes its request line into the shared user log'
	$windowText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
	$trayText = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
	Assert-True ($windowText -match '\$Global:SelfXClient_Script = \(Get-Content -LiteralPath "\$Current_Folder\\SelfXPolicy\.ps1" -Raw\) \+ "`r`n" \+ \(Get-Content -LiteralPath "\$Current_Folder\\SelfXLog\.ps1" -Raw\) \+') 'the runspaces of the window get the policy (R4) and the logger'
	Assert-True ($trayText -match "\`$Global:Tray_Job_Script = \(Get-Content -LiteralPath \(Join-Path \`$Global:Tray_Folder 'SelfXPolicy\.ps1'\) -Raw\) \+ `"``r``n`" \+ \(Get-Content -LiteralPath \(Join-Path \`$Global:Tray_Folder 'SelfXLog\.ps1'\) -Raw\) \+") 'the runspaces of the status icon get the policy (R4) and the logger'
	Set-UserSwitch $null
	[AppDomain]::CurrentDomain.SetData('SelfX.UserLogState', $null)
}
finally {
	foreach ($name in $saved.Keys) {
		if ($null -eq $saved[$name]) { Remove-Item "Env:\$name" -ErrorAction SilentlyContinue } else { Set-Item "Env:\$name" -Value $saved[$name] }
	}
	$Script:SelfXLogState = $null
	try { Remove-Item -LiteralPath $testKey -Recurse -Force -ErrorAction SilentlyContinue } catch { }
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
