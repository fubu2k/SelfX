<#
.SYNOPSIS
    Tests the check of SelfXNative.dll before it is loaded (native calls of the window and the status icon).

.DESCRIPTION
    Dot-sources Sources\SelfXNative.ps1 and runs it against a temporary "install folder" with a stand-in file (plain bytes, no
    real DLL), a hash list like the one the package build writes and, where Windows allows it, junctions. Nothing is
    installed and nothing on this computer is changed.
    Checked: the unchanged folder is accepted and the DLL stays open (no writing while the check holds it); a changed, missing,
    additional or unlisted file, a sub folder, a link (folder, entry), a missing, broken, oversized or unknown list, an invalid
    hash and a list without SelfXNative.dll are refused and leave no handle open; the same for the list of the programs
    (SelfX.Binaries.json, -List Binaries, used by the package wizard); Import-SelfXNative refuses before it loads
    anything; Initialize-SelfXNative returns $false when the check fails; without the library the pipe client cannot confirm
    the service (no request is sent, also no reading one); the window, the status icon and the pipe client use the library
    only after Initialize-SelfXNative and compile nothing on the device. With a built Bin\Native\SelfXNative.dll the real
    library is also loaded and its invalid inputs are checked (nothing is changed: no window, no icon, no service).
    The window helpers of SelfXNative.ps1: Get-SelfXMaterialMode (table of all fallback cases), Get-SelfXTransparencyEnabled
    (a test key below HKCU, removed afterwards), and that Initialize-SelfXDpi, Set-SelfXWindowMaterial and
    Get-SelfXCaptionButtonBounds do nothing without the library. With the built library: the DPI awareness of this test thread
    becomes Per Monitor v2, the window methods refuse a zero, an invalid and a foreign window (a hidden window of a child process that
    the test starts and ends), and they work on a hidden window of this test (created and closed by the test); Mica refused gives
    Solid. Pure functions with tables: Get-SelfXCaptionColor (also invalid values), Get-SelfXTitleBarHeight, Get-SelfXMaximizedOverhang.
    The window and the status icon set the DPI awareness before their first window.
    PowerShell 7 (the library needs SHA256.HashData): pwsh -NoProfile -File .\Test-NativeLoad.ps1

.NOTES
    Name    : Test-NativeLoad.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI; not installed)
    Version : 3.1.9
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (check of SelfXNative.dll before it is loaded).
    3.1.0    2026-11-30  fubu2k               DPI of the UI thread and window frame: methods of the library, the helpers of SelfXNative.ps1, the
                                              order in the window and the status icon.
    3.1.0    2026-11-30  fubu2k               Review: thirteen methods (GetCaptionFrameMetrics) and the same list as the CI; a window of another
                                              process from an own child process (a visible "skipped:" line otherwise); Mica refused gives Solid;
                                              tables of Get-SelfXCaptionColor, Get-SelfXTitleBarHeight and Get-SelfXMaximizedOverhang;
                                              Set-SelfXWindowMaterial returns Mode, CaptionApplied and DarkFrameApplied.
    3.1.1    2026-12-02  fubu2k               B33: fourteen methods (AllowForeground) and the same list as the CI; AllowForeground refuses 0,
                                              ASFW_ANY, the own process, a missing process and a process of another session.
    3.1.1    2026-12-02  fubu2k               B33, review: a visible "skipped:" line when the check with another session cannot run.
    3.1.1    2026-12-02  fubu2k               B14: -List Binaries (SelfX.Binaries.json, ManifestVersion 3, section Binaries): accepted, changed,
                                              missing, wrong version, wrong or missing section, oversized, additional DLL; the default keeps
                                              SelfX.Code.json and its messages; an unknown kind of list is refused.
    3.1.1    2026-12-03  fubu2k               B32: SelfXTrayIcon refuses zero, negative and invalid handles, invalid GUIDs and paths, a window of this
                                              process and of a program other than SelfX.exe, and a window that does not accept the registration;
                                              with the built SelfX.exe /tray and a stand-in SelfX_Tray.ps1 the host passes its window, accepts the
                                              own PowerShell and ends with it (a visible "skipped:" line without Bin\SelfX.exe).
    3.1.1    2026-12-03  fubu2k               B32 review: the host refuses this test process (not its PowerShell child) while the stand-in waits
                                              for a release file; constants of the callbacks (NIN_SELECT, WM_LBUTTONDBLCLK, lock time) and the
                                              events of SelfXTrayIcon.
    3.1.1    2026-12-03  fubu2k               B34: sixteen methods (ResyncWindowSize, GetClientSize) and the same list as the CI; both refuse zero,
                                              invalid and foreign windows (the foreign window keeps its size) and a window of another thread;
                                              tables of ConvertTo-SelfXDevicePixel, Test-SelfXLayoutFit and Get-SelfXWindowBoundsDip with the
                                              values measured for B34.
    3.1.2    2026-12-03  fubu2k               B67: seventeen methods (ResendMaximizedSize): refuses zero, invalid, foreign, other-thread and not maximized
                                              windows; a maximized window of this thread gets WM_SIZE and stays maximized at its size.
    3.1.3    2026-12-06  fubu2k               F11: without the library the pipe client sends no request at all (also no PING, STATUS or HEALTH).
    3.1.4    2026-12-06  fubu2k               F9: without the library a request to a published pipe name (-Published) is refused before anything is
                                              sent, also PING, and counts as not sent; control without -Published on a test pipe (network denied)
    3.1.5    2026-12-07  fubu2k               F5: eighteen methods (GetDriveRemoteName): state 0 and no path for a local drive, a free letter and every text that is no drive letter
    3.1.6    2026-12-08  fubu2k               New GUID of the icon (new path of SelfX.exe)
    3.1.7    2026-12-10  fubu2k               F12: nineteen methods (ActivateInputLocale): refuses zero, invalid and foreign windows and every layout ID
                                              that is not of the form 0000xxxx; with the layout that is active now it changes nothing (1 or 2);
                                              table of Get-SelfXKeyboardSessionLayoutId
    3.1.8    2026-12-25  fubu2k               SelfXUserStart: OpenUriAsShellUser refuses everything but the addresses of SelfX; IsShellToken
    3.1.9    2026-12-28  fubu2k               Twenty methods (GetEntraJoinState): -1, 0 or 1, the same as dsregcmd.exe of the device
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

	# --- the list of the programs (SelfX.Binaries.json of Bin; used by the package wizard with -List Binaries): ManifestVersion 3, section Binaries ---
	function Write-BinariesList([hashtable]$Binaries, $Version = 3, [string]$Section = 'Binaries') {
		$data = [ordered]@{ ManifestVersion = $Version; ToolVersion = '9.9.9' }
		if ($Section) { $data[$Section] = $Binaries }
		[IO.File]::WriteAllText((Join-Path $install 'SelfX.Binaries.json'), ($data | ConvertTo-Json -Depth 4))
	}
	function Assert-BinariesRefused([string]$Pattern, [string]$Message) {
		Assert-Throws { Test-SelfXNativeFiles -InstallFolder $install -List Binaries } $Pattern $Message
		Assert-Equal ($null -eq $Script:SelfXNativeHandle) $true "${Message}: no handle stays open"
	}
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) }
	Test-SelfXNativeFiles -InstallFolder $install -List Binaries
	Assert-Equal ($null -ne $Script:SelfXNativeHandle) $true 'Binaries: a matching SelfX.Binaries.json is accepted and the DLL is kept open'
	Close-Handle
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) }; [IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 9))
	Assert-BinariesRefused 'SelfXNative\.dll does not match SelfX\.Binaries\.json\.$' 'Binaries: a changed SelfXNative.dll is refused'
	New-Install
	Assert-BinariesRefused '^SelfX\.Binaries\.json is missing\.$' 'Binaries: SelfX.Code.json is not used in place of SelfX.Binaries.json'
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) } 1
	Assert-BinariesRefused '^SelfX\.Binaries\.json has an unknown format\.$' 'Binaries: ManifestVersion 1 is refused'
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) } 3 'Files'
	Assert-BinariesRefused 'unknown format' 'Binaries: a list with the section Files instead of Binaries is refused'
	New-Install; Write-BinariesList @{} 3 ''
	Assert-BinariesRefused 'unknown format' 'Binaries: a list without a section is refused'
	New-Install; Write-BinariesList @{ 'Tool_Config.xml' = ('AB' * 32) }
	Assert-BinariesRefused 'SelfXNative\.dll is not listed in SelfX\.Binaries\.json' 'Binaries: a list without SelfXNative.dll is refused'
	New-Install; [IO.File]::WriteAllText((Join-Path $install 'SelfX.Binaries.json'), ('{"ManifestVersion":3,"Binaries":{"x":"' + ('A' * 1100000) + '"}}'))
	Assert-BinariesRefused 'SelfX\.Binaries\.json is too large' 'Binaries: an oversized list is refused'
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) }; [IO.File]::WriteAllBytes((Join-Path $native 'Extra.dll'), [byte[]](1))
	Assert-BinariesRefused 'Extra\.dll is not expected' 'Binaries: an additional DLL is refused'
	# The window and the status icon (no -List) keep SelfX.Code.json and the same messages.
	New-Install; Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')) }; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) }
	Assert-Refused '^SelfXNative\.dll is not listed in SelfX\.Code\.json\.$' 'default: SelfX.Binaries.json is never used without -List Binaries'
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 9))
	Assert-Refused '^Native\\SelfXNative\.dll does not match SelfX\.Code\.json\.$' 'default: the message names SelfX.Code.json as before'
	New-Install; Remove-Item -LiteralPath (Join-Path $install 'SelfX.Code.json')
	Assert-Refused '^SelfX\.Code\.json is missing\.$' 'default: a missing SelfX.Code.json gives the message as before'
	Assert-Throws { Test-SelfXNativeFiles -InstallFolder $install -List 'Other' } 'Other' 'an unknown kind of list is refused'
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = (Get-Hash $dll) }
	Assert-Throws { Import-SelfXNative -InstallFolder $install -List Binaries } 'load|format|assembly' 'Import-SelfXNative -List Binaries: a checked file reaches the loader (stand-in bytes are no assembly)'
	Close-Handle
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install -List Binaries) $false 'Initialize-SelfXNative -List Binaries: stand-in bytes give $false'
	Close-Handle
	New-Install; Write-BinariesList @{ 'Native/SelfXNative.dll' = ('0' * 64) }
	Assert-Equal (Initialize-SelfXNative -InstallFolder $install -List Binaries) $false 'Initialize-SelfXNative -List Binaries: a changed DLL gives $false'
	Close-Handle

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

	# --- the pipe client without the library: the server cannot be confirmed (-1), so no request is sent (F11: also no PING, STATUS, HEALTH) ---
	. (Join-Path $sources 'SelfXServiceClient.ps1')
	$unconnected = New-Object System.IO.Pipes.NamedPipeClientStream('.', ('SelfX.Test.' + [guid]::NewGuid().ToString('N')), [System.IO.Pipes.PipeDirection]::InOut)
	try {
		Assert-Equal (Get-SelfXPipeServerState -Pipe $unconnected) -1 'pipe client: without SelfXNative.dll the state cannot be determined'
		Assert-Throws { Test-SelfXPipeServer -Pipe $unconnected } 'could not be confirmed' 'pipe client: without SelfXNative.dll no request is sent (an action, PING, STATUS or HEALTH)'
	}
	finally { $unconnected.Dispose() }

	# F9: a name published in the service key (-Published) needs the confirmed service for every request, also PING: without the library
	# nothing is sent and the request counts as not sent (the client may then try the fixed name). Control: the same pipe without
	# -Published (a test name) gets the request. The server is a pipe of this test (network access denied) in a thread of its own.
	Add-Type -AssemblyName System.IO.Pipes.AccessControl
	$f9Server = {
		param([string]$Name, [string]$Sid)
		$security = New-Object System.IO.Pipes.PipeSecurity
		$security.AddAccessRule((New-Object System.IO.Pipes.PipeAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-2')), [System.IO.Pipes.PipeAccessRights]::FullControl, [System.Security.AccessControl.AccessControlType]::Deny)))
		$security.AddAccessRule((New-Object System.IO.Pipes.PipeAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), [System.IO.Pipes.PipeAccessRights]::FullControl, [System.Security.AccessControl.AccessControlType]::Allow)))
		$server = [System.IO.Pipes.NamedPipeServerStreamAcl]::Create($Name, [System.IO.Pipes.PipeDirection]::InOut, 1, [System.IO.Pipes.PipeTransmissionMode]::Byte, [System.IO.Pipes.PipeOptions]'Asynchronous, FirstPipeInstance', 0, 0, $security)
		try {
			if (-not $server.WaitForConnectionAsync().Wait(10000)) { return 'no connection' }
			$buffer = New-Object byte[] 64
			$read = $server.ReadAsync($buffer, 0, $buffer.Length)
			if (-not $read.Wait(3000) -or $read.Result -le 0) { return '' }
			$text = [Text.Encoding]::UTF8.GetString($buffer, 0, $read.Result)
			$answer = [Text.Encoding]::UTF8.GetBytes("PONG 1.3.0`n")
			$server.Write($answer, 0, $answer.Length)
			$server.Flush()
			$server.WaitForPipeDrain()
			return $text.Trim()
		}
		finally { $server.Dispose() }
	}
	$f9Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$f9Name = 'SelfX.Test.F9.' + [guid]::NewGuid().ToString('N')
	$f9Job = Start-ThreadJob -ScriptBlock $f9Server -ArgumentList $f9Name, $f9Sid
	$f9Sent = $false
	$f9Error = ''
	try { [void](Invoke-SelfXPipeRequest -Request 'PING' -PipeName $f9Name -ConnectTimeoutMs 5000 -Published -Sent ([ref]$f9Sent)) } catch { $f9Error = $_.Exception.Message }
	$f9Received = "$(Receive-Job -Job $f9Job -Wait -AutoRemoveJob)"
	Assert-Equal ($f9Error -match 'could not be confirmed') $true "pipe client (F9): without SelfXNative.dll a PING to a published name is refused ($f9Error)"
	Assert-Equal "$f9Sent/$f9Received" 'False/' 'pipe client (F9): nothing is sent to a published name that is not confirmed, and the request counts as not sent'
	$f9Name = 'SelfX.Test.F9.' + [guid]::NewGuid().ToString('N')
	$f9Job = Start-ThreadJob -ScriptBlock $f9Server -ArgumentList $f9Name, $f9Sid
	$f9Sent = $false
	$f9Answer = ''
	try { $f9Answer = Invoke-SelfXPipeRequest -Request 'PING' -PipeName $f9Name -ConnectTimeoutMs 5000 -Sent ([ref]$f9Sent) } catch { $f9Answer = 'error: ' + $_.Exception.Message }
	$f9Received = "$(Receive-Job -Job $f9Job -Wait -AutoRemoveJob)"
	Assert-Equal "$f9Sent/$f9Received/$f9Answer" 'True/PING/PONG 1.3.0' 'pipe client (F9, control): a test name without -Published gets the request and the flag "sent"'

	# --- window helpers without the library: nothing happens, the window stays opaque ---
	Assert-Equal ($null -eq ('SelfX.SelfXNative' -as [type])) $true 'helpers: the library is not loaded yet'
	Assert-Equal (Initialize-SelfXDpi).Result 'NoLibrary' 'Initialize-SelfXDpi: without the library nothing is changed'
	$none = Set-SelfXWindowMaterial -Handle ([IntPtr]::new(1)) -Mode Mica -DarkFrame $true -CaptionColor 0x0072BC
	Assert-Equal "$($none.Mode)/$($none.CaptionApplied)/$($none.DarkFrameApplied)" 'Solid/False/False' 'Set-SelfXWindowMaterial: without the library the window stays opaque and nothing is applied (the window paints its title bar)'
	Assert-Equal ($null -eq (Get-SelfXCaptionButtonBounds -Handle ([IntPtr]::new(1)))) $true 'Get-SelfXCaptionButtonBounds: without the library no bounds'
	Assert-Equal ($null -eq (Get-SelfXCaptionFrameMetrics -Handle ([IntPtr]::new(1)))) $true 'Get-SelfXCaptionFrameMetrics: without the library no metrics'
	# B34: re-sync of the window size after a change of the display scaling and the client size (no library: nothing happens).
	$hasResync = [bool](Get-Command Invoke-SelfXWindowResync -ErrorAction SilentlyContinue)
	$hasClient = [bool](Get-Command Get-SelfXClientSize -ErrorAction SilentlyContinue)
	Assert-Equal $hasResync $true 'B34: Invoke-SelfXWindowResync exists'
	Assert-Equal $hasClient $true 'B34: Get-SelfXClientSize exists'
	if ($hasResync) { Assert-Equal (Invoke-SelfXWindowResync -Handle ([IntPtr]::new(1))) $false 'Invoke-SelfXWindowResync: without the library nothing happens (false)' }
	if ($hasClient) { Assert-Equal ($null -eq (Get-SelfXClientSize -Handle ([IntPtr]::new(1)))) $true 'Get-SelfXClientSize: without the library no size' }

	# --- Get-SelfXCaptionColor: company color, else the window color in Solid, else -1; only checked color values ---
	$captionCases = @(
		@{ B = '#0072BC'; M = 'Mica'; W = '#F2F2F4'; E = 0x0072BC; T = 'company color with Mica' },
		@{ B = '#0072BC'; M = 'Solid'; W = '#F2F2F4'; E = 0x0072BC; T = 'company color wins over the window color' },
		@{ B = '#800072bc'; M = 'Solid'; W = ''; E = 0x0072BC; T = 'company color #AARRGGBB, alpha ignored, lower case' },
		@{ B = ' #FFFFFF '; M = 'Mica'; W = ''; E = 0xFFFFFF; T = 'white with spaces' },
		@{ B = '#000000'; M = 'Mica'; W = ''; E = 0; T = 'black' },
		@{ B = ''; M = 'Solid'; W = '#F2F2F4'; E = 0xF2F2F4; T = 'no company color, Solid: window color' },
		@{ B = ''; M = 'Mica'; W = '#F2F2F4'; E = -1; T = 'no company color, Mica: default of Windows' },
		@{ B = 'blue'; M = 'Solid'; W = '#1A1A1F'; E = 0x1A1A1F; T = 'a color name is not used' },
		@{ B = '#12345'; M = 'Solid'; W = ''; E = -1; T = 'five digits are not used' },
		@{ B = '#1234567'; M = 'Mica'; W = ''; E = -1; T = 'seven digits are not used' },
		@{ B = '#GGGGGG'; M = 'Mica'; W = ''; E = -1; T = 'not hexadecimal' },
		@{ B = '0072BC'; M = 'Mica'; W = ''; E = -1; T = 'without #' },
		@{ B = "#0072BC`n#FF0000"; M = 'Mica'; W = ''; E = -1; T = 'two lines' },
		@{ B = '-1'; M = 'Mica'; W = ''; E = -1; T = 'a number is not a color' },
		@{ B = $null; M = $null; W = $null; E = -1; T = 'nothing given' },
		@{ B = ''; M = 'other'; W = 'x'; E = -1; T = 'unknown mode counts as Solid, invalid window color' },
		@{ B = ''; M = 'other'; W = '#202026'; E = 0x202026; T = 'unknown mode counts as Solid (opaque)' }
	)
	foreach ($case in $captionCases) {
		$value = Get-SelfXCaptionColor -BrandColor $case.B -Mode $case.M -WindowColor $case.W
		Assert-Equal $value $case.E "Get-SelfXCaptionColor: $($case.T)"
		Assert-Equal ($value -ge -1 -and $value -le 0xFFFFFF) $true "Get-SelfXCaptionColor: $($case.T) stays in the range -1 to 0xFFFFFF"
	}

	# --- Get-SelfXTitleBarHeight: band of Windows with a caption color, buttons otherwise (values in physical pixels) ---
	# Measured with Windows 11 build 26300 at 100 %: buttons end at 30, the band at 31 (maximized: 37 from the top of the window, 8 of it
	# above the screen). Caption 23, sizing border 4, padded border 4, visible border 1.
	$heightCases = @(
		@{ S = 1; Mx = $false; O = 0; B = 30; C = $true; E = 31; T = '100 %, caption color: ends with the band' },
		@{ S = 1; Mx = $true; O = 8; B = 30; C = $true; E = 29; T = '100 %, maximized, caption color: ends with the band' },
		@{ S = 1; Mx = $false; O = 0; B = 30; C = $false; E = 30; T = '100 %, Mica: as high as the buttons' },
		@{ S = 1; Mx = $true; O = 8; B = 30; C = $false; E = 22; T = '100 %, maximized, Mica: as high as the visible buttons' },
		@{ S = 1.5; Mx = $false; O = 0; B = 45; C = $true; Cp = 34; F = 6; P = 6; V = 2; E = (46 / 1.5); T = '150 %, caption color (system metrics of the window DPI)' },
		@{ S = 2; Mx = $false; O = 0; B = 60; C = $false; Cp = 46; F = 8; P = 8; V = 2; E = 30; T = '200 %, Mica: buttons in device independent units' },
		@{ S = 1; Mx = $false; O = 0; B = 40; C = $true; E = 40; T = 'caption color, buttons lower than the band: never above the buttons' },
		@{ S = 1; Mx = $false; O = 0; B = 30; C = $true; Cp = 0; E = 30; T = 'caption color without metrics: as high as the buttons' },
		@{ S = 1; Mx = $false; O = 0; B = 0; C = $false; Fb = 31; E = 31; T = 'no library: fallback from the system metrics' },
		@{ S = 1; Mx = $false; O = 0; B = 0; C = $false; Fb = 0; E = 16; T = 'nothing known: minimum height' },
		@{ S = 0; Mx = $false; O = 0; B = 30; C = $false; E = 30; T = 'invalid scale counts as 100 %' },
		@{ S = [double]::NaN; Mx = $true; O = [double]::NaN; B = 30; C = $false; E = 30; T = 'NaN scale and overhang are ignored' },
		@{ S = 1; Mx = $false; O = 8; B = 30; C = $false; E = 30; T = 'an overhang counts only while maximized' }
	)
	foreach ($case in $heightCases) {
		$cap = $(if ($case.ContainsKey('Cp')) { $case.Cp } else { 23 })
		$frame = $(if ($case.ContainsKey('F')) { $case.F } else { 4 })
		$pad = $(if ($case.ContainsKey('P')) { $case.P } else { 4 })
		$vis = $(if ($case.ContainsKey('V')) { $case.V } else { 1 })
		$fallback = $(if ($case.ContainsKey('Fb')) { $case.Fb } else { 31 })
		$value = Get-SelfXTitleBarHeight -DpiScale $case.S -Maximized $case.Mx -OverhangPx $case.O -ButtonBottom $case.B -CaptionColorApplied $case.C `
			-CaptionPx $cap -SizeFramePx $frame -PaddedBorderPx $pad -VisibleBorderPx $vis -FallbackHeight $fallback
		Assert-Equal ([Math]::Round($value, 4)) ([Math]::Round($case.E, 4)) "Get-SelfXTitleBarHeight: $($case.T)"
	}

	# --- Get-SelfXMaximizedOverhang: overhang of a maximized window beyond the work area (physical pixels) ---
	$overhangCases = @(
		@{ L = -8; T = -8; WL = 0; WT = 0; E = 8; X = '100 %: 8 pixels (sizing border 4 + padded border 4)' },
		@{ L = -11; T = -11; WL = 0; WT = 0; E = 11; X = '150 %' },
		@{ L = 1912; T = -8; WL = 1920; WT = 0; E = 8; X = 'second screen on the right' },
		@{ L = -8; T = 40; WL = 0; WT = 48; E = 8; X = 'taskbar at the top' },
		@{ L = -1928; T = -8; WL = -1920; WT = 0; E = 8; X = 'screen left of the primary one (negative coordinates)' },
		@{ L = 100; T = 100; WL = 0; WT = 0; E = $null; X = 'not maximized: no overhang' },
		@{ L = 0; T = 0; WL = 0; WT = 0; E = $null; X = 'window on the edge: no overhang' },
		@{ L = -500; T = -500; WL = 0; WT = 0; E = $null; X = 'implausibly large: not used' },
		@{ L = [double]::NaN; T = [double]::NaN; WL = 0; WT = 0; E = $null; X = 'NaN: not used' }
	)
	foreach ($case in $overhangCases) {
		Assert-Equal "$(Get-SelfXMaximizedOverhang -WindowLeft $case.L -WindowTop $case.T -WorkLeft $case.WL -WorkTop $case.WT)" "$($case.E)" "Get-SelfXMaximizedOverhang: $($case.X)"
	}

	# --- B34: pixels of a size in device independent units and the check "the layout fits the window" ---
	# Windows scales with MulDiv(value, dpi, 96): the result is rounded to the nearest pixel, a half away from zero. Values measured on
	# Windows 11 build 26300 (window 1106 x 747 device independent units).
	$hasPixel = [bool](Get-Command ConvertTo-SelfXDevicePixel -ErrorAction SilentlyContinue)
	$hasFit = [bool](Get-Command Test-SelfXLayoutFit -ErrorAction SilentlyContinue)
	Assert-Equal $hasPixel $true 'B34: ConvertTo-SelfXDevicePixel exists'
	Assert-Equal $hasFit $true 'B34: Test-SelfXLayoutFit exists'
	if ($hasPixel) {
		$pixelCases = @(
			@{ V = 1106; D = 96; E = 1106; X = '100 %' },
			@{ V = 1106; D = 120; E = 1383; X = '125 %: 1382.5 is rounded up' },
			@{ V = 1106; D = 144; E = 1659; X = '150 % (measured)' },
			@{ V = 1106; D = 168; E = 1936; X = '175 %: 1935.5 is rounded up' },
			@{ V = 1106; D = 192; E = 2212; X = '200 % (measured)' },
			@{ V = 747.3333333333334; D = 144; E = 1121; X = '150 %, height of WPF (measured 1121)' },
			@{ V = 747.5; D = 192; E = 1495; X = '200 %, height of WPF (measured 1495)' },
			@{ V = 1105; D = 144; E = 1658; X = '150 %: 1657.5 is rounded up' },
			@{ V = 0; D = 192; E = 0; X = 'zero stays zero' },
			@{ V = 1106; D = 0; E = $null; X = 'DPI 0 is not a DPI' },
			@{ V = 1106; D = 2000; E = $null; X = 'DPI above 960 is not used' },
			@{ V = -1; D = 96; E = $null; X = 'a negative size is not used' },
			@{ V = [double]::NaN; D = 96; E = $null; X = 'NaN is not used' },
			@{ V = [double]::PositiveInfinity; D = 96; E = $null; X = 'infinity is not used' }
		)
		foreach ($case in $pixelCases) { Assert-Equal "$(ConvertTo-SelfXDevicePixel -Value $case.V -Dpi $case.D)" "$($case.E)" "ConvertTo-SelfXDevicePixel: $($case.X)" }
	}
	if ($hasFit) {
		$fitCases = @(
			@{ W = 829.5; H = 560.5; D = 192; CW = 2212; CH = 1495; E = $false; X = '150 -> 200 %: layout of the old pixel size (measured, B34)' },
			@{ W = 1106; H = 747.5; D = 192; CW = 2212; CH = 1495; E = $true; X = '150 -> 200 % after the re-sync (measured)' },
			@{ W = 1474.6666666666667; H = 996.6666666666666; D = 144; CW = 1659; CH = 1121; E = $false; X = '200 -> 150 %: layout too large (measured, B34)' },
			@{ W = 1106; H = 747.3333333333334; D = 144; CW = 1659; CH = 1121; E = $true; X = '200 -> 150 % after the re-sync' },
			@{ W = 1106; H = 747; D = 96; CW = 1106; CH = 747; E = $true; X = '100 %: equal' },
			@{ W = 1108; H = 747; D = 96; CW = 1106; CH = 747; E = $true; X = '2 pixels off: within the tolerance' },
			@{ W = 1109; H = 747; D = 96; CW = 1106; CH = 747; E = $false; X = '3 pixels off: does not fit' },
			@{ W = 1106; H = 744; D = 96; CW = 1106; CH = 747; E = $false; X = 'height 3 pixels off: does not fit' },
			@{ W = 1106; H = 747; D = 96; CW = 0; CH = 747; E = $false; X = 'no client width: not judged as fitting' },
			@{ W = 1106; H = 747; D = 0; CW = 1106; CH = 747; E = $false; X = 'no DPI: not judged as fitting' },
			@{ W = [double]::NaN; H = 747; D = 96; CW = 1106; CH = 747; E = $false; X = 'NaN layout: not judged as fitting' }
		)
		foreach ($case in $fitCases) { Assert-Equal (Test-SelfXLayoutFit -LayoutWidth $case.W -LayoutHeight $case.H -Dpi $case.D -ClientWidth $case.CW -ClientHeight $case.CH) $case.E "Test-SelfXLayoutFit: $($case.X)" }
	}

	# --- B34: size saved on closing after a change of the scaling, from pixels (values measured on Windows 11 build 26300) ---
	# F12: only a layout ID whose keyboard is the default device of its own language gives a layout ID for the session.
	foreach ($case in @(@('0407:00000407', '00000407'), @('0807:00000807', '00000807'), @('040c:0000040c', '0000040C'), @('0C07:00000407', ''), @('0C0A:0000040A', ''),
			@('0413:00020409', ''), @('0407:00010407', ''), @('0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}', ''), @('', ''), @($null, ''),
			@('0407:00000407 ', ''), @("0407:00000407`n", ''), @('0407:000004070', ''))) {
		Assert-Equal (Get-SelfXKeyboardSessionLayoutId $case[0]) $case[1] "F12: layout ID for the session of '$($case[0])'"
	}
	$hasBounds = [bool](Get-Command Get-SelfXWindowBoundsDip -ErrorAction SilentlyContinue)
	Assert-Equal $hasBounds $true 'B34: Get-SelfXWindowBoundsDip exists'
	if ($hasBounds) {
		$boundsCases = @(
			@{ L = 2181; T = 72; W = 1659; H = 1121; D = 144; E = '1454,48,1106,747'; X = '150 % (measured window)' },
			@{ L = 1372; T = 10; W = 2212; H = 1494; D = 192; E = '686,5,1106,747'; X = '200 % (measured window)' },
			@{ L = 2734; T = 72; W = 1106; H = 747; D = 96; E = '2734,72,1106,747'; X = '100 %: unchanged' },
			@{ L = -13; T = -13; W = 3866; H = 1530; D = 192; E = '-7,-7,1933,765'; X = 'negative position: a half away from zero' },
			@{ L = 0; T = 0; W = 1659; H = 1121; D = 120; E = '0,0,1327,897'; X = '125 %' },
			@{ L = 0; T = 0; W = 0; H = 747; D = 96; E = ''; X = 'no width: not used' },
			@{ L = 0; T = 0; W = 1106; H = 747; D = 0; E = ''; X = 'DPI 0: not used' },
			@{ L = [double]::NaN; T = 0; W = 1106; H = 747; D = 96; E = ''; X = 'NaN: not used' }
		)
		foreach ($case in $boundsCases) {
			$b = Get-SelfXWindowBoundsDip -LeftPx $case.L -TopPx $case.T -WidthPx $case.W -HeightPx $case.H -Dpi $case.D
			Assert-Equal $(if ($b) { "$($b.Left),$($b.Top),$($b.Width),$($b.Height)" } else { '' }) $case.E "Get-SelfXWindowBoundsDip: $($case.X)"
		}
	}

	# --- Get-SelfXCaptionButtonFallbackWidth: never narrower than the buttons of Windows 11 (measured 153 pixels at 100 %) ---
	$widthCases = @(
		@{ B = 36; C = 23; F = 4; R = 4; E = 154; X = '100 %: wider than the measured 153' },
		@{ B = 60; C = 23; F = 4; R = 4; E = 196; X = 'wide buttons of SM_CXSIZE are used' },
		@{ B = 0; C = 0; F = 0; R = 0; E = 138; X = 'nothing known: last resort' },
		@{ B = -5; C = [double]::NaN; F = 9999; R = 4; E = 146; X = 'invalid values count as 0' }
	)
	foreach ($case in $widthCases) {
		Assert-Equal (Get-SelfXCaptionButtonFallbackWidth -ButtonWidth $case.B -CaptionHeight $case.C -FrameRight $case.F -ResizeRight $case.R) $case.E "Get-SelfXCaptionButtonFallbackWidth: $($case.X)"
	}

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
		# Same list as the step "SelfXNative.dll loads in PowerShell 7" of .github\workflows\service-ci.yml.
		Assert-Equal ($methods -join ',') 'ActivateInputLocale,AllowForeground,DestroyIcon,EnsurePerMonitorV2Thread,GetCaptionButtonBounds,GetCaptionFrameMetrics,GetClientSize,GetDriveRemoteName,GetEntraJoinState,GetPipeServerState,GetThreadDpiLevel,GetWindowDpiLevel,ResendMaximizedSize,ResyncWindowSize,SetBackdrop,SetCaptionColor,SetDarkFrame,SetProcessAppId,SetRoundCorners,SetWindowIdentity' 'built library: exactly the twenty public methods'
		# B32: SelfXTrayIcon (status icon on the window of SelfX.exe /tray). Only refusals here; nothing is shown in the notification area.
		$trayType = [SelfX.SelfXTrayIcon]
		Assert-Equal ($trayType.GetMethods([Reflection.BindingFlags]'Public,Static,DeclaredOnly') | ForEach-Object Name | Sort-Object -Unique) 'Create' 'built library: SelfXTrayIcon has one public static method (Create)'
		Assert-Equal "$([SelfX.SelfXTrayIcon]::RegisterMessage),$([SelfX.SelfXTrayIcon]::CallbackMessage)" '33025,33026' 'built library: the messages of SelfXTrayIcon are WM_APP + 0x101 and + 0x102'
		# B32 review: callbacks measured on Windows 11 26H2 (build 26300): Enter, Space and a single click give WM_LBUTTONDOWN, WM_LBUTTONUP and
		# NIN_SELECT (0x400); a double click gives a second NIN_SELECT after WM_LBUTTONDBLCLK (0x203). Both open the device status once.
		$privateConst = { param($Name) $field = [SelfX.SelfXTrayIcon].GetField($Name, [Reflection.BindingFlags]'NonPublic,Static'); if ($field -and $field.IsLiteral) { $field.GetRawConstantValue() } else { 'missing' } }
		foreach ($case in @(@('NinSelect', 0x400), @('WmLButtonDblClk', 0x203), @('WmContextMenu', 0x7B), @('NinBalloonUserClick', 0x405), @('MinSelectLockMs', 1000))) {
			Assert-Equal (& $privateConst $case[0]) $case[1] "built library: SelfXTrayIcon.$($case[0]) is $($case[1])"
		}
		Assert-Equal (@($trayType.GetEvents() | ForEach-Object Name | Sort-Object) -join ',') 'BalloonClick,ContextMenu,Restored,Select' 'built library: SelfXTrayIcon has the events BalloonClick, ContextMenu, Restored and Select'
		$trayGuid = '7b7b30be-56b0-40e1-a37d-449e68944dc9'
		$fakeHost = Join-Path $root 'SelfX.exe'
		foreach ($case in @(@(0, $fakeHost, $trayGuid, 'a zero handle'), @(-1, $fakeHost, $trayGuid, 'a negative handle'), @(1, $fakeHost, $trayGuid, 'a handle that is no window'),
				@(1, $fakeHost, '', 'an empty GUID'), @(1, $fakeHost, '00000000-0000-0000-0000-000000000000', 'the zero GUID'), @(1, $fakeHost, '{7b7b30be-56b0-40e1-a37d-449e68944dc9}', 'a GUID with braces'),
				@(1, 'SelfX.exe', $trayGuid, 'a relative path'), @(1, '', $trayGuid, 'an empty path'), @(1, "C:\Program Files\SelfXService`n\App\SelfX.exe", $trayGuid, 'a path with a line break'),
				@(1, ('C:\' + ('a' * 1030) + '\SelfX.exe'), $trayGuid, 'a path of more than 1024 characters'))) {
			Assert-Equal ($null -eq [SelfX.SelfXTrayIcon]::Create([long]$case[0], [string]$case[1], [string]$case[2])) $true "built library: SelfXTrayIcon refuses $($case[3])"
		}
		Add-Type -AssemblyName System.Windows.Forms
		$ownForm = New-Object System.Windows.Forms.Form
		try {
			$ownForm.ShowInTaskbar = $false
			Assert-Equal ($null -eq [SelfX.SelfXTrayIcon]::Create($ownForm.Handle.ToInt64(), (Get-Process -Id $PID).Path, $trayGuid)) $true 'built library: SelfXTrayIcon refuses a window of this process as host'
		}
		finally { $ownForm.Dispose() }
		# A window of another process that is not SelfX.exe (a hidden form of an own child process): refused by the program file, and also
		# when the expected path is that program, because the window does not accept the registration (no host).
		$hostCode = 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.ShowInTaskbar = $false; $h = $f.Handle; [Console]::Out.WriteLine($h.ToInt64()); [Console]::Out.Flush(); $t = [Console]::In.ReadLineAsync(); while (-not $t.IsCompleted) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }; $f.Dispose()'
		$hostStart = New-Object System.Diagnostics.ProcessStartInfo
		$hostStart.FileName = (Get-Process -Id $PID).Path
		foreach ($argument in '-NoProfile', '-NonInteractive', '-EncodedCommand', [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($hostCode))) { $hostStart.ArgumentList.Add($argument) }
		$hostStart.UseShellExecute = $false; $hostStart.RedirectStandardInput = $true; $hostStart.RedirectStandardOutput = $true; $hostStart.CreateNoWindow = $true
		$hostChild = $null; $hostHandle = 0
		try {
			$hostChild = [Diagnostics.Process]::Start($hostStart)
			$line = $hostChild.StandardOutput.ReadLineAsync()
			if ($line.Wait(30000) -and ("$($line.Result)" -match '^\d+$')) { $hostHandle = [long]$line.Result }
			if ($hostHandle -gt 0) {
				Assert-Equal ($null -eq [SelfX.SelfXTrayIcon]::Create($hostHandle, $fakeHost, $trayGuid)) $true 'built library: SelfXTrayIcon refuses a window of a program other than the expected SelfX.exe'
				Assert-Equal ($null -eq [SelfX.SelfXTrayIcon]::Create($hostHandle, $hostStart.FileName, $trayGuid)) $true 'built library: SelfXTrayIcon refuses a window that does not accept the registration'
			}
			else { Write-Output 'skipped: SelfXTrayIcon with a window of another process (the child process gave no window handle)' }
		}
		finally {
			if ($hostChild) {
				try { $hostChild.StandardInput.WriteLine(''); if (-not $hostChild.WaitForExit(10000)) { $hostChild.Kill() } } catch { }
				$hostChild.Dispose()
			}
		}
		# The real host: the built SelfX.exe /tray in a temporary folder with a stand-in SelfX_Tray.ps1 that only creates the icon object
		# (shows nothing), writes the result and ends. SelfX.exe must pass its window, accept the window of its own PowerShell and end with
		# it. Needs PowerShell 7 at %ProgramFiles%\PowerShell\7 (SelfX.exe starts only that one).
		$builtLauncher = Join-Path $PSScriptRoot 'Bin\SelfX.exe'
		$systemPwsh = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
		if ((Test-Path -LiteralPath $builtLauncher -PathType Leaf) -and (Test-Path -LiteralPath $systemPwsh -PathType Leaf)) {
			$hostFolder = Join-Path $root 'TrayHost'
			[void](New-Item -ItemType Directory -Path $hostFolder -Force)
			Copy-Item -LiteralPath $builtLauncher -Destination (Join-Path $hostFolder 'SelfX.exe')
			Copy-Item -LiteralPath $built -Destination (Join-Path $hostFolder 'SelfXNative.dll')
			$stub = @'
$ErrorActionPreference = 'Stop'
$out = Join-Path $PSScriptRoot 'result.txt'
# B32 review: the handle of the host for the test process, then wait for the release file (at most ReleaseWaitSeconds) while the
# test process, which is not the child of SelfX.exe, tries to register at the host.
$ReleaseWaitSeconds = 60
$value = "$env:SELFX_TRAY_HOST"
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'host.txt'), $value)
$deadline = (Get-Date).AddSeconds($ReleaseWaitSeconds)
while (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'release.txt')) -and ((Get-Date) -lt $deadline)) { Start-Sleep -Milliseconds 100 }
try {
	Add-Type -LiteralPath (Join-Path $PSScriptRoot 'SelfXNative.dll')
	$icon = [SelfX.SelfXTrayIcon]::Create([long]$value, (Join-Path $PSScriptRoot 'SelfX.exe'), '7b7b30be-56b0-40e1-a37d-449e68944dc9')
	$second = [SelfX.SelfXTrayIcon]::Create([long]$value, (Join-Path $PSScriptRoot 'SelfX.exe'), '7b7b30be-56b0-40e1-a37d-449e68944dc9')
	$wrong = $null
	if ($icon) { $alive = $icon.HostAlive; $visible = $icon.Visible; $icon.Dispose(); $wrong = [SelfX.SelfXTrayIcon]::Create([long]$value, (Join-Path $PSScriptRoot 'Other.exe'), '7b7b30be-56b0-40e1-a37d-449e68944dc9') }
	[IO.File]::WriteAllText($out, ('number={0};created={1};second={2};alive={3};visible={4};wrongpath={5}' -f ($value -match '^[1-9][0-9]*$'), ($null -ne $icon), ($null -ne $second), $alive, $visible, ($null -ne $wrong)))
}
catch { [IO.File]::WriteAllText($out, "error=$($_.Exception.GetType().Name)") }
'@
			[IO.File]::WriteAllText((Join-Path $hostFolder 'SelfX_Tray.ps1'), $stub)
			$launch = New-Object System.Diagnostics.ProcessStartInfo (Join-Path $hostFolder 'SelfX.exe')
			$launch.ArgumentList.Add('/tray'); $launch.UseShellExecute = $false
			# A value of the caller is never passed on: SelfX.exe sets its own.
			$launch.Environment['SELFX_TRAY_HOST'] = '12345'
			$launcherProcess = [Diagnostics.Process]::Start($launch)
			try {
				# B32 review, negative test of the host: this test process is not the PowerShell that SelfX.exe started. Program file and session
				# of the host are right, so the only reason left to refuse is the check of the host (only a window of its own child).
				$hostFile = Join-Path $hostFolder 'host.txt'
				$hostWait = [Diagnostics.Stopwatch]::StartNew()
				while (-not (Test-Path -LiteralPath $hostFile) -and $hostWait.Elapsed.TotalSeconds -lt 60) { Start-Sleep -Milliseconds 100 }
				$hostValue = if (Test-Path -LiteralPath $hostFile) { [IO.File]::ReadAllText($hostFile) } else { '' }
				Assert-Equal ($hostValue -match '^[1-9][0-9]*$') $true 'built SelfX.exe /tray: the stand-in gets a window handle of the host'
				if ($hostValue -match '^[1-9][0-9]*$') {
					Assert-Equal ($null -eq [SelfX.SelfXTrayIcon]::Create([long]$hostValue, (Join-Path $hostFolder 'SelfX.exe'), $trayGuid)) $true 'built SelfX.exe /tray: the host refuses the window of a process that is not its PowerShell child'
				}
				[IO.File]::WriteAllText((Join-Path $hostFolder 'release.txt'), 'go')
				Assert-Equal ($launcherProcess.WaitForExit(90000)) $true 'built SelfX.exe /tray ends when its PowerShell ends'
				if ($launcherProcess.HasExited) { Assert-Equal $launcherProcess.ExitCode 0 'built SelfX.exe /tray: exit code 0' }
				$result = if (Test-Path -LiteralPath (Join-Path $hostFolder 'result.txt')) { [IO.File]::ReadAllText((Join-Path $hostFolder 'result.txt')) } else { 'no result' }
				Assert-Equal $result 'number=True;created=True;second=False;alive=True;visible=False;wrongpath=False' 'built SelfX.exe /tray: PowerShell gets the window of SelfX.exe, the host accepts it, one icon object per process, another expected path is refused'
			}
			finally { if (-not $launcherProcess.HasExited) { $launcherProcess.Kill() }; $launcherProcess.Dispose() }
		}
		else { Write-Output 'skipped: SelfX.exe /tray as host of the status icon (Bin\SelfX.exe or PowerShell 7 in %ProgramFiles% is missing)' }
		# GetDriveRemoteName (F5): only a letter and a colon; a local drive and a free letter have no network path. Nothing is mapped here.
		$freeLetter = @([char[]](90..65) | Where-Object { -not [IO.Directory]::Exists("${_}:\") -and -not (Test-Path -LiteralPath "HKCU:\Network\$_") -and ("${_}:\" -notin [IO.DriveInfo]::GetDrives().Name) })[0]
		foreach ($noPath in $null, '', 'C', ':', 'C:\', '1:', '::', ([string][char]0xC4 + ':'), "C`0", '\\server\share', 'LPT1', $env:SystemDrive, "${freeLetter}:") { $remoteName = 'x'; $driveState = [SelfX.SelfXNative]::GetDriveRemoteName($noPath, [ref]$remoteName); Assert-Equal "$driveState/$remoteName" '0/' "built library: GetDriveRemoteName gives nothing for '$($noPath -replace "`0", '<NUL>')'" }
		# GetEntraJoinState: the kind of the join only; compared with dsregcmd.exe of this device.
		$joinState = [SelfX.SelfXNative]::GetEntraJoinState()
		Assert-Equal ($joinState -in -1, 0, 1) $true "built library: GetEntraJoinState gives -1, 0 or 1 (found $joinState)"
		$dsregLine = @(& (Join-Path ([Environment]::SystemDirectory) 'dsregcmd.exe') /status | Where-Object { $_ -match '\A\s*AzureAdJoined\s+:\s+(YES|NO)\s*\z' })[0]
		if ($dsregLine -and $joinState -ge 0) { Assert-Equal ($joinState -eq 1) ($dsregLine -match ':\s+YES') 'built library: GetEntraJoinState agrees with dsregcmd.exe' }
		# AllowForeground (B33): only one other process of the same session; never ASFW_ANY, never the own process.
		foreach ($bad in 0, -1, -2, $PID) { Assert-Equal ([SelfX.SelfXNative]::AllowForeground($bad)) $false "built library: AllowForeground refuses the process ID $bad" }
		$noProcess = 4
		while (Get-Process -Id $noProcess -ErrorAction SilentlyContinue) { $noProcess += 4 }
		Assert-Equal ([SelfX.SelfXNative]::AllowForeground($noProcess)) $false 'built library: AllowForeground refuses a process that does not exist'
		$systemProcess = Get-Process -Id 4 -ErrorAction SilentlyContinue
		if ($systemProcess -and $systemProcess.SessionId -ne (Get-Process -Id $PID).SessionId) { Assert-Equal ([SelfX.SelfXNative]::AllowForeground(4)) $false 'built library: AllowForeground refuses a process of another session' }
		else { Write-Output 'skipped: AllowForeground with a process of another session (this test runs in session 0, or the process 4 cannot be read)' }
		$ciText = [IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) '.github\workflows\service-ci.yml'))
		Assert-Equal ($ciText.Contains("-ne '$($methods -join ',')'")) $true 'built library: the CI expects the same public methods'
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
			$c = 1; $f = 1; $p = 1; $v = 1
			Assert-Equal ([SelfX.SelfXNative]::GetCaptionFrameMetrics($bad, [ref]$c, [ref]$f, [ref]$p, [ref]$v)) $false "built library: GetCaptionFrameMetrics refuses the handle $bad"
			Assert-Equal "$c,$f,$p,$v" '0,0,0,0' "built library: GetCaptionFrameMetrics gives zero metrics for the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::ResyncWindowSize($bad)) $false "built library: ResyncWindowSize refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::ResendMaximizedSize($bad)) $false "built library: ResendMaximizedSize refuses the handle $bad"
			Assert-Equal ([SelfX.SelfXNative]::ActivateInputLocale($bad, '00000407')) 4 "built library: ActivateInputLocale refuses the handle $bad"
			$cw = 1; $ch = 1
			Assert-Equal ([SelfX.SelfXNative]::GetClientSize($bad, [ref]$cw, [ref]$ch)) $false "built library: GetClientSize refuses the handle $bad"
			Assert-Equal "$cw,$ch" '0,0' "built library: GetClientSize gives zero for the handle $bad"
		}
		# A window of another process: this test starts its own child process with a hidden window (exists on the CI as well), reads the
		# handle and ends the process afterwards. The window is never shown and nothing else on the computer is touched.
		# B34: after the line of the test the child writes its window size, so a refused re-sync can be shown to change nothing.
		$childCode = 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.ShowInTaskbar = $false; [Console]::Out.WriteLine($f.Handle.ToInt64()); [Console]::Out.Flush(); [void][Console]::In.ReadLine(); [Console]::Out.WriteLine("$($f.Width)x$($f.Height)"); [Console]::Out.Flush(); $f.Dispose()'
		$start = New-Object System.Diagnostics.ProcessStartInfo
		$start.FileName = (Get-Process -Id $PID).Path
		foreach ($argument in '-NoProfile', '-NonInteractive', '-EncodedCommand', [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childCode))) { $start.ArgumentList.Add($argument) }
		$start.UseShellExecute = $false; $start.RedirectStandardInput = $true; $start.RedirectStandardOutput = $true; $start.CreateNoWindow = $true
		$child = $null; $handle = [IntPtr]::Zero; $skipReason = ''; $foreignChecked = $false
		try {
			$child = [Diagnostics.Process]::Start($start)
			$line = $child.StandardOutput.ReadLineAsync()
			if (-not $line.Wait(30000)) { $skipReason = 'the child process gave no window handle within 30 s' }
			elseif ("$($line.Result)" -match '^\d+$') { $handle = [IntPtr]::new([long]$line.Result) }
			else { $skipReason = 'the child process gave no window handle' }
		}
		catch { $skipReason = "the child process could not be started ($($_.Exception.GetType().Name))" }
		try {
			if ($handle -ne [IntPtr]::Zero) {
				Assert-Equal ($child.Id -ne $PID) $true 'built library: the foreign window belongs to another process'
				Assert-Equal ([SelfX.SelfXNative]::SetBackdrop($handle, $true)) $false 'built library: SetBackdrop refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::SetDarkFrame($handle, $true)) $false 'built library: SetDarkFrame refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::SetRoundCorners($handle)) $false 'built library: SetRoundCorners refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($handle, 0x0072BC)) $false 'built library: SetCaptionColor refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::GetWindowDpiLevel($handle)) 'Unknown' 'built library: GetWindowDpiLevel refuses a window of another process'
				Assert-Equal (Get-SelfXCaptionButtonBounds -Handle $handle) $null 'built library: no bounds of a window of another process'
				Assert-Equal (Get-SelfXCaptionFrameMetrics -Handle $handle) $null 'built library: no metrics of a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::ResyncWindowSize($handle)) $false 'built library: ResyncWindowSize refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::ResendMaximizedSize($handle)) $false 'built library: ResendMaximizedSize refuses a window of another process'
				Assert-Equal ([SelfX.SelfXNative]::ActivateInputLocale($handle, '00000407')) 4 'built library: ActivateInputLocale refuses a window of another process'
				Assert-Equal (Get-SelfXClientSize -Handle $handle) $null 'built library: no client size of a window of another process'
				$foreignChecked = $true
			}
			else { Write-Output "skipped: window of another process ($skipReason)" }
		}
		finally {
			if ($child) {
				# The size line is read only when the handle line was read: a second read while the first one still waits would throw and
				# skip the end of the child process.
				try {
					$child.StandardInput.WriteLine('')
					if ($foreignChecked) {
						$sizeLine = $child.StandardOutput.ReadLineAsync()
						Assert-Equal ($(if ($sizeLine.Wait(10000)) { $sizeLine.Result } else { 'no answer' })) '300x300' 'built library: the window of another process keeps its size (300 x 300 of a new form)'
					}
				}
				catch { $script:errors.Add("child process: $($_.Exception.GetType().Name)") }
				try { if (-not $child.WaitForExit(10000)) { $child.Kill() } } catch { }
				$child.Dispose()
			}
		}
		# A hidden window of this test: the methods accept it (never shown, closed at once).
		Add-Type -AssemblyName System.Windows.Forms
		$probe = New-Object System.Windows.Forms.Form
		try {
			$probe.ShowInTaskbar = $false
			$own = $probe.Handle
			Assert-Equal ([SelfX.SelfXNative]::GetWindowDpiLevel($own)) 'PerMonitorV2' 'built library: a window of a Per Monitor v2 thread is Per Monitor v2'
			# F12: only a layout ID of the default device of a language (0000xxxx) is taken. A valid ID is the layout that is active now, so the
			# call can never change the keyboard of this session: 2 while no window of this process is in front (the hidden window of this
			# test), else 1 (already active).
			foreach ($badId in $null, '', '0407', '00000407 ', '0407:00000407', '00010407', 'A0000407', '0000040G', '..\x', "0000040`0") {
				Assert-Equal ([SelfX.SelfXNative]::ActivateInputLocale($own, $badId)) 4 "built library: ActivateInputLocale refuses the layout ID '$($badId -replace "`0", '<NUL>')'"
			}
			$activeLayout = [Int64][System.Windows.Forms.InputLanguage]::CurrentInputLanguage.Handle
			$activeLanguage = $activeLayout -band 0xFFFF
			if ((($activeLayout -shr 16) -band 0xFFFF) -eq $activeLanguage) {
				$activeId = '0000{0:X4}' -f $activeLanguage
				Assert-Equal (([SelfX.SelfXNative]::ActivateInputLocale($own, $activeId)) -in 1, 2) $true "built library: ActivateInputLocale with the active layout $activeId changes nothing (1 or 2)"
			}
			else { Write-Output "The active layout of this session is not the default keyboard of its language: the call with a valid layout ID is skipped." }
			# B34: the re-sync changes the size by one pixel and back; the window ends with its size. The client size is the one of WinForms.
			$sizeBefore = "$($probe.Width)x$($probe.Height)"
			Assert-Equal ([SelfX.SelfXNative]::ResyncWindowSize($own)) $true 'built library: ResyncWindowSize accepts a window of this thread'
			Assert-Equal "$($probe.Width)x$($probe.Height)" $sizeBefore 'built library: ResyncWindowSize leaves the window at its size'
			Assert-Equal (Invoke-SelfXWindowResync -Handle $own) $true 'Invoke-SelfXWindowResync: true with the library and a window of this thread'
			$clientSize = Get-SelfXClientSize -Handle $own
			Assert-Equal "$($clientSize.Width)x$($clientSize.Height)" "$($probe.ClientSize.Width)x$($probe.ClientSize.Height)" 'built library: GetClientSize gives the client size of a window of this process'
			Assert-Equal ([SelfX.SelfXNative]::GetThreadDpiLevel()) 'PerMonitorV2' 'built library: ResyncWindowSize and GetClientSize set the DPI awareness of the thread back'
			# B67: only a maximized window of this thread gets its own WM_SIZE; a normal window is refused and keeps its size.
			$sizeBefore = "$($probe.Width)x$($probe.Height)"
			Assert-Equal ([SelfX.SelfXNative]::ResendMaximizedSize($own)) $false 'built library: ResendMaximizedSize refuses a window that is not maximized'
			Assert-Equal (Invoke-SelfXMaximizedResync -Handle $own) $false 'Invoke-SelfXMaximizedResync: false for a window that is not maximized'
			Assert-Equal "$($probe.Width)x$($probe.Height)" $sizeBefore 'built library: ResendMaximizedSize leaves a normal window at its size'
			# A maximized window must be shown: fully transparent (Opacity 0), without a taskbar button, hidden again at once.
			$probe.Opacity = 0
			$probe.WindowState = 'Maximized'
			$probe.Show()
			[System.Windows.Forms.Application]::DoEvents()
			Assert-Equal $probe.WindowState 'Maximized' 'test window: maximized for the B67 check'
			$maxSize = "$($probe.Width)x$($probe.Height)"
			Assert-Equal ([SelfX.SelfXNative]::ResendMaximizedSize($own)) $true 'built library: ResendMaximizedSize accepts a maximized window of this thread'
			# WinForms raises Resize only for a new size, so the WM_SIZE itself is not visible here; its effect on WPF (layout fits the window
			# again) was measured on the device (150 -> 200 % and 200 -> 150 % maximized, C20 0d).
			Assert-Equal "$($probe.Width)x$($probe.Height)/$($probe.WindowState)" "$maxSize/Maximized" 'built library: ResendMaximizedSize keeps the window maximized at its size'
			Assert-Equal ([SelfX.SelfXNative]::GetThreadDpiLevel()) 'PerMonitorV2' 'built library: ResendMaximizedSize sets the DPI awareness of the thread back'
			$probe.Hide()
			$probe.WindowState = 'Normal'
			# A window of another thread of this process (a runspace on its own thread): refused, it keeps its size.
			# ReuseThread: the runspace keeps one thread of its own, so the window lives on while the test calls the library.
			$otherSpace = [runspacefactory]::CreateRunspace()
			$otherSpace.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
			$otherSpace.Open()
			$other = [powershell]::Create()
			$other.Runspace = $otherSpace
			try {
				[void]$other.AddScript('Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.ShowInTaskbar = $false; $f.Handle.ToInt64(); $f')
				$result = $other.Invoke()
				$otherHandle = [IntPtr]::new([long]$result[0])
				Assert-Equal ([SelfX.SelfXNative]::ResyncWindowSize($otherHandle)) $false 'built library: ResyncWindowSize refuses a window of another thread'
				Assert-Equal ([SelfX.SelfXNative]::ResendMaximizedSize($otherHandle)) $false 'built library: ResendMaximizedSize refuses a window of another thread'
				Assert-Equal "$($result[1].Width)x$($result[1].Height)" '300x300' 'built library: the window of another thread keeps its size'
			}
			finally { $other.Dispose(); $otherSpace.Dispose() }
			foreach ($rgb in -2, 0x1000000, [int]::MinValue, [int]::MaxValue) { Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, $rgb)) $false "built library: SetCaptionColor refuses the value $rgb" }
			# The frame attributes exist from build 22000 (Windows 11); the CI may run on an older Windows Server.
			if ([Environment]::OSVersion.Version.Build -ge 22000) {
				Assert-Equal ([SelfX.SelfXNative]::SetDarkFrame($own, $true)) $true 'built library: SetDarkFrame accepts a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetRoundCorners($own)) $true 'built library: SetRoundCorners accepts a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, 0x0072BC)) $true 'built library: SetCaptionColor accepts a color for a window of this process'
				Assert-Equal ([SelfX.SelfXNative]::SetCaptionColor($own, -1)) $true 'built library: SetCaptionColor accepts the default of Windows'
				$metrics = Get-SelfXCaptionFrameMetrics -Handle $own
				Assert-Equal ($null -ne $metrics -and $metrics.Caption -gt 0 -and $metrics.SizeFrame -gt 0 -and $metrics.PaddedBorder -ge 0 -and $metrics.VisibleBorder -ge 0) $true 'built library: caption metrics of a window of this process'
				$solid = Set-SelfXWindowMaterial -Handle $own -Mode Solid -DarkFrame $false -CaptionColor 0x0072BC
				Assert-Equal "$($solid.Mode)/$($solid.CaptionApplied)/$($solid.DarkFrameApplied)" 'Solid/True/True' 'Set-SelfXWindowMaterial: Solid, caption color and frame applied'
			}
			$solid = Set-SelfXWindowMaterial -Handle $own -Mode Solid -DarkFrame $false
			Assert-Equal $solid.Mode 'Solid' 'Set-SelfXWindowMaterial: Solid stays Solid'
			# Mica refused: below build 22621 Windows has no DWMWA_SYSTEMBACKDROP_TYPE, the result must be Solid. From 22621 on Mica or
			# Solid (a CI session may refuse it); never an exception.
			$mica = $null
			try { $mica = Set-SelfXWindowMaterial -Handle $own -Mode Mica -DarkFrame $false } catch { $script:errors.Add("Set-SelfXWindowMaterial -Mode Mica threw: $($_.Exception.Message)") }
			$script:checks++
			if ([Environment]::OSVersion.Version.Build -lt 22621) { Assert-Equal $mica.Mode 'Solid' 'Set-SelfXWindowMaterial: Mica refused below build 22621 gives Solid' }
			else { Assert-Equal ($mica.Mode -in 'Mica', 'Solid') $true "Set-SelfXWindowMaterial: Mica gives Mica or Solid (here $($mica.Mode))" }
			# Windows without DWMWA_CAPTION_COLOR (below build 22000, for example Windows Server 2022): the caption color is not applied,
			# so the window paints its title bar itself.
			if ([Environment]::OSVersion.Version.Build -lt 22000) { Assert-Equal $mica.CaptionApplied $false 'Set-SelfXWindowMaterial: no caption color below build 22000' }
		}
		finally { $probe.Dispose() }
		# SelfXUserStart.OpenUriAsShellUser: another scheme, a second argument or a control character is refused before anything starts.
		foreach ($bad in '', 'C:\Windows\System32\cmd.exe', 'file:///C:/x.exe', 'http://example.com', 'javascript:x', 'shell:AppsFolder', ':x', 'https', 'https://example.com/" /select,C:\', 'https://example.com/a b', "https://example.com/`n", "https://example.com/$([char]0xE4)") {
			$refused = $false
			try { [SelfX.SelfXUserStart]::OpenUriAsShellUser($bad) } catch { $refused = $_.Exception.GetBaseException() -is [InvalidOperationException] -and $_.Exception.GetBaseException().Message -like 'The *address*' }
			Assert-Equal $refused $true "OpenUriAsShellUser: '$($bad -replace '[^ -~]', '?')' is refused"
		}
		$shellToken = $null
		try { $shellToken = [SelfX.SelfXUserStart]::IsShellToken() } catch { $script:errors.Add("IsShellToken threw: $($_.Exception.Message)") }
		Assert-Equal ($shellToken -is [bool]) $true "IsShellToken gives an answer (here $shellToken)"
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
