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
      - the search for any word (F7): when no solution fits all words, the solutions that fit at least one word are listed, those with the most
        matching words first (the order of the lists among equals); with one word, with no hit at all and with an empty search nothing changes;
        the hint says so (with "Clear the search", no "Help and support"); the search text is never logged, nothing is started;      - "Show more solutions": closed only the simple solutions, open both, the search always finds both, a solution with the same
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
    Version : 3.1.3
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (guided start page)
    3.1.0    2026-11-30  fubu2k               Review: search words as a flat list, duplicates with their search words (also within the more specific
                                              solutions), search with several words, hint without a hit and pointer to the device status, status head
                                              (Settings button, unknown rows, service not reachable, place of the recommendation), chip state for
                                              screen readers, focus ring while scrolling, further lines of the explanation, search words and chips
                                              in all 24 language files
    3.1.0    2026-11-30  fubu2k               Guided run (26c-3): a chip closes an open confirmation (Close-SelfXConfirm mocked)
    3.1.1    2026-12-02  fubu2k               A7 review: loads Get-SelfXActionAutomationNames (Initialize-SelfXActionDetails names the buttons of a row);
                                              the info button is named by its solution (InfoShowName, InfoHideName)
    3.1.2    2026-12-03  fubu2k               B36: the glyph of the info button takes its size from the type ramp (IconSmall)
    3.1.3    2026-12-06  fubu2k               F7: search for any word when no solution fits all words (Get-SelfXActionView Partial, order by the number
                                              of matching words, Get-SelfXActionWordHits), the hint (Get-SelfXSearchHint Partial) and the new text
                                              Search_Partial_Text in all 24 language files; negative cases (one word, no hit, empty search)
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
# A chip closes an open confirmation of the guided run (step 26c-3); this starts nothing, it is only counted.
$script:closed = 0
function Close-SelfXConfirm { param($Reason) if ($Reason -eq 'Lose') { $script:closed++ } }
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
foreach ($name in 'Get-SelfXActionInfo', 'Get-SelfXActionAutomationNames', 'Initialize-SelfXActionDetails', 'Get-SelfXSearchWords', 'Test-SelfXActionMatch', 'Get-SelfXActionWordHits', 'Get-SelfXActionView', 'Get-SelfXProblemChips',
    'Set-SelfXSearchText', 'New-SelfXProblemChip', 'Update-SelfXChipState', 'Get-SelfXStatusHead', 'Get-SelfXFixSearchRows', 'Get-SelfXSearchHint',
    'Get-SelfXStatusHeadLayout', 'Get-SelfXFocusViewRect', 'Get-SelfXStatusFreshness', 'Get-SelfXStatusBadge', 'Get-SelfXStatusBannerTitle') {
    . ([scriptblock]::Create((Get-FunctionText $name)))
}
$guiText = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
$chipIds = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$Global:SelfX_ProblemChipIds' }, $true)
$Global:SelfX_ProblemChipIds = @(& ([scriptblock]::Create($chipIds.Right.Extent.Text)))
Assert-True (($Global:SelfX_ProblemChipIds -join ',') -eq 'Teams,Outlook,Internet,Printer,Slow,Storage') 'Problem chips: the fixed list of the code (six chips)'
$fixIds = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$Global:SelfX_FixSearchIds' }, $true)
$Global:SelfX_FixSearchIds = @(& ([scriptblock]::Create($fixIds.Right.Extent.Text)))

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
        $closedBefore = $script:closed
        $chip.RaiseEvent((New-Object System.Windows.RoutedEventArgs ([System.Windows.Controls.Button]::ClickEvent)))
        Assert-True ($script:closed -eq $closedBefore + 1) "Chip '$($chip.Tag)' closes an open confirmation (also when the search has its text)"
        Assert-True ($FilterTextBox.Text -ceq [string]$chip.Tag) "Chip '$($chip.Tag)' puts its text into the search"
        Assert-True ($script:starts.Count -eq 0) "Chip '$($chip.Tag)' starts nothing (called: $($script:starts -join ', '))"
        Assert-True ([System.Windows.Automation.AutomationProperties]::GetName($chip) -ceq [string]$chip.Tag) "Chip '$($chip.Tag)' has its text as the name for screen readers"
        Assert-True ($chip.Style -eq $Form.FindResource('ChipButton') -and $chip.MinHeight -ge 40) "Chip '$($chip.Tag)': style ChipButton, click area of at least 40 pixels"
        Assert-True ($chip.Focusable -and $chip.IsTabStop) "Chip '$($chip.Tag)' is reached with Tab"
        Update-SelfXChipState
        Assert-True ($chip.FontWeight -eq [System.Windows.FontWeights]::SemiBold) "Chip '$($chip.Tag)' looks selected while the search is its text (bold, not color alone)"
        Assert-True ([System.Windows.Automation.AutomationProperties]::GetItemStatus($chip) -ceq (Get-SelfXString 'Problem_Chip_Selected')) "Chip '$($chip.Tag)': screen readers hear 'selected'"
        Assert-True ($chip.FocusVisualStyle -eq $Form.FindResource('SelfXFocusPill')) "Chip '$($chip.Tag)': round focus ring"
        Assert-True (@($ProblemChips.Children | Where-Object { $_.FontWeight -eq [System.Windows.FontWeights]::SemiBold }).Count -eq 1) 'Only one chip looks selected'
    }
    $FilterTextBox.Text = 'teams'
    Update-SelfXChipState
    Assert-True (@($ProblemChips.Children | Where-Object { $_.FontWeight -eq [System.Windows.FontWeights]::SemiBold }).Count -eq 0) 'Another search: no chip looks selected'
    Assert-True (@($ProblemChips.Children | Where-Object { [System.Windows.Automation.AutomationProperties]::GetItemStatus($_) }).Count -eq 0) 'Another search: no chip is "selected" for screen readers'
    Assert-True ($styles -match '(?s)x:Key="SelfXFocusPill".*?RadiusPillFocus.*?FocusOuter.*?RadiusPill.*?FocusInner') 'Round focus ring with the two colors of SelfX'
    # Static: the handler of a chip calls only Set-SelfXSearchText, which only sets the text of the search.
    $chipText = Get-FunctionText 'New-SelfXProblemChip'
    Assert-True ($chipText.Contains('$Chip.Add_Click({ Close-SelfXConfirm -Reason Lose; Set-SelfXSearchText -Text ([string]$this.Tag) })')) 'Chip: the click closes an open confirmation and calls only Set-SelfXSearchText'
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
    # Search words are a flat list of texts (one element per word, never one text of all words).
    $teamsAction = @($client.All | Where-Object Id -eq 'Q_Teams')[0]
    Assert-True ($teamsAction.Keywords.Count -gt 1 -and @($teamsAction.Keywords | Where-Object { $_ -isnot [string] }).Count -eq 0) "Keywords: a flat list of texts ($($teamsAction.Keywords.Count))"
    Assert-True (@($client.All | Where-Object { @($_.Keywords | Where-Object { $_ -isnot [string] }).Count }).Count -eq 0) 'Keywords: no nested list in any action'
    # Several words: each word in the name, the short text or a search word; the words may stand in different fields.
    $multi = [pscustomobject]@{ Name = 'Teams camera'; ShortExplanation = 'The picture is frozen'; Keywords = [string[]]@('no sound', 'video black') }
    Assert-True (Test-SelfXActionMatch -Action $multi -Search 'teams sound') 'Two words in different fields (name and search word)'
    Assert-True (Test-SelfXActionMatch -Action $multi -Search 'sound TEAMS') 'Two words in the other order'
    Assert-True (Test-SelfXActionMatch -Action $multi -Search 'frozen   black') 'Words in short text and search word, several spaces between them'
    Assert-True (-not (Test-SelfXActionMatch -Action $multi -Search 'teams printer')) 'One word without a hit: no hit'
    Assert-True ((@(Get-SelfXSearchWords -Search ' a  b c ')).Count -eq 3 -and (@(Get-SelfXSearchWords -Search '   ')).Count -eq 0) 'Words of a search: split at spaces; only spaces = no words'
    $nine = 'teams sound frozen black camera picture video teams nomatch'
    Assert-True ((@(Get-SelfXSearchWords -Search $nine)).Count -eq 8 -and (Test-SelfXActionMatch -Action $multi -Search $nine)) 'More than 8 words: the rest is ignored'
    $long = ('teams ' * 40).Trim()
    Assert-True ((Test-SelfXActionMatch -Action $multi -Search $long) -and (@(Get-SelfXSearchWords -Search $long)).Count -eq 8) 'A very long text: at most 8 words, no exception'
    Assert-True (Test-SelfXActionMatch -Action @($client.All | Where-Object Id -eq 'D_Teams_SoundCuts')[0] -Search 'teams sound') 'Delivered catalogue: "teams sound" finds the solution for Teams sound'

    # --- "Show more solutions" -------------------------------------------------------------------------------------------------
    $closed = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $false
    Assert-True (@($closed.Shown).Count -eq $client.Quick.Count) 'Closed: only the simple solutions'
    Assert-True (@($closed.Shown | Where-Object { $client.Detailed -contains $_ }).Count -eq 0) 'Closed: no more specific solution'
    Assert-True ($closed.ShowMore -and $closed.MoreCount -gt 0 -and -not $closed.Expanded) 'Closed: the button shows the number of further solutions'
    $twin = @($client.Detailed | Where-Object Id -eq 'D_Outlook_TeamsAddIn')
    Assert-True ($twin.Count -eq 1) 'Catalogue: D_Outlook_TeamsAddIn has the same name and script as Q_Outlook_TeamsAddIn'
    $keys = @($client.Detailed | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
    $quickKeys = @($client.Quick | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
    $uniqueMore = @($keys | Where-Object { $quickKeys -notcontains $_ } | Select-Object -Unique).Count
    Assert-True ($closed.MoreCount -eq $uniqueMore -and $uniqueMore -lt ($client.Detailed.Count - 1)) "Duplicates are counted once, also within the more specific solutions ($($closed.MoreCount))"
    $pair = @($client.Detailed | Where-Object { $_.Id -in 'D_OneDrive_TeamsSync', 'D_Teams_OneDriveSync' })
    Assert-True ($pair.Count -eq 2 -and $pair[0].Name -eq $pair[1].Name -and $pair[0].Script -eq $pair[1].Script) 'Catalogue: D_OneDrive_TeamsSync and D_Teams_OneDriveSync have the same name and script'
    $open = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $true
    Assert-True (@($open.Shown).Count -eq ($client.Quick.Count + $closed.MoreCount) -and $open.ShowMore -and $open.Expanded) 'Open: simple and more specific solutions, the button stays ("Show fewer")'
    Assert-True (@($open.Shown | Where-Object { $_.Name -eq $twin[0].Name }).Count -eq 1) 'Open: a solution with the same name and script appears once'
    $shownKeys = @($open.Shown | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
    Assert-True ($shownKeys.Count -eq @($shownKeys | Select-Object -Unique).Count) 'Open: every name and script at most once'
    # The duplicate that is left out gives its search words to the one that is shown.
    $fresh = Get-TestActions 'Client'
    $qAddIn = @($fresh.Quick | Where-Object Id -eq 'Q_Outlook_TeamsAddIn')[0]
    $dAddIn = @($fresh.Detailed | Where-Object Id -eq 'D_Outlook_TeamsAddIn')[0]
    $onlyTwin = @($dAddIn.Keywords | Where-Object { $qAddIn.Keywords -notcontains $_ -and -not (Test-SelfXActionMatch -Action $qAddIn -Search $_) })
    Assert-True ($onlyTwin.Count -gt 0) "D_Outlook_TeamsAddIn has search words of its own ($($onlyTwin.Count))"
    $found = Get-SelfXActionView -Quick $fresh.Quick -Detailed $fresh.Detailed -Search $onlyTwin[0] -Expanded $false
    Assert-True (@($found.Shown | Where-Object Id -eq 'Q_Outlook_TeamsAddIn').Count -eq 1 -and @($found.Shown | Where-Object Id -eq 'D_Outlook_TeamsAddIn').Count -eq 0) "A search word only of the duplicate ('$($onlyTwin[0])') finds the solution that is shown"
    $before = $qAddIn.Keywords.Count
    [void](Get-SelfXActionView -Quick $fresh.Quick -Detailed $fresh.Detailed -Search '' -Expanded $true)
    Assert-True ($qAddIn.Keywords.Count -eq $before -and $qAddIn.Keywords.Count -eq @($qAddIn.Keywords | Select-Object -Unique).Count) 'The search words are merged once, without duplicates (also when the view is built again)'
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
    # --- Search for any word (F7) ----------------------------------------------------------------------------------------------
    # Delivered catalogue: no solution fits both words of "outlook slow", so the list shows the solutions that fit one of them.
    Assert-True (@($client.All | Where-Object { Test-SelfXActionMatch -Action $_ -Search 'outlook slow' }).Count -eq 0) 'Catalogue: no solution fits both words of "outlook slow"'
    $any = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'outlook slow' -Expanded $false
    Assert-True ($any.Partial -and $any.Searching -and -not $any.ShowMore -and @($any.Shown).Count -gt 1) "Search 'outlook slow': a list for one of the words, marked Partial, no button 'Show more solutions' ($(@($any.Shown).Count))"
    Assert-True (@($any.Shown | Where-Object Id -eq 'Q_Outlook').Count -eq 1 -and @($any.Shown | Where-Object Id -eq 'Q_Device_Slow').Count -eq 1) '"outlook slow": the solutions for Outlook and for a slow device are listed'
    Assert-True (@($any.Shown | Where-Object { (Get-SelfXActionWordHits -Action $_ -Search 'outlook slow') -lt 1 }).Count -eq 0) '"outlook slow": every listed solution fits at least one word'
    Assert-True (@($any.Shown | Where-Object { $client.All -notcontains $_ }).Count -eq 0) '"outlook slow": only solutions of the catalogue of this device'
    $anyKeys = @($any.Shown | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
    Assert-True ($anyKeys.Count -eq @($anyKeys | Select-Object -Unique).Count) '"outlook slow": every name and script at most once'
    $serverAny = Get-SelfXActionView -Quick $server.Quick -Detailed $server.Detailed -Search 'outlook slow' -Expanded $false
    Assert-True (@($serverAny.Shown | Where-Object { $server.All -notcontains $_ }).Count -eq 0 -and ($serverAny.Partial -eq [bool]@($serverAny.Shown).Count)) 'Terminal server: the list for any word holds only solutions that are shown there'

    # The solutions with the most matching words come first; among equals the order of the lists (simple before more specific) stays.
    $makeAction = { param($Id, $Name, $Short, $Words) [pscustomobject]@{ Id = $Id; Name = $Name; Script = "$Id.ps1"; ShortExplanation = $Short; Keywords = [string[]]$Words } }
    $x = & $makeAction 'X' 'Teams camera' 'The picture is frozen' @('no sound')
    $y = & $makeAction 'Y' 'Printer' '' @()
    $z = & $makeAction 'Z' 'Teams chat' '' @()
    $w = & $makeAction 'W' 'Something else' '' @('other')
    $order = Get-SelfXActionView -Quick @($y, $z) -Detailed @($x, $w) -Search 'teams printer sound' -Expanded $false
    Assert-True ($order.Partial -and (@($order.Shown | ForEach-Object Id) -join ',') -eq 'X,Y,Z') "Order: two matching words first, then one word in the order of the lists, none left out ($(@($order.Shown | ForEach-Object Id) -join ','))"
    $order = Get-SelfXActionView -Quick @($z, $y) -Detailed @($x, $w) -Search 'teams printer sound' -Expanded $true
    Assert-True ((@($order.Shown | ForEach-Object Id) -join ',') -eq 'X,Z,Y') "Order: equals keep the order of the lists, also when the more specific list is open ($(@($order.Shown | ForEach-Object Id) -join ','))"
    $v = & $makeAction 'V' 'Teams printer' '' @('sound')
    $full = Get-SelfXActionView -Quick @($y, $z) -Detailed @($x, $v) -Search 'teams printer sound' -Expanded $false
    Assert-True (-not $full.Partial -and (@($full.Shown | ForEach-Object Id) -join ',') -eq 'V') 'A solution that fits all words: only that one, no search for any word'
    $dupe = [pscustomobject]@{ Id = 'Y2'; Name = 'Printer'; Script = 'Y.ps1'; ShortExplanation = ''; Keywords = [string[]]@('sound') }
    $twin = Get-SelfXActionView -Quick @($y) -Detailed @($dupe) -Search 'printer sound zzz-no-such-text' -Expanded $false
    Assert-True ($twin.Partial -and @($twin.Shown).Count -eq 1 -and $twin.Shown[0].Id -eq 'Y') 'The same name and script is listed once, with the words of both'
    $listOne = Get-SelfXActionView -Quick @($y) -Detailed @() -Search 'printer zzz-no-such-text' -Expanded $false
    Assert-True ($listOne.Partial -and $listOne.Shown -is [array] -and @($listOne.Shown).Count -eq 1) 'One solution for any word: the list stays a list (ItemsSource)'

    # Nothing changes: one word, no hit at all, a hit for all words, an empty search.
    $oneWord = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'zzz-no-such-text' -Expanded $false
    Assert-True (-not $oneWord.Partial -and @($oneWord.Shown).Count -eq 0 -and $oneWord.Searching) 'One word without a hit: nothing found, not Partial'
    foreach ($text in 'zzz-no-such-text yyy-no-such-text', 'zzz-no-such-text zzz-no-such-text', ('zzz-no-such-text ' * 12).Trim()) {
        $noHit = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search $text -Expanded $true
        Assert-True (-not $noHit.Partial -and @($noHit.Shown).Count -eq 0 -and -not $noHit.ShowMore) "Several words without any hit, also with the OR search: nothing found, not Partial ('$($text.Substring(0, [Math]::Min(20, $text.Length)))')"
    }
    $andHit = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'Teams will not start' -Expanded $false
    $andExpected = @(@($client.Quick + $client.Detailed) | Where-Object { Test-SelfXActionMatch -Action $_ -Search 'Teams will not start' })
    Assert-True (-not $andHit.Partial -and @($andHit.Shown).Count -gt 0 -and @($andHit.Shown | Where-Object { $andExpected -notcontains $_ }).Count -eq 0) 'A search that finds solutions for all words: not Partial, only those'
    foreach ($text in '', '   ', $null) {
        $emptySearch = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search $text -Expanded $false
        Assert-True (-not $emptySearch.Partial -and -not $emptySearch.Searching -and $emptySearch.ShowMore) 'Empty search: the normal list, not Partial'
    }
    Assert-True ((Get-SelfXActionView -Quick @($y) -Detailed @($null) -Search 'printer zzz-no-such-text' -Expanded $false).Partial) 'A $null in the list of solutions: no exception'

    # Number of matching words.
    Assert-True ((Get-SelfXActionWordHits -Action $x -Search 'teams sound frozen') -eq 3 -and (Get-SelfXActionWordHits -Action $x -Search 'TEAMS teams Teams') -eq 1) 'Hits: one per different word, case does not matter, the same word twice counts once'
    Assert-True ((Get-SelfXActionWordHits -Action $x -Search 'printer') -eq 0 -and (Get-SelfXActionWordHits -Action $x -Search '') -eq 0 -and (Get-SelfXActionWordHits -Action $x -Search '   ') -eq 0) 'Hits: no word, no hit'
    Assert-True ((Get-SelfXActionWordHits -Action ([pscustomobject]@{ Name = $null; ShortExplanation = $null; Keywords = $null }) -Search 'x y') -eq 0) 'Hits: an action without texts has none (no exception)'
    Assert-True ((Get-SelfXActionWordHits -Action $multi -Search 'teams sound frozen black camera picture video teams nomatch') -eq 7) 'Hits: at most the first 8 words of the search count'
    Assert-True ((Get-SelfXActionWordHits -Action $multi -Search ('teams ' * 40)) -eq 1) 'Hits: a very long text, no exception'

    # The search for any word only reads and sorts: nothing is started, nothing is logged, and nothing is passed on.
    foreach ($name in 'Get-SelfXActionView', 'Get-SelfXActionWordHits') {
        Assert-True ((Get-FunctionText $name) -notmatch '(?i)Run_Remediation|Start-|Invoke-|Open-|Show-SelfX|Write-SelfXLog|Process|Uri') "$name starts, opens and logs nothing"
    }
    Assert-True ($guiText.Contains('Update-SelfXSearchHintPanel -ShownCount $ShownCount -Partial ([bool]$View.Partial)') -and (Get-FunctionText 'Update-SelfXSearchHintPanel').Contains("Get-SelfXString 'Search_Partial_Text'")) 'Window: the view hands Partial to the hint; the hint shows Search_Partial_Text'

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
        @{ Name = 'unknown status text next to OK'; Cards = @((New-Card OK), (New-Card '<Error>')); Kind = 'Partial'; Text = (Get-SelfXString 'StatusHead_Partial_One' 1); Glyph = 0xE9CE; Bg = 'NeutralBg'; Action = $false },
        @{ Name = 'OK and two unknown rows'; Cards = @((New-Card OK), (New-Card Unknown), (New-Card Unknown)); Kind = 'Partial'; Text = (Get-SelfXString 'StatusHead_Partial_Many' 2); Glyph = 0xE9CE; Bg = 'NeutralBg'; Action = $false },
        @{ Name = 'lower case status'; Cards = @((New-Card OK), (New-Card error)); Kind = 'Partial'; Text = (Get-SelfXString 'StatusHead_Partial_One' 1); Glyph = 0xE9CE; Bg = 'NeutralBg'; Action = $false },
        @{ Name = 'error with only a Settings button'; Cards = @([pscustomobject]@{ Status = 'Error'; HasFix = $true; HasBlock = $false; IsSettings = $true }); Kind = 'Error'; Text = (Get-SelfXString 'StatusHead_Look_One' 1); Glyph = 0xEA39; Bg = 'ErrBg'; Action = $true })
    foreach ($case in $cases) {
        $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards $case.Cards
        Assert-True ("$($head.Kind)|$($head.Text)|$($head.Glyph)|$($head.Background)|$($head.Action)" -eq "$($case.Kind)|$($case.Text)|$($case.Glyph)|$($case.Bg)|$($case.Action)") "Status head, $($case.Name): $($head.Kind) '$($head.Text)'"
        Assert-True ($head.Text -and $head.Text -notmatch '^StatusHead_') "Status head, $($case.Name): the text exists in en.xml"
    }
    foreach ($cards in @(@(), $null, @($null))) {
        $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards $cards
        Assert-True ($head.Kind -eq 'Checking' -and -not $head.Action) 'Status head: no data yet (empty, $null): "I am checking", no recommendation'
    }
    # B52: the service does not answer. The sentence says so (like the tray), without a recommendation, also when old rows exist.
    $down = Get-SelfXString 'StatusHead_ServiceDown'
    Assert-True ($down -and $down -notmatch '^StatusHead_') 'Status head: the text "the device status cannot be read now" exists in en.xml'
    foreach ($cards in @(@(), @((New-Card Error)), @((New-Card Pending), (New-Card OK)), @((New-Card OK)), @((New-Card Unknown)))) {
        $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -ServiceDown $true -Cards $cards
        Assert-True ($head.Kind -eq 'ServiceDown' -and $head.Text -eq $down -and -not $head.Action -and $head.Glyph -eq 0xE9CE -and $head.Background -eq 'NeutralBg') "Status head: service not reachable ($(@($cards).Count) old rows): the sentence of the tray, no 'look now', no old state"
    }
    $head = Get-SelfXStatusHead -Shown $false -Unavailable $true -ServiceDown $true -Cards @((New-Card Error))
    Assert-True ($head.Kind -eq 'Neutral' -and -not $head.Action) 'Status head: without a device status the neutral text stays, also when the service is down'
    # B52-R: a check that failed while the service answers (Unavailable, no ServiceDown) only changes the recommendation, as before B52.
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -ServiceDown $false -Cards @()
    Assert-True ($head.Kind -eq 'Unavailable' -and $head.Text -eq (Get-SelfXString 'StatusHead_Unavailable') -and -not $head.Action -and $head.Glyph -eq 0xE9CE) 'Status head: a failed check, service answers, no rows: "I cannot read the state of your device right now"'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -ServiceDown $false -Cards @((New-Card Error))
    Assert-True ($head.Kind -eq 'Error' -and $head.Text -eq (Get-SelfXString 'StatusHead_Look_One' 1) -and $head.Action) 'Status head: a failed check, service answers, old rows: "... that you should look at", not "I can fix", not the service-down sentence'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $true -ServiceDown $false -Cards @((New-Card Pending), (New-Card OK))
    Assert-True ($head.Kind -eq 'Warning' -and $head.Action -and $head.Text -ne $down) 'Status head: a failed check, service answers, old warning: the warning sentence stays'
    # An old state is never shown as current without a time: with AsOf the sentence starts with the time, the state stays.
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards @((New-Card Error)) -AsOf '10:15'
    Assert-True ($head.Kind -eq 'Error' -and $head.Text -eq (Get-SelfXString 'StatusHead_AsOf' '10:15' (Get-SelfXString 'StatusHead_Fix_One' 1)) -and $head.Text.Contains('10:15') -and $head.Action) 'Status head: old data with a time: "As of 10:15: ...", state and recommendation stay'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards @((New-Card OK)) -AsOf '10:15'
    Assert-True ($head.Kind -eq 'OK' -and $head.Text.Contains('10:15')) 'Status head: old "all fine" also carries the time'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards @((New-Card OK)) -AsOf ''
    Assert-True ($head.Text -eq (Get-SelfXString 'StatusHead_OK')) 'Status head: current data has no time prefix'
    $head = Get-SelfXStatusHead -Shown $true -Unavailable $false -Cards @() -AsOf '10:15'
    Assert-True ($head.Kind -eq 'Checking' -and -not $head.Text.Contains('10:15')) 'Status head: no rows, no time prefix'

    # --- Freshness of the device status: service there / gone / back, data new / old (pure function, fixed clock) ---------------
    $now = [datetime]::new(2026, 12, 3, 12, 0, 0, [DateTimeKind]::Utc)
    function Get-Fresh([bool]$Down, $Age, [int]$Interval = 15, [string]$State = 'Active') {
        $at = $(If($null -eq $Age) { $null } Else { $now.AddMinutes(-$Age) })
        return (Get-SelfXStatusFreshness -Unavailable $Down -ServiceUp (-not $Down) -CollectedAt $at -IntervalMinutes $Interval -State $State -Now $now)
    }
    Assert-True ((Get-Fresh $false 2) -ceq 'Current') 'Freshness: service answers, data 2 min old: current'
    Assert-True ((Get-Fresh $true 2) -ceq 'Down') 'Freshness: service does not answer, data only 2 min old: down'
    Assert-True ((Get-Fresh $true $null) -ceq 'Down') 'Freshness: service does not answer, no data: down'
    Assert-True ((Get-Fresh $true 600) -ceq 'Down') 'Freshness: service does not answer, old data: down (not "stale")'
    Assert-True ((Get-Fresh $false 1) -ceq 'Current') 'Freshness: service is back and the data is new: the real state counts again'
    Assert-True ((Get-Fresh $false 45) -ceq 'Current' -and (Get-Fresh $false 46) -ceq 'Stale') 'Freshness: interval 15 = three intervals (45 min) are current, older is stale'
    Assert-True ((Get-Fresh $false 30 5) -ceq 'Current' -and (Get-Fresh $false 31 5) -ceq 'Stale') 'Freshness: interval 5: at least 30 min stay current'
    Assert-True ((Get-Fresh $false 61 15 'Battery') -ceq 'Stale' -and (Get-Fresh $false 59 15 'Battery') -ceq 'Current') 'Freshness: background paused (battery): 60 min'
    Assert-True ((Get-Fresh $false 61 0 'Disabled') -ceq 'Stale' -and (Get-Fresh $false 59 0 'Disabled') -ceq 'Current') 'Freshness: no interval: 60 min'
    Assert-True ((Get-Fresh $false -5) -ceq 'Current') 'Freshness: a time in the future (clock difference) is current'
    Assert-True ((Get-SelfXStatusFreshness -Unavailable $false -CollectedAt $null -IntervalMinutes 15 -State 'Active' -Now $now) -ceq 'Current') 'Freshness: no time at all is not stale (the rows come only with a time)'
    Assert-True ((Get-SelfXStatusFreshness -Unavailable $false -CollectedAt 'garbage' -IntervalMinutes 15 -State 'Active' -Now $now) -ceq 'Current') 'Freshness: an unreadable time is not stale and throws nothing'
    $localTime = [datetime]::SpecifyKind($now.AddMinutes(-90).ToLocalTime(), [DateTimeKind]::Local)
    Assert-True ((Get-SelfXStatusFreshness -Unavailable $false -CollectedAt $localTime -IntervalMinutes 15 -State 'Active' -Now $now) -ceq 'Stale') 'Freshness: a local time is converted before the comparison'
    # B52-R: 'Down' only when the service really does not answer (Unavailable and not ServiceUp). Unavailable alone (a failed
    # check, BUSY, ERROR, TIMEOUT while the service answers) is not 'Down'; an unknown reachability counts as not reachable.
    foreach ($case in @(
        @{ Name = 'Unavailable, service answers'; Unavailable = $true; ServiceUp = $true; Expect = 'Current' },
        @{ Name = 'Unavailable, service does not answer'; Unavailable = $true; ServiceUp = $false; Expect = 'Down' },
        @{ Name = 'Unavailable, reachability unknown ($null)'; Unavailable = $true; ServiceUp = $null; Expect = 'Down' },
        @{ Name = 'Unavailable, reachability not a Boolean'; Unavailable = $true; ServiceUp = 'yes'; Expect = 'Down' },
        @{ Name = 'not Unavailable, service answers'; Unavailable = $false; ServiceUp = $true; Expect = 'Current' },
        @{ Name = 'not Unavailable, service does not answer (PING lags)'; Unavailable = $false; ServiceUp = $false; Expect = 'Current' },
        @{ Name = 'not Unavailable, reachability unknown ($null)'; Unavailable = $false; ServiceUp = $null; Expect = 'Current' })) {
        $got = Get-SelfXStatusFreshness -Unavailable $case.Unavailable -ServiceUp $case.ServiceUp -CollectedAt $now.AddMinutes(-2) -IntervalMinutes 15 -State 'Active' -Now $now
        Assert-True ($got -ceq $case.Expect) "Freshness, $($case.Name): $got"
    }
    $got = Get-SelfXStatusFreshness -Unavailable $true -CollectedAt $now.AddMinutes(-2) -IntervalMinutes 15 -State 'Active' -Now $now
    Assert-True ($got -ceq 'Current') 'Freshness: without -ServiceUp the service counts as answering (default $true), so a failed check alone is not down'
    $got = Get-SelfXStatusFreshness -Unavailable $true -ServiceUp $true -CollectedAt $now.AddMinutes(-90) -IntervalMinutes 15 -State 'Active' -Now $now
    Assert-True ($got -ceq 'Stale') 'Freshness: a failed check while the service answers and old data: stale (with its time), not down'
    # What the window shows for each combination (the same calls as Update-SelfXStatusView): head and counter together.
    function Get-WindowView($Unavailable, $ServiceUp, $Cards, $Age = 2) {
        $fresh = Get-SelfXStatusFreshness -Unavailable $Unavailable -ServiceUp $ServiceUp -CollectedAt $now.AddMinutes(-$Age) -IntervalMinutes 15 -State 'Active' -Now $now
        $asOf = $(If ($fresh -ceq 'Stale') { '10:15' } Else { '' })
        return [pscustomobject]@{
            Fresh = $fresh
            Head = (Get-SelfXStatusHead -Shown $true -Unavailable ([bool]$Unavailable) -ServiceDown ($fresh -ceq 'Down') -Cards $Cards -AsOf $asOf)
            Badge = (Get-SelfXStatusBadge -Cards $Cards -Freshness $fresh) }
    }
    $rows = @((New-Card Error), (New-Card Error), (New-Card Pending), (New-Card OK))
    $view = Get-WindowView $true $true $rows
    Assert-True ($view.Fresh -ceq 'Current' -and $view.Head.Kind -eq 'Error' -and $view.Head.Text -eq (Get-SelfXString 'StatusHead_Look_Many' 3) -and $view.Head.Action -and $view.Badge.Visible -and $view.Badge.Issues -eq 3) 'Window: "Check all" fails while the service answers: the sentence for the rows ("... look at", no "fix"), "Look now", the counter stays'
    $view = Get-WindowView $true $false $rows
    Assert-True ($view.Fresh -ceq 'Down' -and $view.Head.Kind -eq 'ServiceDown' -and $view.Head.Text -eq $down -and -not $view.Head.Action -and -not $view.Badge.Visible) 'Window: the service does not answer: the service-down sentence, no "Look now", no counter'
    $view = Get-WindowView $true $null $rows
    Assert-True ($view.Fresh -ceq 'Down' -and $view.Head.Kind -eq 'ServiceDown' -and -not $view.Badge.Visible) 'Window: reachability unknown: like the service does not answer (fail closed)'
    $view = Get-WindowView $false $true $rows
    Assert-True ($view.Fresh -ceq 'Current' -and $view.Head.Text -eq (Get-SelfXString 'StatusHead_Fix_Many' 3) -and $view.Badge.Issues -eq 3) 'Window: all fine with the service: "I can fix" and the counter'
    # Banner title of the device status page: old rows (Down, Stale) carry their time, current data and a missing time do not.
    $plain = Get-SelfXString 'Status_Issues_Title' 3
    foreach ($fresh in @('Down', 'Stale')) {
        $t = Get-SelfXStatusBannerTitle -Title $plain -Freshness $fresh -Time '10:15'
        Assert-True ($t -ceq (Get-SelfXString 'StatusHead_AsOf' '10:15' $plain) -and $t.StartsWith('As of 10:15')) "Banner title: $fresh with rows starts with the time"
        Assert-True ((Get-SelfXStatusBannerTitle -Title $plain -Freshness $fresh -Time '') -ceq $plain) "Banner title: $fresh without a readable time keeps the plain title"
    }
    Assert-True ((Get-SelfXStatusBannerTitle -Title $plain -Freshness 'Current' -Time '10:15') -ceq $plain) 'Banner title: current data keeps the plain title'
    $viewText = (Get-FunctionText 'Update-SelfXStatusView')
    Assert-True ($viewText.Contains('Get-SelfXStatusBannerTitle -Title (Get-SelfXString ''Status_Issues_Title'' $Issues)') -and $viewText.Contains('$Global:Health_CollectedAt -is [datetime]')) 'Banner: Update-SelfXStatusView forms the title through Get-SelfXStatusBannerTitle and reads the time only from a [datetime]'
    # Sequences: there -> Check all fails -> there; there -> service gone -> back.
    $seq = @(@($false, $true, 'Current', 'StatusHead_Fix_Many'), @($true, $true, 'Current', 'StatusHead_Look_Many'), @($false, $true, 'Current', 'StatusHead_Fix_Many'))
    $out = foreach ($step in $seq) { $v = Get-WindowView $step[0] $step[1] $rows; "$($v.Fresh)|$($v.Head.Text -eq (Get-SelfXString $step[3] 3))|$($v.Badge.Visible)" }
    Assert-True (($out -join ',') -ceq 'Current|True|True,Current|True|True,Current|True|True') 'Window sequence: there, "Check all" fails, there: the head never says "cannot get", the counter never disappears'
    $seq = @(@($false, $true), @($true, $false), @($true, $false), @($false, $true))
    $out = foreach ($step in $seq) { $v = Get-WindowView $step[0] $step[1] $rows; "$($v.Head.Kind)|$($v.Badge.Visible)" }
    Assert-True (($out -join ',') -ceq 'Error|True,ServiceDown|False,ServiceDown|False,Error|True') 'Window sequence: there, service gone, gone, back: the real state again'
    # The sequence the window goes through: service there -> gone -> back.
    $steps = @(@($false, 1, 'Current'), @($true, 1, 'Down'), @($true, 2, 'Down'), @($false, 1, 'Current'))
    Assert-True ((($steps | ForEach-Object { Get-Fresh $_[0] $_[1] }) -join ',') -ceq (($steps | ForEach-Object { $_[2] }) -join ',')) 'Freshness: sequence there, gone, gone, back'

    # --- Counter at the device status (navigation badge) ------------------------------------------------------------------
    $badgeCards = @((New-Card Error), (New-Card Error), (New-Card Pending), (New-Card OK))
    $badge = Get-SelfXStatusBadge -Cards $badgeCards -Freshness 'Current'
    Assert-True ($badge.Visible -and $badge.Errors -eq 2 -and $badge.Warnings -eq 1 -and $badge.Issues -eq 3) 'Badge: current data counts errors and warnings'
    $badge = Get-SelfXStatusBadge -Cards $badgeCards -Freshness 'Stale'
    Assert-True ($badge.Visible -and $badge.Issues -eq 3 -and $badge.Stale) 'Badge: old data still counts but is marked stale (the sentence gets the time)'
    $badge = Get-SelfXStatusBadge -Cards $badgeCards -Freshness 'Current'
    Assert-True (-not $badge.Stale) 'Badge: current data is not marked stale'
    $badge = Get-SelfXStatusBadge -Cards $badgeCards -Freshness 'Down'
    Assert-True (-not $badge.Visible -and $badge.Issues -eq 0 -and $badge.Errors -eq 0 -and $badge.Warnings -eq 0) 'Badge: service does not answer: the counter is gone, whatever the old rows say'
    $badge = Get-SelfXStatusBadge -Cards @() -Freshness 'Current'
    Assert-True (-not $badge.Visible -and $badge.Issues -eq 0) 'Badge: no rows, no counter'
    $badge = Get-SelfXStatusBadge -Cards $null -Freshness 'Current'
    Assert-True (-not $badge.Visible) 'Badge: $null rows throw nothing'
    $badge = Get-SelfXStatusBadge -Cards @((New-Card OK), (New-Card Unknown)) -Freshness 'Current'
    Assert-True (-not $badge.Visible) 'Badge: OK and unknown rows are no problem'
    $viewText = Get-FunctionText 'Update-SelfXStatusView'
    Assert-True ($viewText.Contains('Get-SelfXStatusFreshness') -and $viewText.Contains('Get-SelfXStatusBadge') -and $viewText.Contains('-ServiceUp ([bool]$Global:SelfX_ServiceUp)') -and $viewText.Contains("Update-SelfXStatusHead -Cards `$Cards -AsOf `$AsOf -ServiceDown (`$Freshness -ceq 'Down')")) 'Status view: head and counter use the freshness of the data'
    Assert-True ($viewText -cnotmatch '\$NavBadgeText\.Text = "\$Issues"') 'Status view: the counter no longer takes the old rows'

    # Place of the recommendation: below the sentence when it would take more than half of the width.
    foreach ($case in @(@(600, 140, 'Side'), @(300, 140, 'Below'), @(292, 134, 'Side'), @(0, 140, 'Side'), @(600, 0, 'Side'), @(200, 300, 'Below'))) {
        Assert-True ((Get-SelfXStatusHeadLayout -Width $case[0] -ButtonWidth $case[1]) -eq $case[2]) "Status head: width $($case[0]), button $($case[1]) -> $($case[2])"
    }
    Assert-True ($guiText.Contains('$StatusHead_Grid.Add_SizeChanged({ Update-SelfXStatusHeadLayout })')) 'Status head: the place of the recommendation follows the width'
    foreach ($cards in @(@((New-Card Error)), @())) {
        $head = Get-SelfXStatusHead -Shown $false -Unavailable $false -Cards $cards
        Assert-True ("$($head.Kind)|$($head.Glyph)|$($head.Background)|$($head.Action)" -eq 'Neutral|0|SurfaceAlt|False') 'Without a device status (terminal server): neutral sentence, no symbol, no color, no recommendation'
        Assert-True ($head.Text -eq (Get-SelfXString 'StatusHead_Neutral')) 'Without a device status: the neutral text'
    }
    $updateHead = Get-FunctionText 'Update-SelfXStatusHead'
    Assert-True ($updateHead.Contains("-Shown (`$Nav_Status.Visibility -eq 'Visible')") -and $updateHead -cnotmatch 'Invoke-SelfXService|Start-SelfXHealthJob|Start-SysInfoHealthCheck|Send-SelfX') 'Status head: data only from the status cards, no request of its own to the service'
    Assert-True ((Get-FunctionText 'Update-SelfXStatusView').Contains('Update-SelfXStatusHead -Cards $Cards')) 'Status head follows every update of the device status'
    Assert-True ($guiText.Contains('$StatusHead_Action.Add_Click({ Show-SelfXPage ''Status'' })')) 'The recommendation only opens the device status page'
    Assert-True ($guiText -match 'Name="StatusHead_Text"[^>]*LiveSetting="Polite"' -and $guiText.Contains('$SysInfo_Status, $StatusHead_Text,')) 'Status head is a live region'
    Assert-True ($guiText -match 'Name="StatusHead_Action" Grid\.Column="1" Style="\{StaticResource AccentButton\}"') 'The recommendation is a button in the accent'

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
    $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = 'Teams_ResetCache'; Explanation = "First line`n`nSecond line`nFirst line" }) -Mode 'Client'
    Assert-True ($info.More -eq 'Second line') "Explanation: further lines of the catalogue appear below, not the first line again ($($info.More))"
    $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = 'Teams_ResetCache'; Explanation = 'Only one line' }) -Mode 'Client'
    Assert-True ($info.More -eq '') 'Explanation of one line: nothing more'
    $oneDrive = @($client.All | Where-Object { "$($_.Explanation)" -match '\n' -and $_.Plain })
    Assert-True ($oneDrive.Count -gt 0 -and @($oneDrive | Where-Object { -not $_.InfoMore }).Count -eq 0) "Delivered catalogue: every multi-line explanation shows its further lines ($($oneDrive.Count))"
    $rowTemplates = Get-AssignedText '$Global:SelfX_TemplatesXaml'
    Assert-True ($rowTemplates -match 'Name="InfoMoreText" Text="\{Binding InfoMore\}"' -and $rowTemplates -match 'Binding="\{Binding InfoMore\}" Value=""><Setter TargetName="InfoMoreText" Property="Visibility" Value="Collapsed"/>') 'Further lines: own text in the row, hidden when empty'
    foreach ($group in '', 'No_Such_Group', '../Teams', "Teams_ResetCache']|//x", ('a' * 61)) {
        $info = Get-SelfXActionInfo -Action ([pscustomobject]@{ Plain = $group; Explanation = "Catalogue text`nsecond line" }) -Mode 'Client'
        Assert-True ($info.What -eq "Catalogue text`nsecond line" -and $info.Why -eq '' -and $info.More -eq '') "Explanation without a valid group ('$group'): the explanation of the catalogue, no Why"
    }
    Assert-True ($guiText.Contains("'Info' { Switch-SelfXActionInfo -Row `$Row }") -and $guiText -notmatch 'See_Details|Run_Explanation_Text') 'Info opens the explanation in the row, no dialog'
    $templates = Get-AssignedText '$Global:SelfX_TemplatesXaml'
    Assert-True ($templates -match '<Button Name="InfoButton" Tag="Info" Style="\{StaticResource LinkButton\}"[^>]*AutomationProperties\.Name="\{Binding InfoShowName\}"') 'Info button with text and a name for screen readers (the name of its solution, A7)'
    Assert-True ($templates -match '(?s)Text="&#xE946;" FontSize="\{DynamicResource IconSmall\}" Foreground="\{DynamicResource InfoIcon\}"') 'Info glyph in InfoIcon'
    Assert-True ($templates -match '(?s)Binding="\{Binding InfoOpen\}" Value="True">\s*<Setter TargetName="InfoPanel" Property="Visibility" Value="Visible"/>\s*<Setter TargetName="InfoButtonText" Property="Text" Value="\{DynamicResource Str_Info_Hide\}"/>\s*<Setter TargetName="InfoButton" Property="AutomationProperties\.Name" Value="\{Binding InfoHideName\}"/>') 'Open explanation: panel visible, button says "Hide the explanation" (for screen readers with the name of its solution, A7)'
    $switch = Get-FunctionText 'Switch-SelfXActionInfo'
    Assert-True ($switch.Contains("FindName('InfoButton', `$Container)") -and $switch.Contains('.Focus()')) 'After opening or closing the keyboard focus goes back to the button of the row'
    Assert-True ($switch.IndexOf('[void]$Container.ApplyTemplate()') -gt 0 -and $switch.IndexOf('[void]$Container.ApplyTemplate()') -lt $switch.IndexOf("FindName('InfoButton'") -and $switch -match '(?s)Try\s*\{.*ApplyTemplate.*\}\s*Catch \{ Write-SelfXLog') 'Focus back: template applied first, errors logged (no exception in the dispatcher)'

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

    # --- Hint of the search -----------------------------------------------------------------------------------------------------
    $fixRows = @(Get-SelfXFixSearchRows -Ids $Global:SelfX_FixSearchIds)
    Assert-True ($fixRows.Count -eq 7 -and @($fixRows | Where-Object { $_.Keywords.Count -lt 2 }).Count -eq 0) 'Repairs of the device status: search words of every Fix_ entry'
    Assert-True (@(Get-SelfXFixSearchRows -Ids @('Fix_Disk', 'Q_Teams', "Fix_']|x", '')).Count -eq 1) 'Only Fix_ Ids of plain names'
    $none = Get-SelfXSearchHint -Search 'zzz-no-such-text' -ShownCount 0 -FixRows $fixRows -StatusShown $true -HelpShown $true
    Assert-True ("$($none.NoResults)|$($none.Status)|$($none.Help)" -eq 'True|False|True') 'No hit: hint with help'
    $none = Get-SelfXSearchHint -Search 'zzz-no-such-text' -ShownCount 0 -FixRows $fixRows -StatusShown $true -HelpShown $false
    Assert-True ("$($none.NoResults)|$($none.Help)" -eq 'True|False') 'No hit without help in the navigation: no help button'
    $disk = Get-SelfXSearchHint -Search (Get-SelfXString 'Problem_Chip_Storage') -ShownCount 1 -FixRows $fixRows -StatusShown $true -HelpShown $true
    Assert-True ("$($disk.NoResults)|$($disk.Status)|$($disk.Help)" -eq 'False|True|False') 'Chip "Disk full": pointer to the device status (Free up space), also with a hit in the list'
    $disk = Get-SelfXSearchHint -Search (Get-SelfXString 'Problem_Chip_Storage') -ShownCount 0 -FixRows $fixRows -StatusShown $false -HelpShown $true
    Assert-True ("$($disk.NoResults)|$($disk.Status)" -eq 'True|False') 'Without a device status (terminal server): no pointer'
    foreach ($empty in '', '   ', $null) {
        $hint = Get-SelfXSearchHint -Search $empty -ShownCount 0 -FixRows $fixRows -StatusShown $true -HelpShown $true
        Assert-True (-not ($hint.NoResults -or $hint.Status -or $hint.Help)) 'Empty search: no hint'
    }
    $panel = Get-FunctionText 'Update-SelfXSearchHintPanel'
    Assert-True ($panel -notmatch 'Write-SelfXLog|Invoke-|Start-' -and (Get-FunctionText 'Update-SelfXActionList') -notmatch 'Write-SelfXLog') 'The search text is never logged and never leaves the window'
    Assert-True ($panel.IndexOf('$NoResultsPanel.Visibility') -lt $panel.IndexOf('$NoResults_Text.Text') -and $guiText -match 'Name="NoResults_Text"[^>]*LiveSetting="Polite"' -and $guiText -match 'Name="StatusPointer_Text"[^>]*LiveSetting="Polite"' -and $guiText.Contains('$StatusHead_Text, $NoResults_Text, $StatusPointer_Text')) 'Hint: visible first, then the text (live region)'
    Assert-True ($guiText.Contains('$Btn_SearchClear.Add_Click({ $FilterTextBox.Text = ''''; [void]$FilterTextBox.Focus() })') -and $guiText.Contains('$Btn_SearchHelp.Add_Click({ Show-SelfXHelpDialog })') -and $guiText.Contains('$Btn_SearchStatus.Add_Click({ Show-SelfXPage ''Status'' })')) 'Hint buttons: clear the search, the help window, the device status page (no new way)'
    # Hint for the search for any word (F7).
    $part = Get-SelfXSearchHint -Search 'outlook slow' -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
    Assert-True ("$($part.NoResults)|$($part.Partial)|$($part.Help)" -eq 'False|True|False') 'Partial list: the hint says so, without "I found nothing" and without "Help and support"'
    $part = Get-SelfXSearchHint -Search 'outlook slow' -ShownCount 0 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
    Assert-True ("$($part.NoResults)|$($part.Partial)|$($part.Help)" -eq 'True|False|True') 'Partial without any solution: the hint is "I found nothing", not the Partial hint'
    $part = Get-SelfXSearchHint -Search 'outlook slow' -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true
    Assert-True ("$($part.NoResults)|$($part.Partial)" -eq 'False|False') 'A list without the Partial flag (also from older callers): no Partial hint'
    foreach ($empty in '', '   ', $null) {
        $part = Get-SelfXSearchHint -Search $empty -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
        Assert-True (-not ($part.NoResults -or $part.Partial -or $part.Status -or $part.Help)) 'Empty search: no hint, also with Partial'
    }
    $panelText = Get-FunctionText 'Update-SelfXSearchHintPanel'
    Assert-True ($panelText.IndexOf('$NoResultsPanel.Visibility') -lt $panelText.IndexOf('$NoResults_Text.Text') -and $panelText.Contains('$Hint.NoResults -or $Hint.Partial') -and $panelText.Contains('$Btn_SearchHelp.Visibility = $(If($Hint.Help)')) 'Partial hint: panel visible first, then the text (live region); the help button only for "I found nothing"'

    # --- Focus ring while scrolling ----------------------------------------------------------------------------------------------
    $rect = Get-SelfXFocusViewRect -Rect ([System.Windows.Rect]::Empty) -Width 120 -Height 40
    Assert-True ("$($rect.X),$($rect.Y),$($rect.Width),$($rect.Height)" -eq '0,-6,120,52') "Focus ring: whole element plus 6 pixels above and below ($rect)"
    $rect = Get-SelfXFocusViewRect -Rect ([System.Windows.Rect]::new(10, 20, 30, 40)) -Width 120 -Height 80
    Assert-True ("$($rect.X),$($rect.Y),$($rect.Width),$($rect.Height)" -eq '10,14,30,52') "Focus ring: a given part plus 6 pixels ($rect)"
    $rect = Get-SelfXFocusViewRect -Rect ([System.Windows.Rect]::new(0, 0, 0, 0)) -Width -5 -Height ([double]::NaN)
    Assert-True ("$($rect.X),$($rect.Y),$($rect.Width),$($rect.Height)" -eq '0,-6,0,12') "Focus ring: an element without a size (negative, NaN) counts as 0, no exception ($rect)"
    Assert-True ($guiText -match '(?s)\$Page_Actions_Content\.AddHandler\(\[System\.Windows\.FrameworkElement\]::RequestBringIntoViewEvent.*?SelfX_BringIntoViewBusy.*?Get-SelfXFocusViewRect.*?Catch \{ Write-SelfXLog') 'Start page: every request to scroll an element into view keeps 6 pixels for the focus ring (no endless loop, errors logged)'

    # --- Removed parts and texts -----------------------------------------------------------------------------------------------
    foreach ($gone in 'Mode_Simple', 'Mode_Detailed', 'Btn_ViewHelp', 'Name="Categories"', 'Update-SelfXCategories', 'Get-SelfXCurrentActions', 'Solution_Mode_', 'View_Help_Tooltip', 'Issue_filter_Title_Text', 'Filter_All_Text', 'Run_explanation_Text', 'Warning_Click_Run_Explanation_Text', 'x:Key="Segment"') {
        Assert-True (-not $guiText.Contains($gone)) "Removed from the window: $gone"
    }
    $newKeys = @('Search_Label', 'Problem_Chips_Label') + @($Global:SelfX_ProblemChipIds | ForEach-Object { "Problem_Chip_$_" }) + @('StatusHead_OK', 'StatusHead_Fix_One', 'StatusHead_Fix_Many',
        'StatusHead_Look_One', 'StatusHead_Look_Many', 'StatusHead_Soon_One', 'StatusHead_Soon_Many', 'StatusHead_Checking', 'StatusHead_Unavailable', 'StatusHead_Neutral',
        'StatusHead_Action', 'More_Solutions_Show', 'More_Solutions_Hide', 'More_Solutions_Hint', 'Solution_Info_Hide', 'Health_FixBlocked_Line', 'Health_Settings_Hint',
        'StatusHead_Partial_One', 'StatusHead_Partial_Many', 'Problem_Chip_Selected', 'Search_NoResults_Text', 'Search_Partial_Text', 'Search_Clear_Button', 'Search_Status_Text', 'Search_Status_Button')
    $withCount = 'StatusHead_Fix_One', 'StatusHead_Fix_Many', 'StatusHead_Look_One', 'StatusHead_Look_Many', 'StatusHead_Soon_One', 'StatusHead_Soon_Many', 'More_Solutions_Show', 'Health_FixBlocked_Line',
        'StatusHead_Partial_One', 'StatusHead_Partial_Many'
    # Search words (Catalog/Search) in every file: the Ids of en.xml, valid words, no duplicates per entry; chips in the language of the file.
    $en = New-Object System.Xml.XmlDocument
    $en.Load((Join-Path $sources 'Languages\en.xml'))
    $enIds = @($en.SelectNodes('/SelfX_Language/Catalog/Search/Entry') | ForEach-Object { $_.GetAttribute('Id') } | Sort-Object)
    $enChips = @($Global:SelfX_ProblemChipIds | ForEach-Object { $en.SelectSingleNode("/SelfX_Language/UI/Problem_Chip_$_").InnerText })
    # Chip texts that are the same as in English because the word is the same in that language (culture = list of texts). Empty
    # today: every chip of the 22 other files is in its own language. Every other English chip text is an error.
    $sameWord = @{}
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
        $ids = @($doc.SelectNodes('/SelfX_Language/Catalog/Search/Entry') | ForEach-Object { $_.GetAttribute('Id') } | Sort-Object)
        Assert-True (($ids -join ',') -eq ($enIds -join ',')) "$($file.Name): the search entries of en.xml ($($ids.Count) of $($enIds.Count))"
        foreach ($entry in @($doc.SelectNodes('/SelfX_Language/Catalog/Search/Entry'))) {
            $words = @($entry.SelectNodes('Keyword') | ForEach-Object { $_.InnerText })
            foreach ($word in $words) { Assert-True ($null -eq (Get-SelfXPlainKeywordProblem -Text $word)) "$($file.Name) $($entry.GetAttribute('Id')): valid search word '$word'" }
            Assert-True ($words.Count -eq @($words | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique).Count) "$($file.Name) $($entry.GetAttribute('Id')): no duplicate search word"
        }
        if ($file.Name -ne 'en.xml') {
            $culture0 = $doc.DocumentElement.GetAttribute('Culture')
            foreach ($id in $Global:SelfX_ProblemChipIds) {
                $text = $doc.SelectSingleNode("/SelfX_Language/UI/Problem_Chip_$id").InnerText
                $allowed = @($sameWord[$culture0])
                Assert-True (($enChips -notcontains $text) -or ($allowed -contains $text)) "$($file.Name): Problem_Chip_$id is translated ('$text')"
            }
        }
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
    $deActions = Get-TestActions 'Client'
    $deView = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'outlook langsam' -Expanded $false
    Assert-True ($deView.Partial -and @($deView.Shown | Where-Object Id -eq 'Q_Outlook').Count -eq 1 -and @($deView.Shown | Where-Object Id -eq 'Q_Device_Slow').Count -eq 1) 'German: "outlook langsam" finds no solution for both words and lists the solutions for one of them'
    Assert-True ((Get-SelfXString 'Search_Partial_Text') -eq 'Keine Lösung passt zu allen Wörtern – das passt zu einigen davon') 'German hint for the search for any word'
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    Assert-True ((Get-SelfXString 'Search_Partial_Text') -eq 'No solution matches all the words – these match some of them') 'English hint for the search for any word'
}
finally {
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
}

Write-Output "PASS: $script:assertions assertions."
