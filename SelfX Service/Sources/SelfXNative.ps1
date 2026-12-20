<#
.SYNOPSIS
    Loads SelfXNative.dll, the native Windows calls of the window and the status icon, after its SHA256 was checked.

.DESCRIPTION
    Dot-sourced by Self_X.ps1 and SelfX_Tray.ps1 (user context, own session). Nothing is read from or changed on the device when the
    file is loaded. The package wizard of the repository (tools\Wizard\SelfXWizardGui.ps1, build machine) dot-sources it too and checks
    the library of Bin against SelfX.Binaries.json (-List Binaries); the window and the status icon always use SelfX.Code.json.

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
                            returns what is in effect: Mode (Mica, or Solid when Windows refuses Mica), CaptionApplied and
                            DarkFrameApplied (Windows accepted the value). Windows draws its caption buttons only where the window is
                            transparent and colors the band behind them with the caption color. When the caption color does not work
                            (no library, a refused hash, Windows without DWMWA_CAPTION_COLOR such as Windows Server 2022), the window
                            paints the title bar itself left of the caption buttons.
    Get-SelfXCaptionColor   pure choice of the caption color: Brand_TitleBar_Color, else the opaque window color in Solid, else -1
                            (the default of Windows, with Mica the backdrop). Only #RRGGBB or #AARRGGBB is used.
    Get-SelfXCaptionButtonBounds  position of the caption buttons that Windows draws (physical pixels, window relative) or $null.
    Get-SelfXCaptionFrameMetrics  caption height, sizing border, padded border and visible border at the DPI of the window or $null.
    Get-SelfXTitleBarHeight pure height of the title bar: with a caption color that works, as high as the band that Windows paints in
                            it; otherwise as high as the caption buttons (without the library: from the system metrics).
    Get-SelfXMaximizedOverhang  pure: how far a maximized window reaches beyond the work area of its screen (physical pixels) or $null.
    Get-SelfXCaptionButtonFallbackWidth  pure: generous width of the caption buttons without the library (never narrower).
    Invoke-SelfXWindowResync  B34: lets a window of the calling thread lay out its content again at its size (one pixel and back);
                            $false without the library or when Windows refused it. Never throws.
    Get-SelfXClientSize     client size of a window of this process in physical pixels or $null.
    ConvertTo-SelfXDevicePixel  pure: physical pixels of a size in device independent units at a DPI, rounded like Windows (MulDiv).
    Test-SelfXLayoutFit     pure: does the layout size of the window (device independent units) match its client size in pixels?
    Get-SelfXWindowBoundsDip  pure: position and size of a window in device independent units from physical pixels and the DPI.
    Get-SelfXKeyboardSessionLayoutId  pure: the keyboard layout ID (0000xxxx) of a layout ID 0407:00000407 whose keyboard is the default
                            device of its own language, else ''. Only such a layout has an input locale that Windows can activate as documented.
    Invoke-SelfXKeyboardSessionLayout  F12, window only: after SelfX_Keyboard_ResetLayout.ps1 the first layout of the language list of the
                            user becomes the active layout of the session (ActivateInputLocale), while the SelfX window is in front.
                            Returns Activated, AlreadyActive, NotForeground, PerWindow, Invalid, NotConfirmed, Other (a layout that
                            cannot be activated this way), NoLibrary or Failed; never throws.
    ConvertTo-SelfXKeyboardSessionResult, Test-SelfXKeyboardSessionLibrary, Invoke-SelfXActivateInputLocale  F12: parts of
                            Invoke-SelfXKeyboardSessionLayout (name of a result, library loaded, the one native call).
    Test-SelfXInternationalCommand  F12: true only when each named command is the cmdlet of the module International of Windows (same
                            function as in SelfX_Keyboard_ResetLayout.ps1).

    Without the library: the window has no own taskbar identity, the status icon keeps old icon handles until it ends, and the pipe
    client cannot confirm the service (SelfXServiceClient.ps1), so it sends no request and shows the service as not available. The
    window and the status icon stay system aware (sharp at the start, stretched by Windows after a change of the scaling), the window
    has no Mica and uses its opaque colors.

.NOTES
    Name    : SelfXNative.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1 and SelfX_Tray.ps1; also by the package wizard and Test-NativeLoad.ps1)
    Version : 3.1.5

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces Add-Type with source text in Self_X.ps1, SelfX_Tray.ps1 and
                                              SelfXServiceClient.ps1).
    3.1.0    2026-11-30  fubu2k               Initialize-SelfXDpi, Get-SelfXMaterialMode, Get-SelfXTransparencyEnabled, Set-SelfXWindowMaterial,
                                              Get-SelfXCaptionButtonBounds (DPI of the UI thread, Mica, frame and caption color of the window).
    3.1.0    2026-11-30  fubu2k               Set-SelfXWindowMaterial returns Mode, CaptionApplied and DarkFrameApplied; Get-SelfXCaptionColor,
                                              Get-SelfXCaptionFrameMetrics, Get-SelfXTitleBarHeight, Get-SelfXMaximizedOverhang,
                                              Get-SelfXCaptionButtonFallbackWidth.
    3.1.1    2026-12-02  fubu2k               B14: -List Binaries checks the library against SelfX.Binaries.json (ManifestVersion 3, section
                                              Binaries) for the package wizard; the default (SelfX.Code.json) and its messages are unchanged.
    3.1.1    2026-12-03  fubu2k               B34: Invoke-SelfXWindowResync, Get-SelfXClientSize, ConvertTo-SelfXDevicePixel and
                                              Test-SelfXLayoutFit (layout of the window after a change of the display scaling);
                                              Get-SelfXWindowBoundsDip (size saved on closing after such a change).
    3.1.2    2026-12-03  fubu2k               B67: Invoke-SelfXMaximizedResync (a maximized window gets its own WM_SIZE through ResendMaximizedSize).
    3.1.3    2026-12-06  fubu2k               F11: description only: without the library the pipe client sends no request (also no status request).
    3.1.4    2026-12-10  fubu2k               F12: Get-SelfXKeyboardSessionLayoutId and Invoke-SelfXKeyboardSessionLayout (keyboard layout of the display
                                              language in the running session after SelfX_Keyboard_ResetLayout.ps1); Test-SelfXInternationalCommand
                                              (only the cmdlet of Windows reads the language list).
    3.1.5    2026-12-20  fubu2k               Invoke-SelfXKeyboardSessionLayout reads the entries of the language list: the cmdlet writes the list as one
                                              object, so the first entry was the whole list (a first language without a layout took the layout of the next one).
#>

# Open file handle of the checked DLL; it stays open until the process ends (see above).
if ($null -eq $Script:SelfXNativeHandle) { $Script:SelfXNativeHandle = $null }

# The two lists that name the SHA256 of the library: Code = SelfX.Code.json of the install folder (window and status icon, the default);
# Binaries = SelfX.Binaries.json of Bin, written by tools\Build-SelfXBinaries.ps1 (only the package wizard of the repository uses it).
$Script:SelfXNativeLists = @{
	Code     = @{ Name = 'SelfX.Code.json'; Version = '1'; Section = 'Files' }
	Binaries = @{ Name = 'SelfX.Binaries.json'; Version = '3'; Section = 'Binaries' }
}

# SHA256 of Native/SelfXNative.dll from the list in the folder (SelfX.Code.json unless -List Binaries). Throws when the list is missing,
# too large, a link, invalid or does not list the library.
function Get-SelfXNativeExpectedHash {
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [ValidateSet('Code', 'Binaries')][string]$List = 'Code')
	$kind = $Script:SelfXNativeLists[$List]
	$name = $kind.Name
	$listPath = Join-Path $InstallFolder $name
	$item = Get-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
	if (-not $item -or $item.PSIsContainer) { throw "$name is missing." }
	if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$name is a link." }
	if ($item.Length -gt 1048576) { throw "$name is too large." }
	try { $manifest = [IO.File]::ReadAllText($listPath) | ConvertFrom-Json -ErrorAction Stop }
	catch { throw "$name is not valid JSON." }
	if (-not $manifest -or "$($manifest.ManifestVersion)" -ne $kind.Version -or -not $manifest.($kind.Section)) { throw "$name has an unknown format." }
	$property = $manifest.($kind.Section).PSObject.Properties['Native/SelfXNative.dll']
	if (-not $property) { throw "SelfXNative.dll is not listed in $name." }
	$hash = "$($property.Value)"
	if ($hash -notmatch '^[0-9A-Fa-f]{64}$') { throw "$name has an invalid hash for Native/SelfXNative.dll." }
	return $hash.ToUpperInvariant()
}

# Checks the folder Native and the DLL and keeps the DLL open (read sharing only). Throws when anything differs.
function Test-SelfXNativeFiles {
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [ValidateSet('Code', 'Binaries')][string]$List = 'Code')
	$expected = Get-SelfXNativeExpectedHash -InstallFolder $InstallFolder -List $List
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
		if ($actual -ne $expected) { throw "Native\SelfXNative.dll does not match $($Script:SelfXNativeLists[$List].Name)." }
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
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [ValidateSet('Code', 'Binaries')][string]$List = 'Code')
	$InstallFolder = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	Test-SelfXNativeFiles -InstallFolder $InstallFolder -List $List
	[void][Reflection.Assembly]::LoadFrom((Join-Path (Join-Path $InstallFolder 'Native') 'SelfXNative.dll'))
}

function Initialize-SelfXNative {
	# $true when [SelfX.SelfXNative] is available (loaded now or before in this process), $false when the check or the load failed.
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [ValidateSet('Code', 'Binaries')][string]$List = 'Code')
	if ('SelfX.SelfXNative' -as [type]) { return $true }
	try {
		Import-SelfXNative -InstallFolder $InstallFolder -List $List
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
	# Applies the frame to a window of this process. Returns what is in effect: Mode (Mica only when Windows accepted it, otherwise
	# Solid), CaptionApplied and DarkFrameApplied (Windows accepted the value). Without the library: Solid, nothing applied.
	# CaptionColor: 0xRRGGBB of the caption band, or -1 for the default of Windows (Mica shows through).
	param(
		[Parameter(Mandatory = $true)][IntPtr]$Handle,
		[Parameter(Mandatory = $true)][ValidateSet('Mica', 'Solid')][string]$Mode,
		[bool]$DarkFrame,
		[ValidateRange(-1, 0xFFFFFF)][int]$CaptionColor = -1
	)
	$result = [pscustomobject]@{ Mode = 'Solid'; CaptionApplied = $false; DarkFrameApplied = $false }
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $result }
	try {
		$result.DarkFrameApplied = [bool][SelfX.SelfXNative]::SetDarkFrame($Handle, $DarkFrame)
		[void][SelfX.SelfXNative]::SetRoundCorners($Handle)
		$result.CaptionApplied = [bool][SelfX.SelfXNative]::SetCaptionColor($Handle, $CaptionColor)
		if ($Mode -eq 'Mica' -and [SelfX.SelfXNative]::SetBackdrop($Handle, $true)) { $result.Mode = 'Mica' }
		else { [void][SelfX.SelfXNative]::SetBackdrop($Handle, $false) }
	}
	catch {
		# The library methods do not throw; anything unexpected keeps the window opaque and the title bar painted by the window.
		return [pscustomobject]@{ Mode = 'Solid'; CaptionApplied = $false; DarkFrameApplied = $false }
	}
	return $result
}

function Get-SelfXCaptionColor {
	# Color of the caption band as 0xRRGGBB, or -1 for the default of Windows. Order: the company color (Brand_TitleBar_Color), else
	# the opaque window color when the window is Solid, else -1 (with Mica the backdrop shows). Only #RRGGBB or #AARRGGBB is used
	# (the alpha part is ignored); any other value counts as not set.
	param(
		[string]$BrandColor,
		[string]$Mode,
		[string]$WindowColor
	)
	foreach ($candidate in @($BrandColor, $(if ($Mode -ne 'Mica') { $WindowColor } else { '' }))) {
		$value = "$candidate".Trim()
		if ($value -match '^#(?:[0-9A-Fa-f]{2})?([0-9A-Fa-f]{6})$') { return [Convert]::ToInt32($Matches[1], 16) }
	}
	return -1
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

function Get-SelfXCaptionFrameMetrics {
	# Caption height, sizing border, padded border and visible frame border at the DPI of the window (physical pixels), or $null.
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $null }
	try {
		$caption = 0; $frame = 0; $padded = 0; $border = 0
		if (-not [SelfX.SelfXNative]::GetCaptionFrameMetrics($Handle, [ref]$caption, [ref]$frame, [ref]$padded, [ref]$border)) { return $null }
		return [pscustomobject]@{ Caption = $caption; SizeFrame = $frame; PaddedBorder = $padded; VisibleBorder = $border }
	}
	catch { return $null }
}

function Get-SelfXTitleBarHeight {
	# Height of the visible title bar in device independent units. No Windows call.
	# - A caption color that works (CaptionColorApplied): Windows paints it in the band of a standard caption (caption height, sizing
	#   border and padded border at the DPI of the window). Maximized, the band reaches further down: by the overhang minus twice the
	#   visible border (measured with Windows 11 build 26300 at 100 %). The title bar ends with the band, never above the buttons.
	# - Otherwise (Mica or the default color of Windows): as high as the caption buttons (ButtonBottom, physical pixels).
	# - Without bounds (no library): FallbackHeight in device independent units (from the system metrics).
	# Physical values are window relative; the part above the screen (OverhangPx, maximized only) is not visible.
	param(
		[double]$DpiScale = 1,
		[bool]$Maximized,
		[double]$OverhangPx,
		[int]$ButtonBottom,
		[bool]$CaptionColorApplied,
		[int]$CaptionPx,
		[int]$SizeFramePx,
		[int]$PaddedBorderPx,
		[int]$VisibleBorderPx,
		[double]$FallbackHeight
	)
	if ([double]::IsNaN($DpiScale) -or $DpiScale -lt 0.5 -or $DpiScale -gt 10) { $DpiScale = 1 }
	if ([double]::IsNaN($OverhangPx) -or $OverhangPx -lt 0 -or -not $Maximized) { $OverhangPx = 0 }
	$height = 0
	if ($ButtonBottom -gt 0) { $height = $ButtonBottom - $OverhangPx }
	elseif (-not [double]::IsNaN($FallbackHeight) -and $FallbackHeight -gt 0) { $height = $FallbackHeight * $DpiScale }
	if ($CaptionColorApplied -and $CaptionPx -gt 0 -and $SizeFramePx -gt 0 -and $PaddedBorderPx -ge 0 -and $VisibleBorderPx -ge 0) {
		$band = $CaptionPx + $SizeFramePx + $PaddedBorderPx
		if ($Maximized) { $band = $band + $OverhangPx - 2 * $VisibleBorderPx }
		$height = [Math]::Max([double]$height, [double]($band - $OverhangPx))
	}
	return [Math]::Max([double]16, [double]($height / $DpiScale))
}

function Get-SelfXCaptionButtonFallbackWidth {
	# Width to keep free for the caption buttons when their bounds are unknown (no library), device independent units. Windows 11
	# draws wider buttons than SM_CXSIZE (measured 46 against 36 at 100 %), so the estimate is generous and never too narrow: three
	# buttons of at least twice the caption height, plus the frame and the resize border on both sides of them.
	param(
		[double]$ButtonWidth,
		[double]$CaptionHeight,
		[double]$FrameRight,
		[double]$ResizeRight
	)
	$values = foreach ($value in $ButtonWidth, $CaptionHeight, $FrameRight, $ResizeRight) { if ([double]::IsNaN($value) -or $value -lt 0 -or $value -gt 512) { 0 } else { $value } }
	$button = [Math]::Max([double]$values[0], [double](2 * $values[1]))
	if ($button -le 0) { $button = 46 }
	return [double](3 * $button + 2 * ($values[2] + $values[3]))
}

function Get-SelfXMaximizedOverhang {
	# How far a maximized window reaches beyond the work area of its screen (frame of Windows), in physical pixels; $null when the
	# values do not describe such an overhang. Top first, the left edge when the top does not fit (for example a taskbar at the top).
	param(
		[double]$WindowLeft,
		[double]$WindowTop,
		[double]$WorkLeft,
		[double]$WorkTop
	)
	foreach ($value in ($WorkTop - $WindowTop), ($WorkLeft - $WindowLeft)) {
		if (-not [double]::IsNaN($value) -and $value -gt 0 -and $value -le 256) { return [double]$value }
	}
	return $null
}

# Largest difference in physical pixels between the layout size of the window and its client size that still counts as "fits": WPF
# rounds the layout to whole device pixels (UseLayoutRounding) and the size of the window is a whole number of pixels as well.
$Script:SelfXLayoutFitTolerancePx = 2

function Invoke-SelfXWindowResync {
	# B34: one pixel narrower (or wider) and back, so WPF lays the content out again at the real size of the window. Only for a window
	# of the calling thread; $false without the library, for a minimized or foreign window or when Windows refused the size.
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $false }
	try { return [bool][SelfX.SelfXNative]::ResyncWindowSize($Handle) }
	catch { return $false }
}

function Invoke-SelfXMaximizedResync {
	# B67: a maximized window keeps its size, so the step of Invoke-SelfXWindowResync has no effect; the window gets its own WM_SIZE with its
	# client size instead (ResendMaximizedSize). $false without the library, for a window that is not maximized or foreign, or on an error.
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $false }
	try { return [bool][SelfX.SelfXNative]::ResendMaximizedSize($Handle) }
	catch { return $false }
}

function Get-SelfXClientSize {
	# Client size of a window of this process in physical pixels, or $null (no library, foreign window, error).
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not ('SelfX.SelfXNative' -as [type])) { return $null }
	try {
		$width = 0; $height = 0
		if (-not [SelfX.SelfXNative]::GetClientSize($Handle, [ref]$width, [ref]$height)) { return $null }
		return [pscustomobject]@{ Width = $width; Height = $height }
	}
	catch { return $null }
}

function ConvertTo-SelfXDevicePixel {
	# Physical pixels of a size in device independent units (1/96 inch) at a DPI. Windows scales with MulDiv(value, dpi, 96), which
	# rounds to the nearest whole number and a half away from zero. $null for a DPI outside 1 to 960 or a negative, NaN or infinite size.
	param([double]$Value, [int]$Dpi)
	if ($Dpi -lt 1 -or $Dpi -gt 960 -or [double]::IsNaN($Value) -or [double]::IsInfinity($Value) -or $Value -lt 0) { return $null }
	return [long][Math]::Round($Value * $Dpi / 96, [MidpointRounding]::AwayFromZero)
}

function Test-SelfXLayoutFit {
	# $true when the layout size of the window (ActualWidth and ActualHeight, device independent units) matches its client size in
	# physical pixels at the DPI of the window, within $Script:SelfXLayoutFitTolerancePx. Missing or invalid values never count as fitting.
	param(
		[double]$LayoutWidth,
		[double]$LayoutHeight,
		[int]$Dpi,
		[int]$ClientWidth,
		[int]$ClientHeight
	)
	if ($ClientWidth -le 0 -or $ClientHeight -le 0) { return $false }
	$width = ConvertTo-SelfXDevicePixel -Value $LayoutWidth -Dpi $Dpi
	$height = ConvertTo-SelfXDevicePixel -Value $LayoutHeight -Dpi $Dpi
	if ($null -eq $width -or $null -eq $height) { return $false }
	return ([Math]::Abs($width - $ClientWidth) -le $Script:SelfXLayoutFitTolerancePx) -and ([Math]::Abs($height - $ClientHeight) -le $Script:SelfXLayoutFitTolerancePx)
}

function Get-SelfXWindowBoundsDip {
	# Position and size of a window in device independent units (whole numbers) from physical pixels at the DPI of the window, the
	# reverse of MulDiv(value, dpi, 96). $null for a DPI outside 1 to 960, a size of zero or less, or a NaN or infinite value.
	param([double]$LeftPx, [double]$TopPx, [double]$WidthPx, [double]$HeightPx, [int]$Dpi)
	if ($Dpi -lt 1 -or $Dpi -gt 960) { return $null }
	foreach ($value in $LeftPx, $TopPx, $WidthPx, $HeightPx) { if ([double]::IsNaN($value) -or [double]::IsInfinity($value)) { return $null } }
	if ($WidthPx -le 0 -or $HeightPx -le 0) { return $null }
	$scale = 96.0 / $Dpi
	return [pscustomobject]@{
		Left   = [int][Math]::Round($LeftPx * $scale, [MidpointRounding]::AwayFromZero)
		Top    = [int][Math]::Round($TopPx * $scale, [MidpointRounding]::AwayFromZero)
		Width  = [int][Math]::Round($WidthPx * $scale, [MidpointRounding]::AwayFromZero)
		Height = [int][Math]::Round($HeightPx * $scale, [MidpointRounding]::AwayFromZero)
	}
}

# F12: layout ID of the form 0407:00000407 whose keyboard is the default device of its own language (language and keyboard the same ID).
$Script:SelfXKeyboardSessionTipPattern = '\A([0-9A-Fa-f]{4}):0000\1\z'
$Script:SelfXKeyboardSessionResults = @('Activated', 'AlreadyActive', 'NotForeground', 'PerWindow', 'Invalid', 'NotConfirmed')

function Get-SelfXKeyboardSessionLayoutId {
	# '00000407' for '0407:00000407', '' for every other text (another device of the language, another language, an input method editor).
	param([AllowNull()][AllowEmptyString()][string]$Tip)
	if (-not $Tip -or $Tip -notmatch $Script:SelfXKeyboardSessionTipPattern) { return '' }
	return $Tip.Substring(5).ToUpperInvariant()
}

function Test-SelfXInternationalCommand {
	# True only when every name of $Names runs the cmdlet of Windows: command type Cmdlet of the module International, implemented in an
	# assembly of the global assembly cache of Windows. A function, an alias or a script module of the same name (for example a module
	# Microsoft.InternationalSettings.Commands in a module folder of the user, which the manifest of International loads by name) is refused.
	# The same function is in SelfX_Keyboard_ResetLayout.ps1 and SelfXNative.ps1 (Test-KeyboardLayout.ps1 compares both).
	param([Parameter(Mandatory = $true)][string[]]$Names)
	$assemblies = (Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)) 'Microsoft.NET\assembly') + '\'
	foreach ($name in $Names) {
		$command = Get-Command -Name $name -ErrorAction SilentlyContinue
		if (@($command).Count -ne 1 -or $command.CommandType -ne [Management.Automation.CommandTypes]::Cmdlet -or "$($command.ModuleName)" -cne 'International') { return $false }
		$location = "$($command.ImplementingType.Assembly.Location)"
		if (-not $location.StartsWith($assemblies, [StringComparison]::OrdinalIgnoreCase)) { return $false }
	}
	return $true
}

function ConvertTo-SelfXKeyboardSessionResult {
	# Name of a result of ActivateInputLocale (0 to 5); 'Failed' for every other value.
	param($Code)
	if ($Code -is [int] -and $Code -ge 0 -and $Code -lt $Script:SelfXKeyboardSessionResults.Count) { return $Script:SelfXKeyboardSessionResults[$Code] }
	return 'Failed'
}

function Test-SelfXKeyboardSessionLibrary {
	# True when SelfXNative.dll is loaded (Initialize-SelfXNative).
	return [bool]('SelfX.SelfXNative' -as [type])
}

function Invoke-SelfXActivateInputLocale {
	# The one call of ActivateInputLocale (a function of its own, so the tests can replace it without touching the session).
	param([Parameter(Mandatory = $true)][IntPtr]$Handle, [Parameter(Mandatory = $true)][string]$LayoutId)
	return [int][SelfX.SelfXNative]::ActivateInputLocale($Handle, $LayoutId)
}

function Invoke-SelfXKeyboardSessionLayout {
	# The window calls it on its UI thread after SelfX_Keyboard_ResetLayout.ps1 ended with 0 or 3: the first layout of the language list
	# (the target of the script) becomes the active layout of the session. The layout ID comes from Windows only (module International of
	# the system folder, its cmdlet checked with Test-SelfXInternationalCommand) and is checked; nothing of the script output is used.
	param([Parameter(Mandatory = $true)][IntPtr]$Handle)
	if ($Handle -eq [IntPtr]::Zero -or -not (Test-SelfXKeyboardSessionLibrary)) { return 'NoLibrary' }
	try {
		$system = [Environment]::GetFolderPath([Environment+SpecialFolder]::System)
		$module = Import-Module -Name (Join-Path $system 'WindowsPowerShell\v1.0\Modules\International\International.psd1') -PassThru -ErrorAction Stop
		if (-not $module -or -not ("$($module.Path)".StartsWith((Join-Path $system 'WindowsPowerShell\'), [StringComparison]::OrdinalIgnoreCase))) { return 'Failed' }
		# The manifest loads its part by name from the module path of this window; only the cmdlet of Windows is used.
		if (-not (Test-SelfXInternationalCommand -Names @('Get-WinUserLanguageList'))) { return 'Failed' }
		# The cmdlet writes the whole list as one object; ForEach-Object passes on its entries, so [0] is the first language.
		$first = @(Get-WinUserLanguageList | ForEach-Object { $_ })[0]
		$tip = $(if ($first) { "$(@($first.InputMethodTips)[0])" } else { '' })
		$id = Get-SelfXKeyboardSessionLayoutId $tip
		if (-not $id) { return 'Other' }
		return (ConvertTo-SelfXKeyboardSessionResult (Invoke-SelfXActivateInputLocale -Handle $Handle -LayoutId $id))
	}
	catch { return 'Failed' }
}
