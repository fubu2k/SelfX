<#
.SYNOPSIS
    Loads SelfXNative.dll, the native Windows calls of the window and the status icon, after its SHA256 was checked.

.DESCRIPTION
    Dot-sourced by Self_X.ps1 and SelfX_Tray.ps1 (user context, own session). Nothing is read from or changed on the device when the
    file is loaded.

    SelfXNative.dll (Service\SelfXNative.cs) is built once with tools\Build-SelfXBinaries.ps1 and installed into the folder Native
    of the install folder. Nothing is compiled on the device. Before the library is loaded, its SHA256 is compared with
    SelfX.Code.json (same check as SelfXDisturb.ps1): a changed, missing or additional file, a link or an invalid list means nothing
    is loaded.

    Initialize-SelfXNative  checks and loads the library once per process and returns $true when [SelfX.SelfXNative] can be used,
                            $false when the check or the load failed (never throws). Because a loaded library belongs to the whole
                            process, the background runspaces of the window and the status icon (SelfXServiceClient.ps1 as text)
                            use the same checked library and load nothing themselves.

    Initialize-SelfXDpi     makes the calling (UI) thread Per Monitor v2 aware; call it before the first window or menu of the thread.
                            Returns the level before and after and the result for the log; never throws.
    Get-SelfXMaterialMode   pure decision Mica or Solid (no Windows call): Solid in the high contrast mode, with transparency effects
                            off, in a remote session (also every terminal server session) and without the library.
    Get-SelfXTransparencyEnabled  reads the Windows setting "Transparency effects" of the user (read only).
    Set-SelfXWindowMaterial applies backdrop, frame mode, rounded corners and the caption color to a window of this process and
                            returns the mode that is in effect (Solid when Windows refuses Mica). The window keeps its title bar
                            transparent: Windows draws its caption buttons only there and colors the band behind them with the
                            caption color (Brand_TitleBar_Color, else the opaque window color in Solid, else Mica).
    Get-SelfXCaptionButtonBounds  position of the caption buttons that Windows draws (physical pixels, window relative) or $null.

    Without the library: the window has no own taskbar identity, the status icon keeps old icon handles until it ends, and the pipe
    client cannot confirm the service (SelfXServiceClient.ps1), so it sends no action (RUN, APPRETRY) but still reads the status. The
    window and the status icon stay system aware (sharp at the start, stretched by Windows after a change of the scaling), the window
    has no Mica and uses its opaque colors.

.NOTES
    Name    : SelfXNative.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1 and SelfX_Tray.ps1; also loaded by Test-NativeLoad.ps1)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces Add-Type with source text in Self_X.ps1, SelfX_Tray.ps1 and
                                              SelfXServiceClient.ps1).
    3.1.0    2026-11-30  fubu2k               Initialize-SelfXDpi, Get-SelfXMaterialMode, Get-SelfXTransparencyEnabled, Set-SelfXWindowMaterial,
                                              Get-SelfXCaptionButtonBounds (DPI of the UI thread, Mica, frame and caption color of the window).
#>

# Open file handle of the checked DLL; it stays open until the process ends (see above).
if ($null -eq $Script:SelfXNativeHandle) { $Script:SelfXNativeHandle = $null }

# SHA256 of Native/SelfXNative.dll from SelfX.Code.json of the install folder. Throws when the list is missing, too large, a link,
# invalid or does not list the library.
function Get-SelfXNativeExpectedHash {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$listPath = Join-Path $InstallFolder 'SelfX.Code.json'
	$list = Get-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
	if (-not $list -or $list.PSIsContainer) { throw 'SelfX.Code.json is missing.' }
	if ($list.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'SelfX.Code.json is a link.' }
	if ($list.Length -gt 1048576) { throw 'SelfX.Code.json is too large.' }
	try { $manifest = [IO.File]::ReadAllText($listPath) | ConvertFrom-Json -ErrorAction Stop }
	catch { throw 'SelfX.Code.json is not valid JSON.' }
	if (-not $manifest -or "$($manifest.ManifestVersion)" -ne '1' -or -not $manifest.Files) { throw 'SelfX.Code.json has an unknown format.' }
	$property = $manifest.Files.PSObject.Properties['Native/SelfXNative.dll']
	if (-not $property) { throw 'SelfXNative.dll is not listed in SelfX.Code.json.' }
	$hash = "$($property.Value)"
	if ($hash -notmatch '^[0-9A-Fa-f]{64}$') { throw 'SelfX.Code.json has an invalid hash for Native/SelfXNative.dll.' }
	return $hash.ToUpperInvariant()
}

# Checks the folder Native and the DLL and keeps the DLL open (read sharing only). Throws when anything differs.
function Test-SelfXNativeFiles {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$expected = Get-SelfXNativeExpectedHash -InstallFolder $InstallFolder
	$folderPath = Join-Path $InstallFolder 'Native'
	$folder = Get-Item -LiteralPath $folderPath -Force -ErrorAction SilentlyContinue
	if (-not $folder -or -not $folder.PSIsContainer) { throw 'The folder Native is missing.' }
	if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The folder Native is a link.' }
	$entries = @(Get-ChildItem -LiteralPath $folderPath -Force)
	foreach ($entry in $entries) {
		if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Native\$($entry.Name) is a link." }
		if ($entry.PSIsContainer) { throw "Native\$($entry.Name) is a folder." }
		if ($entry.Name -ine 'SelfXNative.dll') { throw "Native\$($entry.Name) is not expected." }
	}
	if ($entries.Count -ne 1) { throw 'Native\SelfXNative.dll is missing.' }
	$stream = $null
	try {
		$stream = New-Object IO.FileStream($entries[0].FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		$actual = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData($stream)).Replace('-', '')
		if ($actual -ne $expected) { throw 'Native\SelfXNative.dll does not match SelfX.Code.json.' }
	}
	catch {
		if ($stream) { $stream.Dispose() }
		$cause = if ($_.Exception.InnerException) { $_.Exception.InnerException } else { $_.Exception }
		if ($cause -is [IO.IOException] -or $cause -is [UnauthorizedAccessException]) { throw "Native\SelfXNative.dll cannot be opened for the check ($($cause.GetType().Name))." }
		throw
	}
	$previous = $Script:SelfXNativeHandle
	$Script:SelfXNativeHandle = $stream
	if ($previous) { $previous.Dispose() }
}

# Checks the file and then loads SelfXNative.dll. Afterwards the methods of [SelfX.SelfXNative] are available.
# Throws (nothing is loaded) when the check fails.
function Import-SelfXNative {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$InstallFolder = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	Test-SelfXNativeFiles -InstallFolder $InstallFolder
	[void][Reflection.Assembly]::LoadFrom((Join-Path (Join-Path $InstallFolder 'Native') 'SelfXNative.dll'))
}

function Initialize-SelfXNative {
	# $true when [SelfX.SelfXNative] is available (loaded now or before in this process), $false when the check or the load failed.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	if ('SelfX.SelfXNative' -as [type]) { return $true }
	try {
		Import-SelfXNative -InstallFolder $InstallFolder
		return [bool]('SelfX.SelfXNative' -as [type])
	}
	catch { return $false }
}

function Initialize-SelfXDpi {
	# Per Monitor v2 for the calling thread. Result: PerMonitorV2, OtherLevel, Failed or NoLibrary (then nothing was changed).
	if (-not ('SelfX.SelfXNative' -as [type])) { return [pscustomobject]@{ Before = 'Unknown'; After = 'Unknown'; Result = 'NoLibrary' } }
	try {
		$before = [SelfX.SelfXNative]::GetThreadDpiLevel()
		$code = [SelfX.SelfXNative]::EnsurePerMonitorV2Thread()
		$result = switch ($code) { 0 { 'PerMonitorV2' } 1 { 'OtherLevel' } default { 'Failed' } }
		return [pscustomobject]@{ Before = $before; After = [SelfX.SelfXNative]::GetThreadDpiLevel(); Result = $result }
	}
	catch { return [pscustomobject]@{ Before = 'Unknown'; After = 'Unknown'; Result = 'Failed' } }
}

function Get-SelfXMaterialMode {
	# Mica only when nothing speaks against it; every unclear case is Solid (the opaque colors of the theme are always readable).
	param(
		[bool]$HighContrast,
		[bool]$TransparencyEnabled,
		[bool]$RemoteSession,
		[bool]$NativeAvailable
	)
	if ($HighContrast -or -not $TransparencyEnabled -or $RemoteSession -or -not $NativeAvailable) { return 'Solid' }
	return 'Mica'
}

function Get-SelfXTransparencyEnabled {
	# Settings > Personalization > Colors > Transparency effects (EnableTransparency of the user). Missing = on (Windows default);
	# a value that is not 0 or 1, or a read error = off, so the window stays opaque.
	param([string]$Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize')
	try {
		$key = Get-Item -LiteralPath $Path -ErrorAction Stop
		$value = $key.GetValue('EnableTransparency', $null)
		if ($null -eq $value) { return $true }
		if ($value -is [int] -and $value -eq 1) { return $true }
		return $false
	}
	catch [System.Management.Automation.ItemNotFoundException] { return $true }
	catch { return $false }
}

function Set-SelfXWindowMaterial {
	# Applies the frame to a window of this process. Returns the mode in effect: Mica only when Windows accepted it, otherwise Solid.
	# CaptionColor: 0xRRGGBB of the caption band, or -1 for the default of Windows (Mica shows through).
	param(
		[Parameter(Mandatory = $true)][IntPtr]$Handle,
		[Parameter(Mandatory = $true)][ValidateSet('Mica', 'Solid')][string]$Mode,
		[bool]$DarkFrame,
		[ValidateRange(-1, 0xFFFFFF)][int]$CaptionColor = -1
	)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return 'Solid' }
	try {
		[void][SelfX.SelfXNative]::SetDarkFrame($Handle, $DarkFrame)
		[void][SelfX.SelfXNative]::SetRoundCorners($Handle)
		[void][SelfX.SelfXNative]::SetCaptionColor($Handle, $CaptionColor)
		if ($Mode -eq 'Mica' -and [SelfX.SelfXNative]::SetBackdrop($Handle, $true)) { return 'Mica' }
		[void][SelfX.SelfXNative]::SetBackdrop($Handle, $false)
	}
	catch {
		# The library methods do not throw; anything unexpected keeps the window opaque (fail closed to the readable colors).
		return 'Solid'
	}
	return 'Solid'
}

function Get-SelfXCaptionButtonBounds {
	# Caption buttons of Windows in physical pixels relative to the window, or $null (no library, minimized, error).
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $null }
	try {
		$left = 0; $top = 0; $right = 0; $bottom = 0
		if (-not [SelfX.SelfXNative]::GetCaptionButtonBounds($Handle, [ref]$left, [ref]$top, [ref]$right, [ref]$bottom)) { return $null }
		return [pscustomobject]@{ Left = $left; Top = $top; Right = $right; Bottom = $bottom }
	}
	catch { return $null }
}
