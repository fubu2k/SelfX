<#
.SYNOPSIS
    Tests how SelfX Service finds, checks and probes the .NET 10 runtime of the device, and that the programs bring none.

.DESCRIPTION
    Install.ps1, Uninstall.ps1: the functions of the block SELFX-RUNTIME (the same text in both) with .NET folders that this test builds below %TEMP%:
    no runtime, only 8, 9 or 11, only a preview, too old, several patches (10.0.10 is newer than 10.0.9), empty and broken version folders, another
    registered place, the 32-bit view of the registry (test key below HKCU), ARM64, a link, a folder and a file that users may change, an owner
    that is not trusted, rights that cannot be read. The probe with stand-ins (cmd.exe): wrong exit code, no marker, another version, no answer. The variables
    DOTNET_*, CORECLR_* and COMPlus_* reach neither the probe nor the helper and are set again afterwards.
    Detection.ps1: the same folders give the same answer. Order of the calls in the three scripts. The minimum version is the same everywhere.
    tools\SelfXBundle.Common.ps1: a program with a runtime, another minimum version, with startup hooks or with another file is refused.
    With Bin (SELFX_REQUIRE_BIN=1: required) also the built programs: content, probe with the runtime of this PC, variables without effect.
    Windows PowerShell 5.1 and PowerShell 7, no administrator rights; works only below %TEMP% and in a test key below HKCU.

.NOTES
    Name    : Test-DotNetRuntime.ps1
    Package : SelfX Service
    Context : Developer PC / CI (any user)
    Version : 1.0.0
    Exit code: 0 = all tests passed, 1 = at least one failed

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-12-09  fubu2k               First version
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -cne "$Expected") { $script:errors.Add("$Message (expected '$Expected', got '$Actual')") }
}
function Assert-Match($Actual, $Pattern, $Message) {
	$script:checks++
	if ("$Actual" -notmatch $Pattern) { $script:errors.Add("$Message (got '$Actual')") }
}

$repository = Split-Path -Parent $PSScriptRoot
$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
$uninstallText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
$detectionText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Detection.ps1'))

# --- One text in both scripts, one minimum version everywhere ---
$blockPattern = '(?s)# SELFX-RUNTIME-BEGIN.*?# SELFX-RUNTIME-END'
$block = [regex]::Match($installText, $blockPattern).Value
Assert-Equal ($block.Length -gt 1000) $true 'Install.ps1 has the block SELFX-RUNTIME'
Assert-Equal ([regex]::Match($uninstallText, $blockPattern).Value.Replace("`r`n", "`n") -ceq $block.Replace("`r`n", "`n")) $true 'Uninstall.ps1 has the same block'
. ([scriptblock]::Create($block))
$ast = [Management.Automation.Language.Parser]::ParseInput($detectionText, [ref]$null, [ref]$null)
$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXDetectionRuntime' }, $true)
. ([scriptblock]::Create($definition.Extent.Text))
. (Join-Path $repository 'tools\SelfXBundle.Common.ps1')
$minimum = Get-SelfXMinimumRuntime -ProjectsFolder (Join-Path $PSScriptRoot 'Service\Projects')
Assert-Equal $script:SelfXMinimumRuntime $minimum 'Install.ps1 and the build have the same minimum version'
Assert-Equal ([regex]::Match($detectionText, "(?m)^\`$MinimumRuntime = '([^']+)'").Groups[1].Value) $minimum 'Detection.ps1 has the same minimum version'
Assert-Equal ([regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SelfXRuntime.cs')), 'MinimumVersion = "([^"]+)"').Groups[1].Value) $minimum 'The service has the same minimum version'
Assert-Equal ([regex]::Match([IO.File]::ReadAllText((Join-Path $repository 'tools\SelfXRelease.Common.ps1')), "SelfXReleaseMinimumRuntime = '([^']+)'").Groups[1].Value) $minimum 'The release notes name the same minimum version'
foreach ($doc in 'docs\Installation.md', 'docs\de\Installation.md') {
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $repository $doc)).Contains("$minimum")) $true "$doc names the minimum version"
}

# --- Project files ---
foreach ($project in 'SelfXService', 'SelfXLauncher') {
	[xml]$xml = [IO.File]::ReadAllText((Join-Path $PSScriptRoot "Service\Projects\$project\$project.csproj"))
	$values = @{}
	foreach ($node in $xml.SelectNodes('/Project/PropertyGroup/*')) { $values[$node.LocalName] = $node.InnerText }
	foreach ($pair in @(@('SelfContained', 'false'), @('PublishSingleFile', 'true'), @('RollForward', 'LatestPatch'), @('AppHostDotNetSearch', 'Global'), @('StartupHookSupport', 'false'), @('RuntimeIdentifier', 'win-x64'))) {
		Assert-Equal $values[$pair[0]] $pair[1] "${project}: $($pair[0])"
	}
	Assert-Equal $values.ContainsKey('RuntimeFrameworkVersion') $false "${project}: the minimum version is no property (it would take an old native starter)"
	Assert-Equal $xml.SelectSingleNode("/Project/ItemGroup/FrameworkReference[@Update='Microsoft.NETCore.App']").GetAttribute('RuntimeFrameworkVersion') '$(SelfXMinimumRuntime)' "${project}: the minimum version of the runtime"
}

# --- .NET folders of this test ---
$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfXDotNet_' + [guid]::NewGuid().ToString('N'))
$testKey = 'SOFTWARE\SelfXTest_' + [guid]::NewGuid().ToString('N')
$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$trusted = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464', $me)
function New-TestDotNet([string]$Name, [string[]]$Versions, [switch]$NoHost) {
	$root = Join-Path $work "$Name\dotnet"
	foreach ($version in $Versions) {
		$folder = Join-Path $root "shared\Microsoft.NETCore.App\$version"
		[void][IO.Directory]::CreateDirectory($folder)
		foreach ($file in 'Microsoft.NETCore.App.deps.json', 'coreclr.dll') { [IO.File]::WriteAllText((Join-Path $folder $file), 'x') }
	}
	[void][IO.Directory]::CreateDirectory((Join-Path $root 'shared\Microsoft.NETCore.App'))
	if (-not $NoHost) {
		[void][IO.Directory]::CreateDirectory((Join-Path $root 'host\fxr\10.0.16'))
		[IO.File]::WriteAllText((Join-Path $root 'host\fxr\10.0.16\hostfxr.dll'), 'x')
	}
	return $root
}
# Ready <version>, Missing, or Refused: <text>.
function Get-Verdict([string]$Root, [string]$Registered = '', [string[]]$Sids = $trusted) {
	try { $result = Test-SelfXDotNetRuntime -Location ([pscustomobject]@{ Default = $Root; Registered = $Registered }) -MinimumVersion '10.0.10' -StopBefore $work -TrustedSids $Sids }
	catch { return "Refused: $($_.Exception.Message)" }
	if ($result.Ready) { return "Ready $($result.Version)" }
	if (-not $result.Reason) { return 'Missing without a reason' }
	return 'Missing'
}
function Get-DetectionVerdict([string]$Root, [string]$Registered = '') {
	$reason = Test-SelfXDetectionRuntime -Root $Root -Registered $Registered -Minimum '10.0.10'
	if ($null -eq $reason) { return 'detected' }
	return 'not detected'
}
function Add-TestRule([string]$Path, [string]$Sid, [string]$Rights) {
	$item = Get-Item -LiteralPath $Path -Force
	if ('System.IO.FileSystemAclExtensions' -as [type]) { $acl = [IO.FileSystemAclExtensions]::GetAccessControl($item, 'Access') } else { $acl = $item.GetAccessControl('Access') }
	$acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($Sid)), [Security.AccessControl.FileSystemRights]$Rights, 'Allow')))
	if ('System.IO.FileSystemAclExtensions' -as [type]) { [IO.FileSystemAclExtensions]::SetAccessControl($item, $acl) } else { $item.SetAccessControl($acl) }
}

try {
	# The test folder gets rights like Program Files: this account instead of the installer, users read.
	[void][IO.Directory]::CreateDirectory($work)
	$security = New-Object Security.AccessControl.DirectorySecurity
	$security.SetAccessRuleProtection($true, $false)
	foreach ($rule in @(@($me, 'FullControl'), @('S-1-5-18', 'FullControl'), @('S-1-5-32-545', 'ReadAndExecute'))) {
		$security.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($rule[0])), [Security.AccessControl.FileSystemRights]$rule[1], [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit', 'None', 'Allow')))
	}
	if ('System.IO.FileSystemAclExtensions' -as [type]) { [IO.FileSystemAclExtensions]::SetAccessControl((New-Object IO.DirectoryInfo($work)), $security) } else { [IO.Directory]::SetAccessControl($work, $security) }

	# --- Versions ---
	$cases = @(
		@('none', @(), 'Missing'), @('only8', @('8.0.34'), 'Missing'), @('only9', @('9.0.20'), 'Missing'), @('only11', @('11.0.0'), 'Missing'), @('minor', @('10.1.20'), 'Missing'),
		@('preview', @('10.0.12-rc.1'), 'Missing'), @('old', @('10.0.9'), 'Missing'), @('leadingzero', @('10.0.012'), 'Missing'),
		@('exact', @('10.0.10'), 'Ready 10.0.10'), @('several', @('10.0.9', '10.0.10', '10.0.2', '8.0.34', '11.0.0'), 'Ready 10.0.10'), @('high', @('10.0.9', '10.0.101', '10.0.99'), 'Ready 10.0.101'),
		@('previewnext', @('10.0.11', '10.0.12-rc.1'), 'Ready 10.0.11')
	)
	foreach ($case in $cases) {
		$root = New-TestDotNet -Name $case[0] -Versions $case[1]
		Assert-Equal (Get-Verdict $root) $case[2] "versions '$($case[1] -join ', ')'"
		Assert-Equal (Get-DetectionVerdict $root) $(if ($case[2] -like 'Ready*') { 'detected' } else { 'not detected' }) "Detection.ps1: versions '$($case[1] -join ', ')'"
	}
	$root = Join-Path $work 'nothing\dotnet'
	Assert-Equal (Get-Verdict $root) 'Missing' 'no .NET folder (also only x86: another folder)'
	Assert-Equal (Get-DetectionVerdict $root) 'not detected' 'Detection.ps1: no .NET folder'
	$root = New-TestDotNet -Name 'nohost' -Versions @('10.0.12') -NoHost
	Assert-Equal (Get-Verdict $root) 'Missing' 'without host\fxr'
	Assert-Equal (Get-DetectionVerdict $root) 'not detected' 'Detection.ps1: without host\fxr'
	$root = New-TestDotNet -Name 'empty' -Versions @('10.0.10')
	[void][IO.Directory]::CreateDirectory((Join-Path $root 'shared\Microsoft.NETCore.App\10.0.20'))
	Assert-Equal (Get-Verdict $root) 'Ready 10.0.10' 'an empty version folder is ignored, as the native starter does'
	[IO.File]::WriteAllText((Join-Path $root 'shared\Microsoft.NETCore.App\10.0.20\Microsoft.NETCore.App.deps.json'), 'x')
	Assert-Equal (Get-Verdict $root) 'Ready 10.0.20' 'a broken newer version is the one the native starter takes: the probe decides'

	# --- Place ---
	$root = New-TestDotNet -Name 'place' -Versions @('10.0.12')
	Assert-Equal (Get-Verdict $root ($root + '\')) 'Ready 10.0.12' 'registered in the default folder (with a backslash at the end)'
	Assert-Match (Get-Verdict $root 'D:\Tools\dotnet\') '^Refused: .*default folder' 'registered in another folder: refused'
	Assert-Equal (Get-DetectionVerdict $root 'D:\Tools\dotnet\') 'not detected' 'Detection.ps1: registered in another folder'
	$base32 = [Microsoft.Win32.RegistryKey]::OpenBaseKey('CurrentUser', 'Registry32')
	$key = $base32.CreateSubKey($testKey); $key.SetValue('InstallLocation', 'C:\X\dotnet\'); $key.Dispose(); $base32.Dispose()
	$location = Get-SelfXDotNetLocation -Hive CurrentUser -SubKey $testKey -ProgramFiles 'C:\PF' -Architecture 'AMD64'
	Assert-Equal "$($location.Default)|$($location.Registered)" 'C:\PF\dotnet|C:\X\dotnet\' 'the registered place and the default place'
	$location = Get-SelfXDotNetLocation -Hive CurrentUser -SubKey ($testKey + 'x') -ProgramFiles 'C:\PF' -Architecture 'ARM64'
	Assert-Equal "$($location.Default)|$($location.Registered)" 'C:\PF\dotnet\x64|' 'ARM64: the x64 version has its own folder; nothing registered'
	foreach ($text in $block, $definition.Extent.Text) { Assert-Equal ($text.Contains('RegistryView]::Registry32') -and -not $text.Contains('Registry64')) $true 'the place is read from the 32-bit view' }
	foreach ($forbidden in 'list-runtimes', 'Get-Command', '$env:PATH', '$env:DOTNET_ROOT') { Assert-Equal $block.Contains($forbidden) $false "no search with $forbidden" }

	# --- Rights and links ---
	$parts = @('', 'host', 'host\fxr', 'host\fxr\10.0.16', 'host\fxr\10.0.16\hostfxr.dll', 'shared', 'shared\Microsoft.NETCore.App', 'shared\Microsoft.NETCore.App\10.0.12', 'shared\Microsoft.NETCore.App\10.0.12\coreclr.dll')
	for ($i = 0; $i -lt $parts.Count; $i++) {
		$root = New-TestDotNet -Name "rights$i" -Versions @('10.0.12')
		Add-TestRule -Path $(if ($parts[$i]) { Join-Path $root $parts[$i] } else { $root }) -Sid 'S-1-5-32-545' -Rights 'Modify'
		Assert-Match (Get-Verdict $root) '^Refused: .*can be changed by normal users \(S-1-5-32-545\)' "users may change '$($parts[$i])': refused"
	}
	$root = New-TestDotNet -Name 'oldrights' -Versions @('10.0.11', '10.0.12')
	Add-TestRule -Path (Join-Path $root 'shared\Microsoft.NETCore.App\10.0.11') -Sid 'S-1-5-32-545' -Rights 'ReadAndExecute'
	Assert-Equal (Get-Verdict $root) 'Ready 10.0.12' 'users may read'
	$root = New-TestDotNet -Name 'parent' -Versions @('10.0.12')
	Add-TestRule -Path (Split-Path -Parent $root) -Sid 'S-1-1-0' -Rights 'DeleteSubdirectoriesAndFiles'
	Assert-Match (Get-Verdict $root) '^Refused: .*S-1-1-0' 'everyone may remove the .NET folder: refused'
	$root = New-TestDotNet -Name 'owner' -Versions @('10.0.12')
	Assert-Match (Get-Verdict $root '' @('S-1-5-18', 'S-1-5-32-544')) '^Refused: ' 'an owner or writer that is not trusted: refused'
	foreach ($part in 'shared\Microsoft.NETCore.App\10.0.12', 'host\fxr', 'shared') {
		$root = New-TestDotNet -Name ('link' + $part.Length) -Versions @('10.0.12')
		$target = Join-Path $root 'moved'
		[IO.Directory]::Move((Join-Path $root $part), $target)
		$null = & (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') /c mklink /J (Join-Path $root $part) $target 2>&1
		Assert-Match (Get-Verdict $root) '^Refused: .*is a link' "'$part' is a junction: refused"
	}
	$root = New-TestDotNet -Name 'unreadable' -Versions @('10.0.12')
	& {
		function Get-SelfXRuntimeRightProblem { throw (New-Object UnauthorizedAccessException) }
		Assert-Match (Get-Verdict $root) '^Refused: The rights of the \.NET runtime .* could not be read' 'rights that cannot be read: refused'
	}

	# --- Probe with stand-ins ---
	$cmd = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'
	Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.16' -Arguments '/d /c echo SELFX-RUNTIME-OK 10.0.16') '' 'probe: exit code 0 and the marker'
	Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.17' -Arguments '/d /c echo SELFX-RUNTIME-OK 10.0.16') 'unexpected answer' 'probe: another version'
	Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.16' -Arguments '/d /c echo hello') 'unexpected answer' 'probe: no marker'
	Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.16' -Arguments '/d /c "echo SELFX-RUNTIME-OK 10.0.16&exit 5"') 'exit code 0x00000005' 'probe: marker with another exit code'
	$watch = [Diagnostics.Stopwatch]::StartNew()
	Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.16' -TimeoutSeconds 2 -Arguments '/d /c ping.exe -n 30 127.0.0.1') 'no answer within 2 s' 'probe: no answer'
	Assert-Equal ($watch.Elapsed.TotalSeconds -lt 15) $true 'probe: the time limit holds'
	Assert-Equal ((Test-SelfXRuntimeProbe -Exe (Join-Path $work 'missing.exe') -Version '10.0.16') -ne '') $true 'probe: a missing program is a reason'

	# --- Variables ---
	$variables = [ordered]@{ DOTNET_ROOT = (Join-Path $work 'fake'); DOTNET_ROLL_FORWARD = 'LatestMajor'; DOTNET_STARTUP_HOOKS = (Join-Path $work 'hook.dll'); CORECLR_ENABLE_PROFILING = '1'; CORECLR_PROFILER = '{00000000-0000-0000-0000-000000000001}'; COMPlus_JitName = 'x.dll' }
	$before = @{}
	foreach ($name in $variables.Keys) { $before[$name] = [Environment]::GetEnvironmentVariable($name); [Environment]::SetEnvironmentVariable($name, $variables[$name]) }
	try {
		$seen = @(Invoke-SelfXWithoutRuntimeVariables { & $cmd /d /c set 2>&1 | ForEach-Object { "$_" } } | Where-Object { $_ -match '^(DOTNET|CORECLR|COMPlus)_' })
		Assert-Equal $seen.Count 0 'the helper gets none of the variables'
		foreach ($name in $variables.Keys) { Assert-Equal ([Environment]::GetEnvironmentVariable($name)) $variables[$name] "$name is set again afterwards" }
		try { Invoke-SelfXWithoutRuntimeVariables { throw 'stop' } } catch { $script:checks++ }
		Assert-Equal ([Environment]::GetEnvironmentVariable('DOTNET_ROLL_FORWARD')) 'LatestMajor' 'the variables are set again after an error'
		Assert-Equal (Test-SelfXRuntimeProbe -Exe $cmd -Version '10.0.16' -Arguments '/d /c "if defined DOTNET_STARTUP_HOOKS (echo hook) else if defined CORECLR_PROFILER (echo profiler) else if defined DOTNET_ROLL_FORWARD (echo roll) else echo SELFX-RUNTIME-OK 10.0.16"') '' 'the probe gets none of the variables'
		$exe = Join-Path $PSScriptRoot 'Bin\SelfXService.exe'
		if (Test-Path -LiteralPath $exe -PathType Leaf) {
			$real = Test-SelfXDotNetRuntime
			if ($real.Ready) {
				Assert-Equal (Test-SelfXRuntimeProbe -Exe $exe -Version $real.Version) '' "the built SelfXService.exe starts with the .NET runtime $($real.Version) of this PC"
				# Without the removal only DOTNET_ROOT and the hook: the program itself ignores both.
				foreach ($name in 'DOTNET_ROLL_FORWARD', 'CORECLR_ENABLE_PROFILING', 'CORECLR_PROFILER', 'COMPlus_JitName') { [Environment]::SetEnvironmentVariable($name, [NullString]::Value) }
				$answer = @(& $exe /runtimeprobe)
				Assert-Equal ($answer -join '|') "SELFX-RUNTIME-OK $($real.Version)" 'DOTNET_ROOT and DOTNET_STARTUP_HOOKS have no effect on the program'
			}
			elseif ($env:SELFX_REQUIRE_BIN -eq '1') { $script:errors.Add("The .NET runtime of this PC cannot be used: $($real.Reason)") }
			else { Write-Output "Skipped: the built program needs a newer .NET runtime on this PC ($($real.Reason))" }
		}
	}
	finally { foreach ($name in $variables.Keys) { if ($null -eq $before[$name]) { [Environment]::SetEnvironmentVariable($name, [NullString]::Value) } else { [Environment]::SetEnvironmentVariable($name, $before[$name]) } } }

	# --- Programs without a runtime (SelfXBundle.Common.ps1) ---
	function New-TestBundle([string]$Name, [string[]]$Files, [string]$Config, [uint32]$Major = 6, [switch]$NoList) {
		$stream = New-Object IO.MemoryStream
		$writer = New-Object IO.BinaryWriter($stream, (New-Object Text.UTF8Encoding($false)))
		$writer.Write((New-Object byte[] 64)); $writer.Write([int64]0); $writer.Write([byte[]]$script:SelfXBundleSignature); $writer.Write((New-Object byte[] 16))
		$configBytes = [Text.Encoding]::UTF8.GetBytes($Config)
		$configAt = $stream.Position; $writer.Write([byte[]]$configBytes); $listAt = $stream.Position
		$writer.Write([uint32]$Major); $writer.Write([uint32]0); $writer.Write([int32]$Files.Count); $writer.Write('testid')
		$writer.Write([int64]0); $writer.Write([int64]0); $writer.Write([int64]$configAt); $writer.Write([int64]$configBytes.Length); $writer.Write([uint64]0)
		foreach ($file in $Files) { $writer.Write([int64]$configAt); $writer.Write([int64]1); $writer.Write([int64]0); $writer.Write([byte]1); $writer.Write($file) }
		if (-not $NoList) { $stream.Position = 64; $writer.Write([int64]$listAt) }
		$path = Join-Path $work $Name
		[IO.File]::WriteAllBytes($path, $stream.ToArray())
		$writer.Dispose()
		return $path
	}
	$good = '{"runtimeOptions":{"rollForward":"LatestPatch","framework":{"name":"Microsoft.NETCore.App","version":"10.0.16"},"configProperties":{"System.StartupHookProvider.IsSupported":false}}}'
	function Get-BundleVerdict([string[]]$Files, [string]$Config) {
		return (Get-SelfXBundleProblem -Info (Get-SelfXBundleInfo -Path (New-TestBundle -Name 'bundle.exe' -Files $Files -Config $Config)) -ExpectedFiles @('a.dll', 'b.json') -MinimumRuntime '10.0.16')
	}
	Assert-Equal (Get-BundleVerdict @('b.json', 'a.dll') $good) '' 'bundle: the expected files'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json', 'System.Private.CoreLib.dll') $good) 'System\.Private\.CoreLib\.dll' 'bundle: a file of the runtime is refused'
	Assert-Match (Get-BundleVerdict @('a.dll') $good) 'b\.json' 'bundle: a missing file is refused'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json') $good.Replace('"framework":{"name":"Microsoft.NETCore.App","version":"10.0.16"}', '"includedFrameworks":[{"name":"Microsoft.NETCore.App","version":"10.0.16"}]')) 'brings its own' 'bundle: self-contained is refused'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json') $good.Replace('10.0.16', '10.0.17')) 'asks for the runtime' 'bundle: the patch of the build machine is refused'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json') $good.Replace('LatestPatch', 'Major')) 'rollForward' 'bundle: another rollForward is refused'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json') $good.Replace('Microsoft.NETCore.App', 'Microsoft.WindowsDesktop.App')) 'framework' 'bundle: another framework is refused'
	Assert-Match (Get-BundleVerdict @('a.dll', 'b.json') $good.Replace('"System.StartupHookProvider.IsSupported":false', '')) 'startup hooks' 'bundle: startup hooks must be off'
	foreach ($case in @(@{ Name = 'another version of the list'; Path = (New-TestBundle -Name 'v7.exe' -Files @('a') -Config $good -Major 7) }, @{ Name = 'no list'; Path = (New-TestBundle -Name 'nolist.exe' -Files @('a') -Config $good -NoList) }, @{ Name = 'no .NET program'; Path = $cmd })) {
		$refused = $false
		try { $null = Get-SelfXBundleInfo -Path $case.Path } catch { $refused = $true }
		Assert-Equal $refused $true "bundle: $($case.Name) is an error"
	}
	$builtPrograms = @{ 'SelfXService.exe' = 6; 'SelfX.exe' = 3 }
	foreach ($name in $builtPrograms.Keys) {
		$path = Join-Path $PSScriptRoot "Bin\$name"
		if (Test-Path -LiteralPath $path -PathType Leaf) {
			$info = Get-SelfXBundleInfo -Path $path
			Assert-Equal @($info.Files).Count $builtPrograms[$name] "$name holds only its own files and packages"
			Assert-Equal (Get-SelfXBundleProblem -Info $info -ExpectedFiles $info.Files -MinimumRuntime $minimum) '' "$name uses the runtime of the device"
		}
		elseif ($env:SELFX_REQUIRE_BIN -eq '1') { $script:errors.Add("Bin\$name is missing.") }
	}
}
finally {
	# Junctions first: nothing is deleted through them.
	if (Test-Path -LiteralPath $work) {
		foreach ($link in @(Get-ChildItem -LiteralPath $work -Directory -Force | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory -Force } | ForEach-Object { @(Join-Path $_.FullName 'shared'; Join-Path $_.FullName 'host\fxr'; Join-Path $_.FullName 'shared\Microsoft.NETCore.App\10.0.12') })) {
			$item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
			if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { [IO.Directory]::Delete($link) }
		}
		Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
	}
	$base32 = [Microsoft.Win32.RegistryKey]::OpenBaseKey('CurrentUser', 'Registry32')
	try { $base32.DeleteSubKeyTree($testKey, $false) } finally { $base32.Dispose() }
}

# --- Order in the scripts: nothing is changed and no helper runs before the check ---
$main = $installText.Substring($installText.IndexOf('# P7: PowerShell 7 first. Windows PowerShell 5.1 starts this script once'))
$assertAt = $main.LastIndexOf("Assert-SelfXRuntime -Exe (Join-Path `$BinFolder 'SelfXService.exe')")
foreach ($earlier in 'Test-SelfXPrebuiltBinaries -BinFolder', 'Test-SelfXFileManifest -PackageFolder', 'Test-SelfXPackageSignatures -PackageFolder') {
	Assert-Equal ($main.IndexOf($earlier) -gt 0 -and $main.IndexOf($earlier) -lt $assertAt) $true "Install.ps1: $earlier comes before the runtime check"
}
foreach ($later in 'Initialize-SelfXDataFolder -Path', "New-Item -ItemType Directory -Path `$LogFolder", 'Restore-SelfXInterruptedUpdate -InstallFolder', 'Invoke-SelfXPayloadExchange -PackageFolder') {
	Assert-Equal ($main.IndexOf($later) -gt $assertAt) $true "Install.ps1: $later comes after the runtime check"
}
$configAt = $main.IndexOf('Assert-SelfXRuntime -Exe (Get-SelfXInstalledDeleteHelper')
Assert-Equal ($configAt -gt 0 -and $configAt -lt $main.IndexOf('$ConfigOnlyResult = Invoke-SelfXConfigOnly')) $true 'Install.ps1 -ConfigOnly: the runtime check comes before Invoke-SelfXConfigOnly'
Assert-Equal ([regex]::Matches($installText, '(?m)^[^#]*& \$Exe @Arguments').Count) 1 'Install.ps1 starts the helper at one place'
foreach ($line in @([regex]::Matches($installText + $uninstallText, '(?m)^.*& \$Exe .*$') | ForEach-Object { $_.Value })) { Assert-Equal $line.Contains('Invoke-SelfXWithoutRuntimeVariables') $true "the helper runs without the variables: $($line.Trim().Substring(0, 40))" }
$uninstallProblem = $uninstallText.IndexOf('$script:SelfXHelperProblem = Get-SelfXHelperProblem')
Assert-Equal ($uninstallProblem -gt 0 -and $uninstallProblem -lt $uninstallText.IndexOf('ForEach($Folder in $DataFolders)')) $true 'Uninstall.ps1: the helper is checked before its first use'
foreach ($text in $installText, $uninstallText) {
	Assert-Equal ($text -match 'SOFTWARE\\Microsoft\\\.NET|dotnet-runtime-[0-9].*\.exe.*(Start-Process|&)|Invoke-WebRequest|Start-BitsTransfer') $false 'SelfX neither downloads nor configures the .NET runtime'
}
Assert-Equal ($detectionText -match "(?s)If\(\`$PackageKind -cne 'ConfigOnly'\)\s*\{\s*\`$RuntimeProblem = Test-SelfXDetectionRuntime") $true 'Detection.ps1: the runtime belongs to the full package'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
