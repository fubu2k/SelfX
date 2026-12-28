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
      - the search for any word (F7): when no solution fits all words, the solutions that fit at least one word are listed; a word that fits
        more than half of 10 or more offered solutions is left out; more matching words first, then rarer words, then the order of the lists;
        words without a letter or a digit never count (also not in the search for all words); with one word, with no hit at all and with an
        empty search nothing changes; the hint says so (with "Clear the search" and "Help and support"), a pointer to the device status
        stands above it; the delivered catalogue with "outlook drucker", "drucker geht nicht", "ich kann nicht drucken" and others; a
        blocked action stays hidden; the search text is never logged, nothing is started;
      - "Show more solutions": closed only the simple solutions, open both, the search always finds both, a solution with the same
        name and script is shown once, without more specific solutions no button;
      - Part_Of: one row per script, the search finds every entry and names it in the row of its solution;
      - the explanation in the row (What and Why of the text group, on a terminal server What_TerminalServer, without a valid group
        the explanation of the catalogue);
      - blocked repair: lock symbol and "Not possible right now: <reason>"; repair that opens the Settings app: symbol E8A7 and
        "opens the Settings"; an invalid page of the Settings app gets no button (Get-SelfXSettingsUri);
      - the out-of-office action (Context Link) with and without its address, its search words and the named terms;
      - the new texts in en.xml and de.xml and in all 24 language files; the removed texts are gone.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-GuidedStart.ps1
.NOTES
    Name    : Test-GuidedStart.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.9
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
    3.1.4    2026-12-06  fubu2k               F7 review: rule for very common words (exactly half, just above, 9 and 10 solutions, only such words,
                                              terminal server), order by rare words, signs and invisible characters, searches of the delivered
                                              catalogue in German and English, hint with help and the pointer above it, a blocked action, punctuation
                                              of Search_Partial_Text; missing line break in the description
    3.1.5    2026-12-08  fubu2k               F9: print queue: order of "outlook drucker", "drucker geht nicht", "ich kann nicht drucken"; the chip of the printer in every language
    3.1.6    2026-12-09  fubu2k               Settings pages: search words of the six Settings actions in all 24 languages; the Teams camera and "No sound" stay
                                              before them; never Teams; hidden on a terminal server; order of the hits in German and English; Select-SelfXSettingsActions; R1: "connection drops" and "mouse" (order written out);
                                              R10: a catalogue of real XML (two elements, attributes, child, comment, CDATA, spaces, character reference)
    3.1.7    2026-12-10  fubu2k               F12: the keyboard action: its search words find it in all 24 languages, it is offered on a terminal
                                              server, and a keyboard that does not work at all (de "Tastatur geht nicht", en "keyboard not working")
                                              does not list it first and does not match all words; a complaint about the language
                                              ("englische Sprache", "English language") does not fit it with all words
    3.1.8    2026-12-10  fubu2k               F11: the out-of-office action (Context Link): shown only with a valid https address in Link_OutOfOffice
                                              (empty, Off, spaces, http, javascript:, user@, an own server), on a terminal server too, no value in the
                                              log; its search words find it in all 24 languages and the four named terms list it first; without the
                                              address no other solution and no repair button of the device status fits any of its search words with
                                              all words, and no search word of it is a search word of another action (review)
    3.1.9    2026-12-28  fubu2k               One solution per script (Part_Of): the row of the simple solution stands for the entries that belong to it, in
                                              all 24 languages; the hits and their order are those of the single entries; an entry with a wrong
                                              Part_Of keeps its own row; names under "Also for"
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'Branding.ps1')
. (Join-Path $sources 'Localization.ps1')
. (Join-Path $sources 'SelfXEnvironment.ps1')
. (Join-Path $sources 'SelfXLog.ps1')
. (Join-Path $sources 'SelfXPolicy.ps1')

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
foreach ($name in 'Get-SelfXActionInfo', 'Get-SelfXActionAutomationNames', 'Initialize-SelfXActionDetails', 'Get-SelfXSearchWords', 'Test-SelfXActionMatch', 'Get-SelfXAnyWords', 'Get-SelfXActionWordHits', 'Get-SelfXActionOwners', 'Get-SelfXOwnerRows', 'Get-SelfXActionView', 'Get-SelfXProblemChips',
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

    # --- Settings actions (pages of the Settings app): own search words in every language; the Teams camera and the sound stay first --------
    $settingsIds = @('D_Device_Microphone', 'D_Device_Webcam', 'D_Device_Bluetooth', 'D_Device_Scanner', 'D_Device_Monitor', 'D_Account_WindowsHello')
    $languageNames = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml' | ForEach-Object { $_.BaseName })
    Assert-True ($languageNames.Count -eq 24) "Settings actions: 24 language files ($($languageNames.Count))"
    foreach ($culture in $languageNames) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $culture)
        $lang = Get-TestActions 'Client'
        foreach ($id in $settingsIds) {
            $entry = @($lang.All | Where-Object Id -eq $id)[0]
            Assert-True ($null -ne $entry -and $entry.Keywords.Count -ge 6) "${culture}: $id has its own search words ($(@($entry.Keywords).Count))"
            foreach ($word in @($entry.Keywords)) {
                $view = Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $word -Expanded $false
                Assert-True (@($view.Shown | Where-Object Id -eq $id).Count -eq 1) "${culture}: the search word '$word' finds $id"
            }
            # The brand Teams is never in a Settings action: "Teams camera" and the like stay with the actions of Teams.
            Assert-True ((@($entry.Name, $entry.ShortExplanation) + @($entry.Keywords)) -join ' ' -notmatch '(?i)teams') "${culture}: $id does not name Teams"
        }
        # Every search word of the Teams camera and of "No sound" finds its own action before any Settings action (they stay at their actions).
        foreach ($ownerId in 'D_Teams_Camera', 'D_Device_NoSound') {
            $owner = @($lang.All | Where-Object Id -eq $ownerId)[0]
            Assert-True ($null -ne $owner) "${culture}: $ownerId is in the catalogue"
            $rowId = $(if ($owner.Part_Of) { $owner.Part_Of } else { $ownerId })   # the row that shows the entry
            foreach ($word in @(@($owner.Keywords) + @($owner.Name))) {
                $shown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $word -Expanded $false).Shown | ForEach-Object Id)
                $ownerAt = [array]::IndexOf($shown, $rowId)
                $firstSettings = @($shown | Where-Object { $_ -cin $settingsIds } | ForEach-Object { [array]::IndexOf($shown, $_) } | Sort-Object | Select-Object -First 1)
                Assert-True ($ownerAt -ge 0 -and (-not $firstSettings.Count -or $ownerAt -lt $firstSettings[0])) "${culture}: '$word' lists $ownerId before any Settings action ($($shown -join ', '))"
            }
        }
        $teamsShown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search 'Teams' -Expanded $false).Shown | ForEach-Object Id)
        Assert-True (@($teamsShown | Where-Object { $_ -cin $settingsIds }).Count -eq 0) "${culture}: the search Teams lists no Settings action"
        # Terminal server: the Settings actions are classified Hide and not offered.
        $serverLang = Get-TestActions 'TerminalServer'
        Assert-True (@($serverLang.All | Where-Object { $_.Id -cin $settingsIds }).Count -eq 0) "${culture}: no Settings action on a terminal server"
    }
    # The order of the hits in German and English (the plan names these searches).
    foreach ($case in @(
            @('de', 'Kamera Teams', 'Q_Teams'), @('de', 'Teams Kamera schwarz', 'Q_Teams'), @('de', 'Headset kein Ton', 'D_Device_NoSound'),
            @('de', 'Mikrofon gesperrt', 'D_Device_Microphone'), @('de', 'Webcam geht nicht', 'D_Device_Webcam'), @('de', 'Bluetooth', 'D_Device_Bluetooth'), @('de', 'Scanner fehlt', 'D_Device_Scanner'),
            @('de', 'zweiter Monitor', 'D_Device_Monitor'), @('de', 'PIN vergessen', 'D_Account_WindowsHello'), @('de', 'Fingerabdruck', 'D_Account_WindowsHello'),
            @('en', 'teams camera', 'Q_Teams'), @('en', 'headset no sound', 'D_Device_NoSound'), @('en', 'microphone blocked', 'D_Device_Microphone'), @('en', 'webcam black', 'D_Device_Webcam'),
            @('en', 'bluetooth mouse', 'D_Device_Bluetooth'), @('en', 'scanner not found', 'D_Device_Scanner'), @('en', 'monitor not detected', 'D_Device_Monitor'), @('en', 'forgot PIN', 'D_Account_WindowsHello'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $case[0])
        $lang = Get-TestActions 'Client'
        $shown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $case[1] -Expanded $false).Shown | ForEach-Object Id)
        Assert-True ($shown.Count -gt 0 -and $shown[0] -ceq $case[2]) "$($case[0]): '$($case[1])' lists $($case[2]) first ($($shown -join ', '))"
    }
    # F12: the keyboard action (wrong layout). Its search words find it in every language; it is offered on a terminal server (Show). A
    # keyboard that does not work at all is a device problem: that search must not list the keyboard action first nor fit it with all words.
    foreach ($culture in $languageNames) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $culture)
        $lang = Get-TestActions 'Client'
        $keyboard = @($lang.All | Where-Object Id -eq 'D_Device_KeyboardLayout')[0]
        Assert-True ($null -ne $keyboard -and $keyboard.Keywords.Count -ge 6) "${culture}: D_Device_KeyboardLayout has its own search words ($(@($keyboard.Keywords).Count))"
        foreach ($word in @($keyboard.Keywords)) {
            $view = Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $word -Expanded $false
            Assert-True (@($view.Shown | Where-Object Id -eq 'D_Device_KeyboardLayout').Count -eq 1) "${culture}: the search word '$word' finds D_Device_KeyboardLayout"
        }
        $serverLang = Get-TestActions 'TerminalServer'
        Assert-True (@($serverLang.All | Where-Object Id -eq 'D_Device_KeyboardLayout').Count -eq 1) "${culture}: the keyboard action is offered on a terminal server"
    }
    foreach ($case in @(@('de', 'Y und Z vertauscht'), @('de', 'Tastatur falsch'), @('de', 'Umlaute fehlen'), @('en', 'wrong characters'), @('en', 'Y and Z swapped'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $case[0])
        $lang = Get-TestActions 'Client'
        $shown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $case[1] -Expanded $false).Shown | ForEach-Object Id)
        Assert-True ($shown.Count -gt 0 -and $shown[0] -ceq 'D_Device_KeyboardLayout') "$($case[0]): '$($case[1])' lists D_Device_KeyboardLayout first ($($shown -join ', '))"
    }
    # A complaint about the language of Windows or of a program is no keyboard problem: the keyboard action must not fit all its words.
    foreach ($case in @(@('de', 'englische Sprache'), @('de', 'Sprache falsch'), @('de', 'Outlook auf Englisch'), @('en', 'English language'), @('en', 'wrong language'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $case[0])
        $lang = Get-TestActions 'Client'
        $keyboard = @($lang.All | Where-Object Id -eq 'D_Device_KeyboardLayout')[0]
        Assert-True (-not (Test-SelfXActionMatch -Action $keyboard -Search $case[1])) "$($case[0]): '$($case[1])' does not fit D_Device_KeyboardLayout with all words"
    }
    foreach ($case in @(@('de', 'Tastatur geht nicht'), @('de', 'Tastatur kaputt'), @('en', 'keyboard not working'), @('en', 'keyboard broken'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $case[0])
        $lang = Get-TestActions 'Client'
        $keyboard = @($lang.All | Where-Object Id -eq 'D_Device_KeyboardLayout')[0]
        $view = Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $case[1] -Expanded $false
        $shown = @($view.Shown | ForEach-Object Id)
        Assert-True (-not (Test-SelfXActionMatch -Action $keyboard -Search $case[1])) "$($case[0]): '$($case[1])' does not fit D_Device_KeyboardLayout with all words"
        Assert-True (-not ($shown.Count -and $shown[0] -ceq 'D_Device_KeyboardLayout')) "$($case[0]): '$($case[1])' does not list D_Device_KeyboardLayout first ($($shown -join ', '))"
        Write-Output "Search $($case[0]) '$($case[1])': $($shown -join ', ') (partial: $($view.Partial))"
    }
    # F11: the out-of-office action (Context Link) is shown only with a valid https address in Link_OutOfOffice. Select-SelfXLinkActions of
    # the window decides with Resolve-SelfXCatalogLink of SupportLinks.ps1; Get-SelfXText is mocked (no file is read, the other link
    # actions keep an address). The first four search words of every language are the four named terms (out-of-office note, out-of-office
    # assistant, automatic reply, vacation): with the address they list the action first. Without the address no other solution and no
    # repair button of the device status (Fix_<Id>) fits any of its search words with all words, and no search word of it is also a
    # search word of another action or repair button. A hit for only some of the words is written to the output for the pull request.
    & {
        . (Join-Path $sources 'TicketMail.ps1')
        . (Join-Path $sources 'SupportLinks.ps1')
        . ([scriptblock]::Create((Get-FunctionText 'Select-SelfXLinkActions')))
        $script:oooValue = ''
        $script:oooLog = New-Object System.Collections.Generic.List[string]
        function Get-SelfXText { param($Name, $Default) if ("$Name" -ceq 'Link_OutOfOffice') { return $script:oooValue } return 'https://example.com/' }
        function Write-SelfXLog { param($Message, $Level) $script:oooLog.Add("$Level|$Message") }
        function Get-OooActions([string]$Mode, [string]$Value) {
            $script:oooValue = $Value
            $all = Get-TestActions $Mode
            $quick = @(Select-SelfXLinkActions $all.Quick)
            $detailed = @(Select-SelfXLinkActions $all.Detailed)
            return [pscustomobject]@{ Quick = $quick; Detailed = $detailed; All = @($quick + $detailed) }
        }
        $oooId = 'D_Outlook_OutOfOffice'
        $entry = $catalogXml.SelectSingleNode("//Action[@Id='$oooId']")
        Assert-True ($null -ne $entry -and $entry.Link -ceq 'Link_OutOfOffice' -and $entry.Context -ceq 'Link' -and $entry.TerminalServer -ceq 'Show' -and $entry.Category -ceq 'Outlook' -and -not $entry.Script) 'Out of office: a link action of the category Outlook, TerminalServer Show, no script'
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
        $badValues = @('', '   ', 'Off', 'off', 'http://mail.example.com/owa/', 'file:///C:/Windows/System32/cmd.exe', 'javascript:alert(1)', 'https://user@mail.example.com/owa/',
            'https://mail.example.com/o wa/', ('https://mail.example.com/' + ('a' * 2100)))
        foreach ($value in $badValues) {
            $script:oooLog.Clear()
            $actions = Get-OooActions 'Client' $value
            $short = $value.Substring(0, [Math]::Min(40, $value.Length))
            Assert-True (@($actions.All | Where-Object Id -eq $oooId).Count -eq 0) "Out of office: '$short' hides the action"
            Assert-True (@($actions.All | Where-Object Id -eq 'D_Account_PasswordReset').Count -eq 1) "Out of office: '$short' leaves the other link actions"
            $isOff = (-not $value.Trim()) -or ($value.Trim() -ieq 'Off')
            Assert-True ($isOff -eq (@($script:oooLog | Where-Object { $_ -like "*$oooId*" }).Count -eq 0)) "Out of office: '$short' writes a warning only for an invalid value"
            if ($value.Trim()) { Assert-True (@($script:oooLog | Where-Object { $_.Contains($value.Trim()) }).Count -eq 0) "Out of office: the value '$short' is not in the log" }
        }
        foreach ($value in 'https://mail.example.com/owa/', '  https://outlook.example.com/mail/options/mail/automaticReplies  ') {
            Assert-True (@((Get-OooActions 'Client' $value).All | Where-Object Id -eq $oooId).Count -eq 1) "Out of office: '$($value.Trim())' shows the action"
            Assert-True (@((Get-OooActions 'TerminalServer' $value).All | Where-Object Id -eq $oooId).Count -eq 1) "Out of office: '$($value.Trim())' shows the action on a terminal server"
        }
        Assert-True (@((Get-OooActions 'TerminalServer' '').All | Where-Object Id -eq $oooId).Count -eq 0) 'Out of office: empty hides the action on a terminal server too'
        foreach ($culture in $languageNames) {
            [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $culture)
            $on = Get-OooActions 'Client' 'https://mail.example.com/owa/'
            $ooo = @($on.All | Where-Object Id -eq $oooId)[0]
            Assert-True ($null -ne $ooo -and @($ooo.Keywords).Count -ge 6) "${culture}: $oooId has its own search words ($(@($ooo.Keywords).Count))"
            foreach ($word in @($ooo.Keywords)) {
                $view = Get-SelfXActionView -Quick $on.Quick -Detailed $on.Detailed -Search $word -Expanded $false
                Assert-True (@($view.Shown | Where-Object Id -eq $oooId).Count -eq 1) "${culture}: the search word '$word' finds $oooId"
            }
            foreach ($term in @($ooo.Keywords | Select-Object -First 4)) {
                $shown = @((Get-SelfXActionView -Quick $on.Quick -Detailed $on.Detailed -Search $term -Expanded $false).Shown | ForEach-Object Id)
                Assert-True ($shown.Count -gt 0 -and $shown[0] -ceq $oooId) "${culture}: '$term' lists $oooId first ($($shown -join ', '))"
            }
            $off = Get-OooActions 'Client' ''
            $fixRows = @(Get-SelfXFixSearchRows -Ids $Global:SelfX_FixSearchIds)
            Assert-True ($fixRows.Count -eq $Global:SelfX_FixSearchIds.Count) "${culture}: every repair button has its search row ($($fixRows.Count))"
            $otherWords = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::CurrentCultureIgnoreCase)
            foreach ($row in @(@($off.All) + $fixRows)) { foreach ($word in @($row.Keywords)) { if ("$word") { [void]$otherWords.Add("$word") } } }
            foreach ($term in @($ooo.Keywords)) {
                Assert-True (-not $otherWords.Contains("$term")) "${culture}: the search word '$term' of $oooId is no search word of another action or repair button"
                $others = @(@($off.All) + $fixRows | Where-Object { Test-SelfXActionMatch -Action $_ -Search $term } | ForEach-Object Id)
                Assert-True ($others.Count -eq 0) "${culture}: without the address no solution or repair button fits '$term' with all words ($($others -join ', '))"
                $offView = Get-SelfXActionView -Quick $off.Quick -Detailed $off.Detailed -Search $term -Expanded $false
                if (@($offView.Shown).Count) { Write-Output "Search $culture '$term' without the address: $(@($offView.Shown | ForEach-Object Id) -join ', ') (partial: $($offView.Partial))" }
            }
        }
    }
    # R1: a dropped connection in general is no Bluetooth problem, and "mouse" alone finds the Bluetooth action only through its name or its
    # explanation (no own search word for a plain mouse). The order of the hits is written to the output for the pull request.
    foreach ($case in @(@('de', 'Verbindung bricht ab', 'Maus'), @('en', 'connection drops', 'mouse'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $case[0])
        $lang = Get-TestActions 'Client'
        $shown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $case[1] -Expanded $false).Shown | ForEach-Object Id)
        Assert-True (-not ($shown.Count -and $shown[0] -ceq 'D_Device_Bluetooth')) "$($case[0]): '$($case[1])' does not list D_Device_Bluetooth first ($($shown -join ', '))"
        $bluetooth = @($lang.All | Where-Object Id -eq 'D_Device_Bluetooth')[0]
        Assert-True (@($bluetooth.Keywords | Where-Object { $_ -match '(?i)verbindung|connection|funk|wireless' -and $_ -notmatch '(?i)bluetooth' }).Count -eq 0) "$($case[0]): no search word of D_Device_Bluetooth names a connection or a wireless device without Bluetooth"
        $mouseShown = @((Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $case[2] -Expanded $false).Shown | ForEach-Object Id)
        $withoutWords = [pscustomobject]@{ Name = $bluetooth.Name; ShortExplanation = $bluetooth.ShortExplanation; Keywords = [string[]]@() }
        Assert-True ($mouseShown -contains 'D_Device_Bluetooth' -and (Test-SelfXActionMatch -Action $withoutWords -Search $case[2])) "$($case[0]): '$($case[2])' finds D_Device_Bluetooth through its name or explanation ($($mouseShown -join ', '))"
        Write-Output "Search $($case[0]) '$($case[1])': $($shown -join ', ') | '$($case[2])': $($mouseShown -join ', ')"
    }
    # R10: a catalogue of real XML through Get-SelfXLocalizedActions and Select-SelfXSettingsActions. Only the plain text of exactly one
    # element Settings counts; every other form hides the action, and no value reaches the log.
    & {
        . ([scriptblock]::Create((Get-FunctionText 'Select-SelfXSettingsActions')))
        $script:xmlLog = New-Object System.Collections.Generic.List[string]
        function Write-SelfXLog { param($Message, $Level) $script:xmlLog.Add("$Level|$Message") }
        $zwsp = [char]0x200B
        $cases = [ordered]@{
            'S_Valid'      = @('<Settings>bluetooth</Settings>', $true)
            'S_Two'        = @('<Settings>bluetooth</Settings><Settings>display</Settings>', $false)
            'S_TwoSame'    = @('<Settings>bluetooth</Settings><Settings>bluetooth</Settings>', $false)
            'S_Attribute'  = @('<Settings mark="x">bluetooth</Settings>', $false)
            'S_Child'      = @('<Settings><b>bluetooth</b></Settings>', $false)
            'S_Comment'    = @('<Settings>blue<!--x-->tooth</Settings>', $false)
            'S_Cdata'      = @('<Settings><![CDATA[bluetooth]]></Settings>', $false)
            'S_Space'      = @('<Settings> bluetooth</Settings>', $false)
            'S_LineBreak'  = @("<Settings>bluetooth`n</Settings>", $false)
            'S_Empty'      = @('<Settings></Settings>', $false)
            'S_Missing'    = @('', $false)
            'S_ZeroWidth'  = @("<Settings>blue$($zwsp)tooth</Settings>", $false)
            'S_CharRef'    = @('<Settings>blue&#116;ooth</Settings>', $true)
        }
        $actionsXml = foreach ($id in $cases.Keys) { "<Action Id=""$id""><Name>$id</Name>$($cases[$id][0])<Context>Settings</Context><TerminalServer>Hide</TerminalServer><Plain>Device_Bluetooth</Plain></Action>" }
        $actionsXml = @($actionsXml) + '<Action Id="S_ActionAttribute" Settings="bluetooth"><Name>S_ActionAttribute</Name><Context>Settings</Context><TerminalServer>Hide</TerminalServer><Plain>Device_Bluetooth</Plain></Action>'
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.LoadXml("<Actions><Quick_Solution/><Detailed_Solution>$($actionsXml -join '')</Detailed_Solution></Actions>")
        $rows = @(Get-SelfXLocalizedActions -Catalog $doc -Section 'Detailed_Solution')
        Assert-True ($rows.Count -eq ($cases.Count + 1)) "Real XML: every action is read ($($rows.Count))"
        $shown = @(Select-SelfXSettingsActions $rows | ForEach-Object Id)
        $expected = @($cases.Keys | Where-Object { $cases[$_][1] })
        Assert-True (($shown -join ',') -ceq ($expected -join ',')) "Real XML: only a plain page of the list stays visible (shown: $($shown -join ', '))"
        Assert-True (@($rows | Where-Object Id -eq 'S_CharRef')[0].Settings -ceq 'bluetooth') 'Real XML: a character reference gives the plain page name'
        Assert-True ($script:xmlLog.Count -eq ($rows.Count - $expected.Count)) "Real XML: one warning per hidden action ($($script:xmlLog.Count))"
        Assert-True (($script:xmlLog -join ' ') -notmatch '(?i)bluetooth|display|tooth') "Real XML: no value of the catalogue in the log ($($script:xmlLog -join ' | '))"
    }
    # Select-SelfXSettingsActions of the window: an action whose page is not on the fixed list is hidden; the value is not logged.
    & {
        . ([scriptblock]::Create((Get-FunctionText 'Select-SelfXSettingsActions')))
        $script:settingsLog = New-Object System.Collections.Generic.List[string]
        function Write-SelfXLog { param($Message, $Level) $script:settingsLog.Add("$Level|$Message") }
        $rows = @(
            [pscustomobject]@{ Id = 'A'; Context = 'Settings'; Settings = 'bluetooth' },
            [pscustomobject]@{ Id = 'B'; Context = 'Settings'; Settings = 'ms-settings:secret-page' },
            [pscustomobject]@{ Id = 'C'; Context = 'User'; Settings = '' },
            [pscustomobject]@{ Id = 'D'; Context = 'Settings'; Settings = 'Bluetooth' },
            [pscustomobject]@{ Id = 'E'; Context = 'Settings'; Settings = 'bluetooth ' },
            [pscustomobject]@{ Id = 'F'; Context = 'Settings'; Settings = '' },
            [pscustomobject]@{ Id = 'G'; Context = 'Link'; Settings = 'bluetooth' },
            [pscustomobject]@{ Id = 'H'; Context = 'Settings'; Settings = 'windowsupdate-action' })
        Assert-True ((@(Select-SelfXSettingsActions $rows) | ForEach-Object Id) -join ',' -ceq 'A,C,G') 'Settings actions: only a page of the fixed list is shown, other actions stay'
        Assert-True ($script:settingsLog.Count -eq 5 -and @($script:settingsLog | Where-Object { $_ -notlike 'Warning|*' }).Count -eq 0) "Settings actions: one warning per hidden action ($($script:settingsLog.Count))"
        Assert-True (($script:settingsLog -join ' ') -notmatch 'secret') 'Settings actions: the value of the catalogue is not logged'
    }
    Assert-True ($guiText.Contains('$Global:SelfX_Detailed_Actions = @(Select-SelfXSettingsActions $Global:SelfX_Detailed_Actions)') -and $guiText.Contains('$Global:SelfX_Quick_Actions = @(Select-SelfXSettingsActions $Global:SelfX_Quick_Actions)')) 'Settings actions: both lists are filtered'
    Assert-True ($guiText.IndexOf('Select-SelfXSettingsActions $Global:SelfX_Quick_Actions') -lt $guiText.IndexOf('Initialize-SelfXActionDetails -Actions')) 'Settings actions: filtered before the list is built'
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    $client = Get-TestActions 'Client'

    # --- "Show more solutions" -------------------------------------------------------------------------------------------------
    $closed = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $false
    Assert-True (@($closed.Shown).Count -eq $client.Quick.Count) 'Closed: only the simple solutions'
    Assert-True (@($closed.Shown | Where-Object { $client.Detailed -contains $_ }).Count -eq 0) 'Closed: no more specific solution'
    Assert-True ($closed.ShowMore -and $closed.MoreCount -gt 0 -and -not $closed.Expanded) 'Closed: the button shows the number of further solutions'
    $twin = @($client.Detailed | Where-Object Id -eq 'D_Outlook_TeamsAddIn')
    Assert-True ($twin.Count -eq 1) 'Catalogue: D_Outlook_TeamsAddIn has the same name and script as Q_Outlook_TeamsAddIn'
    $keys = @($client.Detailed | Where-Object { -not $_.Part_Of } | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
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
    Assert-True (@($search.Shown | Where-Object Id -eq 'Q_Teams').Count -eq 1 -and @($search.Shown | Where-Object Id -eq 'D_Teams_DoesNotOpen').Count -eq 0) 'Search while closed: a hit of a more specific entry shows its solution once'
    $searchIcon = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'virus' -Expanded $false
    Assert-True (@($searchIcon.Shown | Where-Object Id -eq 'D_Defender_QuickScan').Count -eq 1) 'Search while closed finds a more specific solution with its own row'

    # --- One solution per script (Part_Of) ------------------------------------------------------------------------------------------
    foreach ($culture in $languageNames) {
        [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language $culture)
        $lang = Get-TestActions 'Client'
        $all = Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search '' -Expanded $true
        $scriptsShown = @($all.Shown | Where-Object Script | ForEach-Object { $_.Script.ToLowerInvariant() })
        Assert-True ($scriptsShown.Count -eq @($scriptsShown | Select-Object -Unique).Count) "${culture}: every script has one row"
        Assert-True (@($lang.All | Where-Object Script | Where-Object { $scriptsShown -notcontains $_.Script }).Count -eq 0) "${culture}: every script of the catalogue has a row"
        $members = @($lang.All | Where-Object Part_Of)
        Assert-True ($members.Count -eq 35) "${culture}: 35 entries belong to a simple solution ($($members.Count))"
        foreach ($member in $members) {
            $row = @($all.Shown | Where-Object Id -eq $member.Part_Of)[0]
            Assert-True ($null -ne $row -and $row.Script -ceq $member.Script -and @($row.AlsoFor -split "`n") -ccontains $member.Title) "${culture}: $($member.Part_Of) starts the script of $($member.Id) and names it under Also for"
            # Every search word fits its entry; the whole view is built for each word in German and English, in the other languages for the name
            # (the view is the same code in every language, and this loop has more than 7000 words).
            Assert-True (@($member.Keywords | Where-Object { -not (Test-SelfXActionMatch -Action $member -Search $_) }).Count -eq 0) "${culture}: every search word of $($member.Id) fits it"
            foreach ($word in @(@($member.Name) + $(if ($culture -in 'de', 'en') { @($member.Keywords) }))) {
                $hit = Get-SelfXActionView -Quick $lang.Quick -Detailed $lang.Detailed -Search $word -Expanded $false
                Assert-True (-not $hit.Partial -and @($hit.Shown | Where-Object Id -eq $member.Part_Of).Count -eq 1) "${culture}: '$word' of $($member.Id) finds $($member.Part_Of)"
            }
        }
        Assert-True (-not [string]::IsNullOrWhiteSpace((Get-SelfXString 'Also_For_Label'))) "${culture}: text Also_For_Label"
    }
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    $client = Get-TestActions 'Client'
    $camera = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'teams camera' -Expanded $false
    $cameraRow = @($camera.Shown | Where-Object Id -eq 'Q_Teams')[0]
    Assert-True ($cameraRow.SearchMatch -ceq 'The Teams camera is frozen or not visible') "Search: the row names the entry that fits ($($cameraRow.SearchMatch))"
    [void](Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'teams' -Expanded $false)
    Assert-True ($cameraRow.SearchMatch -ceq '') 'Search: a general word that fits the solution and many of its entries names none'
    [void](Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'teams camera' -Expanded $false)
    [void](Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search '' -Expanded $false)
    Assert-True ($cameraRow.SearchMatch -ceq '') 'Without a search no entry is named'
    $exact = Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'Error 0x80071129' -Expanded $false
    $exactRow = @($exact.Shown | Where-Object Id -eq 'Q_OneDrive_Chkdsk')[0]
    Assert-True (@($exactRow.SearchMatch -split '; ') -ccontains 'Error 0x80071129') "Search: the entry is named also when the solution itself fits ($($exactRow.SearchMatch))"
    Assert-True ($guiText.Contains('Value="{Binding RowHelp}"') -and (Get-FunctionText 'Update-SelfXActionList').Contains("Get-SelfXString 'Also_For_Label'")) 'Screen readers: the help text of a row names the entries that fit'
    [void](Get-SelfXActionView -Quick $client.Quick -Detailed $client.Detailed -Search 'teams meeting' -Expanded $false)
    Assert-True ($cameraRow.SearchMatch -cmatch '^[^;]+; [^;]+; [^;]+ \(\+[1-9]\d*\)$') "Search: three entries and the number of the further ones ($($cameraRow.SearchMatch))"
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'de')
    $deClient = Get-TestActions 'Client'
    foreach ($specific in 'Teams Besprechung', 'Teams hängt') {
        $deView = Get-SelfXActionView -Quick $deClient.Quick -Detailed $deClient.Detailed -Search $specific -Expanded $false
        Assert-True ([bool]@($deView.Shown | Where-Object Id -eq 'Q_Teams')[0].SearchMatch) "Search '$specific': entries are named although the solution itself fits"
    }
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    function New-PartRow([string]$Id, [string]$Script, [string]$PartOf, [string]$Name, [string[]]$Words = @(), [string]$Context = 'User') {
        [pscustomobject]@{ Id = $Id; Script = $Script; Part_Of = $PartOf; Name = $Name; Title = $Name; ShortExplanation = ''; Keywords = $Words; Context = $Context; AlsoFor = ''; SearchMatch = '' }
    }
    $main = New-PartRow 'Q_A' 'A.ps1' '' 'Alpha'
    $good = New-PartRow 'D_Good' 'a.PS1' 'Q_A' 'Good red' @('one')
    $good2 = New-PartRow 'D_Good2' 'A.ps1' 'Q_A' 'Good blue' @('two')
    $wrong = @(
        (New-PartRow 'D_OtherScript' 'B.ps1' 'Q_A' 'Other script'), (New-PartRow 'D_Missing' 'A.ps1' 'Q_None' 'Missing owner'), (New-PartRow 'D_Self' 'A.ps1' 'D_Self' 'Itself'),
        (New-PartRow 'D_Chain' 'A.ps1' 'D_Good' 'Chain'), (New-PartRow 'D_Case' 'A.ps1' 'q_a' 'Other case'), (New-PartRow 'D_System' 'A.ps1' 'Q_A' 'System' @() 'System'),
        (New-PartRow 'D_NoScript' '' 'Q_A' 'No script'), (New-PartRow 'D_Plain' 'A.ps1' '' 'Company entry'))
    $parts = Get-SelfXActionView -Quick @($main) -Detailed @(@($good, $good2) + $wrong) -Search '' -Expanded $true
    Assert-True ((@($parts.Shown | ForEach-Object Id) -join ',') -ceq (@('Q_A') + @($wrong | ForEach-Object Id) -join ',')) "Part_Of: only an entry with the same script and Context gives up its row ($(@($parts.Shown | ForEach-Object Id) -join ','))"
    Assert-True ($parts.MoreCount -eq $wrong.Count -and $main.AlsoFor -ceq "Good red`nGood blue") 'Part_Of: the button does not count such entries, the solution names them'
    $words = Get-SelfXActionView -Quick @($main) -Detailed @($good, $good2) -Search 'red one' -Expanded $false
    Assert-True (@($words.Shown).Count -eq 1 -and -not $words.Partial -and $main.SearchMatch -ceq 'Good red') 'Part_Of: all words of one entry'
    $mixed = Get-SelfXActionView -Quick @($main) -Detailed @($good, $good2) -Search 'one two' -Expanded $false
    Assert-True (@($mixed.Shown).Count -eq 1 -and $mixed.Partial -and $main.SearchMatch -ceq 'Good red; Good blue') 'Part_Of: words of two different entries are only a hit for some words'
    $alone = Get-SelfXActionView -Quick @() -Detailed @($good, $good2) -Search '' -Expanded $true
    Assert-True (@($alone.Shown).Count -eq 2) 'Part_Of: without the simple solution both entries have their own row'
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
    function Get-TestView($Set, [string]$Search, [bool]$Expanded = $false) { Get-SelfXActionView -Quick $Set.Quick -Detailed $Set.Detailed -Search $Search -Expanded $Expanded }
    function Get-TestIds($View) { @($View.Shown | ForEach-Object { $_.Id }) }
    $distinctCount = @((Get-TestView $client '' $true).Shown).Count
    # With the delivered search words "outlook slow" fits Q_Outlook with all words: no search for any word.
    $slow = Get-TestView $client 'outlook slow'
    Assert-True (-not $slow.Partial -and (Get-TestIds $slow) -contains 'Q_Outlook') "English: 'outlook slow' finds Q_Outlook with all words, not Partial ($((Get-TestIds $slow) -join ','))"
    $any = Get-TestView $client 'outlook printer'
    Assert-True (@($client.All | Where-Object { Test-SelfXActionMatch -Action $_ -Search 'outlook printer' }).Count -eq 0) 'Catalogue: no solution fits both words of "outlook printer"'
    Assert-True ($any.Partial -and $any.Searching -and -not $any.ShowMore -and ((Get-TestIds $any)[0..1] -join ',') -eq 'D_Device_PrinterQueue,D_Device_GpUpdate' -and (Get-TestIds $any) -contains 'Q_Outlook') "'outlook printer': Partial, the rarer word (printer) first, the print queue before the group policy ($((Get-TestIds $any) -join ','))"
    $anyKeys = @($any.Shown | ForEach-Object { "$($_.Name)|$($_.Script)".ToLowerInvariant() })
    Assert-True ($anyKeys.Count -eq @($anyKeys | Select-Object -Unique).Count -and @($any.Shown | Where-Object { $client.All -notcontains $_ }).Count -eq 0) "'outlook printer': only solutions of this device, every name and script once"
    $mine = Get-TestView $client 'my outlook is slow'
    Assert-True ($mine.Partial -and (Get-TestIds $mine)[0] -eq 'Q_Outlook') "'my outlook is slow': Q_Outlook first ($(@(Get-TestIds $mine | Select-Object -First 3) -join ','))"

    # Rule for very common words: more than half of the offered solutions, from 10 solutions on.
    function New-TestSet([int]$Total, [int]$Common) {
        $list = for ($i = 1; $i -le $Total; $i++) { [pscustomobject]@{ Id = "S$i"; Name = $(if ($i -le $Common) { "common $i" } else { "other $i" }); Script = "S$i.ps1"; ShortExplanation = ''; Keywords = [string[]]@() } }
        $list[$Total - 1].Keywords = [string[]]@('rare')
        [pscustomobject]@{ Quick = @($list); Detailed = @() }
    }
    $half = Get-TestView (New-TestSet 10 5) 'common rare'
    Assert-True ($half.Partial -and @($half.Shown).Count -eq 6 -and (Get-TestIds $half)[0] -eq 'S10') "Exactly half (5 of 10): the word counts, rare word first ($((Get-TestIds $half) -join ','))"
    $above = Get-TestView (New-TestSet 11 6) 'common rare'
    Assert-True ($above.Partial -and ((Get-TestIds $above) -join ',') -eq 'S11') "Just above half (6 of 11): the word is left out ($((Get-TestIds $above) -join ','))"
    $ten = Get-TestView (New-TestSet 10 6) 'common rare'
    Assert-True ($ten.Partial -and ((Get-TestIds $ten) -join ',') -eq 'S10') "10 solutions, word in 6: left out ($((Get-TestIds $ten) -join ','))"
    $nine = Get-TestView (New-TestSet 9 8) 'common rare'
    Assert-True ($nine.Partial -and @($nine.Shown).Count -eq 9 -and (Get-TestIds $nine)[0] -eq 'S9') "9 solutions, word in 8: the rule does not apply below 10 ($((Get-TestIds $nine) -join ','))"
    $onlyCommon = Get-TestView (New-TestSet 10 10) 'common zzz-no-such-text'
    Assert-True (-not $onlyCommon.Partial -and @($onlyCommon.Shown).Count -eq 0 -and $onlyCommon.Searching) 'Only a very common word fits: empty list, not Partial'
    $twoCommon = Get-TestView (New-TestSet 12 12) 'common other zzz-no-such-text'
    Assert-True (-not $twoCommon.Partial -and @($twoCommon.Shown).Count -eq 0) 'Only very common words: empty list, not Partial'
    $serverAny = Get-TestView $server 'outlook printer'
    Assert-True (@($serverAny.Shown | Where-Object { $server.All -notcontains $_ }).Count -eq 0 -and ($serverAny.Partial -eq [bool]@($serverAny.Shown).Count)) 'Terminal server: the list for any word holds only solutions shown there'
    $serverCommon = Get-TestView $server 'teams zzz-no-such-text'
    $serverTeams = @(@($server.Quick + $server.Detailed) | Where-Object { Test-SelfXActionMatch -Action $_ -Search 'teams' } | ForEach-Object { "$($_.Name)|$($_.Script)" } | Select-Object -Unique).Count
    $serverTotal = @(@($server.Quick + $server.Detailed) | ForEach-Object { "$($_.Name)|$($_.Script)" } | Select-Object -Unique).Count
    $expectServer = -not (($serverTotal -ge 10) -and ($serverTeams -gt $serverTotal / 2))
    Assert-True ([bool]$serverCommon.Partial -eq $expectServer) "Terminal server: the rule counts the solutions offered there ($serverTeams of $serverTotal fit 'teams')"

    # Order: more matching words first, then rarer words, then the order of the lists.
    $makeAction = { param($Id, $Name, $Words) [pscustomobject]@{ Id = $Id; Name = $Name; Script = "$Id.ps1"; ShortExplanation = ''; Keywords = [string[]]$Words } }
    $z1 = & $makeAction 'Z1' 'Teams chat' @(); $w = & $makeAction 'W' 'Camera' @(); $z2 = & $makeAction 'Z2' 'Teams call' @()
    $y = & $makeAction 'Y' 'Printer' @(); $x = & $makeAction 'X' 'Teams camera' @()
    $order = Get-SelfXActionView -Quick @($z1, $w, $z2) -Detailed @($y, $x) -Search 'teams printer camera' -Expanded $false
    Assert-True ($order.Partial -and ((Get-TestIds $order) -join ',') -eq 'X,Y,W,Z1,Z2') "Order: two words before one rare word, then the rarer word, then the list ($((Get-TestIds $order) -join ','))"
    $v = & $makeAction 'V' 'Teams printer camera' @()
    $allWords = Get-SelfXActionView -Quick @($z1, $w) -Detailed @($y, $v) -Search 'teams printer camera' -Expanded $false
    Assert-True (-not $allWords.Partial -and ((Get-TestIds $allWords) -join ',') -eq 'V') 'A solution that fits all words: only that one'
    $dupe = [pscustomobject]@{ Id = 'Y2'; Name = 'Printer'; Script = 'Y.ps1'; ShortExplanation = ''; Keywords = [string[]]@('sound') }
    $twin = Get-SelfXActionView -Quick @($y) -Detailed @($dupe) -Search 'printer sound zzz-no-such-text' -Expanded $false
    Assert-True ($twin.Partial -and ((Get-TestIds $twin) -join ',') -eq 'Y') 'The same name and script once, with the words of both'
    $listOne = Get-SelfXActionView -Quick @($y) -Detailed @($null) -Search 'printer zzz-no-such-text' -Expanded $false
    Assert-True ($listOne.Partial -and $listOne.Shown -is [array] -and @($listOne.Shown).Count -eq 1) 'One solution for any word (also $null in the list): the list stays a list'

    # Words and hits.
    Assert-True (((@(Get-SelfXAnyWords -Search 'Teams TEAMS teams sound')) -join ',') -eq 'Teams,sound') 'Any word: each word once, case does not matter'
    Assert-True ((@(Get-SelfXAnyWords -Search 'a b c d e f g h i j')).Count -eq 8) 'Any word: at most 8 words'
    $hits = Get-SelfXActionWordHits -Actions @($x, $null, $y, $z1) -Words @('teams', 'zzz', 'PRINTER')
    Assert-True ($hits.Count -eq 3 -and (@($hits[0]) -join ',') -eq '0,3' -and $hits[1].Length -eq 0 -and (@($hits[2]) -join ',') -eq '2') 'Hits: positions per word, case does not matter, $null fits nothing'
    Assert-True ((Get-SelfXActionWordHits -Actions @([pscustomobject]@{ Name = $null; ShortExplanation = $null; Keywords = $null }) -Words @('x'))[0].Length -eq 0) 'Hits: an action without texts (no exception)'

    # Signs, invisible characters and other special input: no exception, never the whole catalogue.
    $special = @('[', ']', '(', ')', '*', '+', '?', '\', '$(x)', '`', '"', "'", '%', [string][char]1, [string][char]0x00AD, [string][char]0x200B, [string][char]0x200D,
        [char]::ConvertFromUtf32(0x1F600), "e$([char]0x0301)", ('x' * 100), "$([char]0x200B)$([char]0x00AD)")
    foreach ($s in $special) {
        $label = (@($s.ToCharArray() | Select-Object -First 4 | ForEach-Object { 'U+{0:X4}' -f [int]$_ }) -join ' ')
        $alone = Get-TestView $client $s $true
        Assert-True (-not $alone.Partial -and ((-not $alone.Searching) -or @($alone.Shown).Count -lt $distinctCount)) "Special input alone ($label): never the whole catalogue as a search hit"
        $combined = Get-TestView $client "blablubb $s"
        Assert-True (-not $combined.Partial -and @($combined.Shown).Count -eq 0) "Special input with a word without a hit ($label): nothing found, not Partial"
        $withOutlook = Get-TestView $client "outlook $s"
        Assert-True (@($withOutlook.Shown).Count -gt 0 -and @($withOutlook.Shown).Count -lt $distinctCount) "Special input next to 'outlook' ($label): no exception, never the whole catalogue"
    }
    foreach ($invisible in [string][char]0x200B, [string][char]0x00AD, [string][char]1, '-', '- -') {
        $alone = Get-TestView $client $invisible
        Assert-True (-not $alone.Searching -and -not $alone.Partial) "A search of only signs or invisible characters counts as empty ($([int][char]$invisible[0]))"
    }
    $tab = Get-TestView $client "blablubb`toutlook"
    Assert-True ($tab.Partial -and (Get-TestIds $tab) -contains 'Q_Outlook') 'A tab separates words'
    Assert-True (((@(Get-SelfXSearchWords -Search "a $([char]0x200B) - b")) -join ',') -eq 'a,b') 'Words of a search: only words with a letter or a digit'

    # Nothing changes: one word, no hit at all, an empty search.
    $oneWord = Get-TestView $client 'zzz-no-such-text'
    Assert-True (-not $oneWord.Partial -and @($oneWord.Shown).Count -eq 0 -and $oneWord.Searching) 'One word without a hit: nothing found, not Partial'
    foreach ($text in 'zzz-no-such-text yyy-no-such-text', ('zzz-no-such-text ' * 12).Trim()) {
        $noHit = Get-TestView $client $text $true
        Assert-True (-not $noHit.Partial -and @($noHit.Shown).Count -eq 0 -and -not $noHit.ShowMore) 'Several words without any hit: nothing found, not Partial'
    }
    foreach ($text in '', '   ', $null) {
        $emptySearch = Get-TestView $client $text
        Assert-True (-not $emptySearch.Partial -and -not $emptySearch.Searching -and $emptySearch.ShowMore) 'Empty search: the normal list, not Partial'
    }

    # A solution that the policy blocks (R4) is not offered by the search for any word either.
    $blockedCatalog = $catalogXml.Clone()
    $blockedPolicy = New-SelfXPolicyResult
    $blockedPolicy.State = 'Applied'
    $blockedPolicy.Blocked = @('Q_Outlook')
    Assert-True ((Remove-SelfXPolicyBlockedActions -Policy $blockedPolicy -Catalog $blockedCatalog) -gt 0) 'Policy: Q_Outlook and the entries of its script are removed'
    $blockedQuick = @(Get-SelfXLocalizedActions -Catalog $blockedCatalog -Section 'Quick_Solution')
    $blockedDetailed = @(Get-SelfXLocalizedActions -Catalog $blockedCatalog -Section 'Detailed_Solution')
    Initialize-SelfXActionDetails -Actions @($blockedQuick + $blockedDetailed) -Mode 'Client'
    $blockedView = Get-SelfXActionView -Quick $blockedQuick -Detailed $blockedDetailed -Search 'outlook printer' -Expanded $false
    Assert-True ($blockedView.Partial -and @($blockedView.Shown | Where-Object { $_.Script -eq 'SelfX_Outlook_Reboot.ps1' }).Count -eq 0) 'Policy: a blocked action does not appear in the search for any word'

    # The search for any word only reads and sorts: nothing is started, logged or delayed, no pattern is built from the search text.
    foreach ($name in 'Get-SelfXActionView', 'Get-SelfXActionWordHits', 'Get-SelfXAnyWords', 'Get-SelfXSearchWords') {
        Assert-True ((Get-FunctionText $name) -notmatch '(?i)Run_Remediation|Start-|Invoke-|Open-|Show-SelfX|Write-SelfXLog|Process|Uri|Sleep|\[regex\]|-match \$|-like \$') "$name starts, opens, logs and waits for nothing and builds no pattern"
    }
    $viewText = Get-FunctionText 'Get-SelfXActionView'
    Assert-True ($viewText.Contains('$CommonWordMaxShare = 0.5') -and $viewText.Contains('$CommonWordMinSolutions = 10')) 'Limits of the rule for very common words as named constants (0.5, 10)'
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

    # Hint for the search for any word (F7): the text, "Help and support" when the help is offered, the pointer above it.
    $part = Get-SelfXSearchHint -Search 'outlook printer' -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
    Assert-True ("$($part.NoResults)|$($part.Partial)|$($part.Help)" -eq 'False|True|True') 'Partial list: the hint says so, with "Help and support"'
    $part = Get-SelfXSearchHint -Search 'outlook printer' -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $false -Partial $true
    Assert-True ("$($part.Partial)|$($part.Help)" -eq 'True|False') 'Partial list without help in the navigation: no help button'
    $part = Get-SelfXSearchHint -Search 'outlook printer' -ShownCount 0 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
    Assert-True ("$($part.NoResults)|$($part.Partial)|$($part.Help)" -eq 'True|False|True') 'Partial without any solution: "I found nothing", not the Partial hint'
    $part = Get-SelfXSearchHint -Search 'outlook printer' -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true
    Assert-True ("$($part.NoResults)|$($part.Partial)|$($part.Help)" -eq 'False|False|False') 'A list that is not Partial: no hint'
    foreach ($empty in '', '   ', $null) {
        $part = Get-SelfXSearchHint -Search $empty -ShownCount 4 -FixRows $fixRows -StatusShown $true -HelpShown $true -Partial $true
        Assert-True (-not ($part.NoResults -or $part.Partial -or $part.Status -or $part.Help)) 'Empty search: no hint, also with Partial'
    }
    $panelText = Get-FunctionText 'Update-SelfXSearchHintPanel'
    Assert-True ($panelText.IndexOf('$NoResultsPanel.Visibility') -lt $panelText.IndexOf('$NoResults_Text.Text') -and $panelText.Contains('$Hint.NoResults -or $Hint.Partial') -and $panelText -notmatch 'Focus') 'Hint: visible first, then the text (live region); the focus stays in the search field'
    $pointerAt = $guiText.IndexOf('<DockPanel Name="StatusPointerPanel">'); $noResultsAt = $guiText.IndexOf('<StackPanel Name="NoResultsPanel">')
    Assert-True ($pointerAt -gt 0 -and $pointerAt -lt $noResultsAt -and $panelText.Contains('$NoResultsPanel.Margin')) 'The pointer to the device status stands above the hint (also for Tab and screen readers); the lower part has the space'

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
        'StatusHead_Action', 'More_Solutions_Show', 'More_Solutions_Hide', 'More_Solutions_Hint', 'Solution_Info_Hide', 'Also_For_Label', 'Health_FixBlocked_Line', 'Health_Settings_Hint',
        'StatusHead_Partial_One', 'StatusHead_Partial_Many', 'Problem_Chip_Selected', 'Search_NoResults_Text', 'Search_Partial_Text', 'Search_Clear_Button', 'Search_Status_Text', 'Search_Status_Button')
    $withCount = 'StatusHead_Fix_One', 'StatusHead_Fix_Many', 'StatusHead_Look_One', 'StatusHead_Look_Many', 'StatusHead_Soon_One', 'StatusHead_Soon_Many', 'More_Solutions_Show', 'Health_FixBlocked_Line',
        'StatusHead_Partial_One', 'StatusHead_Partial_Many'
    # Search words (Catalog/Search) in every file: the Ids of en.xml, valid words, no duplicates per entry; chips in the language of the file.
    $en = New-Object System.Xml.XmlDocument
    $en.Load((Join-Path $sources 'Languages\en.xml'))
    $enIds = @($en.SelectNodes('/SelfX_Language/Catalog/Search/Entry') | ForEach-Object { $_.GetAttribute('Id') } | Sort-Object)
    $enChips = @($Global:SelfX_ProblemChipIds | ForEach-Object { $en.SelectSingleNode("/SelfX_Language/UI/Problem_Chip_$_").InnerText })
    # Chip texts that are the same as in English because the word is the same in that language (culture = list of texts).
    # Every other English chip text is an error.
    $sameWord = @{ id = @('printer'); nl = @('printer') }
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
        # F9: the chip of the printer shows the print queue and the group policy ("printer missing"), and not half of the catalogue.
        $printerView = Get-SelfXActionView -Quick $actions.Quick -Detailed $actions.Detailed -Search ([string](Get-SelfXString 'Problem_Chip_Printer')) -Expanded $false
        $printerIds = @($printerView.Shown | ForEach-Object Id)
        Assert-True (-not $printerView.Partial -and ($printerIds -contains 'D_Device_PrinterQueue') -and ($printerIds -contains 'D_Device_GpUpdate') -and $printerIds.Count -le 10) "$($file.Name): the chip of the printer shows the print queue and the group policy ($($printerIds -join ','))"
    }
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'de')
    Assert-True ((Get-SelfXString 'Search_Label') -eq 'Was funktioniert nicht?' -and (Get-SelfXString 'StatusHead_OK') -eq 'Dein Gerät ist in Ordnung.' -and (Get-SelfXString 'StatusHead_Fix_Many' 2) -eq 'Ich habe 2 Dinge gefunden, die ich beheben kann.') 'German texts in Du form'
    $deActions = Get-TestActions 'Client'
    $deFix = @(Get-SelfXFixSearchRows -Ids $Global:SelfX_FixSearchIds)
    $deSlow = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'outlook langsam' -Expanded $false
    Assert-True (-not $deSlow.Partial -and @($deSlow.Shown | Where-Object Id -eq 'Q_Outlook').Count -eq 1) "German: 'outlook langsam' finds Q_Outlook with all words ($(@($deSlow.Shown | ForEach-Object Id) -join ','))"
    $dePrint = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'outlook drucker' -Expanded $false
    Assert-True ($dePrint.Partial -and ((@($dePrint.Shown | Select-Object -First 2 | ForEach-Object Id) -join ',') -eq 'D_Device_PrinterQueue,D_Device_GpUpdate')) "German: 'outlook drucker' is Partial, D_Device_PrinterQueue first, then D_Device_GpUpdate ($(@($dePrint.Shown | Select-Object -First 3 | ForEach-Object Id) -join ','))"
    $deNot = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'drucker geht nicht' -Expanded $false
    Assert-True (-not $deNot.Partial -and (@($deNot.Shown | ForEach-Object Id) -join ',') -eq 'D_Device_PrinterQueue') "German: 'drucker geht nicht' fits D_Device_PrinterQueue with all words, only that one ($(@($deNot.Shown | ForEach-Object Id) -join ','))"
    $dePrintCan = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'ich kann nicht drucken' -Expanded $false
    $dePrintHint = Get-SelfXSearchHint -Search 'ich kann nicht drucken' -ShownCount @($dePrintCan.Shown).Count -FixRows $deFix -StatusShown $true -HelpShown $true -Partial ([bool]$dePrintCan.Partial)
    Assert-True (-not $dePrintCan.Partial -and (@($dePrintCan.Shown | ForEach-Object Id) -join ',') -eq 'D_Device_PrinterQueue' -and -not $dePrintHint.Partial -and -not $dePrintHint.NoResults) "German: 'ich kann nicht drucken' finds only D_Device_PrinterQueue, without the hint for some words ($(@($dePrintCan.Shown | ForEach-Object Id) -join ','))"
    foreach ($pair in @(@('Drucker fehlt', 'D_Device_GpUpdate'), @('Drucker druckt nicht', 'D_Device_PrinterQueue'), @('Druckauftrag hängt', 'D_Device_PrinterQueue'), @('Druckerwarteschlange', 'D_Device_PrinterQueue'))) {
        $found = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search $pair[0] -Expanded $false
        Assert-True (-not $found.Partial -and (@($found.Shown | ForEach-Object Id) -join ',') -eq $pair[1]) "German: '$($pair[0])' finds only $($pair[1]) ($(@($found.Shown | ForEach-Object Id) -join ','))"
    }
    foreach ($word in 'Papierstau', 'Toner') {
        $found = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search $word -Expanded $false
        Assert-True (@($found.Shown).Count -eq 0) "German: '$word' finds nothing (no action can help)"
    }
    $deMine = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'mein outlook ist langsam' -Expanded $false
    Assert-True ($deMine.Partial -and $deMine.Shown[0].Id -eq 'Q_Outlook') "German: 'mein outlook ist langsam': Q_Outlook first ($(@($deMine.Shown | Select-Object -First 3 | ForEach-Object Id) -join ','))"
    $deBla = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'blablubb e' -Expanded $false
    $deBlaHint = Get-SelfXSearchHint -Search 'blablubb e' -ShownCount @($deBla.Shown).Count -FixRows $deFix -StatusShown $true -HelpShown $true -Partial ([bool]$deBla.Partial)
    Assert-True (-not $deBla.Partial -and @($deBla.Shown).Count -eq 0 -and $deBlaHint.NoResults -and -not $deBlaHint.Partial) "German: 'blablubb e': nothing found (before 64), the text for no hit"
    $deUpdate = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search 'update hängt' -Expanded $false
    $deUpdateHint = Get-SelfXSearchHint -Search 'update hängt' -ShownCount @($deUpdate.Shown).Count -FixRows $deFix -StatusShown $true -HelpShown $true -Partial ([bool]$deUpdate.Partial)
    Assert-True ($deUpdateHint.Status -and $deUpdateHint.Partial) "German: 'update hängt': the pointer to the device status (above) and the hint for some words"
    $deUpdateServer = Get-SelfXSearchHint -Search 'update hängt' -ShownCount @($deUpdate.Shown).Count -FixRows $deFix -StatusShown $false -HelpShown $true -Partial ([bool]$deUpdate.Partial)
    Assert-True (-not $deUpdateServer.Status) "German: 'update hängt' without a device status (terminal server): no pointer"
    foreach ($pair in @(@('Q_Outlook', 'Email geht nicht'), @('D_Device_NoSound', 'Headset kein Ton'), @('Q_Network_Restart', 'WLAN langsam'))) {
        $found = Get-SelfXActionView -Quick $deActions.Quick -Detailed $deActions.Detailed -Search $pair[1] -Expanded $false
        Assert-True (-not $found.Partial -and @($found.Shown | Where-Object Id -eq $pair[0]).Count -eq 1) "German: '$($pair[1])' finds $($pair[0]) with all words"
    }
    Assert-True ((Get-SelfXString 'Search_Partial_Text') -eq 'Keine Lösung passt zu allen Wörtern – das passt zu einigen davon.') 'German hint for the search for any word, with a full stop'
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
    Assert-True ((Get-SelfXString 'Search_Partial_Text') -eq 'No solution matches all the words – these match some of them.') 'English hint for the search for any word, with a full stop'
    $stops = @{ bn = [string][char]0x0964; hi = [string][char]0x0964; ja = [string][char]0x3002; 'zh-Hans' = [string][char]0x3002; 'zh-Hant' = [string][char]0x3002; ur = [string][char]0x06D4; th = '' }
    foreach ($file in $files) {
        $doc = New-Object System.Xml.XmlDocument; $doc.Load($file.FullName)
        $value = $doc.SelectSingleNode('/SelfX_Language/UI/Search_Partial_Text').InnerText
        $culture1 = $doc.DocumentElement.GetAttribute('Culture')
        $stop = $(if ($stops.ContainsKey($culture1)) { $stops[$culture1] } else { '.' })
        if ($stop) { Assert-True ($value.EndsWith($stop)) "$($file.Name): Search_Partial_Text ends with the full stop of the language" }
        else { Assert-True ([char]::IsLetter($value[$value.Length - 1]) -or [char]::GetUnicodeCategory($value[$value.Length - 1]) -in 'NonSpacingMark', 'SpacingCombiningMark') "$($file.Name): Search_Partial_Text ends without a full stop" }
    }
}
finally {
    [void](Initialize-SelfXLanguage -LanguageFolder (Join-Path $sources 'Languages') -Language 'en')
}

Write-Output "PASS: $script:assertions assertions."
