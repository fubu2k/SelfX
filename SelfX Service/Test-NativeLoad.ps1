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
    The window helpers of SelfXNative.ps1: Get-SelfXMaterialMode (table of all fallback cases), Get-SelfXTransparencyEnabled
    (a test key below HKCU, removed afterwards), and that Initialize-SelfXDpi, Set-SelfXWindowMaterial and
    Get-SelfXCaptionButtonBounds do nothing without the library. With the built library: the DPI awareness of this test thread
    becomes Per Monitor v2, the window methods refuse a zero, an invalid and a foreign window, and they work on a hidden window of
    this test (created and closed by the test). The window and the status icon set the DPI awareness before their first window.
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
    3.1.0    2026-11-30  fubu2k               DPI of the UI thread and window frame: methods of the library, the helpers of SelfXNative.ps1, the
                                              order in the window and the status icon.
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

	# --- window helpers without the library: nothing happens, the window stays opaque ---
	Assert-Equal ($null -eq ('SelfX.SelfXNative' -as [type])) $true 'helpers: the library is not loaded yet'
	Assert-Equal (Initialize-SelfXDpi).Result 'NoLibrary' 'Initialize-SelfXDpi: without the library nothing is changed'
	Assert-Equal (Set-SelfXWindowMaterial -Handle ([IntPtr]::new(1)) -Mode Mica -DarkFrame $true) 'Solid' 'Set-SelfXWindowMaterial: without the library the window stays opaque'
	Assert-Equal ($null -eq (Get-SelfXCaptionButtonBounds -Handle ([IntPtr]::new(1)))) $true 'Get-SelfXCaptionButtonBounds: without the library no bounds'

	# --- Get-SelfXMaterialMode: Mica only when nothing speaks against it ---
	$material = @(
		@{ H = $false; T = $true; R = $false; N = $true; E = 'Mica'; M = 'normal case' },
		@{ H = $true; T = $true; R = $false; N = $true; E = 'Solid'; M = 'high contrast' },
		@{ H = $false; T = $false; R = $false; N = $true; E = 'Solid'; M = 'transparency effects off' },
		@{ H = $false; T = $true; R = $true; N = $true; E = 'Solid'; M = 'remote session (also terminal server)' },
		@{ H = $false; T = $true; R = $false; N = $false; E = 'Solid'; M = 'library missing or refused' },
		@{ H = $true; T = $false; R = $true; N = $false; E = 'Solid'; M = 'everything against Mica' }
	)
	foreach ($case in $material) {
		Assert-Equal (Get-SelfXMaterialMode -HighContrast $case.H -TransparencyEnabled $case.T -RemoteSession $case.R -NativeAvailable $case.N) $case.E "Get-SelfXMaterialMode: $($case.M)"
	}
	Assert-Equal (Get-SelfXMaterialMode) 'Solid' 'Get-SelfXMaterialMode: no information means Solid'
	Assert-Throws { Set-SelfXWindowMaterial -Handle ([IntPtr]::new(1)) -Mode Solid -CaptionColor 0x1000000 } '.' 'Set-SelfXWindowMaterial: a caption color above #FFFFFF is refused'

	# --- Get-SelfXTransparencyEnabled: read only, a test key below HKCU ---
	if ($IsWindows) {
		$testKey = 'HKCU:\Software\SelfXTest_' + [guid]::NewGuid().ToString('N')
		try {
			Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $true 'transparency: a missing key means on (Windows default)'
			New-Item -Path $testKey -Force | Out-Null
			Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $true 'transparency: a missing value means on'
			$regKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($testKey.Substring(6), $true)
			try {
				$regKey.SetValue('EnableTransparency', 1, [Microsoft.Win32.RegistryValueKind]::DWord)
				Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $true 'transparency: 1 means on'
				$regKey.SetValue('EnableTransparency', 0, [Microsoft.Win32.RegistryValueKind]::DWord)
				Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $false 'transparency: 0 means off'
				$regKey.SetValue('EnableTransparency', 7, [Microsoft.Win32.RegistryValueKind]::DWord)
				Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $false 'transparency: another number means off (opaque)'
				$regKey.SetValue('EnableTransparency', '1', [Microsoft.Win32.RegistryValueKind]::String)
				Assert-Equal (Get-SelfXTransparencyEnabled -Path $testKey) $false 'transparency: a text value means off (opaque)'
			}
			finally { $regKey.Dispose() }
		}
		finally { if (Test-Path -LiteralPath $testKey) { Remove-Item -LiteralPath $testKey -Recurse -Force } }
	}

	# --- the real library (only with a built Bin\Native; SELFX_REQUIRE_BIN=1 makes it required) ---
	$built = Join-Path $PSScriptRoot 'Bin\Native\SelfXNative.dll'
	if (Test-Path -LiteralPath $built -PathType Leaf) {
		New-Install
		Copy-Item -LiteralPath $built -Destination $dll -Force
		Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')); 'Native/SelfXNative.dll' = (Get-Hash $dll) }
		Assert-Equal (Initialize-SelfXNative -InstallFolder $install) $true 'built library: the checked DLL is loaded'
		Assert-Equal (Initialize-SelfXNative -InstallFolder (Join-Path $root 'does-not-exist')) $true 'built library: a second call uses the loaded library'
		$methods = @([SelfX.SelfXNative].GetMethods([Reflection.BindingFlags]'Public,Static,DeclaredOnly') | ForEach-Object Name | Sort-Object -Unique)
		Assert-Equal ($methods -join ',') 'DestroyIcon,EnsurePerMonitorV2Thread,GetCaptionButtonBounds,GetPipeServerState,GetThreadDpiLevel,GetWindowDpiLevel,SetBackdrop,SetCaptionColor,SetDarkFrame,SetProcessAppId,SetRoundCorners,SetWindowIdentity' 'built library: exactly the twelve public methods'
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

		# DPI of the calling thread (this test thread only; nothing else on the computer changes).
		$dpi = Initialize-SelfXDpi
		Assert-Equal $dpi.Result 'PerMonitorV2' 'built library: the test thread becomes Per Monitor v2'
		Assert-Equal $dpi.After 'PerMonitorV2' 'built library: the level after the call is reported'
		Assert-Equal ([SelfX.SelfXNative]::EnsurePerMonitorV2Thread()) 0 'built library: a second call keeps Per Monitor v2'
		Assert-Equal ([SelfX.SelfXNative]::GetThreadDpiLevel()) 'PerMonitorV2' 'built library: GetThreadDpiLevel names the level'
		# Window methods: zero, invalid and foreign windows are refused without a change.
		foreach ($bad in [IntPtr]::Zero, [IntPtr]::new(0x7FFFFFF0)) {
			Assert-Equal ([SelfX.SelfXNative]::SetBackdrop($bad, $true)) $false "built library: SetBackdrop refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::SetDarkFrame($bad, $true)) $false "built library: SetDarkFrame refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::SetRoundCorners($bad)) $false "built library: SetRoundCorners refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($bad, 0x0072BC)) $false "built library: SetCaptionColor refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::GetWindowDpiLevel($bad)) 'Unknown' "built library: GetWindowDpiLevel refuses the handle $bad"
			$l = 1; $t = 1; $r = 1; $b = 1
			Assert-Equal ([SelfX.SelfXNative]::GetCaptionButtonBounds($bad, [ref]$l, [ref]$t, [ref]$r, [ref]$b)) $false "built library: GetCaptionButtonBounds refuses the handle $bad"
			Assert-Equal "$l,$t,$r,$b" '0,0,0,0' "built library: GetCaptionButtonBounds gives zero bounds for the handle $bad"
		}
		$foreign = @([Diagnostics.Process]::GetProcesses() | Where-Object { $_.Id -ne $PID -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1)
		if ($foreign.Count -eq 1) {
			$handle = $foreign[0].MainWindowHandle
			Assert-Equal ([SelfX.SelfXNative]::SetBackdrop($handle, $true)) $false 'built library: SetBackdrop refuses a window of another process'
			Assert-Equal ([SelfX.SelfXNative]::SetDarkFrame($handle, $true)) $false 'built library: SetDarkFrame refuses a window of another process'
			Assert-Equal ([SelfX.SelfXNative]::SetRoundCorners($handle)) $false 'built library: SetRoundCorners refuses a window of another process'
			Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($handle, 0x0072BC)) $false 'built library: SetCaptionColor refuses a window of another process'
			Assert-Equal ([SelfX.SelfXNative]::GetWindowDpiLevel($handle)) 'Unknown' 'built library: GetWindowDpiLevel refuses a window of another process'
			Assert-Equal (Get-SelfXCaptionButtonBounds -Handle $handle) $null 'built library: no bounds of a window of another process'
		}
		# A hidden window of this test: the methods accept it (never shown, closed at once).
		Add-Type -AssemblyName System.Windows.Forms
		$probe = New-Object System.Windows.Forms.Form
		try {
			$probe.ShowInTaskbar = $false
			$own = $probe.Handle
			Assert-Equal ([SelfX.SelfXNative]::GetWindowDpiLevel($own)) 'PerMonitorV2' 'built library: a window of a Per Monitor v2 thread is Per Monitor v2'
			foreach ($rgb in -2, 0x1000000, [int]::MinValue, [int]::MaxValue) { Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, $rgb)) $false "built library: SetCaptionColor refuses the value $rgb" }
			# The frame attributes exist from build 22000 (Windows 11); the CI may run on an older Windows Server.
			if ([Environment]::OSVersion.Version.Build -ge 22000) {
				Assert-Equal ([SelfX.SelfXNative]::SetDarkFrame($own, $true)) $true 'built library: SetDarkFrame accepts a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetRoundCorners($own)) $true 'built library: SetRoundCorners accepts a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, 0x0072BC)) $true 'built library: SetCaptionColor accepts a color for a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, -1)) $true 'built library: SetCaptionColor accepts the default of Windows'
			}
			Assert-Equal (Set-SelfXWindowMaterial -Handle $own -Mode Solid -DarkFrame $false) 'Solid' 'Set-SelfXWindowMaterial: Solid stays Solid'
		}
		finally { $probe.Dispose() }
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
	$dpiCall = $gui.IndexOf('$Global:SelfX_Dpi = Initialize-SelfXDpi')
	Assert-Equal ($dpiCall -gt $gui.IndexOf('$Global:SelfX_Native = Initialize-SelfXNative') -and $dpiCall -lt $gui.IndexOf('[Windows.Markup.XamlReader]::Load') -and $dpiCall -lt $gui.IndexOf('New-Object System.Windows.')) $true 'Self_X.ps1 sets the DPI of the UI thread after loading the library and before the first WPF object'
	$trayDpi = $tray.IndexOf('$Global:Tray_Dpi = Initialize-SelfXDpi')
	Assert-Equal ($trayDpi -gt $tray.IndexOf('$Global:Tray_Native = Initialize-SelfXNative') -and $trayDpi -lt $tray.IndexOf('New-Object System.Windows.Forms.')) $true 'SelfX_Tray.ps1 sets the DPI of the UI thread before the first menu or icon'
	Assert-Equal ($gui.Contains('Set-SelfXWindowMaterial -Handle $Global:SelfX_Hwnd') -and $gui.Contains('Get-SelfXMaterialMode -HighContrast')) $true 'Self_X.ps1 sets the frame only through the helpers of SelfXNative.ps1'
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
