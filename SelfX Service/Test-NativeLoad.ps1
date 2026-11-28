<#
.SYNOPSIS
    Tests the check of SelfXNative.dll before it is loaded (native calls of the window and the status icon).

.DESCRIPTION
    Dot-sources Sources\SelfXNative.ps1 and runs it against a temporary "install folder" with a stand-in file (plain bytes, no
    real DLL), a hash list like the one the package build writes and, where Windows allows it, junctions. Nothing is
    installed and nothing on this computer is changed.
    Checked: the unchanged folder is accepted and the DLL stays open (no writing while the check holds it); a changed, missing,
    additional or unlisted file, a sub folder, a link (folder, entry), a missing, broken, oversized or unknown list, an invalid
    hash and a list without SelfXNative.dll are refused and leave no handle open; Import-SelfXNative refuses before it loads
    anything; Initialize-SelfXNative returns $false when the check fails; without the library the pipe client cannot confirm
    the service (no action is sent, a reading request is); the window, the status icon and the pipe client use the library
    only after Initialize-SelfXNative and compile nothing on the device. With a built Bin\Native\SelfXNative.dll the real
    library is also loaded and its invalid inputs are checked (nothing is changed: no window, no icon, no service).
    PowerShell 7 (the library needs SHA256.HashData): pwsh -NoProfile -File .\Test-NativeLoad.ps1

.NOTES
    Name    : Test-NativeLoad.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI; not installed)
    Version : 3.1.0
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (check of SelfXNative.dll before it is loaded).
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Assert-Throws([scriptblock]$Action, [string]$Pattern, [string]$Message) {
	$script:checks++
	try { & $Action | Out-Null; $script:errors.Add("$Message (no error)") }
	catch { if ($_.Exception.Message -notmatch $Pattern) { $script:errors.Add("$Message (wrong error: $($_.Exception.Message))") } }
}

$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXNative.ps1')

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXNativeTest_' + [guid]::NewGuid().ToString('N'))
$install = Join-Path $root 'install'
$native = Join-Path $install 'Native'
$dll = Join-Path $native 'SelfXNative.dll'

function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Close-Handle { if ($Script:SelfXNativeHandle) { $Script:SelfXNativeHandle.Dispose(); $Script:SelfXNativeHandle = $null } }
function Write-List([hashtable]$Files, [int]$Version = 1) {
	$json = [ordered]@{ ManifestVersion = $Version; ToolVersion = '9.9.9'; Files = $Files } | ConvertTo-Json -Depth 4
	[IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), $json)
}
function New-Install {
	Close-Handle
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
	New-Item -ItemType Directory -Path $native -Force | Out-Null
	[IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 4))
	[IO.File]::WriteAllText((Join-Path $install 'Tool_Config.xml'), '<GUI_Config/>')
	Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')); 'Native/SelfXNative.dll' = (Get-Hash $dll) }
}
function Assert-Refused([string]$Pattern, [string]$Message) {
	Assert-Throws { Test-SelfXNativeFiles -InstallFolder $install } $Pattern $Message
	Assert-Equal ($null -eq $Script:SelfXNativeHandle) $true "${Message}: no handle stays open"
}
function Test-CanWrite([string]$Path) {
	try { $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite); $stream.Dispose(); return $true } catch { return $false }
}

try {
	# --- accepted ---
	New-Install
	Test-SelfXNativeFiles -InstallFolder $install
	Assert-Equal ($null -ne $Script:SelfXNativeHandle) $true 'accepted: the DLL is kept open'
	if ($IsWindows) {
		Assert-Equal (Test-CanWrite $dll) $false 'accepted: SelfXNative.dll cannot be written while the handle is open'
		Assert-Throws { Remove-Item -LiteralPath $dll -Force } '.' 'accepted: SelfXNative.dll cannot be deleted or replaced while the handle is open'
	}
	Test-SelfXNativeFiles -InstallFolder $install
	Assert-Equal ($null -ne $Script:SelfXNativeHandle) $true 'accepted: a second check replaces the handle'
	Close-Handle
	Assert-Equal (Test-CanWrite $dll) $true 'accepted: after closing the handle the file can be written again (test setup works)'

	# --- changed, missing, additional ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 9))
	Assert-Refused 'SelfXNative.dll does not match' 'a changed SelfXNative.dll is refused'
	New-Install; Remove-Item -LiteralPath $dll
	Assert-Refused 'SelfXNative.dll is missing' 'a missing SelfXNative.dll is refused'
	New-Install; [IO.File]::WriteAllBytes((Join-Path $native 'Extra.dll'), [byte[]](1))
	Assert-Refused 'Extra.dll is not expected' 'an additional DLL is refused'
	New-Install; New-Item -ItemType Directory -Path (Join-Path $native 'sub') | Out-Null
	Assert-Refused 'is a folder' 'a sub folder in Native is refused'
	New-Install; Remove-Item -LiteralPath $native -Recurse -Force
	Assert-Refused 'folder Native is missing' 'a missing folder Native is refused'

	# --- the list ---
	New-Install; Remove-Item -LiteralPath (Join-Path $install 'SelfX.Code.json')
	Assert-Refused 'SelfX.Code.json is missing' 'a missing list is refused'
	New-Install; [IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), '{ not json')
	Assert-Refused 'not valid JSON' 'a broken list is refused'
	New-Install; Write-List @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) } 2
	Assert-Refused 'unknown format' 'an unknown list format is refused'
	New-Install; Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')) }
	Assert-Refused 'SelfXNative.dll is not listed' 'a list without SelfXNative.dll is refused'
	New-Install; Write-List @{ 'Native/SelfXNative.dll' = 'ABC' }
	Assert-Refused 'invalid hash' 'an invalid hash in the list is refused'
	New-Install; [IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), ('{"ManifestVersion":1,"Files":{"x":"' + ('A' * 1100000) + '"}}'))
	Assert-Refused 'too large' 'an oversized list is refused'
	# The hash of the WinRT library must not be accepted for the native library.
	New-Install; Write-List @{ 'WinRT/SelfXNative.dll' = (Get-Hash $dll) }
	Assert-Refused 'SelfXNative.dll is not listed' 'an entry outside Native is not used'

	# --- links (needs Windows; skipped where junctions cannot be created) ---
	$linkTarget = Join-Path $root 'target'
	New-Install; New-Item -ItemType Directory -Path $linkTarget | Out-Null
	Copy-Item -LiteralPath $dll -Destination $linkTarget
	$junctionOk = [bool]$IsWindows
	if ($junctionOk) { try { Remove-Item -LiteralPath $native -Recurse -Force; New-Item -ItemType Junction -Path $native -Target $linkTarget | Out-Null } catch { $junctionOk = $false } }
	if ($junctionOk) {
		Assert-Refused 'folder Native is a link' 'a junction instead of the folder Native is refused'
		New-Install; New-Item -ItemType Directory -Path $linkTarget | Out-Null
		New-Item -ItemType Junction -Path (Join-Path $native 'jl') -Target $linkTarget | Out-Null
		Assert-Refused 'is a link' 'a junction inside Native is refused'
	}

	# --- Import-SelfXNative: nothing is loaded when the check fails; with a valid check it gets to the loader ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](9, 9, 9, 9))
	Assert-Throws { Import-SelfXNative -InstallFolder $install } 'does not match' 'Import-SelfXNative: a changed DLL is refused before the loader'
	Assert-Equal @([AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { try { $_.Location -and $_.Location.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) } catch { $false } }).Count 0 'Import-SelfXNative: no assembly of the test folder was loaded'
	New-Install
	Assert-Throws { Import-SelfXNative -InstallFolder $install } 'load|format|assembly' 'Import-SelfXNative: a checked file reaches the loader (stand-in bytes are no assembly)'
	Close-Handle

	# --- Initialize-SelfXNative: a failed check gives $false (nothing loaded), never an error ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](9, 9, 9, 9))
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $false 'Initialize-SelfXNative: a changed DLL gives $false'
	Close-Handle
	New-Install; Remove-Item -LiteralPath $dll
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $false 'Initialize-SelfXNative: a missing DLL gives $false'
	New-Install; Remove-Item -LiteralPath (Join-Path $install 'SelfX.Code.json')
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $false 'Initialize-SelfXNative: a missing list gives $false'
	Assert-Equal (Initialize-SelfXNative -InstallFolder (Join-Path $root 'does-not-exist')) $false 'Initialize-SelfXNative: a missing install folder gives $false'
	New-Install
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $false 'Initialize-SelfXNative: stand-in bytes are no assembly, the result is $false'
	Close-Handle
	Assert-Equal ($null -eq ('SelfX.SelfXNative' -as [type])) $true 'no type SelfX.SelfXNative was created by the stand-in tests'

	# --- the pipe client without the library: the server cannot be confirmed (-1), so no action is sent ---
	. (Join-Path $sources 'SelfXServiceClient.ps1')
	$unconnected = New-Object System.IO.Pipes.NamedPipeClientStream('.', ('SelfX.Test.' + [guid]::NewGuid().ToString('N')), [System.IO.Pipes.PipeDirection]::InOut)
	try {
		Assert-Equal (Get-SelfXPipeServerState -Pipe $unconnected) -1 'pipe client: without SelfXNative.dll the state cannot be determined'
		Assert-Throws { Test-SelfXPipeServer -Pipe $unconnected -RequireConfirmed } 'could not be confirmed' 'pipe client: without SelfXNative.dll an action is not sent'
		$readAllowed = $true
		try { Test-SelfXPipeServer -Pipe $unconnected } catch { $readAllowed = $false }
		Assert-Equal $readAllowed $true 'pipe client: without SelfXNative.dll a reading request is still sent'
	}
	finally { $unconnected.Dispose() }

	# --- the real library (only with a built Bin\Native; SELFX_REQUIRE_BIN=1 makes it required) ---
	$built = Join-Path $PSScriptRoot 'Bin\Native\SelfXNative.dll'
	if (Test-Path -LiteralPath $built -PathType Leaf) {
		New-Install
		Copy-Item -LiteralPath $built -Destination $dll -Force
		Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')); 'Native/SelfXNative.dll' = (Get-Hash $dll) }
		Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $true 'built library: the checked DLL is loaded'
		Assert-Equal (Initialize-SelfXNative -InstallFolder (Join-Path $root 'does-not-exist')) $true 'built library: a second call uses the loaded library'
		$methods = @([SelfX.SelfXNative].GetMethods([Reflection.BindingFlags]'Public,Static,DeclaredOnly') | ForEach-Object Name | Sort-Object -Unique)
		Assert-Equal ($methods -join ',') 'DestroyIcon,GetPipeServerState,SetProcessAppId,SetWindowIdentity' 'built library: exactly the four public methods'
		# Invalid input is refused without a Windows call (nothing is changed on this computer).
		Assert-Equal ([SelfX.SelfXNative]::SetProcessAppId('')) $false 'built library: an empty AppUserModelID is refused'
		Assert-Equal ([SelfX.SelfXNative]::SetProcessAppId('SelfX Self Service')) $false 'built library: an AppUserModelID with spaces is refused'
		Assert-Equal ([SelfX.SelfXNative]::SetProcessAppId(('a' * 129))) $false 'built library: an AppUserModelID of 129 characters is refused'
		Assert-Equal ([SelfX.SelfXNative]::SetWindowIdentity([IntPtr]::Zero, 'SelfX.SelfService', 'x', 'SelfX', 'x,0')) $false 'built library: a zero window handle is refused'
		Assert-Equal ([SelfX.SelfXNative]::SetWindowIdentity([IntPtr]::new(1), 'SelfX.SelfService', ("a`nb"), 'SelfX', '')) $false 'built library: a relaunch command with a line break is refused'
		Assert-Equal ([SelfX.SelfXNative]::SetWindowIdentity([IntPtr]::new(1), 'SelfX.SelfService', ('a' * 1025), 'SelfX', '')) $false 'built library: a relaunch command of 1025 characters is refused'
		Assert-Equal ([SelfX.SelfXNative]::DestroyIcon([IntPtr]::Zero)) $false 'built library: a zero icon handle is refused'
		Assert-Equal ([SelfX.SelfXNative]::GetPipeServerState($null, 'SelfXService')) -1 'built library: a missing pipe handle gives -1'
		# A pipe of this test: the server is this process, never the service.
		$pipeName = 'SelfX.Test.Native.' + [guid]::NewGuid().ToString('N')
		$server = New-Object System.IO.Pipes.NamedPipeServerStream($pipeName, [System.IO.Pipes.PipeDirection]::InOut, 1)
		$client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $pipeName, [System.IO.Pipes.PipeDirection]::InOut)
		try {
			$client.Connect(5000)
			Assert-Equal ([SelfX.SelfXNative]::GetPipeServerState($client.SafePipeHandle, 'Bad name')) -1 'built library: an invalid service name gives -1'
			Assert-Equal ([SelfX.SelfXNative]::GetPipeServerState($client.SafePipeHandle, ('a' * 257))) -1 'built library: a service name of 257 characters gives -1'
			Assert-Equal ([SelfX.SelfXNative]::GetPipeServerState($client.SafePipeHandle, ('SelfXNoService' + [guid]::NewGuid().ToString('N')))) -1 'built library: an unknown service gives -1'
			$state = [SelfX.SelfXNative]::GetPipeServerState($client.SafePipeHandle, 'SelfXService')
			Assert-Equal ($state -ne 1) $true 'built library: a pipe of this process is never confirmed as the service'
			Assert-Equal (Get-SelfXPipeServerState -Pipe $client) $state 'pipe client: the client passes the result of the library on'
		}
		finally { $client.Dispose(); $server.Dispose() }
		Close-Handle
	}
	elseif ($env:SELFX_REQUIRE_BIN -eq '1') { $script:errors.Add("The built library '$built' is missing.") }

	# --- the scripts ---
	$script = (Get-Content -LiteralPath (Join-Path $sources 'SelfXNative.ps1') -Raw) -replace '(?s)<#.*?#>', ''
	Assert-Equal ($script -match 'Import-SelfXNative -InstallFolder') $true 'Initialize-SelfXNative loads the library through Import-SelfXNative'
	Assert-Equal ($script -match 'Add-Type|csc\.exe|dotnet\s+build|Assembly\]::Load\(|LoadFile|DllImport') $false 'nothing is compiled on the device and no assembly is loaded from bytes'
	Assert-Equal ($script -match 'Start-Process|Invoke-Expression|Set-ItemProperty|New-ItemProperty|reg\.exe|sc\.exe') $false 'the script starts no process and changes no registry value'
	Assert-Equal ($script -match '\$args|\$env:') $false 'the script uses no argument and no environment variable of the caller'
	$gui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
	$tray = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
	$client = [IO.File]::ReadAllText((Join-Path $sources 'SelfXServiceClient.ps1'))
	Assert-Equal ($gui.Contains('$Global:SelfX_Native = Initialize-SelfXNative -InstallFolder $Current_Folder') -and $gui.IndexOf('Initialize-SelfXNative -InstallFolder') -lt $gui.IndexOf('[SelfX.SelfXNative]::SetProcessAppId(')) $true 'Self_X.ps1 loads the checked library before the first native call'
	Assert-Equal ($gui.IndexOf('[SelfX.SelfXNative]::SetProcessAppId($Global:SelfX_AppId)') -lt $gui.IndexOf('[Windows.Markup.XamlReader]::Load')) $true 'Self_X.ps1 sets the taskbar identity before the window is created'
	Assert-Equal ($gui.IndexOf('Initialize-SelfXNative -InstallFolder') -lt $gui.IndexOf('$Global:SelfXClient_Script =')) $true 'Self_X.ps1 loads the checked library before the background runspaces get the client'
	Assert-Equal ($gui.Contains('If(-not $Global:SelfX_Native) { return }') -and $gui.Contains('[SelfX.SelfXNative]::SetWindowIdentity(')) $true 'Self_X.ps1 sets the window identity only with the library'
	Assert-Equal ($tray.Contains('$Global:Tray_Native = Initialize-SelfXNative -InstallFolder $Global:Tray_Folder') -and $tray.IndexOf('Initialize-SelfXNative -InstallFolder') -lt $tray.IndexOf('$Global:Tray_Job_Script =')) $true 'SelfX_Tray.ps1 loads the checked library before the background runspaces get the client'
	Assert-Equal ($tray.Contains('-and $Global:Tray_Native) { [void][SelfX.SelfXNative]::DestroyIcon($Global:Tray_Icon_Handle) }')) $true 'SelfX_Tray.ps1 releases icon handles only with the library'
	Assert-Equal ($client.Contains("if (-not ('SelfX.SelfXNative' -as [type])) { return -1 }") -and $client.Contains('[SelfX.SelfXNative]::GetPipeServerState($Pipe.SafePipeHandle, $ServiceName)')) $true 'SelfXServiceClient.ps1 uses the loaded library and loads nothing itself'
	Assert-Equal ($client -match 'DangerousGetHandle|SelfXNative\.ps1"|Import-SelfXNative') $false 'SelfXServiceClient.ps1 passes the safe handle and loads no library'
	foreach ($text in $gui, $tray, $client) {
		Assert-Equal ([regex]::IsMatch($text, '(?im)^[^#\r\n]*\b(Add-Type\b[^\r\n]*-(TypeDefinition|MemberDefinition)|DllImport|ComImport)\b')) $false 'the window, the status icon and the pipe client compile nothing and declare no native call'
	}
}
finally {
	Close-Handle
	if (Test-Path -LiteralPath $root) {
		foreach ($link in @(Get-ChildItem -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })) {
			try { if ($link.PSIsContainer) { [IO.Directory]::Delete($link.FullName) } else { [IO.File]::Delete($link.FullName) } } catch { }
		}
		Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
	}
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
