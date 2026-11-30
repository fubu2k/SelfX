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
    Version : 3.1.0
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (accent Pink or Blue, status icon with a ring in color and shape)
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
    }
    foreach ($name in $cases.Keys) {
        $file = Join-Path $temp "case-$($name -replace '\W', '_').xaml"
        if ($null -ne $cases[$name]) { [IO.File]::WriteAllText($file, $cases[$name]) }
        $result = $null; $threw = $false
        try { $result = Import-SelfXStyleResources -Path $file } catch { $threw = $true }
        Assert-True (-not $threw -and $null -eq $result -and $Script:SelfXStylesWarning -match 'not usable') "Shared file with $name`: not usable, a warning, no exception"
    }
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
        'Error.Light' = '#C42B1C'; 'Error.Dark' = '#FF99A4'; 'Unknown.Light' = '#6B6B6B'; 'Unknown.Dark' = '#A6A6A6'
    }
    $expectedShape = @{ OK = 'Closed'; Warning = 'OpenTop'; Error = 'Dot'; Unknown = 'Dashed'; None = 'None' }
    # Colors of the taskbar of Windows 11 (with and without Mica) that the wrench and the ring must stand out from.
    $taskbars = @{ Light = @('#EEEEEE', '#F3F3F3', '#F9F9F9'); Dark = @('#1C1C1C', '#202020', '#2C2C2C') }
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
                    switch ($spec.Shape) {
                        'Closed'  { Assert-True ((Test-SamePixel $top $ringHex) -and (Test-SamePixel $bottom $ringHex) -and $dot.A -eq 0) "$label`: ring closed, no dot" }
                        'OpenTop' { Assert-True ($top.A -eq 0 -and (Test-SamePixel $bottom $ringHex) -and (Test-SamePixel $right $ringHex) -and $dot.A -eq 0) "$label`: ring open at the top" }
                        'Dot'     { Assert-True ((Test-SamePixel $top $ringHex) -and (Test-SamePixel $bottom $ringHex) -and (Test-SamePixel $dot $ringHex)) "$label`: ring closed with a dot" }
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
    foreach ($state in 'OK', 'Warning', 'Error', 'Unknown', 'None') {
        $icon = New-TrayIcon $state
        Assert-True ($icon -is [System.Drawing.Icon] -and $Global:Tray_State -eq $state) "Status icon $state is drawn and remembered for a redraw"
    }
    Assert-True ($script:logLines.Count -eq 0) 'Status icon: no warning while the shared file is usable'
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
