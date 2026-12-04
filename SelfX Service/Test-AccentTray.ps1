<#
.SYNOPSIS
    Checks the accents Pink and Blue, the choice of the accent and the status icon (wrench with a ring of the state).
.DESCRIPTION
    Loads Sources\Branding.ps1 and the shared resources Sources\SelfX_Styles.xaml and checks, without showing anything and without
    reading or writing a setting of the user:
      - the shared file: every key in its type, only the namespaces of WPF and XAML, no code or external source; file class Code;
        negative cases (missing, DTD, code, data provider, CLR namespace, other namespace, binding, wrong root, missing key, wrong
        type, too large, invalid UTF-8): not usable, a warning, no exception;
      - the choice: only Pink or Blue count (a path, a command, another word or another type is "not set"); the user wins over
        Ui_Accent, without both Pink; a missing and an invalid Ui_Accent are told apart for the log;
      - the window: Brand_Accent_Color, else Tool_Color, else the accent; Blue brings the night blue dark surfaces; without the shared
        file the former default color;
      - the status icon for both accents, five states (OK, to do soon, error, unknown, no ring) and a light and a dark taskbar: fixed
        colors of the wrench and the ring, the shape per state, at least 3:1 against the taskbar; drawn at 16, 20, 24 and 32 pixels
        with the ring shape at the expected pixels;
      - company colors never reach the status icon, and its symbols come only from code files (static checks of SelfX_Tray.ps1);
      - New-TrayIcon of SelfX_Tray.ps1 with a mocked user setting: the choice of the user wins, an invalid value counts as not set,
        without the shared file the former icon is drawn (no exception);
      - the delivered Tool_Config.xml, the switch in the settings and the new texts in all 24 language files.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-AccentTray.ps1
.NOTES
    Name    : Test-AccentTray.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.4
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (accent Pink or Blue, status icon with a ring in color and shape)
    3.1.0    2026-11-30  fubu2k               Review: positive list of the shared file (namespace in single quotes with a character reference and
                                              x:Arguments, x:FactoryMethod, Source as property element, extra key, processing instruction, CDATA,
                                              {x:Null}, text outside Color, named color); tinted light taskbar #D1E2ED; one red for the error
                                              state with the dot free in a gap of the ring (pixels of the gap); redraw after a change of the
                                              taskbar theme (Update-TrayTaskbarTheme); ConvertTo-SelfXTaskbarTheme; markup extension and unknown
                                              key in x:Key refused before the XAML parser
    3.1.1    2026-12-03  fubu2k               B32: the redrawn icon goes through Set-TrayIconImage of SelfX_Tray.ps1 (no host: the icon of PowerShell)
    3.1.2    2026-12-03  fubu2k               B40: window icon per accent and taskbar tone (ICO, sizes, pixels like the status icon); tone of the title bar icon by contrast
                                              against the title bar background; decision by the resolved icon path; redraw on a change of the design
    3.1.3    2026-12-03  fubu2k               B68: high contrast mode: icon and text of the title bar in the caption text color of Windows (active and inactive),
                                              at least 3:1 (icon) and 4.5:1 (text) for the colors of the four contrast themes; redraw on activation
    3.1.4    2026-12-04  fubu2k               R4-R2: with Show_Theme_Button False only Tool_Theme and Ui_Accent count (policy before file), the choice of the
                                              user in HKCU is not read (window and status icon, one switch, read before its first use)
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'Branding.ps1')
. (Join-Path $sources 'Localization.ps1')

$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    $script:assertions++
    if (-not $Condition) { throw "FAIL: $Message" }
}
function ConvertTo-TestColor([string]$Hex) { [System.Windows.Media.ColorConverter]::ConvertFromString($Hex) }
function Format-TestColor($Color) { '#{0:X2}{1:X2}{2:X2}' -f $Color.R, $Color.G, $Color.B }
function Test-SamePixel($Pixel, [string]$Hex) {
    $c = ConvertTo-TestColor $Hex
    return ($Pixel.A -ge 250 -and [Math]::Abs($Pixel.R - $c.R) -le 3 -and [Math]::Abs($Pixel.G - $c.G) -le 3 -and [Math]::Abs($Pixel.B - $c.B) -le 3)
}
function Reset-TestStyles { $Script:SelfXStylesLoaded = $False; $Script:SelfXStyles = $null; $Script:SelfXStylesWarning = '' }

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXAccentTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
    # --- Shared file SelfX_Styles.xaml ---------------------------------------------------------------
    $stylesPath = Join-Path $sources 'SelfX_Styles.xaml'
    Assert-True ($Script:SelfXStylesFile -eq $stylesPath) 'The shared file is the fixed file next to Branding.ps1'
    $styles = Get-SelfXStyleResources
    Assert-True ($null -ne $styles) "The shared file loads ($Script:SelfXStylesWarning)"
    foreach ($key in $Script:SelfXStyleKeys.Keys) {
        Assert-True ($styles[$key] -is ($Script:SelfXStyleKeys[$key] -as [type])) "Shared file: $key is a $($Script:SelfXStyleKeys[$key])"
        if ($styles[$key] -is [System.Windows.Freezable]) { Assert-True $styles[$key].IsFrozen "Shared file: $key is frozen" }
    }
    $stylesText = [IO.File]::ReadAllText($stylesPath)
    Assert-True ($stylesText -notmatch '(?i)x:Code|ObjectDataProvider|XmlDataProvider|clr-namespace|x:Static|x:Type|\{Binding|StaticResource|DynamicResource|Source\s*=|pack:|file:') 'Shared file: no code, no data provider, no CLR type, no reference'
    $namespaces = @([regex]::Matches($stylesText, 'xmlns(:[A-Za-z]+)?\s*=\s*"([^"]*)"') | ForEach-Object { $_.Groups[2].Value })
    Assert-True (($namespaces -join '|') -eq 'http://schemas.microsoft.com/winfx/2006/xaml/presentation|http://schemas.microsoft.com/winfx/2006/xaml') 'Shared file: only the namespaces of WPF and XAML'
    Assert-True ($stylesText -match '[\x00-\x7F]*' -and -not ($stylesText -match '[^\x00-\x7F]')) 'Shared file: plain ASCII'
    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'tools\SelfXPackage.Common.ps1')
    Assert-True ((Get-SelfXFileClass 'SelfX_Styles.xaml') -eq 'Code') 'SelfX_Styles.xaml is a code file (SelfX.Code.json)'
    Assert-True ((Get-SelfXFileClass 'Branding/SelfX_Styles.xaml') -eq 'Config') 'A file of the same name below Branding is configuration, never loaded as styles'

    # Negative cases: every broken file is not usable, gives a warning and throws nothing.
    $mutexName = 'SelfX.Test.Styles.' + [guid]::NewGuid().ToString('N')
    $good = $stylesText
    $cases = [ordered]@{
        'missing file'      = $null
        'DTD'               = '<?xml version="1.0"?><!DOCTYPE x [<!ENTITY a "b">]>' + $good.Substring($good.IndexOf('<ResourceDictionary'))
        'x:Code'            = $good.Replace('</ResourceDictionary>', '<x:Code>class A {}</x:Code></ResourceDictionary>')
        'data provider'     = $good.Replace('</ResourceDictionary>', '<ObjectDataProvider x:Key="p" MethodName="Start"/></ResourceDictionary>')
        'CLR namespace'     = $good.Replace('xmlns:x=', 'xmlns:s="clr-namespace:System.Diagnostics;assembly=System" xmlns:x=')
        'other namespace'   = $good.Replace('xmlns:x=', 'xmlns:o="http://example.com/other" xmlns:x=')
        'binding'           = $good.Replace('<Pen x:Key="Pattern.RingPen" Thickness="3.5"/>', '<Pen x:Key="Pattern.RingPen" Thickness="{Binding A}"/>')
        'external source'   = $good.Replace('</ResourceDictionary>', '<ResourceDictionary x:Key="r" Source="https://example.com/a.xaml"/></ResourceDictionary>')
        'wrong root'        = '<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"/>'
        'missing key'       = $good.Replace('x:Key="Pattern.Dot"', 'x:Key="Pattern.Other"')
        'wrong type'        = $good.Replace('<Color x:Key="Accent.Blue.Area">#2F5DA8</Color>', '<SolidColorBrush x:Key="Accent.Blue.Area" Color="#2F5DA8"/>')
        'too large'         = $good.Replace('</ResourceDictionary>', ('<!--' + ('x' * 70000) + '--></ResourceDictionary>'))
        'invalid XAML'      = $good.Replace('</ResourceDictionary>', '')
        # Ways around a check on the raw text (review S1): the positive list on the structure refuses them.
        'CLR namespace in single quotes with a character reference and x:Arguments' = $good.Replace('xmlns:x=', "xmlns:t='clr&#45;namespace:System.Threading;assembly=System.Threading' xmlns:x=").Replace('</ResourceDictionary>', "<t:Mutex x:Key=`"M`"><x:Arguments><x:Boolean>false</x:Boolean><x:String>$mutexName</x:String></x:Arguments></t:Mutex></ResourceDictionary>")
        'prefix with a digit and x:FactoryMethod' = $good.Replace('xmlns:x=', 'xmlns:s1="clr&#45;namespace:System;assembly=System.Runtime" xmlns:x=').Replace('</ResourceDictionary>', '<s1:Version x:Key="V" x:FactoryMethod="s1:Version.Parse"><x:Arguments><x:String>9.8.7.6</x:String></x:Arguments></s1:Version></ResourceDictionary>')
        'Source as property element' = $good.Replace('</ResourceDictionary>', '<ResourceDictionary.MergedDictionaries><ResourceDictionary><ResourceDictionary.Source>C:\nothing\x.xaml</ResourceDictionary.Source></ResourceDictionary></ResourceDictionary.MergedDictionaries></ResourceDictionary>')
        'extra key'         = $good.Replace('</ResourceDictionary>', '<Button x:Key="Extra"/></ResourceDictionary>')
        'extra color key'   = $good.Replace('</ResourceDictionary>', '<Color x:Key="Extra">#112233</Color></ResourceDictionary>')
        'processing instruction' = $good.Replace('</ResourceDictionary>', '<?selfx data?></ResourceDictionary>')
        'CDATA'             = $good.Replace('<Color x:Key="Accent.Pink.Area">#D6336C</Color>', '<Color x:Key="Accent.Pink.Area"><![CDATA[#D6336C]]></Color>')
        'markup extension {x:Null}' = $good.Replace('<Pen x:Key="Pattern.RingPen" Thickness="3.5"/>', '<Pen x:Key="Pattern.RingPen" Thickness="3.5" Brush="{x:Null}"/>')
        'markup extension in an allowed attribute' = $good.Replace('<Pen x:Key="Pattern.RingPen" Thickness="3.5"/>', '<Pen x:Key="Pattern.RingPen" Thickness="{x:Static SystemParameters.BorderWidth}"/>')
        'text outside Color' = $good.Replace('<Pen x:Key="Pattern.RingPen" Thickness="3.5"/>', '<Pen x:Key="Pattern.RingPen" Thickness="3.5">text</Pen>')
        'named color'       = $good.Replace('<Color x:Key="Accent.Pink.Area">#D6336C</Color>', '<Color x:Key="Accent.Pink.Area">Red</Color>')
        'attribute of another namespace' = $good.Replace('<Pen x:Key="Pattern.RingPen" Thickness="3.5"/>', '<Pen x:Key="Pattern.RingPen" Thickness="3.5" x:Name="P"/>')
        'markup extension in x:Key' = $good.Replace('<Color x:Key="Accent.Pink.Area">', '<Color x:Key="{x:Static SystemParameters.HighContrast}">')
        'markup extension in an extra x:Key' = $good.Replace('</ResourceDictionary>', '<Color x:Key="{x:Static SystemParameters.HighContrast}">#112233</Color></ResourceDictionary>')
        'unknown x:Key' = $good.Replace('<Color x:Key="Accent.Pink.Area">', '<Color x:Key="Accent.Pink.Other">')
    }
    foreach ($name in $cases.Keys) {
        $file = Join-Path $temp "case-$($name -replace '\W', '_').xaml"
        if ($null -ne $cases[$name]) { [IO.File]::WriteAllText($file, $cases[$name]) }
        $result = $null; $threw = $false
        try { $result = Import-SelfXStyleResources -Path $file } catch { $threw = $true }
        Assert-True (-not $threw -and $null -eq $result -and $Script:SelfXStylesWarning -match 'not usable') "Shared file with $name`: not usable, a warning, no exception"
        if ($name -match '^(CLR namespace|prefix with a digit|Source as property|extra key|extra color key|markup extension in (an extra )?x:Key|unknown x:Key)') { Assert-True ($Script:SelfXStylesWarning -match 'is not allowed|namespace other than WPF|key that SelfX does not expect') "Shared file with $name`: refused by the positive list before the XAML parser" }
    }
    $mutexExists = $false
    try { $probe = [System.Threading.Mutex]::OpenExisting($mutexName); $probe.Dispose(); $mutexExists = $true } catch { $mutexExists = $false }
    Assert-True (-not $mutexExists) 'Refused shared file: the object of the CLR namespace (named mutex) was never created'
    Assert-True ($Script:SelfXStylesWarning -notmatch 'Mutex|9\.8\.7\.6|clr') 'Warnings name no content of the file'
    $file = Join-Path $temp 'case-utf8.xaml'
    [IO.File]::WriteAllBytes($file, [byte[]](0x3C, 0xC3, 0x28, 0x3E))
    Assert-True ($null -eq (Import-SelfXStyleResources -Path $file)) 'Shared file with invalid UTF-8: not usable'
    $file = Join-Path $temp 'case-good.xaml'
    [IO.File]::WriteAllText($file, $good)
    Assert-True ($null -ne (Import-SelfXStyleResources -Path $file) -and -not $Script:SelfXStylesWarning) 'A copy of the delivered file is usable (the checks do not refuse the real file)'

    # Without the shared file: the window uses the former default color, the status icon has no specification (former icon).
    $savedFile = $Script:SelfXStylesFile
    $Script:SelfXStylesFile = Join-Path $temp 'missing.xaml'
    Reset-TestStyles
    Assert-True ($null -eq (Get-SelfXStyleResources) -and $Script:SelfXStylesWarning -match 'missing') 'Missing shared file: not usable, with the reason'
    $fallback = Get-SelfXWindowAccent -BrandColor '' -ToolColor '' -AccentName 'Blue'
    Assert-True ($fallback.Source -eq 'Fallback' -and (Format-TestColor $fallback.Color) -eq '#1BA1E2' -and $fallback.DarkSurfaces -eq 'Neutral') 'Missing shared file: window with the former default color Cyan'
    Assert-True ($null -eq (Get-SelfXTrayIconSpec -AccentName Pink -State OK -Taskbar Light) -and $null -eq (Get-SelfXAccentPalette -Name Pink)) 'Missing shared file: no icon specification, no palette'
    $threw = $false; try { [void](New-SelfXTrayIconImage -Spec ([pscustomobject]@{ Shape = 'None' }) -Size 16) } catch { $threw = $true }
    Assert-True $threw 'Missing shared file: drawing refuses (the status icon catches it and draws the former icon)'
    $Script:SelfXStylesFile = $savedFile
    Reset-TestStyles
    Assert-True ($null -ne (Get-SelfXStyleResources)) 'Shared file usable again'

    # --- Choice of the accent: only Pink or Blue -----------------------------------------------------
    foreach ($case in @('Pink', 'Pink'), @('pink', 'Pink'), @('BLUE', 'Blue'), @('Blue', 'Blue')) {
        Assert-True ((ConvertTo-SelfXAccentName $case[0]) -eq $case[1]) "Accent value '$($case[0])' is $($case[1])"
    }
    $invalidValues = @('', ' ', 'Blau', 'Brand', ' Pink', 'Pink ', "Pink`0", 'Pink;Blue', 'C:\Windows\System32\cmd.exe', '..\..\Branding\x.xaml',
        '\\server\share\styles.xaml', 'cmd.exe /c calc', '$(Start-Process calc)', 'powershell -enc AAAA', '#D6336C', ('Pink' + ('x' * 5000)), 'Pínk')
    foreach ($value in $invalidValues) { Assert-True ((ConvertTo-SelfXAccentName $value) -eq '') "Accent value '$($value.Substring(0, [Math]::Min(30, $value.Length)))' counts as not set" }
    foreach ($value in @($null, 1, 0, [byte[]](0x50, 0x69), @('Pink'), [string[]]@('Blue'), (New-Object psobject))) { Assert-True ((ConvertTo-SelfXAccentName $value) -eq '') "Accent value of type $(if ($null -eq $value) { 'null' } else { $value.GetType().Name }) counts as not set" }

    $choice = Resolve-SelfXAccentChoice -UserValue 'Blue' -ConfigValue 'Pink'
    Assert-True ("$($choice.Name)/$($choice.Source)/$($choice.ConfigState)" -eq 'Blue/User/Valid') 'The choice of the user wins over Ui_Accent'
    $choice = Resolve-SelfXAccentChoice -UserValue 'Pink' -ConfigValue 'Blue'
    Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Pink/User') 'The choice Pink of the user wins over Ui_Accent Blue'
    $choice = Resolve-SelfXAccentChoice -UserValue 'C:\Windows\System32\cmd.exe' -ConfigValue 'Blue'
    Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Blue/Config') 'An invalid value of the user counts as not set: Ui_Accent'
    $choice = Resolve-SelfXAccentChoice -UserValue '' -ConfigValue ''
    Assert-True ("$($choice.Name)/$($choice.Source)/$($choice.ConfigState)" -eq 'Pink/Default/Missing') 'Without both: Pink, Ui_Accent missing (log line)'
    $choice = Resolve-SelfXAccentChoice -UserValue $null -ConfigValue 'Blau'
    Assert-True ("$($choice.Name)/$($choice.Source)/$($choice.ConfigState)" -eq 'Pink/Default/Invalid') 'Invalid Ui_Accent: Pink (warning in the log)'
    $choice = Resolve-SelfXAccentChoice -UserValue 'Blue' -ConfigValue 'rot'
    Assert-True ("$($choice.Name)/$($choice.ConfigState)" -eq 'Blue/Invalid') 'Invalid Ui_Accent is reported also when the user has chosen'
    $choice = Resolve-SelfXAccentChoice -UserValue 'Pink; Remove-Item' -ConfigValue $null
    Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Pink/Default') 'Command-like value of the user and no Ui_Accent: default Pink'

    # R4-R2 (2): with Show_Theme_Button False the choice of the user does not count (as the language with Show_Language_Setting False).
    $hasThemeChoice = [bool](Get-Command Resolve-SelfXThemeChoice -ErrorAction SilentlyContinue)
    $hasAllow = (Get-Command Resolve-SelfXAccentChoice).Parameters.ContainsKey('AllowUserChoice')
    Assert-True ($hasThemeChoice -and $hasAllow) 'R4-R2: Resolve-SelfXThemeChoice exists and Resolve-SelfXAccentChoice has AllowUserChoice'
    if ($hasThemeChoice -and $hasAllow) {
        Assert-True ((Resolve-SelfXThemeChoice -UserValue 'Dark' -ConfigValue 'Light' -AllowUserChoice $false) -ceq 'Light') 'R4-R2: user Dark, Tool_Theme Light, switch off = Light'
        Assert-True ((Resolve-SelfXThemeChoice -UserValue 'Dark' -ConfigValue 'Light' -AllowUserChoice $true) -ceq 'Dark') 'R4-R2: user Dark, Tool_Theme Light, switch on = Dark'
        Assert-True ((Resolve-SelfXThemeChoice -UserValue $null -ConfigValue 'Light' -AllowUserChoice $true) -ceq 'Light' -and (Resolve-SelfXThemeChoice -UserValue '' -ConfigValue '' -AllowUserChoice $false) -ceq 'Auto') 'R4-R2: without a choice of the user Tool_Theme, without both Auto'
        Assert-True ((Resolve-SelfXThemeChoice -UserValue 'dark' -ConfigValue 'Purple' -AllowUserChoice $false) -ceq 'Auto' -and (Resolve-SelfXThemeChoice -UserValue 'Light; calc' -ConfigValue 'Dark' -AllowUserChoice $true) -ceq 'Dark') 'R4-R2: an invalid theme counts as not set'
        $choice = Resolve-SelfXAccentChoice -UserValue 'Pink' -ConfigValue 'Blue' -AllowUserChoice $false
        Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Blue/Config') 'R4-R2: user Pink, Ui_Accent Blue, switch off = Blue'
        $choice = Resolve-SelfXAccentChoice -UserValue 'Pink' -ConfigValue 'Blue' -AllowUserChoice $true
        Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Pink/User') 'R4-R2: user Pink, Ui_Accent Blue, switch on = Pink'
        $choice = Resolve-SelfXAccentChoice -UserValue 'Blue' -ConfigValue '' -AllowUserChoice $false
        Assert-True ("$($choice.Name)/$($choice.Source)" -eq 'Pink/Default') 'R4-R2: switch off and no Ui_Accent = Pink'
    }
    # The window and the status icon read the switch once, before the first use, and read HKCU only while it is on (nothing is written).
    $guiAll = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    $trayAll = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
    $switchAt = $guiAll.IndexOf('$Show_Theme_Setting = (Get-SelfXText "Show_Theme_Button" "True") -eq ''True''')
    Assert-True ($switchAt -gt 0 -and ([regex]::Matches($guiAll, '\$Show_Theme_Setting = ')).Count -eq 1 -and $switchAt -lt $guiAll.IndexOf('$Global:SelfX_AccentChoice = Resolve-SelfXAccentChoice')) 'R4-R2: the window reads Show_Theme_Button once, before the first choice of theme or accent'
    Assert-True ($guiAll.Contains('Resolve-SelfXAccentChoice -UserValue $(If($Show_Theme_Setting) { Get-SelfXUserSetting ''Accent'' '''' } Else { '''' }) -ConfigValue (Get-SelfXText ''Ui_Accent'' '''') -AllowUserChoice $Show_Theme_Setting') -and $guiAll.Contains('Resolve-SelfXThemeChoice -UserValue $(If($Show_Theme_Setting) { Get-SelfXUserSetting ''Theme'' '''' } Else { '''' }) -ConfigValue (Get-SelfXText "Tool_Theme" "Auto") -AllowUserChoice $Show_Theme_Setting') -and $guiAll -notmatch 'Set-SelfXTheme \(Get-SelfXUserSetting ''Theme''') 'R4-R2: the window reads Theme and Accent of HKCU only with the switch on'
    Assert-True ($trayAll.Contains('$Global:Tray_Show_Theme = (Get-TrayConfig ''Show_Theme_Button'' ''True'') -eq ''True''') -and ([regex]::Matches($trayAll, 'Resolve-SelfXAccentChoice -UserValue \$\(If\(\$Global:Tray_Show_Theme\) \{ Get-TrayUserSetting ''Accent'' '''' \} Else \{ '''' \}\) -ConfigValue \$Global:Tray_Config_Accent -AllowUserChoice \$Global:Tray_Show_Theme')).Count -eq 2) 'R4-R2: the status icon reads Accent of HKCU only with the switch on (start and every drawing)'

    # --- Window accent: Brand_Accent_Color, Tool_Color, accent ----------------------------------------
    $w = Get-SelfXWindowAccent -BrandColor '#E20074' -ToolColor 'Teal' -AccentName 'Blue'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)/$($w.DarkSurfaces)" -eq '#E20074/Brand/Neutral') 'Brand_Accent_Color wins in the window, the accent Blue does not change it'
    $w = Get-SelfXWindowAccent -BrandColor '' -ToolColor 'Teal' -AccentName 'Blue'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)/$($w.DarkSurfaces)" -eq '#00ABA9/ToolColor/Neutral') 'Tool_Color wins over the accent'
    $w = Get-SelfXWindowAccent -BrandColor '' -ToolColor 'Unknown' -AccentName 'Pink'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)" -eq '#1BA1E2/ToolColor') 'An unknown Tool_Color keeps the former Cyan'
    $w = Get-SelfXWindowAccent -BrandColor 'red' -ToolColor '' -AccentName 'Blue'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)/$($w.DarkSurfaces)" -eq '#2F5DA8/Accent/Blue') 'Invalid Brand_Accent_Color and no Tool_Color: the accent Blue with the night blue surfaces'
    $w = Get-SelfXWindowAccent -BrandColor '' -ToolColor '' -AccentName 'Pink'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)/$($w.DarkSurfaces)" -eq '#D6336C/Accent/Neutral') 'Without company colors: the accent Pink with the neutral surfaces'
    $w = Get-SelfXWindowAccent -BrandColor '' -ToolColor '' -AccentName 'cmd.exe'
    Assert-True ("$(Format-TestColor $w.Color)/$($w.Source)" -eq '#D6336C/Accent') 'An invalid accent name gives Pink'
    $blueDark = New-SelfXThemeColors -Theme Dark -Accent (Get-SelfXWindowAccent -AccentName Blue).Color -DarkSurfaces (Get-SelfXWindowAccent -AccentName Blue).DarkSurfaces
    Assert-True ((Format-TestColor $blueDark['WindowBg']) -eq '#141B2B') 'Window with the accent Blue: night blue dark surfaces'

    # --- Status icon: colors and shapes for both accents, all states, light and dark taskbar ------------
    $expectedKey = @{ 'Pink.Light' = '#D6336C'; 'Pink.Dark' = '#F06C9B'; 'Blue.Light' = '#2F5DA8'; 'Blue.Dark' = '#8AB4F8' }
    $expectedRing = @{
        'OK.Light' = '#107C10'; 'OK.Dark' = '#6CCB5F'; 'Warning.Light' = '#9D5D00'; 'Warning.Dark' = '#FCD34D'
        'Error.Light' = '#E5383B'; 'Error.Dark' = '#E5383B'; 'Unknown.Light' = '#6B6B6B'; 'Unknown.Dark' = '#A6A6A6'
    }
    $expectedShape = @{ OK = 'Closed'; Warning = 'OpenTop'; Error = 'Dot'; Unknown = 'Dashed'; None = 'None' }
    # Colors of the taskbar of Windows 11 that the wrench and the ring must stand out from (3:1): without transparency, the overflow
    # window, and a light taskbar tinted by the wallpaper with transparency on (#D1E2ED, measured on the development PC, build 26300).
    # Limits for 3:1 as the gray level of the background (computed): light taskbar - Pink from #D1, Blue from #B1, the error red from #DA,
    # the other rings from #C2 to #C4; dark taskbar - Pink up to #4B, Blue up to #5F, the error red up to #32, the other rings from #56
    # upwards. A darker wallpaper under a light taskbar or a lighter one under a dark taskbar can go below that: device test.
    $taskbars = @{ Light = @('#EEEEEE', '#F3F3F3', '#F9F9F9', '#D1E2ED'); Dark = @('#1C1C1C', '#202020', '#2C2C2C') }
    $shapesPerAccent = @{}
    foreach ($accent in 'Pink', 'Blue') {
        foreach ($taskbar in 'Light', 'Dark') {
            foreach ($state in 'OK', 'Warning', 'Error', 'Unknown', 'None') {
                $spec = Get-SelfXTrayIconSpec -AccentName $accent -State $state -Taskbar $taskbar
                $label = "Status icon $accent/$state/$taskbar taskbar"
                Assert-True ((Format-TestColor $spec.Key) -eq $expectedKey["$accent.$taskbar"]) "$label`: wrench $($expectedKey["$accent.$taskbar"])"
                Assert-True ($spec.Shape -eq $expectedShape[$state]) "$label`: ring $($expectedShape[$state])"
                if ($state -eq 'None') { Assert-True ($null -eq $spec.Ring) "$label`: no ring" }
                else { Assert-True ((Format-TestColor $spec.Ring) -eq $expectedRing["$state.$taskbar"]) "$label`: ring color $($expectedRing["$state.$taskbar"])" }
                foreach ($back in $taskbars[$taskbar]) {
                    $ratio = Get-SelfXContrastRatio $spec.Key (ConvertTo-TestColor $back)
                    Assert-True ($ratio -ge 3.0) ("{0}: wrench on {1} is {2:N2}:1, needs 3:1" -f $label, $back, $ratio)
                    if ($spec.Ring) {
                        $ratio = Get-SelfXContrastRatio $spec.Ring (ConvertTo-TestColor $back)
                        Assert-True ($ratio -ge 3.0) ("{0}: ring on {1} is {2:N2}:1, needs 3:1" -f $label, $back, $ratio)
                    }
                }
                $shapesPerAccent["$accent.$taskbar.$($spec.Shape)"] = $true
            }
        }
    }
    Assert-True ($shapesPerAccent.Count -eq 20) 'Every accent and taskbar has five different ring shapes'
    foreach ($taskbar in 'Light', 'Dark') {
        $rings = @('OK', 'Warning', 'Error', 'Unknown' | ForEach-Object { Format-TestColor (Get-SelfXTrayIconSpec -State $_ -Taskbar $taskbar).Ring })
        Assert-True (@($rings | Select-Object -Unique).Count -eq 4) "$taskbar taskbar: four different ring colors"
    }
    Assert-True ((Format-TestColor (Get-SelfXTrayIconSpec -State Error -Taskbar Light).Ring) -eq (Format-TestColor (Get-SelfXTrayIconSpec -State Error -Taskbar Dark).Ring)) 'Error state: one red on both taskbars'

    # Drawn icon: size and the ring shape at the expected pixels (box of 32 units, drawn at 32 pixels: one unit is one pixel).
    foreach ($accent in 'Pink', 'Blue') {
        foreach ($taskbar in 'Light', 'Dark') {
            foreach ($state in 'OK', 'Warning', 'Error', 'Unknown', 'None') {
                $spec = Get-SelfXTrayIconSpec -AccentName $accent -State $state -Taskbar $taskbar
                $label = "Drawn icon $accent/$state/$taskbar"
                foreach ($size in 16, 20, 24) {
                    $small = New-SelfXTrayIconImage -Spec $spec -Size $size
                    Assert-True ($small.Width -eq $size -and $small.Height -eq $size) "$label`: $size pixels"
                    $small.Dispose()
                }
                $bitmap = New-SelfXTrayIconImage -Spec $spec -Size 32
                try {
                    $key = Format-TestColor $spec.Key
                    Assert-True (Test-SamePixel $bitmap.GetPixel(16, 16) $key) "$label`: wrench in the middle"
                    $ringHex = $(if ($spec.Ring) { Format-TestColor $spec.Ring } else { '' })
                    $top = $bitmap.GetPixel(16, 2); $bottom = $bitmap.GetPixel(16, 29); $right = $bitmap.GetPixel(29, 16); $dot = $bitmap.GetPixel(21, 24)
                    # On the ring line at 12 and 78 degrees (clockwise from the right): inside the gap of the error state.
                    $gap12 = $bitmap.GetPixel(29, 18); $gap78 = $bitmap.GetPixel(18, 29)
                    switch ($spec.Shape) {
                        'Closed'  {
                            Assert-True ((Test-SamePixel $top $ringHex) -and (Test-SamePixel $bottom $ringHex) -and $dot.A -eq 0) "$label`: ring closed, no dot"
                            Assert-True ((Test-SamePixel $gap12 $ringHex) -and (Test-SamePixel $gap78 $ringHex)) "$label`: closed ring without a gap"
                        }
                        'OpenTop' { Assert-True ($top.A -eq 0 -and (Test-SamePixel $bottom $ringHex) -and (Test-SamePixel $right $ringHex) -and $dot.A -eq 0) "$label`: ring open at the top" }
                        'Dot'     {
                            Assert-True ((Test-SamePixel $top $ringHex) -and (Test-SamePixel $bitmap.GetPixel(2, 16) $ringHex) -and (Test-SamePixel $dot $ringHex)) "$label`: ring and dot in the ring color"
                            Assert-True ($gap12.A -eq 0 -and $gap78.A -eq 0) "$label`: gap between the ends of the ring and the dot on both sides (12 and 78 degrees)"
                            $small = New-SelfXTrayIconImage -Spec $spec -Size 16
                            try { Assert-True ($small.GetPixel(14, 9).A -lt 64 -and $small.GetPixel(9, 14).A -lt 64) "$label`: gap visible at 16 pixels" } finally { $small.Dispose() }
                        }
                        'Dashed'  { Assert-True ($top.A -eq 0 -and $bottom.A -eq 0 -and (Test-SamePixel $right $ringHex) -and $dot.A -eq 0) "$label`: ring dashed" }
                        'None'    { Assert-True ($top.A -eq 0 -and $bottom.A -eq 0 -and $right.A -eq 0 -and $bitmap.GetPixel(1, 16).A -eq 0) "$label`: no ring" }
                    }
                    Assert-True ($bitmap.GetPixel(0, 0).A -eq 0) "$label`: transparent corner"
                }
                finally { $bitmap.Dispose() }
            }
        }
    }

    # --- Company colors never reach the status icon; its symbols come only from code files ----------------
    $specParameters = @((Get-Command Get-SelfXTrayIconSpec).Parameters.Keys | Where-Object { $_ -notin [System.Management.Automation.PSCmdlet]::CommonParameters })
    Assert-True (($specParameters | Sort-Object) -join ',' -eq 'AccentName,State,Taskbar') 'The icon specification knows only the accent, the state and the taskbar (no company color)'
    $trayText = [IO.File]::ReadAllText((Join-Path $sources 'SelfX_Tray.ps1'))
    # The code without the help block and without comment lines.
    $trayCode = [regex]::Replace($trayText, '(?s)<#.*?#>', '')
    $trayCode = ($trayCode -split '\r?\n' | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
    Assert-True ($trayCode -notmatch 'Brand_|Tool_Color') 'SelfX_Tray.ps1 reads no company color and no Brand_Icon'
    Assert-True ($trayCode -notmatch 'Get-SelfXImagePath|Get-SelfXImage\b') 'SelfX_Tray.ps1 loads no image named in the configuration'
    Assert-True ($trayCode.Contains("foreach(`$Candidate in @('icon_systray.ico', 'Repair.ico'))") -and $trayCode.Contains('$Path = Join-Path $Global:Tray_Folder $Candidate')) 'The former icon comes only from the code folder'
    Assert-True ([regex]::Matches($trayCode, "Get-TrayConfig '([A-Za-z_]+)'").Groups.Where({ $_.Name -eq '1' }).Value -notcontains 'Brand_Icon') 'No setting names an icon of the status icon'
    $brandingText = [IO.File]::ReadAllText((Join-Path $sources 'Branding.ps1'))
    Assert-True ($brandingText.Contains("`$Script:SelfXStylesFile = Join-Path `$PSScriptRoot 'SelfX_Styles.xaml'")) 'The shared file has a fixed path in the code folder'
    foreach ($file in 'Self_X.ps1', 'SelfX_Tray.ps1', 'Branding.ps1') {
        $text = [IO.File]::ReadAllText((Join-Path $sources $file))
        Assert-True ($text -notmatch 'Import-SelfXStyleResources\s+-Path') "$file passes no path to the shared file"
        Assert-True ($text -notmatch 'SelfXStylesFile\s*=(?!\s*Join-Path \$PSScriptRoot)') "$file does not change the path of the shared file"
    }

    # --- New-TrayIcon of SelfX_Tray.ps1 with a mocked setting of the user --------------------------------
    $trayAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'SelfX_Tray.ps1'), [ref]$null, [ref]$null)
    foreach ($name in 'Get-TrayAccentName', 'New-TrayIcon') {
        $node = $trayAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $true)
        Assert-True ($null -ne $node) "SelfX_Tray.ps1 has $name"
        . ([scriptblock]::Create($node.Extent.Text))
    }
    $script:userSettings = @{}
    $script:logLines = New-Object System.Collections.Generic.List[string]
    function Get-TrayUserSetting { param($Name, $Default) if ($script:userSettings.ContainsKey($Name)) { $script:userSettings[$Name] } else { $Default } }
    function Write-SelfXLog { param($Message, $Level) $script:logLines.Add("$Level|$Message") }
    $Global:Tray_Native = $false
    $Global:Tray_Icon_Handle = [IntPtr]::Zero
    $Global:Tray_Base_Icon = $null
    $Global:Tray_Base_Path = $null
    $Global:Tray_Base_Cache = @{}
    $Global:Tray_Show_Theme = $true
    $Global:Tray_Config_Accent = 'Pink'
    Assert-True ((Get-TrayAccentName) -eq 'Pink') 'Status icon: Ui_Accent Pink without a choice of the user'
    $script:userSettings['Accent'] = 'Blue'
    Assert-True ((Get-TrayAccentName) -eq 'Blue') 'Status icon: the choice of the user overrides Ui_Accent'
    foreach ($bad in 'C:\Windows\System32\cmd.exe', 'cmd /c calc', '$(calc)', 'Blau', 1, [byte[]](1, 2)) {
        $script:userSettings['Accent'] = $bad
        Assert-True ((Get-TrayAccentName) -eq 'Pink') "Status icon: invalid value of the user '$bad' counts as not set"
    }
    $Global:Tray_Config_Accent = 'Blue'; $script:userSettings.Remove('Accent')
    Assert-True ((Get-TrayAccentName) -eq 'Blue') 'Status icon: Ui_Accent Blue without a choice of the user'
    $Global:Tray_Config_Accent = 'Magenta'
    Assert-True ((Get-TrayAccentName) -eq 'Pink') 'Status icon: invalid Ui_Accent gives Pink'
    $Global:Tray_Config_Accent = ''
    Assert-True ((Get-TrayAccentName) -eq 'Pink') 'Status icon: missing Ui_Accent gives Pink'
    # R4-R2: with the design choice off the icon takes Ui_Accent only, the choice of the user is not read.
    $Global:Tray_Config_Accent = 'Pink'; $script:userSettings['Accent'] = 'Blue'; $Global:Tray_Show_Theme = $false
    Assert-True ((Get-TrayAccentName) -eq 'Pink') 'R4-R2: status icon with Show_Theme_Button False: Ui_Accent Pink wins over the choice Blue of the user'
    $Global:Tray_Show_Theme = $true
    Assert-True ((Get-TrayAccentName) -eq 'Blue') 'R4-R2: status icon with Show_Theme_Button True: the choice Blue of the user wins again'
    $script:userSettings.Remove('Accent')
    foreach ($state in 'OK', 'Warning', 'Error', 'Unknown', 'None') {
        $icon = New-TrayIcon $state
        Assert-True ($icon -is [System.Drawing.Icon] -and $Global:Tray_State -eq $state) "Status icon $state is drawn and remembered for a redraw"
    }
    Assert-True ($script:logLines.Count -eq 0) 'Status icon: no warning while the shared file is usable'

    # Theme of the taskbar: the value of SystemUsesLightTheme (H3) and the redraw after a change (H1), also without the device status.
    foreach ($case in @(0, 'Dark'), @(1, 'Light'), @($null, 'Light'), @('0', 'Light'), @([long]0, 'Light'), @([byte[]](0), 'Light'), @(2, 'Light')) {
        Assert-True ((ConvertTo-SelfXTaskbarTheme $case[0]) -eq $case[1]) "Taskbar value '$($case[0])' ($(if ($null -eq $case[0]) { 'missing' } else { $case[0].GetType().Name })) is $($case[1])"
    }
    $node = $trayAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Update-TrayTaskbarTheme' }, $true)
    Assert-True ($null -ne $node) 'SelfX_Tray.ps1 has Update-TrayTaskbarTheme'
    . ([scriptblock]::Create($node.Extent.Text))
    # B32: the redrawn icon goes through Set-TrayIconImage (from the script); here the former icon of PowerShell (no host).
    $node = $trayAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Set-TrayIconImage' }, $true)
    Assert-True ($null -ne $node) 'SelfX_Tray.ps1 has Set-TrayIconImage'
    . ([scriptblock]::Create($node.Extent.Text))
    $Global:Tray_Shell = $null
    $Global:Tray = New-Object PSObject -Property @{ Icon = $null }
    $script:theme = 'Light'
    function Get-SelfXTaskbarTheme { $script:theme }
    $script:drawn = New-Object System.Collections.Generic.List[string]
    $script:iconObject = [System.Drawing.SystemIcons]::Information
    function New-TrayIcon { param($State) $script:drawn.Add("$State|$script:theme"); $Global:Tray_State = $State; $Global:Tray_Taskbar = $script:theme; $script:iconObject }
    foreach ($state in 'None', 'Error') {
        $script:drawn.Clear()
        [void](New-TrayIcon $state)
        Update-TrayTaskbarTheme
        Assert-True ($script:drawn.Count -eq 1) "Taskbar theme unchanged ($state): no redraw"
        $script:theme = $(if ($script:theme -eq 'Light') { 'Dark' } else { 'Light' })
        Update-TrayTaskbarTheme
        Assert-True ($script:drawn.Count -eq 2 -and $script:drawn[1] -eq "$state|$script:theme" -and [object]::ReferenceEquals($Global:Tray.Icon, $script:iconObject)) "Taskbar theme changed ($state): drawn again in the remembered state"
    }
    $Global:Tray_State = ''
    $script:drawn.Clear(); $script:theme = 'Dark'
    Update-TrayTaskbarTheme
    Assert-True ($script:drawn.Count -eq 0) 'Taskbar theme: nothing is drawn before the first icon'
    Remove-Item Function:\New-TrayIcon, Function:\Get-SelfXTaskbarTheme
    . (Join-Path $sources 'Branding.ps1')
    $node = $trayAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'New-TrayIcon' }, $true)
    . ([scriptblock]::Create($node.Extent.Text))
    $Global:Tray_Draw_Warnings = New-Object System.Collections.Generic.HashSet[string]
    # Without the shared file: warning-free fallback to the former icon (no exception), also without a base icon.
    $Script:SelfXStylesFile = Join-Path $temp 'missing.xaml'
    Reset-TestStyles
    foreach ($state in 'OK', 'Warning', 'Error', 'Unknown', 'None') {
        $threw = $false
        try { $icon = New-TrayIcon $state } catch { $threw = $true }
        Assert-True (-not $threw -and $icon -is [System.Drawing.Icon]) "Missing shared file: status icon $state falls back to the former icon"
    }
    $Global:Tray_Base_Path = Join-Path $sources 'icon_systray.ico'
    $Global:Tray_Base_Icon = New-Object System.Drawing.Icon($Global:Tray_Base_Path, 32, 32)
    Assert-True ((New-TrayIcon Error) -is [System.Drawing.Icon]) 'Missing shared file: former icon with the default icon of the code folder'
    $Script:SelfXStylesFile = $savedFile
    Reset-TestStyles

    # --- Window: settings switch and accent in the theme ------------------------------------------------
    $guiText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    Assert-True ($guiText.Contains('-ToolColor (Get-SelfXText "Tool_Color" "")') -and -not $guiText.Contains('(Get-SelfXText "Tool_Color" "Cyan")')) 'Window: an empty Tool_Color leaves the choice to the accent'
    Assert-True ($guiText.Contains('-DarkSurfaces $(If($Global:SelfX_WindowAccent) { $Global:SelfX_WindowAccent.DarkSurfaces } Else { ''Neutral'' })')) 'Window: the dark surfaces follow the accent'
    Assert-True ($guiText -match "param\(\[ValidateSet\('Pink', 'Blue'\)\]\[string\]\`$Name\)\s+Set-SelfXUserSetting 'Accent' \`$Name") 'Window: only Pink or Blue is saved for the user'
    Assert-True ($guiText.Contains("`$AccentPink.Add_Checked({ Set-SelfXUserAccent 'Pink' })") -and $guiText.Contains("`$AccentBlue.Add_Checked({ Set-SelfXUserAccent 'Blue' })")) 'Window: the switch saves the choice and applies it at once'
    Assert-True ($guiText -match "(?s)Function Set-SelfXUserAccent.*?Set-SelfXTheme \`$Global:SelfX_ThemeChoice.*?OpenExisting\('Local\\SelfX\.Tray\.Command'\)") 'Window: a new accent redraws the window and asks the status icon to redraw'

    # --- B40: the icon of the window (title bar, taskbar, Alt+Tab) follows the accent like the status icon ------------------------------
    Assert-True ($null -ne (Get-Command New-SelfXWindowIconBytes -ErrorAction SilentlyContinue) -and $null -ne (Get-Command New-SelfXWindowIconFrame -ErrorAction SilentlyContinue)) 'B40: Branding.ps1 draws the window icon (New-SelfXWindowIconBytes, New-SelfXWindowIconFrame)'
    $expectedSizes = @(16, 20, 24, 32, 40, 48, 64, 128, 256)
    Assert-True ((@($Script:SelfXWindowIconSizes) -join ',') -eq ($expectedSizes -join ',')) 'B40: the window icon has the sizes 16 to 256 pixels'
    $windowIconKeys = @{}
    foreach ($accent in 'Pink', 'Blue') {
        foreach ($taskbar in 'Light', 'Dark') {
            $label = "B40 window icon $accent/$taskbar"
            $bytes = New-SelfXWindowIconBytes -AccentName $accent -Taskbar $taskbar
            Assert-True ($bytes -is [byte[]] -and $bytes.Length -gt 22) "$label`: bytes of an .ico file"
            Assert-True ($bytes[0] -eq 0 -and $bytes[1] -eq 0 -and $bytes[2] -eq 1 -and $bytes[3] -eq 0) "$label`: header of an .ico file"
            $count = [BitConverter]::ToUInt16($bytes, 4)
            Assert-True ($count -eq $expectedSizes.Count) "$label`: $($expectedSizes.Count) sizes"
            $spec = Get-SelfXTrayIconSpec -AccentName $accent -State None -Taskbar $taskbar
            for ($i = 0; $i -lt $count; $i++) {
                $entry = 6 + 16 * $i
                $width = $(if ($bytes[$entry] -eq 0) { 256 } else { [int]$bytes[$entry] })
                $height = $(if ($bytes[$entry + 1] -eq 0) { 256 } else { [int]$bytes[$entry + 1] })
                $length = [BitConverter]::ToUInt32($bytes, $entry + 8)
                $offset = [BitConverter]::ToUInt32($bytes, $entry + 12)
                Assert-True ($width -eq $expectedSizes[$i] -and $height -eq $expectedSizes[$i]) "$label`: entry $i is $($expectedSizes[$i]) pixels"
                Assert-True ($offset + $length -le $bytes.Length) "$label`: entry $i lies inside the file"
                $stream = New-Object System.IO.MemoryStream(, $bytes[$offset..($offset + $length - 1)])
                $image = [System.Drawing.Bitmap]::FromStream($stream)
                try {
                    Assert-True ($image.Width -eq $width -and $image.Height -eq $height) "$label`: picture $width px has its size"
                    $middle = [int]($width / 2)
                    Assert-True ($image.GetPixel(0, 0).A -eq 0) "$label`: $width px has a transparent corner"
                    # The wrench alone (no ring) in the accent color of the status icon: same drawing source.
                    if ($width -eq 32) { Assert-True (Test-SamePixel $image.GetPixel(16, 16) (Format-TestColor $spec.Key)) "$label`: wrench in the accent color of the status icon" }
                    $same = New-SelfXTrayIconImage -Spec $spec -Size $width
                    try { Assert-True ($same.GetPixel($middle, $middle).ToArgb() -eq $image.GetPixel($middle, $middle).ToArgb()) "$label`: $width px equals the drawing of the status icon" } finally { $same.Dispose() }
                }
                finally { $image.Dispose(); $stream.Dispose() }
            }
            $windowIconKeys["$accent|$taskbar"] = [Convert]::ToBase64String($bytes)
            $frame = New-SelfXWindowIconFrame -AccentName $accent -Taskbar $taskbar
            Assert-True ($frame -is [System.Windows.Media.Imaging.BitmapFrame] -and $frame.Decoder.Frames.Count -eq $expectedSizes.Count) "$label`: window frame with all sizes"
            Assert-True ($frame.IsFrozen) "$label`: frame is frozen (usable by the window)"
        }
    }
    Assert-True ($windowIconKeys['Pink|Light'] -ne $windowIconKeys['Blue|Light'] -and $windowIconKeys['Pink|Dark'] -ne $windowIconKeys['Blue|Dark']) 'B40: Pink and Blue give different window icons'
    Assert-True ($windowIconKeys['Pink|Light'] -ne $windowIconKeys['Pink|Dark']) 'B40: the tone follows the taskbar'
    Reset-TestStyles
    $savedFile = $Script:SelfXStylesFile
    $Script:SelfXStylesFile = Join-Path $temp 'does-not-exist.xaml'
    Assert-True ($null -eq (New-SelfXWindowIconBytes -AccentName Pink -Taskbar Light) -and $null -eq (New-SelfXWindowIconFrame -AccentName Pink -Taskbar Light)) 'B40: without the shared file there is no window icon (the former icon stays), no exception'
    $Script:SelfXStylesFile = $savedFile
    Reset-TestStyles
    $guiIconText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    Assert-True ($guiIconText -match '(?s)Function Update-SelfXWindowIcon.*?\$Form\.Icon = .*?\$AppIcon\.Source = ') 'B40: Update-SelfXWindowIcon sets the icon of the window and of the title bar'
    Assert-True ($guiIconText -match '(?s)Function Set-SelfXUserAccent.*?Update-SelfXWindowAccent.*?Update-SelfXWindowIcon.*?OpenExisting\(''Local\\SelfX\.Tray\.Command''\)') 'B40: a new accent changes the window icon at once (before the status icon is asked)'
    Assert-True ($guiIconText -match '(?s)Function Update-SelfXAutoTheme.*?Update-SelfXWindowIcon') 'B40: a change of the taskbar tone redraws the window icon'
    Assert-True ($guiIconText.Contains('$Global:SelfX_IconFollowsAccent') -and $guiIconText -match "(?s)SelfX_IconFollowsAccent = .*?Repair\.ico") 'B40: only the delivered Brand_Icon (Repair.ico) follows the accent; another icon of the company stays'
    Assert-True ($guiIconText.Contains('SetWindowIdentity($Handle, $Global:SelfX_AppId, $Command, $Tool_Name, "$Global:SelfX_Icon_Path,0")')) 'B40: shortcuts and the pinned taskbar button keep the file icon (they cannot change while running)'
    # --- B14-R: the tone of the icon in the title bar follows the background of the title bar (contrast), not only the taskbar -----------
    Assert-True ($null -ne (Get-Command Get-SelfXWindowIconTone -ErrorAction SilentlyContinue)) 'B14-R: Get-SelfXWindowIconTone chooses the tone of the icon in the title bar'
    if ($null -ne (Get-Command Get-SelfXWindowIconTone -ErrorAction SilentlyContinue)) {
        $toneBackgrounds = [ordered]@{ 'Windows light #F3F3F3' = '#F3F3F3'; 'Windows dark #202020' = '#202020'; 'white' = '#FFFFFF'; 'black' = '#000000'; 'company dark blue' = '#1F3A5F'; 'company yellow' = '#FFD700'; 'company mid gray' = '#808080' }
        foreach ($accent in 'Pink', 'Blue') {
            $ratios = @{}
            foreach ($tb in 'Light', 'Dark') { $ratios[$tb] = (Get-SelfXTrayIconSpec -AccentName $accent -State 'None' -Taskbar $tb).Key }
            foreach ($name in $toneBackgrounds.Keys) {
                $bg = ConvertTo-SelfXColor $toneBackgrounds[$name]
                $light = Get-SelfXContrastRatio $ratios['Light'] $bg
                $dark = Get-SelfXContrastRatio $ratios['Dark'] $bg
                $tone = Get-SelfXWindowIconTone -AccentName $accent -TitleBarBg $bg
                $best = $(if ($dark -gt $light) { 'Dark' } else { 'Light' })
                Assert-True ($tone -eq $best) "B14-R tone $accent on $name`: the tone with the higher contrast ($best; Light $([math]::Round($light, 1)):1, Dark $([math]::Round($dark, 1)):1) is chosen"
            }
        }
        # The measured findings of the device test: the icon of the taskbar tone was hardly visible on the other background.
        Assert-True ((Get-SelfXWindowIconTone -AccentName 'Blue' -TitleBarBg (ConvertTo-SelfXColor '#F3F3F3')) -eq 'Light') 'B14-R: Blue on a light title bar uses the dark wrench (the light one reaches 1.9:1)'
        Assert-True ((Get-SelfXWindowIconTone -AccentName 'Pink' -TitleBarBg (ConvertTo-SelfXColor '#F3F3F3')) -eq 'Light') 'B14-R: Pink on a light title bar uses the dark wrench (the light one reaches 2.6:1)'
        Assert-True ((Get-SelfXWindowIconTone -AccentName 'Blue' -TitleBarBg (ConvertTo-SelfXColor '#202020')) -eq 'Dark') 'B14-R: Blue on a dark title bar uses the light wrench (the dark one reaches 2.5:1)'
    }
    $themeIconText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
    Assert-True ($themeIconText -match '(?s)Function Update-SelfXWindowIcon.*?Get-SelfXWindowIconTone.*?TitleBarBg') 'B14-R: the title bar icon takes its tone from the title bar background (TitleBarBg of the theme)'
    Assert-True ($themeIconText -match '(?s)Function Update-SelfXWindowIcon.*?\$Key = "[^"]*\$Taskbar[^"]*\$TitleTone|(?s)Function Update-SelfXWindowIcon.*?\$Key = "[^"]*\$TitleTone[^"]*\$Taskbar') 'B14-R: the key of the redraw holds both tones (taskbar and title bar)'
    Assert-True ($themeIconText -match '(?s)Function Set-SelfXTheme\b(?:(?!\n#\*{10}).)*?Update-SelfXWindowIcon') 'B14-R: a change of the design redraws the window icon (title bar color changes)'
    Assert-True ($themeIconText -match '(?s)\$Form\.Icon = \$Frame') 'B14-R: the icon of the window (taskbar, Alt+Tab) keeps the tone of the taskbar'

    # --- B68: high contrast mode. Windows draws the title bar in the caption color of the contrast theme (ActiveTitle / InactiveTitle of the
    # .theme files in %WINDIR%\Resources\Ease of Access Themes), not in the window color: icon and title text take the caption text color.
    $hcThemes = [ordered]@{
        'hc1'     = @{ Window = '#2D3236'; ActiveCaption = '#DAFDFF'; ActiveCaptionText = '#000000'; InactiveCaption = '#A6A6A6'; InactiveCaptionText = '#000000'; WindowText = '#FFFFFF' }
        'hc2'     = @{ Window = '#000000'; ActiveCaption = '#868CFF'; ActiveCaptionText = '#000000'; InactiveCaption = '#A6A6A6'; InactiveCaptionText = '#000000'; WindowText = '#FFFFFF' }
        'hcblack' = @{ Window = '#202020'; ActiveCaption = '#F5C52A'; ActiveCaptionText = '#000000'; InactiveCaption = '#A6A6A6'; InactiveCaptionText = '#000000'; WindowText = '#FFFFFF' }
        'hcwhite' = @{ Window = '#FFFAEF'; ActiveCaption = '#365879'; ActiveCaptionText = '#FFFFFF'; InactiveCaption = '#A6A6A6'; InactiveCaptionText = '#000000'; WindowText = '#3D3D3D' }
    }
    Assert-True ($null -ne (Get-Command Get-SelfXHighContrastCaption -ErrorAction SilentlyContinue)) 'B68: Get-SelfXHighContrastCaption gives the caption colors of the contrast theme (active and inactive)'
    Assert-True ($null -ne (Get-Command New-SelfXKeyIconBytes -ErrorAction SilentlyContinue)) 'B68: New-SelfXKeyIconBytes draws the wrench in a given color'
    foreach ($theme in $hcThemes.Keys) {
        $system = @{}
        foreach ($k in $hcThemes[$theme].Keys) { $system[$k] = ConvertTo-SelfXColor $hcThemes[$theme][$k] }
        foreach ($active in $true, $false) {
            $state = $(if ($active) { 'active' } else { 'inactive' })
            $caption = Get-SelfXHighContrastCaption -System $system -Active $active
            $want = $(if ($active) { $system['ActiveCaption'] } else { $system['InactiveCaption'] })
            Assert-True ($caption.Background -eq $want) "B68 $theme $state`: the background is the caption color of Windows"
            $ratio = Get-SelfXContrastRatio $caption.Foreground $caption.Background
            Assert-True ($ratio -ge 3.0) "B68 $theme $state`: the title bar icon reaches 3:1 ($([math]::Round($ratio, 2)):1)"
            Assert-True ($ratio -ge 4.5) "B68 $theme $state`: the title text reaches 4.5:1 ($([math]::Round($ratio, 2)):1)"
        }
        $hc = New-SelfXHighContrastColors -System $system
        Assert-True ($hc['TitleBarBg'] -eq $system['ActiveCaption'] -and $hc['TitleBarFg'] -eq $system['ActiveCaptionText']) "B68 $theme`: TitleBarBg and TitleBarFg of the contrast mode are the caption colors (title text readable)"
        $icon = New-SelfXKeyIconBytes -KeyColor $system['ActiveCaptionText'] -Sizes @(64)
        $iconStream = New-Object IO.MemoryStream(, $icon)
        $frame = [System.Windows.Media.Imaging.BitmapFrame]::Create($iconStream, 'None', 'OnLoad')
        $iconStream.Dispose()
        $pixels = New-Object byte[] (64 * 64 * 4)
        (New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)).CopyPixels($pixels, 256, 0)
        $opaque = 0; $other = 0
        for ($i = 0; $i -lt $pixels.Length; $i += 4) {
            if ($pixels[$i + 3] -ge 250) {
                $opaque++
                $c = $system['ActiveCaptionText']
                if ([math]::Abs($pixels[$i + 2] - $c.R) -gt 3 -or [math]::Abs($pixels[$i + 1] - $c.G) -gt 3 -or [math]::Abs($pixels[$i] - $c.B) -gt 3) { $other++ }
            }
        }
        Assert-True ($opaque -gt 200 -and $other -eq 0) "B68 $theme`: the wrench of the title bar is drawn in the caption text color only ($opaque opaque pixels, $other in another color)"
    }
    Assert-True ($themeIconText -match '(?s)Function Update-SelfXWindowIcon.*?Get-SelfXHighContrastCaption') 'B68: Update-SelfXWindowIcon uses the caption text color in the contrast mode'
    # B68: a change from one contrast theme to another (high contrast stays on) is noticed by the colors of the theme.
    $keys = @{}
    foreach ($theme in $hcThemes.Keys) {
        $system = @{}
        foreach ($k in $hcThemes[$theme].Keys) { $system[$k] = ConvertTo-SelfXColor $hcThemes[$theme][$k] }
        $keys[$theme] = Get-SelfXHighContrastKey -System $system
    }
    Assert-True (@($keys.Values | Sort-Object -Unique).Count -eq $hcThemes.Count) 'B68: every contrast theme gives another key (Get-SelfXHighContrastKey)'
    Assert-True ((Get-SelfXHighContrastKey -System @{}) -eq (@('-') * 10 -join ',')) 'B68: missing colors give a fixed key, no exception'
    Assert-True ($themeIconText -match '(?s)Function Update-SelfXAutoTheme.*?Get-SelfXHighContrastKey.*?-ne \$Global:SelfX_HighContrastKey') 'B68: Update-SelfXAutoTheme applies a change to another contrast theme'
    Assert-True ($themeIconText -match '(?s)Function Set-SelfXTheme.*?\$Global:SelfX_HighContrastKey = ') 'B68: Set-SelfXTheme remembers the colors of the contrast theme in use'
    Assert-True ($themeIconText -match '(?s)\$Form\.Add_Activated\(.*?Update-SelfXWindowIcon' -and $themeIconText -match '(?s)\$Form\.Add_Deactivated\(.*?Update-SelfXWindowIcon') 'B68: activating and deactivating the window redraws the title bar icon (active and inactive caption)'

    # --- B14-R: the icon follows the accent only when Brand_Icon is the delivered Repair.ico (decided by the resolved path) -----------
    Assert-True ($null -ne (Get-Command Test-SelfXIconFollowsAccent -ErrorAction SilentlyContinue)) 'B14-R: Test-SelfXIconFollowsAccent decides by the resolved path'
    if ($null -ne (Get-Command Test-SelfXIconFollowsAccent -ErrorAction SilentlyContinue)) {
        $codeRoot = Join-Path $temp 'Code'
        $default = Join-Path $codeRoot 'Repair.ico'
        Assert-True (Test-SelfXIconFollowsAccent -IconPath $default -DefaultPath $default) 'B14-R: the delivered Repair.ico follows the accent'
        Assert-True (Test-SelfXIconFollowsAccent -IconPath (Join-Path $codeRoot 'REPAIR.ICO') -DefaultPath $default) 'B14-R: the comparison ignores the case'
        Assert-True (Test-SelfXIconFollowsAccent -IconPath (Join-Path $codeRoot 'Images\..\Repair.ico') -DefaultPath $default) 'B14-R: the comparison normalizes the path'
        Assert-True (-not (Test-SelfXIconFollowsAccent -IconPath (Join-Path $codeRoot 'Company.ico') -DefaultPath $default)) 'B14-R: a valid icon of the company stays'
        Assert-True (-not (Test-SelfXIconFollowsAccent -IconPath (Join-Path $codeRoot 'Images\Repair.ico') -DefaultPath $default)) 'B14-R: a Repair.ico in another folder is an icon of the company'
        Assert-True (-not (Test-SelfXIconFollowsAccent -IconPath '' -DefaultPath $default)) 'B14-R: no path, no accent icon'
        Assert-True (-not (Test-SelfXIconFollowsAccent -IconPath '\\server\share\Repair.ico' -DefaultPath $default)) 'B14-R: a path on another computer is an icon of the company'
    }
    Assert-True ($themeIconText -match 'Test-SelfXIconFollowsAccent -IconPath \$Global:SelfX_Icon_Path') 'B14-R: Self_X.ps1 decides by the resolved icon path ($Global:SelfX_Icon_Path), not by the text of Brand_Icon'
    Assert-True (-not ($themeIconText -match '\$Global:SelfX_IconFollowsAccent = \("\$\(Get-SelfXText')) 'B14-R: the text of Brand_Icon no longer decides'
    # --- Delivered Tool_Config.xml: Pink is the delivered look -------------------------------------------
    $toolConfig = New-Object System.Xml.XmlDocument
    $toolConfig.Load((Join-Path $sources 'Tool_Config.xml'))
    $gui = $toolConfig.GUI_Config
    Assert-True ("$($gui.Ui_Accent)".Trim() -eq 'Pink') 'Tool_Config.xml: Ui_Accent Pink'
    foreach ($name in 'Brand_Accent_Color', 'Brand_TitleBar_Color', 'Brand_Run_Button_Color', 'Brand_Info_Button_Color', 'Tool_Color') {
        Assert-True ([string]::IsNullOrWhiteSpace("$($gui.$name)")) "Tool_Config.xml: $name is empty (sample company colors removed)"
    }
    $delivered = Get-SelfXWindowAccent -BrandColor "$($gui.Brand_Accent_Color)".Trim() -ToolColor "$($gui.Tool_Color)".Trim() -AccentName (Resolve-SelfXAccentChoice -UserValue '' -ConfigValue "$($gui.Ui_Accent)".Trim()).Name
    Assert-True ("$(Format-TestColor $delivered.Color)/$($delivered.Source)" -eq '#D6336C/Accent') 'Delivered configuration: the window is Pink'

    # --- Texts in all 24 language files -------------------------------------------------------------------
    $keys = 'Settings_Accent_Text', 'Settings_Accent_Pink', 'Settings_Accent_Blue', 'Settings_Accent_Hint', 'Settings_Accent_Hint_Brand', 'Tray_Tooltip_Soon'
    $files = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
    Assert-True ($files.Count -eq 24) 'Language files: 24'
    foreach ($file in $files) {
        $doc = New-Object System.Xml.XmlDocument
        $doc.Load($file.FullName)
        foreach ($key in $keys) {
            $node = $doc.SelectSingleNode("/SelfX_Language/UI/$key")
            Assert-True ($null -ne $node -and -not [string]::IsNullOrWhiteSpace($node.InnerText)) "$($file.Name) has $key"
        }
        $soon = $doc.SelectSingleNode('/SelfX_Language/UI/Tray_Tooltip_Soon').InnerText
        Assert-True ($soon.Contains('{0}') -and -not $soon.Contains('{1}')) "$($file.Name): Tray_Tooltip_Soon has the placeholder {0}"
        Assert-True (($soon -f 12).Length -le 63) "$($file.Name): Tray_Tooltip_Soon fits the tooltip of the notification area (63 characters)"
    }
}
finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Output "PASS: $script:assertions assertions."
