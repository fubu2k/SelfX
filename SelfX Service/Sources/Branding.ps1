<#
.SYNOPSIS
    Branding and themes of the SelfX window and the tray icon: company logo, icon and colors.

.DESCRIPTION
    Helper functions used by Self_X.ps1 and SelfX_Tray.ps1 to apply the Branding section of Tool_Config.xml:
      - Brand_Accent_Color      : company color (#RRGGBB) for buttons, selections, links and icons.
                                  Empty = Tool_Color (named color, e.g. Cyan)
      - Brand_TitleBar_Color    : background of the title bar (text color is chosen automatically)
      - Brand_Run_Button_Color  : color of the "run" and "fix" buttons
      - Brand_Info_Button_Color : color of the "more information" icons
      - Brand_Logo, Brand_Icon  : images loaded from the local install folder
    New-SelfXThemeColors builds all colors of the dark or light theme from these settings;
    Set-SelfXThemeResources puts them as brushes into a WPF resource dictionary, so every window
    that uses the dictionary changes its colors at once (for example when the user switches the theme).
    Invalid values are ignored, so a wrong setting never prevents the window from opening.
    Readability follows WCAG 2.x: Get-SelfXContrastRatio computes the contrast of two colors; text and symbols in the accent or a
    company color (AccentText, InfoIcon) are mixed towards white (dark theme) or black (light theme) until they reach 4.5:1 on every
    background they are used on, the borders of the accent and run buttons until 3:1; the hue stays, the area of a button keeps the
    configured color. Text on a colored area (AccentFg, RunButtonFg, TitleBarFg) is white when white reaches 4.5:1, else black.
    In the high contrast mode of Windows all colors come from the system colors (New-SelfXHighContrastColors) and the branding is not used.
    Set-SelfXTypeResources puts the type ramp and the minimum sizes, multiplied with the text size of Windows (Get-SelfXTextScale), into
    the same dictionary.
    All files are read from the local install folder; nothing is downloaded.

.NOTES
    Name    : Branding.ps1
    Package : SelfX Service
    Context : GUI helper (dot-sourced by Self_X.ps1 and SelfX_Tray.ps1 as the signed-in user)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Get-SelfXImage resolves Branding\... in the configuration folder (Config) and other relative values in
                                              the code folder (App) through Get-SelfXImagePath (SelfXPaths.ps1)
    3.1.0    2026-11-30  fubu2k               Design tokens of the window: new dark surfaces (no pure black), NavBg, StrokeStrong, HoverBg,
                                              SelectedBg, PrimaryBorder, RunButtonBorder, FocusOuter, FocusInner, text colors of the solid
                                              status colors; contrast after WCAG (Get-SelfXContrastRatio) for AccentText, InfoIcon, AccentFg,
                                              RunButtonFg, TitleBarFg and the button borders; dark blue surfaces and the accents Pink and Blue
                                              as constants; colors of the high contrast mode from the system colors; type ramp and minimum
                                              sizes multiplied with the text size of Windows (TextScaleFactor)
#>

# Named accent colors of the former MahApps themes (Tool_Color), so existing configurations keep their color.
$Script:SelfXNamedAccents = @{
	Red = '#E51400'; Green = '#60A917'; Blue = '#0050EF'; Purple = '#6459DF'; Orange = '#FA6800'; Lime = '#A4C400'
	Emerald = '#008A00'; Teal = '#00ABA9'; Cyan = '#1BA1E2'; Cobalt = '#0050EF'; Indigo = '#6A00FF'; Violet = '#AA00FF'
	Pink = '#F472D0'; Magenta = '#D80073'; Crimson = '#A20025'; Amber = '#F0A30A'; Yellow = '#FEDE06'; Brown = '#825A2C'
	Olive = '#6D8764'; Steel = '#647687'; Mauve = '#76608A'; Taupe = '#87794E'; Sienna = '#A0522D'
}

# Base colors of the themes (Windows 11 style, 60-30-10: calm areas, structure, accent). Status colors are fixed so that OK/warning/
# error look the same everywhere. Stroke only outlines cards (decorative); StrokeStrong outlines controls (3:1). The focus ring has two
# colors of its own, independent of the accent and the branding, so that no company color can hide it. Dark has no pure black.
$Script:SelfXThemeBase = @{
	Dark = @{
		WindowBg = '#1A1A1F'; NavBg = '#1A1A1F'; ContentBg = '#202026'; Surface = '#26262D'; SurfaceAlt = '#2E2E36'; Stroke = '#3A3A42'
		StrokeStrong = '#7A7A85'; HoverBg = '#33333B'; SelectedBg = '#34343D'; TextPrimary = '#F3F3F5'; TextSecondary = '#B4B4BC'; ScrollThumb = '#7A7A85'
		OkBg = '#1F3A26'; OkFg = '#6CCB5F'; OkSolid = '#6CCB5F'; WarnBg = '#3D3320'; WarnFg = '#FCD34D'; WarnSolid = '#F7B500'
		ErrBg = '#442726'; ErrFg = '#FF99A4'; ErrSolid = '#D13438'; NeutralBg = '#333333'; NeutralFg = '#C8C8C8'; InfoBg = '#2B3440'
		FocusOuter = '#F3F3F5'; FocusInner = '#1A1A1F'
	}
	# Dark with blue surfaces (accent Blue, step 26c chooses it; the values are fixed here and checked by Test-ThemeContrast.ps1).
	DarkBlue = @{
		WindowBg = '#141B2B'; NavBg = '#141B2B'; ContentBg = '#1A2233'; Surface = '#202A3D'; SurfaceAlt = '#283349'; Stroke = '#344058'
		StrokeStrong = '#8792A8'; HoverBg = '#2C3851'; SelectedBg = '#2F3B54'; TextPrimary = '#F3F3F5'; TextSecondary = '#B4B4BC'; ScrollThumb = '#8792A8'
		OkBg = '#1F3A26'; OkFg = '#6CCB5F'; OkSolid = '#6CCB5F'; WarnBg = '#3D3320'; WarnFg = '#FCD34D'; WarnSolid = '#F7B500'
		ErrBg = '#442726'; ErrFg = '#FF99A4'; ErrSolid = '#D13438'; NeutralBg = '#333C4D'; NeutralFg = '#C8C8C8'; InfoBg = '#283349'
		FocusOuter = '#F3F3F5'; FocusInner = '#141B2B'
	}
	Light = @{
		WindowBg = '#F2F2F4'; NavBg = '#F2F2F4'; ContentBg = '#FAFAFB'; Surface = '#FFFFFF'; SurfaceAlt = '#F1F1F4'; Stroke = '#E4E4E8'
		StrokeStrong = '#8A8A94'; HoverBg = '#E6E6EA'; SelectedBg = '#DDDDE3'; TextPrimary = '#1B1B1B'; TextSecondary = '#5F5F5F'; ScrollThumb = '#8A8A94'
		OkBg = '#DFF6DD'; OkFg = '#107C10'; OkSolid = '#13A10E'; WarnBg = '#FFF4CE'; WarnFg = '#8A5300'; WarnSolid = '#F7B500'
		ErrBg = '#FDE7E9'; ErrFg = '#C42B1C'; ErrSolid = '#C42B1C'; NeutralBg = '#EBEBEB'; NeutralFg = '#5F5F5F'; InfoBg = '#EEF5FB'
		FocusOuter = '#1B1B1B'; FocusInner = '#FFFFFF'
	}
}

# The two accents of SelfX (Pink is the default). Step 26c lets the administrator and the user choose them (Ui_Accent); until then
# they are only the reference values of the contrast test. Hover = the area of a pressed or hovered accent button.
$Script:SelfXAccentPalettes = @{
	Pink = @{ Accent = '#D6336C'; AccentHover = '#B02A5B'; DarkSurfaces = 'Dark' }
	Blue = @{ Accent = '#2F5DA8'; AccentHover = '#244A86'; DarkSurfaces = 'DarkBlue' }
}

# Contrast targets (WCAG 2.x, level AA): text and symbols 4.5:1, borders of controls and the focus ring 3:1.
$Script:SelfXContrastText = 4.5
$Script:SelfXContrastGraphic = 3.0

# Type ramp of Windows 11 and the minimum sizes of controls (device independent pixels at a text size of 100 %). Set-SelfXTypeResources
# multiplies them with the text size of Windows; symbols (glyphs) keep their size, like in Windows.
$Script:SelfXTypeRamp = [ordered]@{
	FontCaption = 12; FontBody = 14; FontSubtitle = 20; FontTitle = 28
	HitMin = 40; HitComfort = 44; SearchMinHeight = 48; ToolTileWidth = 136; ToolTileMaxWidth = 220; ToolTileMinHeight = 84
}

# Converts "#RRGGBB" or "#AARRGGBB" into a WPF color; returns $null for empty or invalid values.
Function ConvertTo-SelfXColor
{
	param([string]$Value)
	If([string]::IsNullOrWhiteSpace($Value)) { return $null }
	$Value = $Value.Trim()
	If($Value -notmatch '^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$') { return $null }
	return [System.Windows.Media.ColorConverter]::ConvertFromString($Value)
}

# Returns Color with another alpha value and brightness factor (used for the accent color variants).
Function New-SelfXColor
{
	param([System.Windows.Media.Color]$Color, [byte]$Alpha = 255, [double]$Factor = 1)
	return [System.Windows.Media.Color]::FromArgb($Alpha,
		[byte][Math]::Min(255, [Math]::Round($Color.R * $Factor)),
		[byte][Math]::Min(255, [Math]::Round($Color.G * $Factor)),
		[byte][Math]::Min(255, [Math]::Round($Color.B * $Factor)))
}

# Mixes two colors: Amount 0 = First, 1 = Second.
Function Join-SelfXColor
{
	param([System.Windows.Media.Color]$First, [System.Windows.Media.Color]$Second, [double]$Amount)
	return [System.Windows.Media.Color]::FromRgb(
		[byte][Math]::Round($First.R + ($Second.R - $First.R) * $Amount),
		[byte][Math]::Round($First.G + ($Second.G - $First.G) * $Amount),
		[byte][Math]::Round($First.B + ($Second.B - $First.B) * $Amount))
}

# Relative luminance (ITU-R BT.709) between 0 (black) and 1 (white).
Function Get-SelfXLuminance
{
	param([System.Windows.Media.Color]$Color)
	return (0.2126 * $Color.R + 0.7152 * $Color.G + 0.0722 * $Color.B) / 255
}

# Relative luminance after WCAG 2.x (sRGB channels linearized) between 0 (black) and 1 (white). Used for every contrast decision.
Function Get-SelfXWcagLuminance
{
	param([System.Windows.Media.Color]$Color)
	$Channels = foreach($Value in $Color.R, $Color.G, $Color.B)
		{
			$Part = $Value / 255
			If($Part -le 0.04045) { $Part / 12.92 } Else { [Math]::Pow(($Part + 0.055) / 1.055, 2.4) }
		}
	return 0.2126 * $Channels[0] + 0.7152 * $Channels[1] + 0.0722 * $Channels[2]
}

# Contrast ratio after WCAG 2.x between 1 (same color) and 21 (black on white); the order of the colors does not matter.
Function Get-SelfXContrastRatio
{
	param([System.Windows.Media.Color]$First, [System.Windows.Media.Color]$Second)
	$A = Get-SelfXWcagLuminance $First
	$B = Get-SelfXWcagLuminance $Second
	return ([Math]::Max($A, $B) + 0.05) / ([Math]::Min($A, $B) + 0.05)
}

# Text color on a colored area: white when white reaches 4.5:1 (the usual look of a button), else black. One of both always reaches
# at least 4.58:1, whatever the area color is.
Function Get-SelfXIdealForeground
{
	param([System.Windows.Media.Color]$Color)
	$White = [System.Windows.Media.Colors]::White
	If((Get-SelfXContrastRatio $White $Color) -ge $Script:SelfXContrastText) { return $White }
	return [System.Windows.Media.Colors]::Black
}

# Returns Color unchanged when it reaches Minimum against every color of Backgrounds; otherwise Color mixed towards white (Toward Light,
# for dark backgrounds) or black (Toward Dark, for light backgrounds) in small steps until it does. The hue stays recognizable.
Function Get-SelfXReadableColor
{
	param(
		[System.Windows.Media.Color]$Color,
		[System.Windows.Media.Color[]]$Backgrounds,
		[double]$Minimum,
		[ValidateSet('Light', 'Dark')][string]$Toward
	)
	$Target = $(If($Toward -eq 'Light') { [System.Windows.Media.Colors]::White } Else { [System.Windows.Media.Colors]::Black })
	$BackgroundLuminance = @($Backgrounds | ForEach-Object { Get-SelfXWcagLuminance $_ })
	For($Step = 0; $Step -le 50; $Step++)
		{
			$Candidate = $(If($Step -eq 0) { [System.Windows.Media.Color]::FromRgb($Color.R, $Color.G, $Color.B) } Else { Join-SelfXColor $Color $Target ($Step / 50) })
			$Own = Get-SelfXWcagLuminance $Candidate
			$Readable = $True
			foreach($Other in $BackgroundLuminance)
				{
					If((([Math]::Max($Own, $Other) + 0.05) / ([Math]::Min($Own, $Other) + 0.05)) -lt $Minimum) { $Readable = $False; break }
				}
			If($Readable) { return $Candidate }
		}
	return $Target
}

# Returns the accent color: Brand_Accent_Color, else the named Tool_Color, else Cyan.
Function Get-SelfXAccentColor
{
	param([string]$BrandColor, [string]$ToolColor)
	$Color = ConvertTo-SelfXColor $BrandColor
	If($Color -ne $null) { return $Color }
	$Named = $Script:SelfXNamedAccents["$ToolColor".Trim()]
	If(-not $Named) { $Named = $Script:SelfXNamedAccents['Cyan'] }
	return [System.Windows.Media.ColorConverter]::ConvertFromString($Named)
}

# Builds all theme colors (name -> Color) from the theme and the branding colors.
Function New-SelfXThemeColors
{
	param(
		[ValidateSet('Dark', 'Light')][string]$Theme = 'Dark',
		[System.Windows.Media.Color]$Accent,
		[string]$TitleBarColor = '',
		[string]$RunButtonColor = '',
		[string]$InfoButtonColor = '',
		# Surfaces of the dark theme: Neutral (anthracite) or Blue (night blue, for the accent Blue). The light theme has one set.
		[ValidateSet('Neutral', 'Blue')][string]$DarkSurfaces = 'Neutral'
	)
	$Base = $(If($Theme -eq 'Dark' -and $DarkSurfaces -eq 'Blue') { 'DarkBlue' } Else { $Theme })
	$Colors = @{}
	foreach($Key in $Script:SelfXThemeBase[$Base].Keys) { $Colors[$Key] = [System.Windows.Media.ColorConverter]::ConvertFromString($Script:SelfXThemeBase[$Base][$Key]) }
	$White = [System.Windows.Media.Colors]::White
	$Black = [System.Windows.Media.Colors]::Black
	# Text in an accent or company color moves towards white on dark backgrounds and towards black on light ones.
	$Toward = $(If($Theme -eq 'Dark') { 'Light' } Else { 'Dark' })

	$Colors['Accent'] = $Accent
	$Colors['AccentFg'] = Get-SelfXIdealForeground $Accent
	# Hover and pressed: further away from the text color, so the text stays readable.
	$Colors['AccentHover'] = $(If($Colors['AccentFg'] -eq $White) { Join-SelfXColor $Accent $Black 0.18 } Else { Join-SelfXColor $Accent $White 0.25 })
	$Colors['AccentSoft'] = Join-SelfXColor $Colors['Surface'] $Accent $(If($Theme -eq 'Dark') { 0.22 } Else { 0.12 })
	# Backgrounds that carry text or symbols in the accent color, and the ones a button border must stand out from.
	$TextBackgrounds = @('WindowBg', 'NavBg', 'ContentBg', 'Surface', 'SurfaceAlt', 'InfoBg', 'AccentSoft') | ForEach-Object { $Colors[$_] }
	$BorderBackgrounds = @($TextBackgrounds) + @(@('HoverBg', 'SelectedBg', 'OkBg', 'WarnBg', 'ErrBg', 'NeutralBg') | ForEach-Object { $Colors[$_] })
	# Accent used for text and symbols: the configured color while it reaches 4.5:1 on every one of these backgrounds, else adjusted.
	$AccentText = Get-SelfXReadableColor -Color $Accent -Backgrounds $TextBackgrounds -Minimum $Script:SelfXContrastText -Toward $Toward
	$Colors['AccentText'] = $AccentText
	# Border of an accent button (3:1), so the button stands out also where its area does not (blue on a dark surface).
	$Colors['PrimaryBorder'] = Get-SelfXReadableColor -Color $Accent -Backgrounds $BorderBackgrounds -Minimum $Script:SelfXContrastGraphic -Toward $Toward

	# Brand_Run_Button_Color keeps the area of "Start" and the repair buttons; only their text and border follow the contrast rules.
	$Run = ConvertTo-SelfXColor $RunButtonColor
	If($Run -eq $null) { $Run = $Accent }
	$Colors['RunButton'] = $Run
	$Colors['RunButtonFg'] = Get-SelfXIdealForeground $Run
	$Colors['RunButtonBorder'] = Get-SelfXReadableColor -Color $Run -Backgrounds $BorderBackgrounds -Minimum $Script:SelfXContrastGraphic -Toward $Toward

	# Brand_Info_Button_Color colors the info symbol; adjusted like the accent text when it would not be readable.
	$Info = ConvertTo-SelfXColor $InfoButtonColor
	If($Info -eq $null) { $Info = $AccentText }
	$Colors['InfoIcon'] = Get-SelfXReadableColor -Color $Info -Backgrounds $TextBackgrounds -Minimum $Script:SelfXContrastText -Toward $Toward

	# Text on the solid status colors (badge of the navigation).
	foreach($Key in 'OkSolid', 'WarnSolid', 'ErrSolid') { $Colors["$($Key)Fg"] = Get-SelfXIdealForeground $Colors[$Key] }

	$Title = ConvertTo-SelfXColor $TitleBarColor
	If($Title -eq $null)
		{
			$Colors['TitleBarBg'] = $Colors['WindowBg']
			$Colors['TitleBarFg'] = $Colors['TextPrimary']
		}
	Else
		{
			$Colors['TitleBarBg'] = $Title
			$Colors['TitleBarFg'] = Get-SelfXIdealForeground $Title
		}
	return $Colors
}

# Colors of the high contrast mode of Windows: every token comes from the system colors, the branding and the accent are not used.
# Areas are the window color with a border in the window text color; states differ by symbol and text, not by color.
# System = the colors to use (name -> Color); default: the current system colors of Windows.
Function New-SelfXHighContrastColors
{
	param([hashtable]$System)
	If(-not $System)
		{
			$System = @{}
			foreach($Name in 'Window', 'WindowText', 'Highlight', 'HighlightText', 'HotTrack', 'GrayText', 'Control', 'ControlText')
				{
					$System[$Name] = [System.Windows.SystemColors]::"$($Name)Color"
				}
		}
	$Window = $System['Window']
	$Text = $System['WindowText']
	$Colors = @{}
	# The same names as New-SelfXThemeColors, so every DynamicResource of the windows is found.
	foreach($Key in @($Script:SelfXThemeBase['Light'].Keys))
		{
			$Colors[$Key] = $(If($Key -match 'Bg$') { $Window } Else { $Text })
		}
	foreach($Key in 'Surface', 'SurfaceAlt', 'FocusInner') { $Colors[$Key] = $Window }
	foreach($Key in 'Accent', 'AccentHover', 'RunButton') { $Colors[$Key] = $System['Highlight'] }
	foreach($Key in 'AccentFg', 'RunButtonFg') { $Colors[$Key] = $System['HighlightText'] }
	foreach($Key in 'AccentText', 'InfoIcon') { $Colors[$Key] = $System['HotTrack'] }
	foreach($Key in 'PrimaryBorder', 'RunButtonBorder', 'OkSolid', 'WarnSolid', 'ErrSolid') { $Colors[$Key] = $Text }
	foreach($Key in 'OkSolidFg', 'WarnSolidFg', 'ErrSolidFg', 'AccentSoft') { $Colors[$Key] = $Window }
	$Colors['TitleBarBg'] = $Window
	$Colors['TitleBarFg'] = $Text
	return $Colors
}

# Puts the theme colors as frozen brushes into a resource dictionary (DynamicResource updates all windows), together with the type
# ramp and the minimum sizes for the text size TextScale (percent, Set-SelfXTypeResources).
Function Set-SelfXThemeResources
{
	param([System.Windows.ResourceDictionary]$Dictionary, [hashtable]$Colors, [int]$TextScale = 100)
	foreach($Key in $Colors.Keys)
		{
			$Brush = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]$Colors[$Key])
			$Brush.Freeze()
			# The cast passes the WPF object itself, not its PowerShell wrapper.
			$Dictionary[$Key] = [System.Windows.Media.Brush]$Brush
		}
	Set-SelfXTypeResources -Dictionary $Dictionary -TextScale $TextScale
}

# Text size of Windows (Settings > Accessibility > Text size) as percent: 100 to 225. Any other value means 100.
Function ConvertTo-SelfXTextScale
{
	param([object]$Value)
	$Number = 0
	If(($null -eq $Value) -or -not [int]::TryParse("$Value", [ref]$Number)) { return 100 }
	If(($Number -lt 100) -or ($Number -gt 225)) { return 100 }
	return $Number
}

# Reads the text size of the signed-in user (HKCU\Software\Microsoft\Accessibility, TextScaleFactor; Windows writes the value only when
# it is not 100). Only read, never written; a missing or unreadable value means 100.
Function Get-SelfXTextScale
{
	$Key = $null
	Try
		{
			$Key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Accessibility', $False)
			If($null -eq $Key) { return 100 }
			return (ConvertTo-SelfXTextScale $Key.GetValue('TextScaleFactor', $null))
		}
	Catch { return 100 }
	Finally { If($Key) { $Key.Dispose() } }
}

# Puts the type ramp and the minimum sizes, multiplied with TextScale, as numbers into the dictionary (DynamicResource FontBody ...).
# WPF does not follow the text size of Windows by itself. The short explanation of an action is cut after two lines only at 100 %;
# with a larger text size it wraps without a limit (ShortTextMaxHeight).
Function Set-SelfXTypeResources
{
	param([System.Windows.ResourceDictionary]$Dictionary, [int]$TextScale = 100)
	$Scale = (ConvertTo-SelfXTextScale $TextScale) / 100
	foreach($Key in $Script:SelfXTypeRamp.Keys) { $Dictionary[$Key] = [double]([Math]::Round($Script:SelfXTypeRamp[$Key] * $Scale, 1)) }
	$Dictionary['ShortTextMaxHeight'] = $(If($Scale -le 1) { [double]40 } Else { [double]::PositiveInfinity })
}

# Loads an image file named in Tool_Config.xml as BitmapImage; returns $null if it is missing or invalid.
Function Get-SelfXImage
{
	# Loads a local image (png, jpg, bmp, gif or ico): Branding\... from the configuration folder, another relative value from the
	# code folder BaseFolder (default images), a rooted value as it is (Get-SelfXImagePath in SelfXPaths.ps1). $null if not usable.
	param([string]$FileName, [string]$BaseFolder)
	If([string]::IsNullOrWhiteSpace($FileName)) { return $null }
	$Path = Get-SelfXImagePath -Value $FileName -CodeRoot $BaseFolder
	If(-not $Path) { return $null }
	If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
	If([IO.Path]::GetExtension($Path) -notin '.png', '.jpg', '.jpeg', '.bmp', '.gif', '.ico') { return $null }
	Try
	{
		$Image = New-Object System.Windows.Media.Imaging.BitmapImage
		$Image.BeginInit()
		$Image.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
		$Image.UriSource = New-Object Uri((Resolve-Path -LiteralPath $Path).ProviderPath)
		$Image.EndInit()
		$Image.Freeze()
		return $Image
	}
	Catch
	{
		return $null
	}
}

# Returns a SolidColorBrush for "#RRGGBB", or $null when the value is empty or invalid.
Function Get-SelfXBrush
{
	param([string]$HexColor)
	$Color = ConvertTo-SelfXColor $HexColor
	If($Color -eq $null) { return $null }
	$Brush = New-Object System.Windows.Media.SolidColorBrush($Color)
	$Brush.Freeze()
	return $Brush
}
