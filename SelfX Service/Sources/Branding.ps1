<#
.SYNOPSIS
    Branding and themes of the SelfX window and the tray icon: company logo, icon and colors.

.DESCRIPTION
    Helper functions used by Self_X.ps1 and SelfX_Tray.ps1 to apply the Branding section of Tool_Config.xml:
      - Brand_Accent_Color      : company color (#RRGGBB) for buttons, selections, links and icons of the window.
                                  Empty = Tool_Color (named color, e.g. Cyan); both empty = the accent Pink or Blue
                                  (choice of the user, else Ui_Accent, else Pink; Get-SelfXWindowAccent)
      - Brand_TitleBar_Color    : background of the title bar (text color is chosen automatically)
      - Brand_Run_Button_Color  : color of the "run" and "fix" buttons
      - Brand_Info_Button_Color : color of the "more information" icons
      - Brand_Logo, Brand_Icon  : images loaded from the local install folder (window and taskbar; not the status icon). The delivered
                                  Brand_Icon (Repair.ico) is replaced in the window by the wrench in the accent (New-SelfXWindowIconFrame)
    The accents Pink and Blue and the shapes and colors of the status icon come from SelfX_Styles.xaml next to this file
    (Get-SelfXStyleResources; fixed path, checked before it is parsed, read once). The status icon (Get-SelfXTrayIconSpec,
    New-SelfXTrayIconImage) uses only the accent and the fixed status colors of that file, never a company color.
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
    Version : 3.1.4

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
    3.1.0    2026-11-30  fubu2k               Accents Pink and Blue and the status icon from SelfX_Styles.xaml (Get-SelfXStyleResources, checked
                                              before parsing); Ui_Accent and the choice of the user (Resolve-SelfXAccentChoice, only Pink or Blue);
                                              order of the window accent Brand_Accent_Color, Tool_Color, accent (Get-SelfXWindowAccent); wrench and
                                              ring of the status icon after the accent, the state and the theme of the taskbar (Get-SelfXTrayIconSpec,
                                              New-SelfXTrayIconImage); $Script:SelfXAccentPalettes replaced by Get-SelfXAccentPalette
    3.1.0    2026-11-30  fubu2k               Review: SelfX_Styles.xaml checked against a positive list on the structure (XmlReader) instead of a
                                              block list on the text, exactly the expected keys, no merged dictionaries, messages without file
                                              content; the error state draws Pattern.Ring.Dot (gap around the free dot); ConvertTo-SelfXTaskbarTheme;
                                              x:Key only with a key of $Script:SelfXStyleKeys (no markup extension in a key)
    3.1.1    2026-12-03  fubu2k               B40: the window icon in the accent (New-SelfXWindowIconBytes, New-SelfXWindowIconFrame): the wrench of the status icon without a
                                              ring at 16 to 256 pixels as an .ico in memory; Get-SelfXWindowIconTone (the tone of the wrench in the title bar by contrast
                                              against the title bar background); Test-SelfXIconFollowsAccent (decision by the resolved icon path)
    3.1.2    2026-12-03  fubu2k               B36: Get-SelfXScaledSize; the type ramp has the sizes of the symbols of the navigation, the search and the
                                              information buttons (IconNav, IconNavBox, IconSmall, IconSearch, IconClear, IconDot), multiplied with the text size
    3.1.3    2026-12-03  fubu2k               New-SelfXKeyIconBytes: the wrench in a given color, optionally on a rounded tile (pink default icon, made by
                                              tools\New-SelfXDefaultIcon.ps1); New-SelfXWindowIconBytes draws through it (same bytes as before). B68:
                                              Get-SelfXHighContrastCaption (caption colors of the contrast theme, active and inactive); in the contrast mode
                                              TitleBarBg and TitleBarFg are the caption colors; Get-SelfXHighContrastKey (a change of the contrast theme).
                                              B69: IconBar (15) and IconStatusHead (18) in the type ramp
    3.1.4    2026-12-04  fubu2k               R4-R2: Resolve-SelfXThemeChoice; Resolve-SelfXAccentChoice -AllowUserChoice: with the design choice of the users
                                              off (Show_Theme_Button = False) only Tool_Theme and Ui_Accent count, a choice of the user is ignored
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

# The two accents of SelfX (Pink is the default) and the colors and shapes of the status icon are in SelfX_Styles.xaml next to this
# file (shared with the status icon and, from step 26d, the package wizard). The path is fixed: never from the configuration.
$Script:SelfXStylesFile = Join-Path $PSScriptRoot 'SelfX_Styles.xaml'
$Script:SelfXStylesMaxBytes = 65536
# The values the administrator (Ui_Accent) and the user (HKCU\Software\SelfX, value Accent) can choose. Anything else counts as not set.
$Script:SelfXAccentNames = @('Pink', 'Blue')
$Script:SelfXAccentDefault = 'Pink'
# Ring of the status icon per state: OK closed, Warning ("to do soon") open at the top, Error with a dot, Unknown dashed, None without a ring
# (terminal server without the device status).
$Script:SelfXTrayRingShapes = [ordered]@{ OK = 'Closed'; Warning = 'OpenTop'; Error = 'Dot'; Unknown = 'Dashed'; None = 'None' }
# Keys and types that SelfX_Styles.xaml must contain; a missing key or another type makes the file unusable (fail closed).
# Built in a child scope: the file is dot-sourced, its loop variables must not reach the caller.
$Script:SelfXStyleKeys = & {
	$Keys = [ordered]@{}
	foreach($Name in $Script:SelfXAccentNames) { foreach($Part in 'Area', 'Hover', 'Tray.LightTaskbar', 'Tray.DarkTaskbar') { $Keys["Accent.$Name.$Part"] = 'System.Windows.Media.Color' } }
	foreach($State in 'OK', 'Warning', 'Error', 'Unknown') { foreach($Taskbar in 'LightTaskbar', 'DarkTaskbar') { $Keys["Status.$State.$Taskbar"] = 'System.Windows.Media.Color' } }
	foreach($Key in 'Pattern.Wrench', 'Pattern.Ring.Closed', 'Pattern.Ring.OpenTop', 'Pattern.Ring.Dashed', 'Pattern.Ring.Dot', 'Pattern.Dot') { $Keys[$Key] = 'System.Windows.Media.Geometry' }
	$Keys['Pattern.RingPen'] = 'System.Windows.Media.Pen'
	$Keys
}
# Positive list of SelfX_Styles.xaml: the only elements (WPF namespace) and attributes (no namespace, plus x:Key) the file may contain.
$Script:SelfXStyleElements = @('ResourceDictionary', 'Color', 'CombinedGeometry', 'CombinedGeometry.Geometry1', 'CombinedGeometry.Geometry2',
	'CombinedGeometry.Transform', 'RectangleGeometry', 'EllipseGeometry', 'PathGeometry', 'TransformGroup', 'RotateTransform', 'TranslateTransform', 'Pen')
$Script:SelfXStyleAttributes = @('GeometryCombineMode', 'Rect', 'RadiusX', 'RadiusY', 'Center', 'Figures', 'Angle', 'X', 'Y', 'Thickness')
# Result of the first load (the file is read once per process); Warning says why it is not usable.
$Script:SelfXStyles = $null
$Script:SelfXStylesLoaded = $False
$Script:SelfXStylesWarning = ''

# Contrast targets (WCAG 2.x, level AA): text and symbols 4.5:1, borders of controls and the focus ring 3:1.
$Script:SelfXContrastText = 4.5
$Script:SelfXContrastGraphic = 3.0

# Type ramp of Windows 11 and the minimum sizes of controls (device independent pixels at a text size of 100 %). Set-SelfXTypeResources
# multiplies them with the text size of Windows. The symbols of the navigation, the search, the information buttons, the hint bar and the status head (Icon...) grow with the text;
# the other symbols keep their size.
$Script:SelfXTypeRamp = [ordered]@{
	FontCaption = 12; FontBody = 14; FontSubtitle = 20; FontTitle = 28
	HitMin = 40; HitComfort = 44; SearchMinHeight = 48; ToolTileWidth = 136; ToolTileMaxWidth = 220; ToolTileMinHeight = 84
	IconNav = 16; IconNavBox = 20; IconSmall = 14; IconSearch = 13; IconClear = 10; IconDot = 12
	# B69: symbol of the hint bar and of the status head (next to text that grows with the text size).
	IconBar = 15; IconStatusHead = 18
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

# Reads SelfX_Styles.xaml (colors and shapes of the accents and the status icon) and returns its resource dictionary, or $null with the
# reason in $Script:SelfXStylesWarning. The file is read once (at most 64 KB, UTF-8) and checked against a positive list before the XAML
# parser sees it: an XmlReader (DTD prohibited, no resolver) walks the whole text and allows only the elements of
# $Script:SelfXStyleElements in the WPF namespace, the attributes of $Script:SelfXStyleAttributes without a namespace, x:Key with exactly
# one of the keys of $Script:SelfXStyleKeys, namespace
# declarations of exactly the WPF and XAML addresses (checked on the value the reader resolved), no value that starts with "{", text only
# as #RRGGBB inside Color, and no other node (processing instruction, CDATA, entity reference). Only then XamlReader.Load reads the same
# text. After loading: root ResourceDictionary, no merged dictionaries, exactly the keys of $Script:SelfXStyleKeys, each in its type.
# Messages name only an element, an attribute or a key, never the content of the file. Path is for the tests only; SelfX always uses the
# fixed file next to this script.
Function Import-SelfXStyleResources
{
	param([string]$Path = $Script:SelfXStylesFile)
	$Script:SelfXStylesWarning = ''
	$Wpf = 'http://schemas.microsoft.com/winfx/2006/xaml/presentation'
	$Xaml = 'http://schemas.microsoft.com/winfx/2006/xaml'
	Try
		{
			If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'the file is missing' }
			$Bytes = [IO.File]::ReadAllBytes($Path)
			If($Bytes.Length -gt $Script:SelfXStylesMaxBytes) { throw "the file is larger than $($Script:SelfXStylesMaxBytes) bytes" }
			Try { $Text = (New-Object System.Text.UTF8Encoding($False, $True)).GetString($Bytes).TrimStart([char]0xFEFF) }
			Catch { throw 'the file is not valid UTF-8' }
			$Settings = New-Object System.Xml.XmlReaderSettings
			$Settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
			$Settings.XmlResolver = $null
			# Positive list on the structure the XML reader sees (character references are already resolved there).
			$Check = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($Text)), $Settings)
			$Open = New-Object System.Collections.Generic.List[string]
			Try
				{
					while($Check.Read())
						{
							$Type = "$($Check.NodeType)"
							If($Type -in 'Whitespace', 'SignificantWhitespace', 'Comment', 'XmlDeclaration') { continue }
							If($Type -eq 'EndElement') { If($Open.Count) { $Open.RemoveAt($Open.Count - 1) }; continue }
							If($Type -eq 'Text')
								{
									$Parent = $(If($Open.Count) { $Open[$Open.Count - 1] } Else { '' })
									If(($Parent -cne 'Color') -or ($Check.Value.Trim() -cnotmatch '^#[0-9A-Fa-f]{6}$')) { throw 'the file contains text that is not a color' }
									continue
								}
							If($Type -ne 'Element') { throw "the file contains a node of the type $Type" }
							If(($Check.NamespaceURI -cne $Wpf) -or ($Check.LocalName -cnotin $Script:SelfXStyleElements)) { throw "the element $($Check.LocalName) is not allowed" }
							$Name = $Check.LocalName
							$Empty = $Check.IsEmptyElement
							while($Check.MoveToNextAttribute())
								{
									If($Check.NamespaceURI -ceq 'http://www.w3.org/2000/xmlns/')
										{
											If($Check.Value -cnotin $Wpf, $Xaml) { throw 'the file uses a namespace other than WPF and XAML' }
											continue
										}
									If($Check.NamespaceURI -ceq $Xaml)
										{
											If($Check.LocalName -cne 'Key') { throw "the attribute x:$($Check.LocalName) is not allowed" }
											# Only a key SelfX expects (exact): no markup extension, no unknown key reaches the parser.
											If($Check.Value -cnotin @($Script:SelfXStyleKeys.Keys)) { throw 'the file uses a key that SelfX does not expect' }
											continue
										}
									If(($Check.NamespaceURI -cne '') -or ($Check.LocalName -cnotin $Script:SelfXStyleAttributes)) { throw "the attribute $($Check.LocalName) is not allowed" }
									If($Check.Value.TrimStart().StartsWith('{')) { throw "the attribute $($Check.LocalName) contains a markup extension" }
								}
							If(-not $Empty) { $Open.Add($Name) }
						}
				}
			Catch [System.Xml.XmlException] { throw 'the file is not well-formed XML or uses a DTD' }
			Finally { $Check.Dispose() }
			$Reader = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($Text)), $Settings)
			Try { $Dictionary = [System.Windows.Markup.XamlReader]::Load($Reader) }
			Catch { throw 'the XAML parser refused the file' }
			Finally { $Reader.Dispose() }
			If($Dictionary -isnot [System.Windows.ResourceDictionary]) { throw 'the root is not a ResourceDictionary' }
			If($Dictionary.MergedDictionaries.Count -ne 0) { throw 'the file merges other dictionaries' }
			If($Dictionary.Count -ne $Script:SelfXStyleKeys.Count) { throw "the file has $($Dictionary.Count) keys instead of $($Script:SelfXStyleKeys.Count)" }
			foreach($Key in $Script:SelfXStyleKeys.Keys)
				{
					If(-not $Dictionary.Contains($Key)) { throw "the key $Key is missing" }
					If($Dictionary[$Key] -isnot ($Script:SelfXStyleKeys[$Key] -as [type])) { throw "the key $Key is not a $($Script:SelfXStyleKeys[$Key])" }
					If($Dictionary[$Key] -is [System.Windows.Freezable] -and $Dictionary[$Key].CanFreeze) { $Dictionary[$Key].Freeze() }
				}
			return $Dictionary
		}
	Catch
		{
			$Script:SelfXStylesWarning = "SelfX_Styles.xaml is not usable ($($_.Exception.Message)): the window uses the former default color, the status icon its former symbol."
			return $null
		}
}
# The shared resources of SelfX_Styles.xaml, read once per process; $null when the file is missing or not usable (fail closed).
Function Get-SelfXStyleResources
{
	If(-not $Script:SelfXStylesLoaded)
		{
			$Script:SelfXStyles = Import-SelfXStyleResources
			$Script:SelfXStylesLoaded = $True
		}
	return $Script:SelfXStyles
}

# 'Pink' or 'Blue' for an accepted accent value, else ''. Only the exact names count (case ignored): a path, a command, another word or
# any other type is "not set". Trimming is left to the caller (Tool_Config.xml values are trimmed, values of the registry are not).
Function ConvertTo-SelfXAccentName
{
	param([object]$Value)
	If($Value -isnot [string]) { return '' }
	foreach($Name in $Script:SelfXAccentNames) { If([string]::Equals($Value, $Name, [StringComparison]::OrdinalIgnoreCase)) { return $Name } }
	return ''
}

# Which accent applies: the choice of the user (HKCU) wins over Ui_Accent of Tool_Config.xml; without both Pink. ConfigState tells the
# caller what to log: Valid, Missing (no Ui_Accent) or Invalid (a value that is neither Pink nor Blue). An invalid user value counts as not set.
# AllowUserChoice = $false (Show_Theme_Button = False, also by policy): the choice of the user does not count; it is not deleted.
Function Resolve-SelfXAccentChoice
{
	param([object]$UserValue, [object]$ConfigValue, [bool]$AllowUserChoice = $true)
	$User = $(If($AllowUserChoice) { ConvertTo-SelfXAccentName $UserValue } Else { '' })
	$Config = ConvertTo-SelfXAccentName $ConfigValue
	$State = $(If($Config) { 'Valid' } ElseIf([string]::IsNullOrWhiteSpace("$ConfigValue")) { 'Missing' } Else { 'Invalid' })
	If($User) { return [pscustomobject]@{ Name = $User; Source = 'User'; ConfigState = $State } }
	If($Config) { return [pscustomobject]@{ Name = $Config; Source = 'Config'; ConfigState = $State } }
	return [pscustomobject]@{ Name = $Script:SelfXAccentDefault; Source = 'Default'; ConfigState = $State }
}

# Which color scheme applies: Auto, Dark or Light. The choice of the user (HKCU) counts only while AllowUserChoice is on (Show_Theme_Button);
# then Tool_Theme; without both Auto. Only the exact names count (case ignored); any other value or type is "not set".
Function Resolve-SelfXThemeChoice
{
	param([object]$UserValue, [object]$ConfigValue, [bool]$AllowUserChoice = $true)
	foreach($Value in @($(If($AllowUserChoice) { $UserValue } Else { $null }), $ConfigValue))
		{
			If($Value -isnot [string]) { continue }
			foreach($Name in 'Auto', 'Dark', 'Light') { If([string]::Equals($Value, $Name, [StringComparison]::OrdinalIgnoreCase)) { return $Name } }
		}
	return 'Auto'
}

# Colors of one accent from SelfX_Styles.xaml (area, hover, wrench on a light and a dark taskbar) and the dark surfaces that go with it;
# $null when the shared file is not usable.
Function Get-SelfXAccentPalette
{
	param([ValidateSet('Pink', 'Blue')][string]$Name)
	$Styles = Get-SelfXStyleResources
	If($null -eq $Styles) { return $null }
	return [pscustomobject]@{
		Name = $Name
		Accent = $Styles["Accent.$Name.Area"]
		AccentHover = $Styles["Accent.$Name.Hover"]
		TrayLightTaskbar = $Styles["Accent.$Name.Tray.LightTaskbar"]
		TrayDarkTaskbar = $Styles["Accent.$Name.Tray.DarkTaskbar"]
		DarkSurfaces = $(If($Name -eq 'Blue') { 'Blue' } Else { 'Neutral' })
	}
}

# Accent of the window. Order: Brand_Accent_Color (valid #RRGGBB), else Tool_Color (named color; an unknown name keeps the former Cyan),
# else the accent Pink or Blue of AccentName. Source names the winner (Brand, ToolColor, Accent); Fallback = the shared file is not usable
# and the former default Cyan is used. Company colors keep the neutral dark surfaces; the accent Blue brings the night blue ones.
Function Get-SelfXWindowAccent
{
	param([string]$BrandColor, [string]$ToolColor, [string]$AccentName = 'Pink')
	$Brand = ConvertTo-SelfXColor $BrandColor
	If($null -ne $Brand) { return [pscustomobject]@{ Color = $Brand; DarkSurfaces = 'Neutral'; Source = 'Brand' } }
	If(-not [string]::IsNullOrWhiteSpace($ToolColor)) { return [pscustomobject]@{ Color = (Get-SelfXAccentColor -BrandColor '' -ToolColor $ToolColor); DarkSurfaces = 'Neutral'; Source = 'ToolColor' } }
	$Name = ConvertTo-SelfXAccentName $AccentName
	If(-not $Name) { $Name = $Script:SelfXAccentDefault }
	$Palette = Get-SelfXAccentPalette -Name $Name
	If($null -eq $Palette) { return [pscustomobject]@{ Color = (Get-SelfXAccentColor -BrandColor '' -ToolColor 'Cyan'); DarkSurfaces = 'Neutral'; Source = 'Fallback' } }
	return [pscustomobject]@{ Color = $Palette.Accent; DarkSurfaces = $Palette.DarkSurfaces; Source = 'Accent' }
}

# Theme of the taskbar for a value of SystemUsesLightTheme: the number 0 (DWORD) is Dark; 1, a missing value, the text '0' and any other
# type are Light.
Function ConvertTo-SelfXTaskbarTheme
{
	param([object]$Value)
	If(($Value -is [int]) -and ($Value -eq 0)) { return 'Dark' }
	return 'Light'
}

# Theme of the taskbar (Settings > Personalization > Colors, "Windows mode"): SystemUsesLightTheme = 0 is Dark, everything else Light
# (also a missing or unreadable value). Only read, never written. The status icon follows the taskbar, not the app mode.
Function Get-SelfXTaskbarTheme
{
	$Key = $null
	Try
		{
			$Key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', $False)
			If($null -eq $Key) { return 'Light' }
			return (ConvertTo-SelfXTaskbarTheme $Key.GetValue('SystemUsesLightTheme', $null))
		}
	Catch { return 'Light' }
	Finally { If($Key) { $Key.Dispose() } }
}

# What the status icon draws: the wrench in the accent (Pink or Blue, never a company color) in the tone for the taskbar, and the ring of
# the state in its color and shape. State None = no ring (terminal server without the device status). $null when the shared file is not usable.
Function Get-SelfXTrayIconSpec
{
	param(
		[ValidateSet('Pink', 'Blue')][string]$AccentName = 'Pink',
		[ValidateSet('OK', 'Warning', 'Error', 'Unknown', 'None')][string]$State = 'Unknown',
		[ValidateSet('Light', 'Dark')][string]$Taskbar = 'Light'
	)
	$Styles = Get-SelfXStyleResources
	If($null -eq $Styles) { return $null }
	$Ring = $null
	If($State -ne 'None') { $Ring = $Styles["Status.$State.$($Taskbar)Taskbar"] }
	return [pscustomobject]@{
		Accent = $AccentName
		State = $State
		Taskbar = $Taskbar
		Key = $Styles["Accent.$AccentName.Tray.$($Taskbar)Taskbar"]
		Ring = $Ring
		Shape = $Script:SelfXTrayRingShapes[$State]
	}
}

# Draws the status icon of Spec (Get-SelfXTrayIconSpec) as a System.Drawing.Bitmap of Size x Size pixels with transparency. The shapes of
# SelfX_Styles.xaml are vectors in a box of 32 units, so every size is sharp; without a ring the wrench is drawn a little larger.
Function New-SelfXTrayIconImage
{
	param([Parameter(Mandatory = $True)]$Spec, [ValidateRange(16, 256)][int]$Size = 32)
	$Styles = Get-SelfXStyleResources
	If($null -eq $Styles) { throw 'SelfX_Styles.xaml is not usable.' }
	$Visual = New-Object System.Windows.Media.DrawingVisual
	$Context = $Visual.RenderOpen()
	Try
		{
			# Optional tile (default icon of the files, New-SelfXKeyIconBytes): a rounded square in whole pixels, so the edges of the small
			# sizes stay sharp; drawn before the wrench in the pixel grid, not in the box of 32 units.
			$HasTile = ($null -ne $Spec.PSObject.Properties['Tile']) -and ($null -ne $Spec.Tile)
			If($HasTile)
				{
					$Tile = Get-SelfXTileGeometry -Size $Size
					$TileBrush = New-Object System.Windows.Media.SolidColorBrush($Spec.Tile)
					$TileBrush.Freeze()
					$Context.DrawGeometry($TileBrush, $null, (New-Object System.Windows.Media.RectangleGeometry((New-Object System.Windows.Rect($Tile.Margin, $Tile.Margin, $Tile.Edge, $Tile.Edge)), $Tile.Radius, $Tile.Radius)))
				}
			$Context.PushTransform((New-Object System.Windows.Media.ScaleTransform(($Size / 32.0), ($Size / 32.0))))
			$KeyBrush = New-Object System.Windows.Media.SolidColorBrush($Spec.Key)
			$KeyBrush.Freeze()
			If($Spec.Shape -eq 'None')
				{
					# The wrench alone fills the icon a little more (no ring around it); on a tile it keeps a border of the tile color.
					$KeyScale = $(If($HasTile) { $Script:SelfXTileKeyScale } Else { 1.3 })
					$Context.PushTransform((New-Object System.Windows.Media.ScaleTransform($KeyScale, $KeyScale, 16, 16)))
					$Context.DrawGeometry($KeyBrush, $null, $Styles['Pattern.Wrench'])
					$Context.Pop()
				}
			Else
				{
					$Context.DrawGeometry($KeyBrush, $null, $Styles['Pattern.Wrench'])
					$RingBrush = New-Object System.Windows.Media.SolidColorBrush($Spec.Ring)
					$RingBrush.Freeze()
					$Pen = $Styles['Pattern.RingPen'].CloneCurrentValue()
					$Pen.Brush = $RingBrush
					$Pen.Freeze()
					# Error: the ring leaves a gap around the dot, so the dot stands free (Pattern.Ring.Dot).
					$RingKey = "Pattern.Ring.$($Spec.Shape)"
					$Context.DrawGeometry($null, $Pen, $Styles[$RingKey])
					If($Spec.Shape -eq 'Dot') { $Context.DrawGeometry($RingBrush, $null, $Styles['Pattern.Dot']) }
				}
			$Context.Pop()
		}
	Finally { $Context.Close() }
	$Target = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($Size, $Size, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
	$Target.Render($Visual)
	$Encoder = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
	$Encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($Target))
	$Stream = New-Object System.IO.MemoryStream
	Try
		{
			$Encoder.Save($Stream)
			[void]$Stream.Seek(0, [System.IO.SeekOrigin]::Begin)
			$Loaded = [System.Drawing.Bitmap]::FromStream($Stream)
			# A copy that does not depend on the stream.
			Try { return (New-Object System.Drawing.Bitmap($Loaded)) } Finally { $Loaded.Dispose() }
		}
	Finally { $Stream.Dispose() }
}

# Sizes (pixels) of the window icon: the small ones for the title bar and the taskbar at every display scaling, 128 and 256 for Alt+Tab
# and large views. Every size is drawn from the vectors of SelfX_Styles.xaml, like the status icon.
$Script:SelfXWindowIconSizes = @(16, 20, 24, 32, 40, 48, 64, 128, 256)

# The window icon as the bytes of an .ico file (one PNG picture per size of $Script:SelfXWindowIconSizes): the wrench alone in the accent
# (Pink or Blue) in the tone for the taskbar, drawn by New-SelfXTrayIconImage with the same specification as the status icon without a
# ring (Get-SelfXTrayIconSpec, state None). $null when SelfX_Styles.xaml is not usable, so the caller keeps the former icon.
Function New-SelfXWindowIconBytes
{
	param([ValidateSet('Pink', 'Blue')][string]$AccentName = 'Pink', [ValidateSet('Light', 'Dark')][string]$Taskbar = 'Light')
	$Spec = Get-SelfXTrayIconSpec -AccentName $AccentName -State 'None' -Taskbar $Taskbar
	If($null -eq $Spec) { return $null }
	return ,(New-SelfXKeyIconBytes -KeyColor $Spec.Key)
}

# Tile of the default icon (Repair.ico): a rounded square with a border, both measured on the former Repair.ico (border 0 to 7 pixels,
# about 2.7 % of the edge; corner radius about 22 % of the tile). Whole pixels, so the small sizes are sharp at the edges.
$Script:SelfXTileMargins = @{ 16 = 0; 20 = 1; 24 = 1; 32 = 1; 40 = 1; 48 = 1; 64 = 2; 128 = 4; 256 = 7 }
$Script:SelfXTileRadiusShare = 0.22
# Size of the wrench on the tile (the wrench alone is drawn at 1.3; on the tile a border of the tile color stays around it).
$Script:SelfXTileKeyScale = 1.05
Function Get-SelfXTileGeometry
{
	param([ValidateRange(16, 256)][int]$Size)
	$Margin = $(If($Script:SelfXTileMargins.ContainsKey($Size)) { [int]$Script:SelfXTileMargins[$Size] } Else { [int][Math]::Round($Size * 0.027) })
	$Edge = $Size - (2 * $Margin)
	return [pscustomobject]@{ Margin = [double]$Margin; Edge = [double]$Edge; Radius = [double][Math]::Round($Edge * $Script:SelfXTileRadiusShare) }
}

# An .ico (bytes, one PNG picture per size) of the wrench of SelfX_Styles.xaml in KeyColor, optionally on a tile in TileColor. Pure: reads
# only SelfX_Styles.xaml, writes nothing. The window icon (wrench alone in the accent), the title bar icon in the contrast mode (wrench in
# the caption text color) and the default icon of the files (white wrench on the pink tile, tools\New-SelfXDefaultIcon.ps1) are drawn
# here, so there is one drawing of the wrench. Throws when SelfX_Styles.xaml is not usable (New-SelfXTrayIconImage).
Function New-SelfXKeyIconBytes
{
	param(
		[Parameter(Mandatory = $True)][System.Windows.Media.Color]$KeyColor,
		[Nullable[System.Windows.Media.Color]]$TileColor = $null,
		[ValidateRange(16, 256)][int[]]$Sizes = $Script:SelfXWindowIconSizes
	)
	$Tile = $null
	If($null -ne $TileColor) { $Tile = [System.Windows.Media.Color]$TileColor }
	$Spec = [pscustomobject]@{ Key = $KeyColor; Shape = 'None'; Ring = $null; Tile = $Tile }
	$Pictures = New-Object 'System.Collections.Generic.List[byte[]]'
	foreach($Size in $Sizes)
		{
			$Bitmap = New-SelfXTrayIconImage -Spec $Spec -Size $Size
			$Png = New-Object System.IO.MemoryStream
			Try
				{
					$Bitmap.Save($Png, [System.Drawing.Imaging.ImageFormat]::Png)
					$Pictures.Add($Png.ToArray())
				}
			Finally { $Png.Dispose(); $Bitmap.Dispose() }
		}
	$Out = New-Object System.IO.MemoryStream
	$Writer = New-Object System.IO.BinaryWriter($Out)
	Try
		{
			# ICONDIR: reserved, type 1 (icon), number of pictures; then one ICONDIRENTRY of 16 bytes per picture (width and height 0 = 256).
			$Writer.Write([uint16]0); $Writer.Write([uint16]1); $Writer.Write([uint16]$Pictures.Count)
			$Offset = 6 + (16 * $Pictures.Count)
			For($Index = 0; $Index -lt $Pictures.Count; $Index++)
				{
					$Size = [int]$Sizes[$Index]
					$Writer.Write([byte]($Size % 256)); $Writer.Write([byte]($Size % 256)); $Writer.Write([byte]0); $Writer.Write([byte]0)
					$Writer.Write([uint16]1); $Writer.Write([uint16]32)
					$Writer.Write([uint32]$Pictures[$Index].Length); $Writer.Write([uint32]$Offset)
					$Offset += $Pictures[$Index].Length
				}
			foreach($Picture in $Pictures) { $Writer.Write($Picture) }
			$Writer.Flush()
			# The comma keeps the array whole (a byte[] would be unrolled into the pipeline).
			return ,$Out.ToArray()
		}
	Finally { $Writer.Dispose(); $Out.Dispose() }
}

# The window icon as a frozen WPF frame with all sizes (Window.Icon picks the size for the title bar, the taskbar and Alt+Tab from the
# frames of its decoder). $null when SelfX_Styles.xaml is not usable. With KeyColor (B68: the caption text color of the contrast mode) the
# wrench is drawn in that color instead of the accent.
Function New-SelfXWindowIconFrame
{
	param(
		[ValidateSet('Pink', 'Blue')][string]$AccentName = 'Pink',
		[ValidateSet('Light', 'Dark')][string]$Taskbar = 'Light',
		[Nullable[System.Windows.Media.Color]]$KeyColor = $null
	)
	If($null -ne $KeyColor)
		{
			If($null -eq (Get-SelfXStyleResources)) { return $null }
			$Bytes = New-SelfXKeyIconBytes -KeyColor ([System.Windows.Media.Color]$KeyColor)
		}
	Else { $Bytes = New-SelfXWindowIconBytes -AccentName $AccentName -Taskbar $Taskbar }
	If($null -eq $Bytes) { return $null }
	$Stream = New-Object System.IO.MemoryStream(, $Bytes)
	Try
		{
			$Frame = [System.Windows.Media.Imaging.BitmapFrame]::Create($Stream, [System.Windows.Media.Imaging.BitmapCreateOptions]::None, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
			If($Frame.CanFreeze) { $Frame.Freeze() }
			return $Frame
		}
	Finally { $Stream.Dispose() }
}

# B14-R: the tone of the wrench in the title bar. The icon of the taskbar has the tone of the taskbar; the title bar has its own background
# (Brand_TitleBar_Color, else the window color of the theme), so the tone with the higher contrast against that background is chosen.
# Fallback (a missing drawing source): the given tone.
Function Get-SelfXWindowIconTone
{
	param(
		[ValidateSet('Pink', 'Blue')][string]$AccentName = 'Pink',
		[Parameter(Mandatory = $True)][System.Windows.Media.Color]$TitleBarBg,
		[ValidateSet('Light', 'Dark')][string]$Fallback = 'Light'
	)
	$LightSpec = Get-SelfXTrayIconSpec -AccentName $AccentName -State 'None' -Taskbar 'Light'
	$DarkSpec = Get-SelfXTrayIconSpec -AccentName $AccentName -State 'None' -Taskbar 'Dark'
	If(($null -eq $LightSpec) -or ($null -eq $DarkSpec)) { return $Fallback }
	If((Get-SelfXContrastRatio $DarkSpec.Key $TitleBarBg) -gt (Get-SelfXContrastRatio $LightSpec.Key $TitleBarBg)) { return 'Dark' }
	return 'Light'
}

# B14-R: does the window icon follow the accent? Only when the icon that is really used (the resolved path after the checks for a missing
# file or another type) is the delivered Repair.ico of the program folder; any other icon is an icon of the company and stays.
Function Test-SelfXIconFollowsAccent
{
	param([string]$IconPath, [string]$DefaultPath)
	If([string]::IsNullOrWhiteSpace($IconPath) -or [string]::IsNullOrWhiteSpace($DefaultPath)) { return $false }
	Try { return ([System.IO.Path]::GetFullPath($IconPath) -ieq [System.IO.Path]::GetFullPath($DefaultPath)) }
	Catch { return $false }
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
			foreach($Name in 'Window', 'WindowText', 'Highlight', 'HighlightText', 'HotTrack', 'GrayText', 'Control', 'ControlText', 'ActiveCaption', 'ActiveCaptionText', 'InactiveCaption', 'InactiveCaptionText')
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
	# B68: Windows draws the title bar of the contrast mode in the caption color of the theme (not in the window color): the title bar
	# of SelfX takes the caption colors, so its text and icon are readable. Without them (tests, old callers) the window colors.
	$Caption = Get-SelfXHighContrastCaption -System $System -Active $True
	$Colors['TitleBarBg'] = $(If($null -ne $Caption) { $Caption.Background } Else { $Window })
	$Colors['TitleBarFg'] = $(If($null -ne $Caption) { $Caption.Foreground } Else { $Text })
	return $Colors
}

# B68: the system colors that a contrast theme sets, as one text (#RRGGBB per color). A change of the contrast theme while the window
# is open (for example from Night sky to Desert) changes this text while the high contrast mode stays on; the window then takes the new
# colors. System = name -> Color (tests); default: the current system colors of Windows.
$Script:SelfXHighContrastKeyColors = @('Window', 'WindowText', 'Highlight', 'HighlightText', 'HotTrack', 'GrayText', 'ActiveCaption', 'ActiveCaptionText', 'InactiveCaption', 'InactiveCaptionText')
Function Get-SelfXHighContrastKey
{
	param([hashtable]$System)
	$Parts = foreach($Name in $Script:SelfXHighContrastKeyColors)
		{
			$Color = $(If($System) { $System[$Name] } Else { [System.Windows.SystemColors]::"$($Name)Color" })
			If($Color -is [System.Windows.Media.Color]) { '#{0:X2}{1:X2}{2:X2}' -f $Color.R, $Color.G, $Color.B } Else { '-' }
		}
	return ($Parts -join ',')
}

# B68: the caption colors of the contrast theme of Windows for an active or inactive window (ActiveCaption / ActiveCaptionText,
# InactiveCaption / InactiveCaptionText; measured in all four contrast themes of Windows 11, the .theme files name them ActiveTitle,
# TitleText, InactiveTitle and InactiveTitleText). Background = what Windows draws behind the title, Foreground = its text color, used
# for the title text and the wrench of the title bar. $null when System does not hold both colors.
# System = name -> Color; default: the current system colors of Windows.
Function Get-SelfXHighContrastCaption
{
	param([hashtable]$System, [bool]$Active = $True)
	If(-not $System)
		{
			$System = @{}
			foreach($Name in 'ActiveCaption', 'ActiveCaptionText', 'InactiveCaption', 'InactiveCaptionText')
				{
					$System[$Name] = [System.Windows.SystemColors]::"$($Name)Color"
				}
		}
	$Prefix = $(If($Active) { 'Active' } Else { 'Inactive' })
	$Background = $System["$($Prefix)Caption"]
	$Foreground = $System["$($Prefix)CaptionText"]
	If(($Background -isnot [System.Windows.Media.Color]) -or ($Foreground -isnot [System.Windows.Media.Color])) { return $null }
	return [pscustomobject]@{ Background = $Background; Foreground = $Foreground }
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

# A size in device independent pixels at a text size of 100 %, multiplied with the text size of Windows (100 to 225, else 100) and rounded to
# one decimal: 16 gives 16, 24 and 32 pixels at 100, 150 and 200 %.
Function Get-SelfXScaledSize
{
	param([double]$Base, [int]$TextScale = 100)
	return [double][Math]::Round($Base * (ConvertTo-SelfXTextScale $TextScale) / 100, 1)
}

# Puts the type ramp and the minimum sizes, multiplied with TextScale, as numbers into the dictionary (DynamicResource FontBody ...).
# WPF does not follow the text size of Windows by itself. The short explanation of an action is cut after two lines only at 100 %;
# with a larger text size it wraps without a limit (ShortTextMaxHeight).
Function Set-SelfXTypeResources
{
	param([System.Windows.ResourceDictionary]$Dictionary, [int]$TextScale = 100)
	$Scale = (ConvertTo-SelfXTextScale $TextScale) / 100
	foreach($Key in $Script:SelfXTypeRamp.Keys) { $Dictionary[$Key] = (Get-SelfXScaledSize -Base $Script:SelfXTypeRamp[$Key] -TextScale $TextScale) }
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
