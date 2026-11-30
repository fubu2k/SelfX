<#
.SYNOPSIS
    Checks the guided start page of the window: status head, problem chips, search, "Show more solutions", explanation in the row,
    blocked repairs and repairs that open the Settings app.
.DESCRIPTION
    Takes the functions and the XAML of Sources\Self_X.ps1 from its syntax tree (nothing of the window is run, no window is shown)
    and checks with the delivered catalogue and language files:
      - the problem chips only fill the search: a click sets the search text and nothing else; every way to start something
        (Run_Remediation, Start-SelfXSystemAction, Start-SelfXHiddenPowerShell, Start-Process, Invoke-SelfXService,
        Open-SelfXSettingsPage, Show-SelfXPage) is mocked and must stay unused;
      - which chips are shown: only valid texts that find at least one solution; an unknown, empty, too long or marked-up text and a
        duplicate are left out; on a terminal server a chip without a solution there is left out; every chip of every language file
        finds a solution of the delivered catalogue;
      - the status head for OK, to do soon, error (can fix / look at it, one and many), unknown, no data yet, service not reachable
        and without a device status (neutral, no symbol, no recommendation); empty and broken status rows;
      - the search: name, short text and search words, case does not matter, an empty search shows the list, no hit shows nothing;
      - "Show more solutions": closed only the simple solutions, open both, the search always finds both, a solution with the same
        name and script is shown once, without more specific solutions no button;
      - the explanation in the row (What and Why of the text group, on a terminal server What_TerminalServer, without a valid group
        the explanation of the catalogue);
      - blocked repair: lock symbol and "Not possible right now: <reason>"; repair that opens the Settings app: symbol E8A7 and
        "opens the Settings"; an invalid page of the Settings app gets no button (Get-SelfXSettingsUri);
      - the new texts in en.xml and de.xml and in all 24 language files; the removed texts are gone.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-GuidedStart.ps1
.NOTES
    Name    : Test-GuidedStart.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.0
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (guided start page)
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'Branding.ps1')
. (Join-Path $sources 'Localization.ps1')
. (Join-Path $sources 'SelfXEnvironment.ps1')
. (Join-Path $sources 'SelfXLog.ps1')

$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    $script:assertions++
    if (-not $Condition) { throw "FAIL: $Message" }
}

# Every way of the window to start something is mocked: a chip must never reach one of them.
$script:starts = New-Object System.Collections.Generic.List[string]
function Run_Remediation { param($rowObj) $script:starts.Add('Run_Remediation') }
function Start-SelfXSystemAction { $script:starts.Add('Start-SelfXSystemAction') }
function Start-SelfXHiddenPowerShell { $script:starts.Add('Start-SelfXHiddenPowerShell') }
function Start-Process { $script:starts.Add('Start-Process') }
function Invoke-SelfXService { $script:starts.Add('Invoke-SelfXService') }
function Open-SelfXSettingsPage { $script:starts.Add('Open-SelfXSettingsPage') }
function Show-SelfXPage { param($Name) $script:starts.Add("Show-SelfXPage $Name") }
function Write-SelfXLog { param($Message, $Level) }

$gui = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'Self_X.ps1'), [ref]$null, [ref]$null)
function Get-FunctionText([string]$Name) {
    $node = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Name }, $true)
    if (-not $node) { throw "Function $Name not found" }
    return $node.Extent.Text
}
function Get-AssignedText([string]$Variable) {
    $node = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq $Variable -and $n.Right.Extent.Text.StartsWith("@'") }, $true)
    if (-not $node) { throw "Assignment $Variable not found" }
    return $node.Right.Expression.Value
}
foreach ($name in 'Get-SelfXActionInfo', 'Initialize-SelfXActionDetails', 'Test-SelfXActionMatch', 'Get-SelfXActionView', 'Get-SelfXProblemChips',
    'Set-SelfXSearchText', 'New-SelfXProblemChip', 'Update-SelfXChipState', 'Get-SelfXStatusHead') {
    . ([scriptblock]::Create((Get-FunctionText $name)))
}
$guiText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
$chipIds = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$Global:SelfX_ProblemChipIds' }, $true)
$Global:SelfX_ProblemChipIds = @(& ([scriptblock]::Create($chipIds.Right.Extent.Text)))
Assert-True (($Global:SelfX_ProblemChipIds -join ',') -eq 'Teams,Outlook,Internet,Printer,Slow,Storage') 'Problem chips: the fixed list of the code (six chips)'

$catalogXml = New-Object System.Xml.XmlDocument
$catalogXml.Load((Join-Path $sources 'Issues_List.xml'))
$Global:SelfX_CategoryGlyphs = @{}
function Get-TestActions([string]$Mode) {
    $quick = @(Get-SelfXLocalizedActions -Catalog $catalogXml -Section 'Quick_Solution')
    $detailed = @(Get-SelfXLocalizedActions -Catalog $catalogXml -Section 'Detailed_Solution')
    if ($Mode -eq 'TerminalServer') {
        $quick = @($quick | Where-Object { Test-SelfXShownInEnvironment 'TerminalServer' $_.TerminalServer })
        $detailed = @($detailed | Where-Object { Test-SelfXShownInEnvironment 'TerminalServer' $_.TerminalServer })
    }
    Initialize-SelfXActionDetails -Actions @($quick + $detailed) -Mode $Mode
    return [pscustomobject]@{ Quick = $quick; Detailed = $detailed; All = @($quick + $detailed) }
}

try {
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    $client = Get-TestActions 'Client'
    Assert-True ($client.Quick.Count -gt 5 -and $client.Detailed.Count -gt 5) 'Delivered catalogue: simple and more specific solutions'
    Assert-True (@($client.All | Where-Object { -not $_.Plain }).Count -eq 0) 'Every delivered action carries its text group (Plain)'

    # --- Problem chips only fill the search ------------------------------------------------------------------------------------
    $styles = Get-AssignedText '$Global:SelfX_StylesXaml'
    $Form = [Windows.Markup.XamlReader]::Parse("<Window xmlns=""http://schemas.microsoft.com/winfx/2006/xaml/presentation"" xmlns:x=""http://schemas.microsoft.com/winfx/2006/xaml""><Window.Resources>$styles</Window.Resources><StackPanel><TextBox Name=""FilterTextBox""/><WrapPanel Name=""ProblemChips""/></StackPanel></Window>")
    $dictionary = New-Object System.Windows.ResourceDictionary
    Set-SelfXThemeResources -Dictionary $dictionary -Colors (New-SelfXThemeColors -Theme Light -Accent ([System.Windows.Media.ColorConverter]::ConvertFromString('#D6336C')))
    $Form.Resources.MergedDictionaries.Add($dictionary)
    $FilterTextBox = $Form.FindName('FilterTextBox')
    $ProblemChips = $Form.FindName('ProblemChips')
    $chips = Get-SelfXProblemChips -Texts @($Global:SelfX_ProblemChipIds | ForEach-Object { [string](Get-SelfXString "Problem_Chip_$_") }) -Actions $client.All
    Assert-True ($chips.Count -eq 6) "English: all six chips find a solution ($($chips -join ', '))"
    foreach ($text in $chips) { [void]$ProblemChips.Children.Add((New-SelfXProblemChip -Text $text)) }
    $FilterTextBox.Text = 'something typed before'
    foreach ($chip in @($ProblemChips.Children)) {
        $script:starts.Clear()
        $chip.RaiseEvent((New-Object System.Windows.RoutedEventArgs ([System.Windows.Controls.Button]::ClickEvent)))
        Assert-True ($FilterTextBox.Text -ceq [string]$chip.Tag) "Chip '$($chip.Tag)' puts its text into the search"
        Assert-True ($script:starts.Count -eq 0) "Chip '$($chip.Tag)' starts nothing (called: $($script:starts -join ', '))"
        Assert-True ([System.Windows.Automation.AutomationProperties]::GetName($chip) -ceq [string]$chip.Tag) "Chip '$($chip.Tag)' has its text as the name for screen readers"
        Assert-True ($chip.Style -eq $Form.FindResource('ChipButton') -and $chip.MinHeight -ge 40) "Chip '$($chip.Tag)': style ChipButton, click area of at least 40 pixels"
        Assert-True ($chip.Focusable -and $chip.IsTabStop) "Chip '$($chip.Tag)' is reached with Tab"
        Update-SelfXChipState
        Assert-True ($chip.FontWeight -eq [System.Windows.FontWeights]::SemiBold) "Chip '$($chip.Tag)' looks selected while the search is its text (bold, not color alone)"
        Assert-True (@($ProblemChips.Children | Where-Object { $_.FontWeight -eq [System.Windows.FontWeights]::SemiBold }).Count -eq 1) 'Only one chip looks selected'
    }
    $FilterTextBox.Text = 'teams'
    Update-SelfXChipState
    Assert-True (@($ProblemChips.Children | Where-Object { $_.FontWeight -eq [System.Windows.FontWeights]::SemiBold }).Count -eq 0) 'Another search: no chip looks selected'
    # Static: the handler of a chip calls only Set-SelfXSearchText, which only sets the text of the search.
    $chipText = Get-FunctionText 'New-SelfXProblemChip'
    Assert-True ($chipText.Contains('$Chip.Add_Click({ Set-SelfXSearchText -Text ([string]$this.Tag) })')) 'Chip: the click calls only Set-SelfXSearchText'
    $setText = Get-FunctionText 'Set-SelfXSearchText'
    Assert-True ($setText -notmatch '(?i)Run_Remediation|Start-|Invoke-|Open-|Show-SelfX|Process|Uri') 'Set-SelfXSearchText starts and opens nothing'
    Assert-True ($guiText -match '<WrapPanel Name="ProblemChips" KeyboardNavigation\.DirectionalNavigation="Cycle"/>') 'Chips in a WrapPanel: the arrow keys move between them'

    # Which chips are shown (negative cases).
    $bad = Get-SelfXProblemChips -Texts @('', '   ', 'x', ('y' * 61), '<b>Teams</b>', "Teams`tx", 'Problem_Chip_Unknown', 'no match at all here', 'Teams will not start', 'TEAMS WILL NOT START') -Actions $client.All
    Assert-True (($bad -join '|') -eq 'Teams will not start') "Chips: empty, too short, too long, markup, control character, unknown text, no hit and a duplicate are left out ($($bad -join '|'))"
    Assert-True ((Get-SelfXProblemChips -Texts @('Teams will not start') -Actions @()).Count -eq 0) 'Chips: without any solution no chip'
    Assert-True ((Get-SelfXProblemChips -Texts @() -Actions $client.All).Count -eq 0) 'Chips: no texts, no chips'
    $server = Get-TestActions 'TerminalServer'
    $serverChips = Get-SelfXProblemChips -Texts @($Global:SelfX_ProblemChipIds | ForEach-Object { [string](Get-SelfXString "Problem_Chip_$_") }) -Actions $server.All
    Assert-True ($serverChips -notcontains (Get-SelfXString 'Problem_Chip_Internet')) 'Terminal server: "No internet" has no solution there and is left out'
    Assert-True ($serverChips -contains (Get-SelfXString 'Problem_Chip_Teams')) 'Terminal server: "Teams will not start" stays'
    foreach ($text in $serverChips) { Assert-True (@($server.All | Where-Object { Test-SelfXActionMatch -Action $_ -Search $text }).Count -gt 0) "Terminal server: chip '$text' finds a solution shown there" }

    # --- Search ----------------------------------------------------------------------------------------------------------------
    $connection = @($client.All | Where-Object Id -eq 'Q_Device_Connection')[0]
    Assert-True (Test-SelfXActionMatch -Action $connection -Search 'no internet') 'Search finds a search word (Keywords)'
    Assert-True (Test-SelfXActionMatch -Action $connection -Search 'CONNECTION ISSUES') 'Search finds the name, case does not matter'
    Assert-True (Test-SelfXActionMatch -Action $connection -Search '') 'Empty search matches'
    Assert-True (Test-SelfXActionMatch -Action $connection -Search '   ') 'Search of spaces matches like an empty search'
    Assert-True (-not (Test-SelfXActionMatch -Action $connection -Search 'zzz-no-such-text')) 'Search without a hit'
    $probe = [pscustomobject]@{ Name = 'Name'; ShortExplanation = 'A short text about printers'; Keywords = @() }
    Assert-True (Test-SelfXActionMatch -Action $probe -Search 'printers') 'Search finds the short text'
    Assert-True (-not (Test-SelfXActionMatch -Action ([pscustomobject]@{ Name = $null; ShortExplanation = $null; Keywords = $null }) -Search 'x')) 'Search: an action without texts does not match (no exception)'
    Assert-True ($guiText -match 'Name="FilterTextBox"[^>]*MaxLength="100"') 'Search text: at most 100 characters'

    # --- "Show more solutions" -------------------------------------------------------------------------------------------------
    $closed = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $false
    Assert-True (@($closed.Shown).Count -eq $client.Quick.Count) 'Closed: only the simple solutions'
    Assert-True (@($closed.Shown | Where-Object { $client.Detailed -contains $_ }).Count -eq 0) 'Closed: no more specific solution'
    Assert-True ($closed.ShowMore -and $closed.MoreCount -gt 0 -and -not $closed.Expanded) 'Closed: the button shows the number of further solutions'
    $twin = @($client.Detailed | Where-Object Id -eq 'D_Outlook_TeamsAddIn')
    Assert-True ($twin.Count -eq 1) 'Catalogue: D_Outlook_TeamsAddIn has the same name and script as Q_Outlook_TeamsAddIn'
    Assert-True ($closed.MoreCount -eq ($client.Detailed.Count - 1)) 'The more specific solution with the same name and script as a simple one is counted once'
    $open = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $true
    Assert-True (@($open.Shown).Count -eq ($client.Quick.Count + $closed.MoreCount) -and $open.ShowMore -and $open.Expanded) 'Open: simple and more specific solutions, the button stays ("Show fewer")'
    Assert-True (@($open.Shown | Where-Object { $_.Name -eq $twin[0].Name }).Count -eq 1) 'Open: a solution with the same name and script appears once'
    $search = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'Teams will not start' -Expanded $false
    Assert-True (@($search.Shown | Where-Object Id -eq 'D_Teams_DoesNotOpen').Count -eq 1 -and @($search.Shown | Where-Object Id -eq 'Q_Teams').Count -eq 1) 'Search while closed finds the simple and the more specific solution'
    Assert-True (-not $search.ShowMore -and $search.Searching) 'Search: no button "Show more solutions"'
    $none = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'zzz-no-such-text' -Expanded $true
    Assert-True (@($none.Shown).Count -eq 0 -and -not $none.ShowMore) 'Search without a hit: empty list'
    $onlyQuick = Get-SelfXActionView -Quick $client.Quick -Detailed @() -Search '' -Expanded $false
    Assert-True (-not $onlyQuick.ShowMore -and $onlyQuick.MoreCount -eq 0) 'Without more specific solutions: no button'
    $empty = Get-SelfXActionView -Quick @() -Detailed @($null) -Search '' -Expanded $false
    Assert-True (@($empty.Shown).Count -eq 0 -and -not $empty.ShowMore) 'No solutions at all (also $null in the list): empty list, no exception'
    $one = Get-SelfXActionView -Quick @($client.Quick[0]) -Detailed @() -Search '' -Expanded $false
    Assert-True ($one.Shown -is [array] -and @($one.Shown).Count -eq 1) 'One solution: the list stays a list (ItemsSource)'
    Assert-True ($guiText.Contains('$Global:SelfX_MoreOpen = ((Get-SelfXText "Default_Solution_Mode" "Simplified") -eq "Detailed")')) 'Default_Solution_Mode Detailed opens "Show more solutions" at the start'

    # --- Status head -----------------------------------------------------------------------------------------------------------
    function New-Card([string]$Status, [bool]$Fix = $true, [bool]$Block = $false) { [pscustomobject]@{ Status = $Status; HasFix = $Fix; HasBlock = $Block } }
    $cases = @(
        @{ Name = 'OK'; Cards = @((New-Card OK), (New-Card OK)); Kind = 'OK'; Text = (Get-SelfXString 'StatusHead_OK'); Glyph = 0xE73E; Bg = 'OkBg'; Action = $false },
        @{ Name = 'warning'; Cards = @((New-Card OK), (New-Card Pending)); Kind = 'Warning'; Text = (Get-SelfXString 'StatusHead_Soon_One' 1); Glyph = 0xE7BA; Bg = 'WarnBg'; Action = $true },
        @{ Name = 'warnings'; Cards = @((New-Card Pending), (New-Card Pending $false)); Kind = 'Warning'; Text = (Get-SelfXString 'StatusHead_Soon_Many' 2); Glyph = 0xE7BA; Bg = 'WarnBg'; Action = $true },
        @{ Name = 'error with a repair'; Cards = @((New-Card OK), (New-Card Error)); Kind = 'Error'; Text = (Get-SelfXString 'StatusHead_Fix_One' 1); Glyph = 0xEA39; Bg = 'ErrBg'; Action = $true },
        @{ Name = 'error and warning with repairs'; Cards = @((New-Card Error), (New-Card Pending)); Kind = 'Error'; Text = (Get-SelfXString 'StatusHead_Fix_Many' 2); Glyph = 0xEA39; Bg = 'ErrBg'; Action = $true },
        @{ Name = 'error without a repair'; Cards = @((New-Card Error $false)); Kind = 'Error'; Text = (Get-SelfXString 'StatusHead_Look_One' 1); Glyph = 0xEA39; Bg = 'ErrBg'; Action = $true },
        @{ Name = 'error with a blocked repair'; Cards = @((New-Card Error $true $true), (New-Card Error)); Kind = 'Error'; Text = (Get-SelfXString 'StatusHead_Look_Many' 2); Glyph = 0xEA39; Bg = 'ErrBg'; Action = $true },
        @{ Name = 'only unknown rows'; Cards = @((New-Card Unknown), (New-Card 'Garbage')); Kind = 'Unknown'; Text = (Get-SelfXString 'StatusHead_Unavailable'); Glyph = 0xE9CE; Bg = 'NeutralBg'; Action = $false },
        @{ Name = 'unknown status text next to OK'; Cards = @((New-Card OK), (New-Card '<Error>')); Kind = 'OK'; Text = (Get-SelfXString 'StatusHead_OK'); Glyph = 0xE73E; Bg = 'OkBg'; Action = $false })
    foreach ($case in $cases) {
        $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards $case.Cards
        Assert-True ("$($head.Kind)|$($head.Text)|$($head.Glyph)|$($head.Background)|$($head.Action)" -eq "$($case.Kind)|$($case.Text)|$($case.Glyph)|$($case.Bg)|$($case.Action)") "Status head, $($case.Name): $($head.Kind) '$($head.Text)'"
        Assert-True ($head.Text -and $head.Text -notmatch '^StatusHead_') "Status head, $($case.Name): the text exists in en.xml"
    }
    foreach ($cards in @(@(), $null, @($null))) {
        $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards $cards
        Assert-True ($head.Kind -eq 'Checking' -and -not $head.Action) 'Status head: no data yet (empty, $null): "I am checking", no recommendation'
    }
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -Cards @()
    Assert-True ($head.Kind -eq 'Unavailable' -and -not $head.Action -and $head.Glyph -eq 0xE9CE) 'Status head: service not reachable without data'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -Cards @((New-Card Error))
    Assert-True ($head.Kind -eq 'Error') 'Status head: cached rows count also when the last check failed'
    foreach ($cards in @(@((New-Card Error)), @())) {
        $head = Get-SelfXStatusHead -Shown $false -Unavailable $false -Cards $cards
        Assert-True ("$($head.Kind)|$($head.Glyph)|$($head.Background)|$($head.Action)" -eq 'Neutral|0|SurfaceAlt|False') 'Without a device status (terminal server): neutral sentence, no symbol, no color, no recommendation'
        Assert-True ($head.Text -eq (Get-SelfXString 'StatusHead_Neutral')) 'Without a device status: the neutral text'
    }
    $updateHead = Get-FunctionText 'Update-SelfXStatusHead'
    Assert-True ($updateHead.Contains("-Shown (`$Nav_Status.Visibility -eq 'Visible')") -and $updateHead -cnotmatch 'Invoke-SelfXService|Start-SelfXHealthJob|Start-SysInfoHealthCheck|Send-SelfX') 'Status head: data only from the status cards, no request of its own to the service'
    Assert-True ((Get-FunctionText 'Update-SelfXStatusView').Contains('Update-SelfXStatusHead -Cards $Cards')) 'Status head follows every update of the device status'
    Assert-True ($guiText.Contains('$StatusHead_Action.Add_Click({ Show-SelfXPage ''Status'' })')) 'The recommendation only opens the device status page'
    Assert-True ($guiText -match 'Name="StatusHead_Text"[^>]*LiveSetting="Polite"' -and $guiText.Contains('$SysInfo_Status, $StatusHead_Text)')) 'Status head is a live region'
    Assert-True ($guiText -match 'Name="StatusHead_Action" DockPanel\.Dock="Right" Style="\{StaticResource AccentButton\}"') 'The recommendation is a button in the accent'

    # --- Explanation in the row ------------------------------------------------------------------------------------------------
    $teams = @($client.All | Where-Object Id -eq 'Q_Teams')[0]
    Assert-True ($teams.InfoWhat -eq (Get-SelfXPlainText -Group 'Teams_ResetCache' -Field 'What') -and $teams.InfoWhy -eq (Get-SelfXPlainText -Group 'Teams_ResetCache' -Field 'Why')) 'Explanation: What and Why of the text group'
    Assert-True (-not $teams.InfoOpen) 'Explanation is closed at the start'
    $groups = @($catalogXml.SelectNodes('//Plain') | ForEach-Object { $_.InnerText.Trim() } | Sort-Object -Unique)
    $tsGroup = @($groups | Where-Object { Get-SelfXPlainText -Group $_ -Field 'What_TerminalServer' })[0]
    if ($tsGroup) {
        $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = $tsGroup; Explanation = 'x' }) -Mode 'TerminalServer'
        Assert-True ($info.What -eq (Get-SelfXPlainText -Group $tsGroup -Field 'What_TerminalServer')) 'Explanation on a terminal server: What_TerminalServer'
        $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = $tsGroup; Explanation = 'x' }) -Mode 'Client'
        Assert-True ($info.What -eq (Get-SelfXPlainText -Group $tsGroup -Field 'What')) 'Explanation on Windows 11: What'
    }
    foreach ($group in '', 'No_Such_Group', '../Teams', "Teams_ResetCache']|//x", ('a' * 61)) {
        $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = $group; Explanation = "Catalogue text`nsecond line" }) -Mode 'Client'
        Assert-True ($info.What -eq "Catalogue text`nsecond line" -and $info.Why -eq '') "Explanation without a valid group ('$group'): the explanation of the catalogue, no Why"
    }
    Assert-True ($guiText.Contains("'Info' { Switch-SelfXActionInfo -Row `$Row }") -and $guiText -notmatch 'See_Details|Run_Explanation_Text') 'Info opens the explanation in the row, no dialog'
    $templates = Get-AssignedText '$Global:SelfX_TemplatesXaml'
    Assert-True ($templates -match '<Button Name="InfoButton" Tag="Info" Style="\{StaticResource LinkButton\}"[^>]*AutomationProperties\.Name="\{DynamicResource Str_Info_Show\}"') 'Info button with text and a name for screen readers'
    Assert-True ($templates -match '(?s)Text="&#xE946;" FontSize="14" Foreground="\{DynamicResource InfoIcon\}"') 'Info glyph in InfoIcon'
    Assert-True ($templates -match '(?s)Binding="\{Binding InfoOpen\}" Value="True">\s*<Setter TargetName="InfoPanel" Property="Visibility" Value="Visible"/>\s*<Setter TargetName="InfoButtonText" Property="Text" Value="\{DynamicResource Str_Info_Hide\}"/>\s*<Setter TargetName="InfoButton" Property="AutomationProperties\.Name" Value="\{DynamicResource Str_Info_Hide\}"/>') 'Open explanation: panel visible, button says "Hide the explanation" (also for screen readers)'
    $switch = Get-FunctionText 'Switch-SelfXActionInfo'
    Assert-True ($switch.Contains("FindName('InfoButton', `$Container)") -and $switch.Contains('.Focus()')) 'After opening or closing the keyboard focus goes back to the button of the row'

    # --- Device status: blocked repair and Settings button ---------------------------------------------------------------------
    Assert-True ($templates -match '(?s)<DockPanel Name="FixBlockedNote" Visibility="Collapsed"[^>]*>\s*<TextBlock Style="\{StaticResource Glyph\}" Text="&#xE72E;"[^>]*/>\s*<TextBlock Text="\{Binding FixBlockedText\}"') 'Blocked repair: lock symbol and the reason as text'
    foreach ($reason in 'IndexBusy', 'OnBattery', 'LowDisk', 'Unavailable') {
        $line = Get-SelfXString 'Health_FixBlocked_Line' (Get-SelfXString "Health_FixBlocked_$reason")
        Assert-True ($line -eq ('Not possible right now: ' + (Get-SelfXString "Health_FixBlocked_$reason"))) "Blocked repair ($reason): 'Not possible right now: <reason>'"
    }
    Assert-True ($guiText.Contains('$Blocked_Text = Get-SelfXString ''Health_FixBlocked_Line'' $Blocked_Text')) 'Blocked repair: the reason is shown in the line "Not possible right now"'
    Assert-True ($guiText.Contains("ElseIf(`$SettingsPage) { `$Fix_Text = Get-SelfXString 'Health_Updates_Button'; `$Fix_Glyph = 0xE8A7 }")) 'Settings button: symbol E8A7 (opens outside SelfX)'
    Assert-True ($guiText.Contains('IsSettings = [bool]$SettingsPage;') -and $templates -match 'Binding="\{Binding IsSettings\}" Value="True"><Setter TargetName="FixHint" Property="Visibility" Value="Visible"/>') 'Settings button: second line "opens the Settings"'
    Assert-True ($templates -match '<Button Name="Fix" Tag="Fix" Style="\{StaticResource PrimaryButton\}"') 'Settings button: run color like every repair (PrimaryButton)'
    Assert-True ($templates -match 'Name="FixHint" Text="\{DynamicResource Str_Settings_Hint\}"' -and $guiText.Contains("@('Str_Settings_Hint', 'Health_Settings_Hint')")) 'Settings hint from the language file'
    Assert-True ((Get-SelfXString 'Health_Settings_Hint') -eq 'opens the Settings') 'Settings hint in en.xml'
    # Protection of the device status: only a page of the fixed list becomes a button; anything else is no page.
    Assert-True ([bool](Get-SelfXSettingsUri 'windowsupdate-action')) 'Settings: the page of the fixed list'
    foreach ($page in '', 'bogus', 'windowsupdate-action;x', '../windowsupdate', 'WINDOWSUPDATE-ACTION ', 'ms-settings:windowsupdate', $null) {
        Assert-True (-not (Get-SelfXSettingsUri $page)) "Settings: '$page' is not a page (no button, nothing opened)"
    }
    Assert-True ($guiText.Contains('$Settings_Uri = Get-SelfXSettingsUri "$($_.SettingsPage)"') -and $guiText.Contains('HasFix = [bool]($Remediation -or $SettingsPage)')) 'Settings: the card gets a button only with a page of the fixed list'

    # --- Removed parts and texts -----------------------------------------------------------------------------------------------
    foreach ($gone in 'Mode_Simple', 'Mode_Detailed', 'Btn_ViewHelp', 'Name="Categories"', 'Update-SelfXCategories', 'Get-SelfXCurrentActions', 'Solution_Mode_', 'View_Help_Tooltip', 'Issue_filter_Title_Text', 'Filter_All_Text', 'Run_explanation_Text', 'Warning_Click_Run_Explanation_Text') {
        Assert-True (-not $guiText.Contains($gone)) "Removed from the window: $gone"
    }
    $newKeys = @('Search_Label', 'Problem_Chips_Label') + @($Global:SelfX_ProblemChipIds | ForEach-Object { "Problem_Chip_$_" }) + @('StatusHead_OK', 'StatusHead_Fix_One', 'StatusHead_Fix_Many',
        'StatusHead_Look_One', 'StatusHead_Look_Many', 'StatusHead_Soon_One', 'StatusHead_Soon_Many', 'StatusHead_Checking', 'StatusHead_Unavailable', 'StatusHead_Neutral',
        'StatusHead_Action', 'More_Solutions_Show', 'More_Solutions_Hide', 'More_Solutions_Hint', 'Solution_Info_Hide', 'Health_FixBlocked_Line', 'Health_Settings_Hint')
    $withCount = 'StatusHead_Fix_One', 'StatusHead_Fix_Many', 'StatusHead_Look_One', 'StatusHead_Look_Many', 'StatusHead_Soon_One', 'StatusHead_Soon_Many', 'More_Solutions_Show', 'Health_FixBlocked_Line'
    $oldKeys = 'Solution_Mode_Simple', 'Solution_Mode_Detailed', 'Solution_Mode_Info_Title', 'Solution_Mode_Info_Text', 'View_Help_Tooltip', 'Issue_filter_Title_Text', 'Filter_All_Text', 'Run_explanation_Text', 'Warning_Click_Run_Explanation_Text'
    $files = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
    Assert-True ($files.Count -eq 24) 'Language files: 24'
    foreach ($file in $files) {
        $doc = New-Object System.Xml.XmlDocument
        $doc.Load($file.FullName)
        foreach ($key in $newKeys) {
            $node = $doc.SelectSingleNode("/SelfX_Language/UI/$key")
            Assert-True ($null -ne $node -and -not [string]::IsNullOrWhiteSpace($node.InnerText)) "$($file.Name) has $key"
            $value = $node.InnerText
            Assert-True ($value.IndexOfAny([char[]]@('<', '>')) -lt 0) "$($file.Name): $key has no markup"
            if ($withCount -contains $key) { Assert-True ($value.Contains('{0}') -and -not $value.Contains('{1}')) "$($file.Name): $key has the placeholder {0}" }
            else { Assert-True (-not $value.Contains('{')) "$($file.Name): $key has no placeholder" }
        }
        foreach ($key in $oldKeys) { Assert-True ($null -eq $doc.SelectSingleNode("/SelfX_Language/UI/$key")) "$($file.Name): $key removed" }
        # Every chip of the language finds a solution of the delivered catalogue in that language.
        $culture = $doc.DocumentElement.GetAttribute('Culture')
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $culture)
        $actions = Get-TestActions 'Client'
        $texts = @($Global:SelfX_ProblemChipIds | ForEach-Object { [string](Get-SelfXString "Problem_Chip_$_") })
        $found = Get-SelfXProblemChips -Texts $texts -Actions $actions.All
        Assert-True ($found.Count -eq $texts.Count) "$($file.Name): every chip finds a solution (missing: $(@($texts | Where-Object { $found -notcontains $_ }) -join ', '))"
    }
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'de')
    Assert-True ((Get-SelfXString 'Search_Label') -eq 'Was funktioniert nicht?' -and (Get-SelfXString 'StatusHead_OK') -eq 'Dein Gerät ist in Ordnung.' -and (Get-SelfXString 'StatusHead_Fix_Many' 2) -eq 'Ich habe 2 Dinge gefunden, die ich beheben kann.') 'German texts in Du form'
}
finally {
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
}

Write-Output "PASS: $script:assertions assertions."
