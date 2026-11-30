<#
.SYNOPSIS
    Checks the contrast of every color pair of the SelfX themes after WCAG 2.x, for the delivered colors and for any company color.
.DESCRIPTION
    Loads Sources\Branding.ps1 (functions and tables only; nothing is shown, nothing is written) and checks:
      - Get-SelfXContrastRatio against known values (black on white 21:1, same color 1:1, #777777 on white below 4.5:1);
      - the design tokens of the light, dark and dark blue surfaces with the accents Pink and Blue and the default Tool_Color:
        text and symbols at least 4.5:1, borders of controls, the button borders and the focus ring at least 3:1 (no rounding);
      - the reference values of the plan (accents, hover colors, surfaces, focus colors);
      - 100 random company colors (fixed seed) and the edge cases white, black, #FFFF00 and #0000FF as Brand_Accent_Color,
        Brand_Run_Button_Color, Brand_Info_Button_Color and Brand_TitleBar_Color in light and dark: AccentText and InfoIcon always 4.5:1,
        text on the accent, run button and title bar always 4.5:1, the borders of the accent and run buttons always 3:1; the area of the
        run button and of the title bar keeps the configured color (the meaning of the Brand_* settings does not change);
      - the high contrast mode with the colors of the four contrast themes of Windows 11: same names as the normal themes, every pair
        readable, no company color;
      - the text size of Windows: valid values 100 to 225, everything else 100; type ramp and minimum sizes multiplied, the short
        explanation of an action cut after two lines only at 100 %.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-ThemeContrast.ps1
.NOTES
    Name    : Test-ThemeContrast.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.0
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (design tokens and contrast of the window)
    3.1.0    2026-11-30  fubu2k               Accents Pink and Blue from SelfX_Styles.xaml (Get-SelfXAccentPalette); the window with the accent Blue
                                              uses the night blue dark surfaces
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'Branding.ps1')

$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    $script:assertions++
    if (-not $Condition) { throw "FAIL: $Message" }
}
function ConvertTo-TestColor([string]$Hex) { [System.Windows.Media.ColorConverter]::ConvertFromString($Hex) }
function Format-TestColor($Color) { '#{0:X2}{1:X2}{2:X2}' -f $Color.R, $Color.G, $Color.B }

# Pairs that carry text or symbols (4.5:1) and borders of controls (3:1). The same list for every theme, company color and contrast theme.
$surfaces = 'WindowBg', 'NavBg', 'ContentBg', 'Surface', 'SurfaceAlt'
$textPairs = @()
foreach ($text in 'TextPrimary', 'TextSecondary') { foreach ($back in @($surfaces) + @('HoverBg', 'SelectedBg', 'InfoBg')) { $textPairs += , @($text, $back) } }
foreach ($state in 'Ok', 'Warn', 'Err', 'Neutral') { $textPairs += , @("$($state)Fg", "$($state)Bg") }
foreach ($text in 'AccentText', 'InfoIcon') { foreach ($back in @($surfaces) + @('InfoBg', 'AccentSoft')) { $textPairs += , @($text, $back) } }
$textPairs += @(@('AccentFg', 'Accent'), @('AccentFg', 'AccentHover'), @('RunButtonFg', 'RunButton'), @('TitleBarFg', 'TitleBarBg'),
    @('OkSolidFg', 'OkSolid'), @('WarnSolidFg', 'WarnSolid'), @('ErrSolidFg', 'ErrSolid'))
$graphicPairs = @()
foreach ($back in $surfaces) { $graphicPairs += , @('StrokeStrong', $back) }
foreach ($border in 'PrimaryBorder', 'RunButtonBorder', 'FocusOuter') {
    foreach ($back in @($surfaces) + @('InfoBg', 'HoverBg', 'SelectedBg', 'OkBg', 'WarnBg', 'ErrBg', 'NeutralBg')) { $graphicPairs += , @($border, $back) }
}
$graphicPairs += , @('FocusOuter', 'FocusInner')

function Test-ThemePairs([hashtable]$Colors, [string]$Label) {
    foreach ($pair in $textPairs) {
        $ratio = Get-SelfXContrastRatio $Colors[$pair[0]] $Colors[$pair[1]]
        Assert-True ($ratio -ge 4.5) ("{0}: {1} {2} on {3} {4} is {5:N2}:1, needs 4.5:1" -f $Label, $pair[0], (Format-TestColor $Colors[$pair[0]]), $pair[1], (Format-TestColor $Colors[$pair[1]]), $ratio)
    }
    foreach ($pair in $graphicPairs) {
        $ratio = Get-SelfXContrastRatio $Colors[$pair[0]] $Colors[$pair[1]]
        Assert-True ($ratio -ge 3.0) ("{0}: {1} {2} on {3} {4} is {5:N2}:1, needs 3:1" -f $Label, $pair[0], (Format-TestColor $Colors[$pair[0]]), $pair[1], (Format-TestColor $Colors[$pair[1]]), $ratio)
    }
}

# --- Contrast formula ------------------------------------------------------------------------------
$white = [System.Windows.Media.Colors]::White
$black = [System.Windows.Media.Colors]::Black
Assert-True ([Math]::Abs((Get-SelfXContrastRatio $black $white) - 21) -lt 0.001) 'Black on white is 21:1'
Assert-True ([Math]::Abs((Get-SelfXContrastRatio $white $white) - 1) -lt 0.001) 'Same color is 1:1'
Assert-True ([Math]::Abs((Get-SelfXContrastRatio $white $black) - (Get-SelfXContrastRatio $black $white)) -lt 0.0001) 'Order of the colors does not matter'
$gray = Get-SelfXContrastRatio (ConvertTo-TestColor '#777777') $white
Assert-True ($gray -gt 4.4 -and $gray -lt 4.5) "#777777 on white is just below 4.5:1 (sRGB linearized), got $gray"
Assert-True ((Get-SelfXContrastRatio (ConvertTo-TestColor '#767676') $white) -ge 4.5) '#767676 on white reaches 4.5:1'

# --- Reference values of the plan ------------------------------------------------------------------
$expected = @{
    Light = @{ WindowBg = '#F2F2F4'; ContentBg = '#FAFAFB'; Surface = '#FFFFFF'; SurfaceAlt = '#F1F1F4'; Stroke = '#E4E4E8'; StrokeStrong = '#8A8A94'; HoverBg = '#E6E6EA'; SelectedBg = '#DDDDE3'; TextPrimary = '#1B1B1B'; TextSecondary = '#5F5F5F'; FocusOuter = '#1B1B1B'; FocusInner = '#FFFFFF' }
    Dark = @{ WindowBg = '#1A1A1F'; ContentBg = '#202026'; Surface = '#26262D'; SurfaceAlt = '#2E2E36'; Stroke = '#3A3A42'; StrokeStrong = '#7A7A85'; HoverBg = '#33333B'; SelectedBg = '#34343D'; TextPrimary = '#F3F3F5'; TextSecondary = '#B4B4BC'; FocusOuter = '#F3F3F5'; FocusInner = '#1A1A1F' }
    DarkBlue = @{ WindowBg = '#141B2B'; ContentBg = '#1A2233'; Surface = '#202A3D'; SurfaceAlt = '#283349'; Stroke = '#344058'; StrokeStrong = '#8792A8'; HoverBg = '#2C3851'; SelectedBg = '#2F3B54'; NeutralBg = '#333C4D'; FocusInner = '#141B2B' }
}
foreach ($base in $expected.Keys) {
    foreach ($key in $expected[$base].Keys) { Assert-True ($Script:SelfXThemeBase[$base][$key] -eq $expected[$base][$key]) "Plan value $base.$key = $($expected[$base][$key])" }
    Assert-True ($Script:SelfXThemeBase[$base]['NavBg'] -eq $Script:SelfXThemeBase[$base]['WindowBg']) "$base`: NavBg (fallback of Mica) is the window color"
}
Assert-True ((@($Script:SelfXThemeBase['Dark'].Keys | Sort-Object) -join ',') -eq (@($Script:SelfXThemeBase['Light'].Keys | Sort-Object) -join ',')) 'Dark and light have the same names'
Assert-True ((@($Script:SelfXThemeBase['DarkBlue'].Keys | Sort-Object) -join ',') -eq (@($Script:SelfXThemeBase['Light'].Keys | Sort-Object) -join ',')) 'Dark blue and light have the same names'
foreach ($theme in $Script:SelfXThemeBase.Keys) {
    Assert-True ($Script:SelfXThemeBase[$theme]['WindowBg'] -ne '#000000') "$theme`: no pure black"
}
$pinkPalette = Get-SelfXAccentPalette -Name Pink
$bluePalette = Get-SelfXAccentPalette -Name Blue
Assert-True ("$(Format-TestColor $pinkPalette.Accent)/$(Format-TestColor $pinkPalette.AccentHover)/$($pinkPalette.DarkSurfaces)" -eq '#D6336C/#B02A5B/Neutral') 'Accent Pink (SelfX_Styles.xaml)'
Assert-True ("$(Format-TestColor $bluePalette.Accent)/$(Format-TestColor $bluePalette.AccentHover)/$($bluePalette.DarkSurfaces)" -eq '#2F5DA8/#244A86/Blue') 'Accent Blue (SelfX_Styles.xaml)'
foreach ($palette in $pinkPalette, $bluePalette) {
    Assert-True ((Get-SelfXContrastRatio $white $palette.Accent) -ge 4.5) "$($palette.Name)`: white on the accent"
    Assert-True ((Get-SelfXContrastRatio $white $palette.AccentHover) -ge 4.5) "$($palette.Name)`: white on the hover color"
}

# --- Delivered themes with Pink, Blue and the default Tool_Color --------------------------------------
$accents = @{ Pink = '#D6336C'; Blue = '#2F5DA8'; ToolColorCyan = (Format-TestColor (Get-SelfXAccentColor -BrandColor '' -ToolColor 'Cyan')) }
foreach ($accentName in $accents.Keys) {
    $accent = ConvertTo-TestColor $accents[$accentName]
    foreach ($variant in @('Light', 'Neutral'), @('Dark', 'Neutral'), @('Dark', 'Blue')) {
        $colors = New-SelfXThemeColors -Theme $variant[0] -Accent $accent -DarkSurfaces $variant[1]
        Test-ThemePairs $colors "$($variant[0])/$($variant[1]) $accentName"
        Assert-True ($colors['Accent'] -eq $accent) "$($variant[0])/$($variant[1]) $accentName`: the accent area keeps the color"
    }
}
# Plan: white on Pink and Blue (the usual look of an accent button), hover darker.
$pinkLight = New-SelfXThemeColors -Theme Light -Accent (ConvertTo-TestColor '#D6336C')
Assert-True ($pinkLight['AccentFg'] -eq $white) 'Pink: white text on the accent button'
Assert-True ((Get-SelfXWcagLuminance $pinkLight['AccentHover']) -lt (Get-SelfXWcagLuminance $pinkLight['Accent'])) 'Pink: hover is darker'
Assert-True ((Format-TestColor $pinkLight['PrimaryBorder']) -eq '#D6336C') 'Light: the border of an accent button is the accent while it reaches 3:1'
$pinkDark = New-SelfXThemeColors -Theme Dark -Accent (ConvertTo-TestColor '#D6336C')
Assert-True ((Get-SelfXWcagLuminance $pinkDark['AccentText']) -gt (Get-SelfXWcagLuminance $pinkDark['Accent'])) 'Dark: Pink as text is lighter than the accent area'
$blueDark = New-SelfXThemeColors -Theme Dark -Accent (ConvertTo-TestColor '#2F5DA8') -DarkSurfaces Blue
Assert-True ((Get-SelfXContrastRatio $blueDark['Accent'] $blueDark['Surface']) -lt 3) 'Dark blue: the accent area alone does not stand out (reason for the border)'
Assert-True ($blueDark['WindowBg'] -eq (ConvertTo-TestColor '#141B2B')) 'Dark surfaces Blue use the night blue window color'

# --- Company colors (fuzz with a fixed seed and edge cases) -----------------------------------------------
$random = [Random]::new(26112)
$companyColors = @('#FFFFFF', '#000000', '#FFFF00', '#0000FF', '#777777', '#808080', '#E20074', '#0072BC')
for ($i = 0; $i -lt 100; $i++) { $companyColors += '#{0:X6}' -f $random.Next(0, 0x1000000) }
foreach ($hex in $companyColors) {
    $color = ConvertTo-TestColor $hex
    foreach ($theme in 'Light', 'Dark') {
        $colors = New-SelfXThemeColors -Theme $theme -Accent $color -TitleBarColor $hex -RunButtonColor $hex -InfoButtonColor $hex
        Test-ThemePairs $colors "$theme with company color $hex"
        # The meaning of the Brand_* settings stays: the areas keep the configured color, only text and borders adjust.
        Assert-True ((Format-TestColor $colors['RunButton']) -eq $hex) "$theme $hex`: Brand_Run_Button_Color keeps the area of the run buttons"
        Assert-True ((Format-TestColor $colors['TitleBarBg']) -eq $hex) "$theme $hex`: Brand_TitleBar_Color keeps the title bar"
        Assert-True ((Format-TestColor $colors['Accent']) -eq $hex) "$theme $hex`: Brand_Accent_Color keeps the accent area"
    }
}
# A readable company color is not changed.
$readable = New-SelfXThemeColors -Theme Light -Accent (ConvertTo-TestColor '#0050EF') -InfoButtonColor '#0B5A0B'
Assert-True ((Format-TestColor $readable['AccentText']) -eq '#0050EF') 'A readable accent stays unchanged as text'
Assert-True ((Format-TestColor $readable['InfoIcon']) -eq '#0B5A0B') 'A readable Brand_Info_Button_Color stays unchanged'
# Invalid values are ignored (as before).
$invalid = New-SelfXThemeColors -Theme Dark -Accent (ConvertTo-TestColor '#D6336C') -TitleBarColor 'red' -RunButtonColor '#12345' -InfoButtonColor 'javascript:x'
Assert-True ($invalid['RunButton'] -eq $invalid['Accent'] -and $invalid['InfoIcon'] -eq $invalid['AccentText'] -and $invalid['TitleBarBg'] -eq $invalid['WindowBg']) 'Invalid Brand_* values use the defaults'

# --- High contrast mode: colors of the contrast themes of Windows 11 ----------------------------------------
$normalKeys = @((New-SelfXThemeColors -Theme Light -Accent (ConvertTo-TestColor '#D6336C')).Keys | Sort-Object) -join ','
$contrastThemes = @{
    Aquatic = @{ Window = '#202020'; WindowText = '#FFFFFF'; Highlight = '#8EE3F0'; HighlightText = '#263B50'; HotTrack = '#75E9FC'; GrayText = '#A6A6A6'; Control = '#202020'; ControlText = '#FFFFFF' }
    Desert = @{ Window = '#FFFAEF'; WindowText = '#3D3D3D'; Highlight = '#903909'; HighlightText = '#FFF5E3'; HotTrack = '#1C5E75'; GrayText = '#676767'; Control = '#FFFAEF'; ControlText = '#3D3D3D' }
    Dusk = @{ Window = '#2D3236'; WindowText = '#B6F6F0'; Highlight = '#A1BFDE'; HighlightText = '#212D3B'; HotTrack = '#70EBDE'; GrayText = '#A6A6A6'; Control = '#2D3236'; ControlText = '#B6F6F0' }
    NightSky = @{ Window = '#000000'; WindowText = '#FFFFFF'; Highlight = '#D6B4FD'; HighlightText = '#2B2B2B'; HotTrack = '#8080FF'; GrayText = '#A6A6A6'; Control = '#000000'; ControlText = '#FFFFFF' }
}
foreach ($name in $contrastThemes.Keys) {
    $system = @{}
    foreach ($key in $contrastThemes[$name].Keys) { $system[$key] = ConvertTo-TestColor $contrastThemes[$name][$key] }
    $colors = New-SelfXHighContrastColors -System $system
    Assert-True ((@($colors.Keys | Sort-Object) -join ',') -eq $normalKeys) "High contrast $name`: same names as the normal theme"
    Test-ThemePairs $colors "High contrast $name"
    $allowed = @($system.Values | ForEach-Object { Format-TestColor $_ })
    foreach ($key in $colors.Keys) { Assert-True ((Format-TestColor $colors[$key]) -in $allowed) "High contrast $name`: $key is a system color" }
    Assert-True ($colors['Stroke'] -eq $system['WindowText']) "High contrast $name`: every area has a border in the window text color"
}
# Without parameters the current system colors of Windows are used (the call must work on every machine).
$current = New-SelfXHighContrastColors
Assert-True ($current['WindowBg'] -eq [System.Windows.SystemColors]::WindowColor -and $current['TextPrimary'] -eq [System.Windows.SystemColors]::WindowTextColor) 'High contrast: the current system colors of Windows'

# --- Text size of Windows -------------------------------------------------------------------------------
foreach ($case in @(100, 100), @(150, 150), @(225, 225), @(226, 100), @(99, 100), @(0, 100), @(-5, 100), @('abc', 100), @('150', 150), @('1e2', 100), @($null, 100), @('', 100), @(2147483648, 100)) {
    Assert-True ((ConvertTo-SelfXTextScale $case[0]) -eq $case[1]) "Text size '$($case[0])' gives $($case[1])"
}
$scale = Get-SelfXTextScale
Assert-True ($scale -ge 100 -and $scale -le 225) "The text size of this machine is read in the valid range ($scale)"
$dictionary = New-Object System.Windows.ResourceDictionary
Set-SelfXTypeResources -Dictionary $dictionary -TextScale 100
Assert-True ("$($dictionary['FontCaption'])/$($dictionary['FontBody'])/$($dictionary['FontSubtitle'])/$($dictionary['FontTitle'])" -eq '12/14/20/28') 'Type ramp of Windows 11 at 100 %'
Assert-True ("$($dictionary['HitMin'])/$($dictionary['HitComfort'])/$($dictionary['SearchMinHeight'])" -eq '40/44/48') 'Minimum sizes at 100 %'
Assert-True ($dictionary['ShortTextMaxHeight'] -eq 40) 'Short explanation: two lines at 100 %'
Set-SelfXTypeResources -Dictionary $dictionary -TextScale 200
Assert-True ("$($dictionary['FontBody'])/$($dictionary['FontTitle'])/$($dictionary['HitMin'])" -eq '28/56/80') 'Text and minimum sizes double at 200 %'
Assert-True ([double]::IsPositiveInfinity($dictionary['ShortTextMaxHeight'])) 'Short explanation: no height limit with a larger text size'
Set-SelfXTypeResources -Dictionary $dictionary -TextScale 999
Assert-True ($dictionary['FontBody'] -eq 14) 'An invalid text size acts as 100 %'
foreach ($key in $Script:SelfXTypeRamp.Keys) { Assert-True ($dictionary[$key] -is [double]) "$key is a number for WPF" }
# The theme dictionary always gets the sizes (also the package wizard, which does not know the text size).
$wizardLike = New-Object System.Windows.ResourceDictionary
Set-SelfXThemeResources -Dictionary $wizardLike -Colors (New-SelfXThemeColors -Theme Light -Accent (ConvertTo-TestColor '#D6336C'))
Assert-True ($wizardLike['FontBody'] -eq 14 -and $wizardLike['HitMin'] -eq 40) 'Set-SelfXThemeResources adds the sizes at 100 %'

Write-Output "PASS: $script:assertions assertions."
