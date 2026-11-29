<#
.SYNOPSIS
    Tests Sources\AssistHelper.ps1 (Invoke-SelfXAssistHelper): the check of SelfX.Assist.exe before the start, the fixed argument
    list, the limits of input and output, the time limit and the exit codes.

.DESCRIPTION
    The helper is never started. Start-SelfXAssistProcess is replaced by a function of this test that records the start data and
    starts a small stand-in in PowerShell 7 instead (reads stdin, writes a given answer, ends with a given exit code or waits).
    The install folder is a temporary folder with a stand-in file and its own SelfX.Code.json. Nothing on the device is changed and
    nothing is sent. Runs in PowerShell 7 (the window of SelfX runs there).

.NOTES
    Name    : Test-AssistHelper.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.0
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (step 28c).
    3.1.0    2026-11-29  fubu2k               The program file cannot be changed while the helper runs and is released after it ended; variables of the
                                              .NET runtime are removed from the environment of the helper (any case), DOTNET_EnableDiagnostics=0
                                              is set, others are kept; the stand-in runs with the cleaned environment.
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
function Get-ErrorText([scriptblock]$Code) {
	try { & $Code | Out-Null; return '' } catch { return "$($_.Exception.Message)" }
}

. (Join-Path $PSScriptRoot 'Sources\AssistHelper.ps1')

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXAssistHelperTest_' + [guid]::NewGuid().ToString('N'))
$app = Join-Path $root 'App'
$assist = Join-Path $app 'Assist'
$exe = Join-Path $assist 'SelfX.Assist.exe'
$pwsh = (Get-Process -Id $PID).Path
$payload = '{"arguments":{"schemaVersion":1}}'

function Write-List([hashtable]$Files, [string]$Version = '1') {
	$list = [ordered]@{ ManifestVersion = $Version; Version = '3.1.0'; Files = $Files }
	[IO.File]::WriteAllText((Join-Path $app 'SelfX.Code.json'), ($list | ConvertTo-Json -Depth 4))
}
function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Reset-Install {
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
	New-Item -ItemType Directory -Path $assist -Force | Out-Null
	[IO.File]::WriteAllBytes($exe, [byte[]](77, 90, 1, 2, 3))
	Write-List @{ 'Assist/SelfX.Assist.exe' = (Get-Hash $exe) }
}
# Can the file be opened for writing now? Used while the stand-in runs (the helper holds the program file open).
function Test-Replaceable([string]$Path) {
	try { $s = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite); $s.Dispose(); return $true }
	catch [System.IO.IOException], [System.UnauthorizedAccessException] { return $false }
}

# Stand-in of the process start: records the start data and runs a PowerShell 7 script with the same redirection.
$script:started = New-Object System.Collections.Generic.List[object]
$script:behaviour = @{ Exit = 0; Output = '{"schemaVersion":1}'; Sleep = 0; Echo = $false }
function Start-SelfXAssistProcess {
	param([Parameter(Mandatory = $true)][System.Diagnostics.ProcessStartInfo]$StartInfo)
	$script:started.Add([pscustomobject]@{
			FileName = $StartInfo.FileName; Arguments = @($StartInfo.ArgumentList); UseShellExecute = $StartInfo.UseShellExecute
			CreateNoWindow = $StartInfo.CreateNoWindow; WorkingDirectory = $StartInfo.WorkingDirectory; RawArguments = $StartInfo.Arguments
			ProgramReplaceable = (Test-Replaceable $exe); EnvironmentNames = @($StartInfo.Environment.Keys)
			EnableDiagnostics = $StartInfo.Environment['DOTNET_EnableDiagnostics']
		})
	$b = $script:behaviour
	$outFile = Join-Path $root 'answer.txt'
	[IO.File]::WriteAllText($outFile, [string]$b.Output, [Text.UTF8Encoding]::new($false))
	# The stand-in reads stdin as bytes (the console encoding must not change them).
	$script = '$ms = [IO.MemoryStream]::new(); [Console]::OpenStandardInput().CopyTo($ms); ' +
		$(if ($b.Echo) { "[IO.File]::WriteAllBytes('$((Join-Path $root 'stdin.txt'))', `$ms.ToArray()); " } else { '' }) +
		$(if ($b.Sleep -gt 0) { "Start-Sleep -Seconds $($b.Sleep); " } else { '' }) +
		"`$o = [Console]::OpenStandardOutput(); `$bytes = [IO.File]::ReadAllBytes('$outFile'); `$o.Write(`$bytes, 0, `$bytes.Length); `$o.Flush(); exit $($b.Exit)"
	$info = [System.Diagnostics.ProcessStartInfo]::new($pwsh)
	foreach ($a in @('-NoProfile', '-NonInteractive', '-Command', $script)) { $info.ArgumentList.Add($a) }
	# The stand-in gets the same (cleaned) environment as the real start would.
	$info.Environment.Clear(); foreach ($key in @($StartInfo.Environment.Keys)) { $info.Environment[$key] = $StartInfo.Environment[$key] }
	$info.UseShellExecute = $false; $info.CreateNoWindow = $true
	$info.RedirectStandardInput = $true; $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
	$info.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
	return [System.Diagnostics.Process]::Start($info)
}

try {
	# --- the check of the program file -------------------------------------------------------------------------------
	Reset-Install
	$result = Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal $result.ExitCode 0 'start: checked file, exit code 0'
	Assert-Equal $result.Result.schemaVersion 1 'start: answer parsed'
	$s = $script:started[-1]
	Assert-Equal $s.FileName ([IO.Path]::GetFullPath($exe)) 'start: full path of App\Assist\SelfX.Assist.exe'
	Assert-Equal ($s.Arguments -join ' ') 'analyze' 'start: only the verb as argument'
	Assert-Equal $s.RawArguments '' 'start: no argument string (argument list only)'
	Assert-Equal $s.UseShellExecute $false 'start: no shell'
	Assert-Equal $s.CreateNoWindow $true 'start: no window'
	Assert-Equal $s.WorkingDirectory ([IO.Path]::GetFullPath($assist)) 'start: working folder is the folder of the program'
	Assert-Equal $s.ProgramReplaceable $false 'start: SelfX.Assist.exe cannot be changed while the helper runs'
	Assert-Equal (Test-Replaceable $exe) $true 'start: SelfX.Assist.exe is released after the helper ended'

	$before = $script:started.Count
	Reset-Install; [IO.File]::WriteAllBytes($exe, [byte[]](1))
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'does not match') $true 'check: changed program is refused'
	Reset-Install; Remove-Item -LiteralPath $exe
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'missing') $true 'check: missing program is refused'
	Reset-Install; [IO.File]::WriteAllText((Join-Path $assist 'version.dll'), 'x')
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'not expected') $true 'check: additional file next to the program (DLL sideloading) is refused'
	Reset-Install; New-Item -ItemType Directory -Path (Join-Path $assist 'sub') | Out-Null
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'is a folder') $true 'check: folder next to the program is refused'
	Reset-Install; Write-List @{ 'Native/SelfXNative.dll' = ('A' * 64) }
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'not listed') $true 'check: program not in SelfX.Code.json is refused'
	Reset-Install; Write-List @{ 'Assist/SelfX.Assist.exe' = 'ABC' }
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'invalid hash') $true 'check: invalid hash in the list is refused'
	Reset-Install; Write-List @{ 'Assist/SelfX.Assist.exe' = (Get-Hash $exe) } '2'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'unknown format') $true 'check: unknown list format is refused'
	Reset-Install; Remove-Item -LiteralPath (Join-Path $app 'SelfX.Code.json')
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'SelfX.Code.json is missing') $true 'check: missing list is refused'
	Reset-Install; [IO.File]::WriteAllText((Join-Path $app 'SelfX.Code.json'), '{ not json')
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'not valid JSON') $true 'check: broken list is refused'
	# A junction in place of the folder Assist (needs no administrator rights).
	Reset-Install
	$target = Join-Path $root 'elsewhere'
	New-Item -ItemType Directory -Path $target | Out-Null
	Move-Item -LiteralPath $exe -Destination (Join-Path $target 'SelfX.Assist.exe')
	Remove-Item -LiteralPath $assist
	New-Item -ItemType Junction -Path $assist -Target $target | Out-Null
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app }) -match 'is a link') $true 'check: the folder Assist as a junction is refused'
	Assert-Equal $script:started.Count $before 'check: nothing was started after a failed check'

	# --- environment: no variables of the .NET runtime -----------------------------------------------------------------------
	$runtimeVariables = @('DOTNET_STARTUP_HOOKS', 'dotnet_gcName', 'COMPlus_GCName', 'CORECLR_ENABLE_PROFILING', 'CORECLR_PROFILER_PATH_64')
	try {
		# A path in the own temporary folder that does not exist (never a folder that other users can write).
		$noFile = Join-Path $root 'missing-hook.dll'
		foreach ($name in $runtimeVariables) { [Environment]::SetEnvironmentVariable($name, $noFile, 'Process') }
		[Environment]::SetEnvironmentVariable('SELFX_TEST_KEEP', '1', 'Process')
		Reset-Install
		$envResult = Invoke-SelfXAssistHelper -Verb schema -PayloadJson '{}' -InstallFolder $app -TimeoutSeconds 30
		Assert-Equal $envResult.ExitCode 0 'environment: the stand-in with the cleaned environment runs (no hook of the test is loaded)'
		$names = @($script:started[-1].EnvironmentNames)
		Assert-Equal ((@($names | Where-Object { $_ -match '^(DOTNET_|COMPlus_|CORECLR_)' }) | Sort-Object) -join ',') 'DOTNET_EnableDiagnostics' 'environment: no DOTNET_, COMPlus_ or CORECLR_ variable of the window reaches the helper (any case), only DOTNET_EnableDiagnostics'
		Assert-Equal $script:started[-1].EnableDiagnostics '0' 'environment: diagnostics of the runtime are switched off for the helper'
		Assert-Equal ($names -contains 'SELFX_TEST_KEEP') $true 'environment: other variables of the window are kept'
		Assert-Equal ([Environment]::GetEnvironmentVariable('DOTNET_STARTUP_HOOKS', 'Process')) $noFile 'environment: the environment of the window itself is not changed'
	}
	finally {
		foreach ($name in $runtimeVariables + 'SELFX_TEST_KEEP') { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
	}

	# --- arguments ---------------------------------------------------------------------------------------------------------
	Reset-Install
	$null = Invoke-SelfXAssistHelper -Verb schema -PayloadJson '{}' -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal ($script:started[-1].Arguments -join ' ') 'schema' 'arguments: schema'
	$null = Invoke-SelfXAssistHelper -Verb outcome -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal ($script:started[-1].Arguments -join ' ') 'outcome' 'arguments: outcome'
	$null = Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -ParentWindow 132456 -TimeoutSeconds 30
	Assert-Equal ($script:started[-1].Arguments -join '|') 'analyze|--parent-window|132456' 'arguments: window handle only as a number after the fixed switch'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb 'analyze --url x' -PayloadJson $payload -InstallFolder $app }) -ne '') $true 'arguments: another verb is refused'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb run -PayloadJson $payload -InstallFolder $app }) -ne '') $true 'arguments: unknown verb is refused'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -ParentWindow -1 }) -ne '') $true 'arguments: negative window handle is refused'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -ParentWindow 'abc' }) -ne '') $true 'arguments: window handle with letters is refused'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 5 }) -ne '') $true 'arguments: time limit below 10 seconds is refused'
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 301 }) -ne '') $true 'arguments: time limit above 300 seconds is refused'
	$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\AssistHelper.ps1'))
	Assert-Equal ($text -match 'Add-Type|LoadFrom|Assembly\]::Load|Invoke-Expression|\.Arguments\s*=') $false 'source: no Add-Type, no loaded assembly, no argument string'

	# --- input and output --------------------------------------------------------------------------------------------------
	$before = $script:started.Count
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson ('{"x":"' + ('a' * 17000) + '"}') -InstallFolder $app }) -match 'permitted size') $true 'input: more than 16 KB is refused before the start'
	Assert-Equal $script:started.Count $before 'input: nothing was started'
	$script:behaviour = @{ Exit = 0; Output = '{"schemaVersion":1}'; Sleep = 0; Echo = $true }
	$utf8 = '{"arguments":{"problem":{"description":"Teams lädt nicht – Ärger"}}}'
	$null = Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $utf8 -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $root 'stdin.txt'), [Text.UTF8Encoding]::new($false))) $utf8 'input: payload reaches stdin as UTF-8 without change'
	$script:behaviour = @{ Exit = 0; Output = ('{"x":"' + ('a' * 33000) + '"}'); Sleep = 0; Echo = $false }
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 30 }) -match 'output exceeds') $true 'output: more than 32 KB is refused'
	$script:behaviour = @{ Exit = 0; Output = 'not json'; Sleep = 0; Echo = $false }
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 30 }) -match 'no valid JSON') $true 'output: invalid JSON with exit 0 is refused'
	$script:behaviour = @{ Exit = 0; Output = '["windows","network"]'; Sleep = 0; Echo = $false }
	$blocks = Invoke-SelfXAssistHelper -Verb schema -PayloadJson '{}' -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal (@($blocks.Result) -join ',') 'windows,network' 'output: the list of schema stays a list'
	$script:behaviour = @{ Exit = 0; Output = '["network"]'; Sleep = 0; Echo = $false }
	$one = Invoke-SelfXAssistHelper -Verb schema -PayloadJson '{}' -InstallFolder $app -TimeoutSeconds 30
	Assert-Equal (@($one.Result).Count) 1 'output: a list with one block stays a list'

	# --- exit codes --------------------------------------------------------------------------------------------------
	foreach ($code in 10, 11, 20, 21, 30, 31, 32, 40, 50, 60) {
		$script:behaviour = @{ Exit = $code; Output = '{"ignored":true}'; Sleep = 0; Echo = $false }
		$r = Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 30
		Assert-Equal $r.ExitCode $code "exit code $code is handed on"
		Assert-Equal ($null -eq $r.Result) $true "exit code ${code}: no answer is used"
	}

	# --- time limit ------------------------------------------------------------------------------------------------------
	$script:behaviour = @{ Exit = 0; Output = '{}'; Sleep = 30; Echo = $false }
	$watch = [Diagnostics.Stopwatch]::StartNew()
	Assert-Equal ((Get-ErrorText { Invoke-SelfXAssistHelper -Verb analyze -PayloadJson $payload -InstallFolder $app -TimeoutSeconds 10 }) -match 'did not respond in time') $true 'time limit: a helper that hangs is ended'
	Assert-Equal ($watch.Elapsed.TotalSeconds -lt 25) $true 'time limit: the call returns after the limit'
}
finally {
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }
	Write-Host "Test-AssistHelper: $($script:errors.Count) of $script:checks checks failed." -ForegroundColor Red
	exit 1
}
Write-Host "Test-AssistHelper: all $script:checks checks passed." -ForegroundColor Green
exit 0
