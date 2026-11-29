<#
.SYNOPSIS
    Starts SelfX.Assist.exe, the MCP client of the on-premises AI interface, with a fixed verb and returns its exit code and answer.

.DESCRIPTION
    Dot-sourced by Self_X.ps1 (user context, own session). Defines functions only; nothing is started when the file is loaded.

    The window never talks to the AI gateway itself and never loads the MCP SDK or a sign-in library: Invoke-SelfXAssistHelper
    starts App\Assist\SelfX.Assist.exe with the full path, without a window (CreateNoWindow) and with an argument list of a fixed
    verb (analyze, outcome, schema) and, only for the sign-in after a click, "--parent-window <number>". Address, host and way of
    signing in are read by the helper itself from the protected configuration folder; nothing of it is passed by the window.

    Before the start, the SHA256 of Assist\SelfX.Assist.exe is compared with SelfX.Code.json of the install folder (same check as
    SelfXNative.ps1): a changed, missing or additional file, a link or an invalid list means nothing is started. The checked file
    stays open (read sharing only) until the helper has ended, so it cannot be replaced between the check and the start, nor while
    the helper runs. Variables of the .NET runtime (DOTNET_*, COMPlus_*, CORECLR_*) are removed from the environment of the
    helper: they are read before Main and could load startup hooks, a profiler or another GC library into it.

    Limits: payload at most 16 KB (UTF-8, stdin), answer at most 32 KB (stdout), time limit 10 to 300 seconds (the process and its
    children are ended when it is reached). Exit codes of the helper: docs\Configuration.md, section "On-premises AI interface".

.NOTES
    Name    : AssistHelper.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1; also loaded by Test-AssistHelper.ps1)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (step 28c): Invoke-SelfXAssistHelper with the check of the program file.
    3.1.0    2026-11-29  fubu2k               Writing the input counts into the time limit (a helper that does not read is ended).
    3.1.0    2026-11-29  fubu2k               The checked program file stays open with read sharing until the helper has ended (not only during the start);
                                              variables of the .NET runtime (DOTNET_*, COMPlus_*, CORECLR_*) are removed from the environment of the helper.
#>

$Script:SelfXAssistMaxInputBytes = 16384
$Script:SelfXAssistMaxOutputChars = 32768
# The files of the folder Assist, exactly these. Names in SelfX.Code.json: 'Assist/<name>'.
$Script:SelfXAssistFileNames = @('SelfX.Assist.exe')

# Prefixes of the environment variables that the .NET runtime reads before Main (startup hooks, profiler, GC library, runtime knobs).
# They are removed from the environment of the helper, whatever their case.
$Script:SelfXAssistRuntimeVariablePattern = '^(DOTNET_|COMPlus_|CORECLR_)'

# SHA256 of the files of the folder Assist from SelfX.Code.json of the install folder (hashtable name -> hash). Throws when the list
# is missing, too large, a link, invalid or does not list one of the files.
function Get-SelfXAssistExpectedHash {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$listPath = Join-Path $InstallFolder 'SelfX.Code.json'
	$list = Get-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
	if (-not $list -or $list.PSIsContainer) { throw 'SelfX.Code.json is missing.' }
	if ($list.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'SelfX.Code.json is a link.' }
	if ($list.Length -gt 1048576) { throw 'SelfX.Code.json is too large.' }
	try { $manifest = [IO.File]::ReadAllText($listPath) | ConvertFrom-Json -ErrorAction Stop }
	catch { throw 'SelfX.Code.json is not valid JSON.' }
	if (-not $manifest -or "$($manifest.ManifestVersion)" -ne '1' -or -not $manifest.Files) { throw 'SelfX.Code.json has an unknown format.' }
	$hashes = @{}
	foreach ($name in $Script:SelfXAssistFileNames) {
		$property = $manifest.Files.PSObject.Properties["Assist/$name"]
		if (-not $property) { throw "$name is not listed in SelfX.Code.json." }
		$hash = "$($property.Value)"
		if ($hash -notmatch '^[0-9A-Fa-f]{64}$') { throw "SelfX.Code.json has an invalid hash for Assist/$name." }
		$hashes[$name] = $hash.ToUpperInvariant()
	}
	return $hashes
}

# Checks the folder Assist and its file and returns it open with read sharing only: an object with Program (the stream of
# SelfX.Assist.exe) and Dispose(). The caller disposes it after the helper has ended. Throws when anything differs; then no file
# stays open.
function Open-SelfXAssistHelperFile {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$InstallFolder = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	$expected = Get-SelfXAssistExpectedHash -InstallFolder $InstallFolder
	$folderPath = Join-Path $InstallFolder 'Assist'
	$folder = Get-Item -LiteralPath $folderPath -Force -ErrorAction SilentlyContinue
	if (-not $folder -or -not $folder.PSIsContainer) { throw 'The folder Assist is missing.' }
	if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The folder Assist is a link.' }
	$entries = @(Get-ChildItem -LiteralPath $folderPath -Force)
	foreach ($entry in $entries) {
		if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Assist\$($entry.Name) is a link." }
		if ($entry.PSIsContainer) { throw "Assist\$($entry.Name) is a folder." }
		if ($Script:SelfXAssistFileNames -notcontains $entry.Name) { throw "Assist\$($entry.Name) is not expected." }
	}
	foreach ($name in $Script:SelfXAssistFileNames) {
		if (-not (@($entries | Where-Object { $_.Name -ieq $name }))) { throw "Assist\$name is missing." }
	}
	$streams = New-Object System.Collections.Generic.List[IO.FileStream]
	try {
		foreach ($name in $Script:SelfXAssistFileNames) {
			$path = Join-Path $folderPath $name
			try { $stream = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read) }
			catch {
				$cause = if ($_.Exception.InnerException) { $_.Exception.InnerException } else { $_.Exception }
				if ($cause -is [IO.IOException] -or $cause -is [UnauthorizedAccessException]) { throw "Assist\$name cannot be opened for the check ($($cause.GetType().Name))." }
				throw
			}
			$streams.Add($stream)
			$actual = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData($stream)).Replace('-', '')
			if ($actual -ne $expected[$name]) { throw "Assist\$name does not match SelfX.Code.json." }
		}
	}
	catch {
		foreach ($open in $streams) { $open.Dispose() }
		throw
	}
	$files = [pscustomobject]@{ Program = $streams[0]; Streams = $streams }
	$files | Add-Member -MemberType ScriptMethod -Name Dispose -Value { foreach ($open in $this.Streams) { $open.Dispose() } }
	return $files
}

# Starts the process. A function of its own so that Test-AssistHelper.ps1 can replace the start (the tests never start the helper).
function Start-SelfXAssistProcess {
	param([Parameter(Mandatory = $true)][System.Diagnostics.ProcessStartInfo]$StartInfo)
	return [System.Diagnostics.Process]::Start($StartInfo)
}

function Invoke-SelfXAssistHelper {
	<#
	.SYNOPSIS
	    Starts SelfX.Assist.exe with a fixed verb and returns ExitCode and Result (the parsed answer, only with exit code 0).
	.PARAMETER Verb
	    analyze, outcome or schema.
	.PARAMETER PayloadJson
	    The JSON object for stdin (see SelfXAssist.cs); at most 16 KB as UTF-8. For schema an empty object.
	.PARAMETER InstallFolder
	    The code folder of SelfX (App); the program is App\Assist\SelfX.Assist.exe.
	.PARAMETER ParentWindow
	    Window handle of the dialog. Only after a click on "Sign in": the helper then signs in with Entra ID and anchors the window of
	    Windows to this window. 0 = silent sign-in only.
	.PARAMETER TimeoutSeconds
	    Time limit of the whole call (the sign-in on click needs a longer one).
	#>
	[CmdletBinding()]
	[OutputType([pscustomobject])]
	param(
		[Parameter(Mandatory = $true)][ValidateSet('analyze', 'outcome', 'schema')][string]$Verb,
		[Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$PayloadJson,
		[Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$InstallFolder,
		[Parameter()][ValidateRange(0, [long]::MaxValue)][long]$ParentWindow = 0,
		[Parameter()][ValidateRange(10, 300)][int]$TimeoutSeconds = 60
	)
	$payloadBytes = [System.Text.UTF8Encoding]::new($false).GetBytes($PayloadJson)
	if ($payloadBytes.Length -gt $Script:SelfXAssistMaxInputBytes) { throw [System.ArgumentException]::new('The payload exceeds the permitted size.') }

	# The file stays open with read sharing until the helper has ended: it cannot be replaced between the check and the start, nor
	# while the helper runs.
	$files = Open-SelfXAssistHelperFile -InstallFolder $InstallFolder
	try {
		$startInfo = [System.Diagnostics.ProcessStartInfo]::new()
		$startInfo.FileName = $files.Program.Name
		$startInfo.UseShellExecute = $false
		$startInfo.CreateNoWindow = $true
		$startInfo.RedirectStandardInput = $true
		$startInfo.RedirectStandardOutput = $true
		$startInfo.RedirectStandardError = $true
		$startInfo.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
		$startInfo.WorkingDirectory = Split-Path -Path $files.Program.Name -Parent
		# The runtime reads these variables before Main: a value the user set (for example in HKCU\Environment) must not load code into
		# the helper (startup hook, profiler, GC library). The rest of the environment of the window is kept.
		foreach ($name in @($startInfo.Environment.Keys)) {
			if ($name -match $Script:SelfXAssistRuntimeVariablePattern) { [void]$startInfo.Environment.Remove($name) }
		}
		# Only the fixed verb and, after a click, the switch with the handle as an invariant number: no text of the user.
		$startInfo.ArgumentList.Add($Verb)
		if ($ParentWindow -gt 0) {
			$startInfo.ArgumentList.Add('--parent-window')
			$startInfo.ArgumentList.Add($ParentWindow.ToString([System.Globalization.CultureInfo]::InvariantCulture))
		}
		$process = Start-SelfXAssistProcess -StartInfo $startInfo
		if ($null -eq $process) { throw [System.InvalidOperationException]::new('The assistance helper could not be started.') }
		try {
			$stdoutTask = $process.StandardOutput.ReadToEndAsync()
			$stderrTask = $process.StandardError.ReadToEndAsync()
			# One time limit for the whole call: writing the input counts too (a helper that does not read must not block the window).
			$watch = [System.Diagnostics.Stopwatch]::StartNew()
			$limitMs = $TimeoutSeconds * 1000
			$timedOut = $false
			try {
				$writeTask = $process.StandardInput.BaseStream.WriteAsync($payloadBytes, 0, $payloadBytes.Length)
				try {
					if ($writeTask.Wait($limitMs)) { $process.StandardInput.BaseStream.Flush() }
					else { $timedOut = $true }
				}
				catch [System.AggregateException], [System.IO.IOException] {
					# The helper ended before it read the input (for example invalid arguments): its exit code tells why.
					Write-Verbose 'The assistance helper did not read the whole input.'
				}
			}
			finally {
				if (-not $timedOut) {
					try { $process.StandardInput.Close() } catch [System.IO.IOException] { Write-Verbose 'The input of the assistance helper was already closed.' }
				}
			}

			$remainingMs = [int][Math]::Max(0, $limitMs - $watch.ElapsedMilliseconds)
			if ($timedOut -or -not $process.WaitForExit($remainingMs)) {
				try { $process.Kill($true) } catch [System.InvalidOperationException] { Write-Verbose 'The assistance helper had already ended.' }
				throw [System.TimeoutException]::new('The assistance helper did not respond in time.')
			}
			$process.WaitForExit()
			$null = $stderrTask.Wait(2000)
			$stdout = $stdoutTask.Result
			if ($stdout.Length -gt $Script:SelfXAssistMaxOutputChars) { throw [System.IO.InvalidDataException]::new('The assistance helper output exceeds the permitted size.') }

			$exitCode = $process.ExitCode
			$result = $null
			if ($exitCode -eq 0) {
				try { $result = ConvertFrom-Json -InputObject $stdout -ErrorAction Stop -NoEnumerate }
				catch { throw [System.IO.InvalidDataException]::new('The assistance helper returned no valid JSON.') }
			}
			return [pscustomobject]@{ ExitCode = $exitCode; Result = $result }
		}
		finally {
			$process.Dispose()
		}
	}
	finally {
		# After the end of the helper (or a failed start) the files are released.
		$files.Dispose()
	}
}
