<#
.SYNOPSIS
    Tests the window of the package wizard (tools\Wizard\SelfXWizardGui.ps1) without showing it.

.DESCRIPTION
    Isolated: works in a temporary folder, changes no repository file, sends nothing, needs no .NET SDK and no IntuneWinAppUtil.exe (the
    builds use -ConfigureOnly on a fake payload). The window is created but never shown. Checks:
      - texts: every text id of the window and every question of every page exists in de and en with the same placeholders;
      - pages: every question of the console is on exactly one page;
      - look: the shared styles come from Self_X.ps1 (parsed, not run), negative cases for a changed Self_X.ps1;
      - the XAML loads in this edition (Windows PowerShell 5.1 or PowerShell 7) in light and dark, every page opens, every input has a name
        for screen readers and no text is missing;
      - checks at the field: wrong e-mail address, required value, wrong logo, assignments (empty, twice, wrong group tag or OU), next page blocked;
      - answers: the answers of the window are identical to the answers of the console with the same input (selfx-answers.json, Tool_Config.xml
        and Ticket_Config.xml of a build with -ConfigureOnly, the window's build running in the background runspace);
      - answer files: load, unknown answer, too large, not JSON; cancel of a running build leaves no half-finished output;
      - signature: an expired certificate is not offered, a valid test certificate is; the PFX password (a test value) appears nowhere: not
        in a text of the window, its title, a help text, the state, the answers or an error; the box is emptied; time stamp and additional
        signers are checked; the instructions as steps with copy values. Test certificates are created in Cert:\CurrentUser\My and
        removed at the end (no trusted root is added; a signed build is tested by Test-SelfXPackageWizard.ps1).
    Works in Windows PowerShell 5.1 and PowerShell 7 on Windows. Restarts itself with -STA when the thread is not single-threaded (WPF).

.NOTES
    Name    : Test-SelfXWizardGui.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 1.30.0
    History : 1.0.0 (2026-11-27, fubu2k) Initial version
              1.1.0 (2026-11-27, fubu2k) Page Signature (store list without expired certificates, PFX file, password never in a text, the
                                         state, the answers or the window title; time stamp; additional signers), instructions as steps
              1.2.0 (2026-11-27, fubu2k) choice of the package kind (configuration package)
              1.3.0 (2026-11-28, fubu2k) package for Windows Server: no tool field, no step pack, no .intunewin file in the result
              1.4.0 (2026-11-28, fubu2k) time stamp service: one field of the page Signature (300 characters), -NoTimestamp to the build, loaded from
                                         and saved to selfx-answers.json, never in the answers of the settings
              1.5.0 (2026-11-28, fubu2k) fake payload with Native/SelfXNative.dll
              1.6.0 (2026-11-28, fubu2k) page Basics: ProviderName and ProviderUrl; units: Phone and Hours (window = console)
              1.7.0 (2026-11-29, fubu2k) page AI help: errors at the fields, the confirmation is not saved
              1.8.0 (2026-11-29, fubu2k) fake payload with Assist/SelfX.Assist.exe
              1.9.0 (2026-11-29, fubu2k) fake payload with Search/SelfXSearch.dll
              1.10.0 (2026-11-29, fubu2k) page AI help removed with the on-premises AI interface: no page, no panel, no question of it
              1.11.0 (2026-11-29, fubu2k) fake payload without WinRT/SelfXWinRT.dll, with licence texts in Bin\Licenses; no question GreetingName
              1.12.0 (2026-11-30, fubu2k) window color of the dark theme as in Branding.ps1 (#1A1A1F)
              1.13.0 (2026-11-30, fubu2k) step 26d: color variant UiAccent and company color, preview of the status icon, foldable explanations (New-WizardGuiFoldout), page intros
              1.14.0 (2026-11-30, fubu2k) preview checks independent of the taskbar and the high contrast setting of this PC; high contrast, no shared colors, help text of the toggle, limits and missing ids of a foldout, source check of the three explanation functions
              1.15.0 (2026-12-01, fubu2k) field help (step 26e): an explanation under every field with metadata (separate list, four parts, facts, automation id and name), F1 opens and closes it, the switch "Show all explanations" (not part of the answers), texts after a change of the language, control characters removed, the default line matches the start value
              1.16.0 (2026-12-01, fubu2k) field help (step 26e-2): every build and signature field with a foldout has all four texts in en and de; negative test: a language table without the four texts of a field shows no text block, the facts and no id in brackets
              1.17.0 (2026-12-01, fubu2k) preview: one missing palette color gives the note that the colors are not available
              1.18.0 (2026-12-01, fubu2k) ticket routing by assignments: list, fields with names for screen readers, kind as a choice, errors at the field
                                         (two group tags, ;, required mail, DC= only, the same assignment twice), focus after adding and removing, the
                                         Contoso example (window = console), one script per group tag and category, group rules to copy, answer files;
                                         an entry without Kind, Value or Mail refused, kind in small letters normalized, collision and support hours with
                                         a direction mark at the field, MultiOrg off with rows builds without assignments, 34 entries with the same verdict
                                         in the answer file and the window
              1.19.0 (2026-12-02, fubu2k) B7: the start file clears PSModulePath for its own process; run with the module path of PowerShell 7, without
                                         a PSModulePath (double click) and with the one of Windows PowerShell
              1.20.0 (2026-12-02, fubu2k) B-7: page hint, focus frame room, copy button names, network targets after repeated Back and Next
              1.21.0 (2026-12-02, fubu2k) B-7 review: page hint after a change of the language, copy button texts, network targets after a blocked Next, a switch and a language change
              1.22.0 (2026-12-02, fubu2k) B4: every button of the window has an automation name; the preview button is named;
                                         A7 review: history line in this block, comment in plain ASCII
              1.23.0 (2026-12-02, fubu2k) B14: dark title bar and live change of the theme (theme value, frame, change while the window is open,
                                         fallback with a log line, loader of SelfXNative.dll, start file prefers PowerShell 7)
              1.24.0 (2026-12-02, fubu2k) B-8 review: loader negatives with the check of the window (foreign file and sub folder in Native, Native,
                                         Bin and App as junctions, list and DLL as symbolic links or a visible "skipped:" line, list too large, wrong
                                         ManifestVersion, no section), payload layout with a stand-in and with the built library (own process)
              1.25.0 (2026-12-03, fubu2k) W1: every yes/no question is a wrapping text block with the whole question as its name, more than one line
                                         at 700 px (HealthRemediation, de and en), the same block after a change of the language; the answer file
                                         selfx-answers-<version>.json of the window, on the result page and in the save dialog (after and before a build)
              1.26.0 (2026-12-04, fubu2k) R4-R: question ShowSupportPhone: the answer no of the window equals the console and writes
                                         Show_Support_Phone False, the defaults write True
              1.27.0 (2026-12-05, fubu2k) R7: the fake payload lists every part of the service (folder Service\SelfXService) in SelfX.Binaries.json
              1.28.0 (2026-12-07, fubu2k) F3: field SupportAgent (agent ID, error at the field); an answer file with an empty SupportTeams is loaded, a value is refused
              1.29.0 (2026-12-07, fubu2k) F5: switches NetworkDrives (only with the measurement) and NetworkDrivePaths (always) on the page Connection check
              1.30.0 (2026-12-09, fubu2k) Start file: the window starts with start "" and a hidden console, the start file ends at once;
                                         the probe waits for the file of the stand-in
    Exit code: 0 = all tests passed, 1 = at least one failed
#>
$ErrorActionPreference = 'Stop'
$hostExe = (Get-Process -Id $PID).Path
if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) {
    & $hostExe -NoProfile -STA -ExecutionPolicy Bypass -File $MyInvocation.MyCommand.Path
    exit $LASTEXITCODE
}
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder
$WizardFolder = Join-Path $ScriptFolder 'Wizard'
. (Join-Path $WizardFolder 'SelfXWizardGui.ps1')
. (Join-Path $ScriptFolder 'SelfXTestCertificate.ps1')

# The tests do not depend on the settings of this PC: no high contrast unless a test sets it, the taskbar is set where a test needs it.
Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $false }

$script:Failed = 0
function Assert {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name" -ForegroundColor Red; $script:Failed++ }
}
function Assert-Throws {
    param([scriptblock]$Code, [string]$Name)
    $threw = $false
    try { & $Code | Out-Null } catch { $threw = $true }
    Assert $threw $Name
}

function New-FakePayload {
    # A payload as the release archive has it (App and Config, Bin with dummy programs and SelfX.Binaries.json), made from the repository.
    param([string]$Folder)
    $repo = Join-Path $Folder 'repo'
    New-Item -ItemType Directory -Path $repo -Force | Out-Null
    Copy-Item -Path (Join-Path $RepositoryRoot 'SelfX Service\*') -Destination $repo -Recurse -Force
    $bin = Join-Path $repo 'Bin'
    if (Test-Path -LiteralPath $bin) { Remove-Item -LiteralPath $bin -Recurse -Force }
    # Stand-ins for the licence texts that the build writes into Bin\Licenses (listed under Licenses); a Bin of a real build is not used.
    $licenceBin = Join-Path $bin 'Licenses'
    New-Item -ItemType Directory -Path $licenceBin -Force | Out-Null
    $licences = [ordered]@{}
    foreach ($licence in @($script:SelfXLicenseFileNames | ForEach-Object { $_.Substring('Licenses/'.Length) } | Where-Object { $script:SelfXRepositoryLicenseFiles -notcontains $_ })) {
        [IO.File]::WriteAllText((Join-Path $licenceBin $licence), "licence $licence")
        $licences[$licence] = (Get-FileHash -LiteralPath (Join-Path $licenceBin $licence) -Algorithm SHA256).Hash
    }
    $programs = [ordered]@{ 'SelfXService.exe' = 'Service/SelfXService'; 'SelfX.exe' = 'Service/SelfXLauncher.cs'; 'SelfXSessionStarter.dll' = 'Service/SelfXSessionStarter.cs'; 'Audio/SelfXAudio.dll' = 'Service/SelfXAudio.cs'; 'Disturb/SelfXDisturb.dll' = 'Service/SelfXDisturb.cs'; 'Native/SelfXNative.dll' = 'Service/SelfXNative.cs'; 'Search/SelfXSearch.dll' = 'Service/SelfXSearch.cs' }
    $sources = [ordered]@{}; $binaries = [ordered]@{}
    foreach ($name in $programs.Keys) {
        $path = Join-Path $bin $name.Replace('/', '\')
        New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
        [IO.File]::WriteAllText($path, "binary $name")
        $binaries[$name] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        # R7: the source of the service is the folder Service/SelfXService (every .cs file in it, Get-SelfXProgramSourceFiles).
        foreach ($sourceFile in (Get-SelfXProgramSourceFiles -PackageFolder $repo -Source $programs[$name])) { $sources[$sourceFile] = (Get-FileHash -LiteralPath (Join-Path $repo $sourceFile.Replace('/', '\')) -Algorithm SHA256).Hash }
    }
    $manifest = [ordered]@{ ManifestVersion = 3; ToolVersion = 'test'; BuiltUtc = ''; Sources = $sources; Binaries = $binaries; Licenses = $licences }
    [IO.File]::WriteAllText((Join-Path $bin 'SelfX.Binaries.json'), ($manifest | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
    $payload = Join-Path $Folder 'payload'
    $null = New-SelfXPayloadFromRepository -SourceFolder $repo -Target $payload -LicenseSource $RepositoryRoot
    Remove-Item -LiteralPath $repo -Recurse -Force
    return $payload
}

function Set-Field {
    # Types a value into a field of the window as a user does: the change handler of the window stores it.
    param([string]$Id, $Value)
    $field = $script:Gui.Fields[$Id]
    $control = $field.Control
    if ($control -is [System.Windows.Controls.CheckBox]) { $control.IsChecked = [bool]$Value }
    elseif ($control -is [System.Windows.Controls.ComboBox]) { $control.SelectedItem = @($control.Items | Where-Object { $(if ($_ -is [System.Windows.Controls.ComboBoxItem]) { "$($_.Tag)" } else { "$_" }) -ieq "$Value" })[0] }
    else { $control.Text = "$Value" }
}

function Wait-GuiBuild {
    param($Build, [int]$Seconds = 180)
    $deadline = (Get-Date).AddSeconds($Seconds)
    while (-not $Build.Handle.IsCompleted -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 100 }
    $null = Receive-WizardGuiBuildProgress -Build $Build
    Close-WizardGuiBuild -Build $Build
}

function Get-AllWindowText {
    # Every text the window holds: texts of text blocks, boxes, access texts, string contents and tool tips, names and help texts for screen
    # readers, and the window title.
    param($Root)
    $texts = New-Object System.Collections.Generic.List[string]
    $texts.Add([string]$script:Gui.Window.Title)
    $queue = New-Object System.Collections.Generic.Queue[object]
    $queue.Enqueue($Root)
    while ($queue.Count) {
        $node = $queue.Dequeue()
        if ($node -is [System.Windows.DependencyObject]) {
            $texts.Add([string][System.Windows.Automation.AutomationProperties]::GetName($node))
            $texts.Add([string][System.Windows.Automation.AutomationProperties]::GetHelpText($node))
            foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($node)) { $queue.Enqueue($child) }
        }
        if ($node -is [string]) { $texts.Add($node) }
        if ($node -is [System.Windows.Controls.TextBlock]) { $texts.Add($node.Text) }
        if ($node -is [System.Windows.Controls.TextBox]) { $texts.Add($node.Text) }
        if ($node -is [System.Windows.Controls.AccessText]) { $texts.Add($node.Text) }
        if ($node -is [System.Windows.FrameworkElement] -and $node.ToolTip -is [string]) { $texts.Add($node.ToolTip) }
    }
    return ($texts -join "`n")
}

function Click {
    param($Button)
    $Button.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-WizardGuiTest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
$repoDigest = @((Get-FileHash (Join-Path $RepositoryRoot 'SelfX Service\Sources\Tool_Config.xml')).Hash, (Get-FileHash (Join-Path $RepositoryRoot 'SelfX Service\Sources\Ticket_Config.xml')).Hash) -join ','
try {
    # ---------------------------------------------------------- texts and pages
    Write-Host 'Texts and pages'
    $en = Read-WizardTextFile -Path (Join-Path $WizardFolder 'Wizard.en.xml')
    $de = Read-WizardTextFile -Path (Join-Path $WizardFolder 'Wizard.de.xml')
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($id in (Get-WizardGuiTextIds)) { $ids.Add($id) }
    $questions = Get-WizardGuiQuestionTable
    foreach ($id in $questions.Keys) { $ids.Add("$id.ask"); $ids.Add("$id.rec") }
    # The list of a choice with ChoiceTexts shows a text of the language for every value (the color variant).
    foreach ($question in @($questions.Values | Where-Object { $_.ChoiceTexts })) { foreach ($choice in $question.Choices) { $ids.Add("$($question.Id).choice.$choice") } }
    foreach ($table in @(@('en', $en), @('de', $de))) {
        $missing = @($ids | Where-Object { -not $table[1].ContainsKey($_) -or -not $table[1][$_] })
        Assert ($missing.Count -eq 0) ("$($table[0]): every text id of the window exists" + $(if ($missing) { ': ' + ($missing -join ', ') }))
    }
    $buildFoldouts = @(@($script:WizardGuiBuildQuestions) + @($script:WizardGuiSigningQuestions) | Where-Object { $_.ContainsKey('File') })
    Assert ($buildFoldouts.Count -gt 0) 'the build and signature fields have foldouts'
    foreach ($question in $buildFoldouts) {
        foreach ($table in @(@('en', $en), @('de', $de))) {
            $missingParts = @($script:WizardHelpParts | Where-Object { -not $table[1].ContainsKey("$($question.Id).help.$_") -or -not $table[1]["$($question.Id).help.$_"] })
            Assert ($missingParts.Count -eq 0) "$($table[0]): $($question.Id) has all four explanation texts"
        }
    }
    $placeholder = @($ids | Where-Object { $en.ContainsKey($_) -and $de.ContainsKey($_) -and ((([regex]::Matches($en[$_], '\{\d+\}') | ForEach-Object Value | Sort-Object) -join ',') -ne (([regex]::Matches($de[$_], '\{\d+\}') | ForEach-Object Value | Sort-Object) -join ',')) })
    Assert ($placeholder.Count -eq 0) 'de and en have the same placeholders in the texts of the window'
    foreach ($page in $script:WizardGuiPages) {
        $pageIds = @("gui.page.$($page.Id)", "gui.page.$($page.Id).intro") + @($page.Questions | ForEach-Object { "$_.ask"; "$_.rec" })
        $gap = @($pageIds | Where-Object { -not $en.ContainsKey($_) -or -not $de.ContainsKey($_) })
        Assert ($gap.Count -eq 0) "page $($page.Id) has all its texts in de and en"
    }
    $onPages = @($script:WizardGuiPages | ForEach-Object { $_.Questions } | ForEach-Object { $_ })
    $consoleIds = @((Get-WizardQuestions) | ForEach-Object { $_.Id })
    Assert (@($consoleIds | Where-Object { @($onPages -eq $_).Count -ne 1 }).Count -eq 0) 'every question of the console is on exactly one page'
    Assert (@($onPages | Where-Object { $consoleIds -notcontains $_ }).Count -eq 0) 'the pages name only questions of the console'
    # Publisher (step 27): both questions on the page Basics; the units have Phone and Hours.
    $basics = @($script:WizardGuiPages | Where-Object { $_.Id -eq 'basics' })[0].Questions
    Assert (($basics -contains 'ProviderName') -and ($basics -contains 'ProviderUrl') -and ([array]::IndexOf($basics, 'ProviderName') + 1 -eq [array]::IndexOf($basics, 'ProviderUrl'))) 'page Basics: ProviderName and then ProviderUrl'
    Assert ((@((New-WizardGuiUnit).Keys | Sort-Object) -join ',') -eq ((@((Get-WizardAssignmentQuestions) | ForEach-Object { $_.Id }) | Sort-Object) -join ',') -and (New-WizardGuiUnit).AssignmentKind -eq 'GroupTag') 'a new assignment of the window has every field of the console, kind Group Tag'
    $ticketPage = @($script:WizardGuiPages | Where-Object { $_.Id -eq 'ticket' })[0].Questions
    Assert ((($ticketPage) -join ',') -eq 'TicketEnabled,TicketMail,TicketSubjectTag,MultiOrg') 'page Ticket: no questions HybridJoin, UseGroupTags, UseDeviceClass'
    # The time stamp service is a field of the page Signature only: no console question, no other page, one field of the signing list.
    Assert ($consoleIds -notcontains 'Timestamp' -and $consoleIds -notcontains 'TimestampServer' -and $onPages -notcontains 'Timestamp') 'the time stamp service is no question of the settings pages'
    $stampFields = @($script:WizardGuiSigningQuestions | Where-Object { $_.Id -eq 'Timestamp' })
    Assert ($stampFields.Count -eq 1 -and $stampFields[0].Max -eq 300 -and $stampFields[0].Kind -eq 'timestamp') 'the time stamp service is one field of the page Signature (at most 300 characters)'
    Assert (@($script:WizardGuiBuildQuestions | Where-Object { $_.Id -like '*Timestamp*' }).Count -eq 0) 'the time stamp service is not a build setting of the page Summary'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false) -join ',') -eq 'check,copy,config,pack,detection,rules,guide,finish') 'progress list has the steps of Invoke-SelfXPackageBuild'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false -Signed $true -PackageKind ConfigOnly) -join ',') -eq 'check,copy,config,sign,pack,detection,rules,guide,finish') 'progress list of the signed configuration package has no code catalog step'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false -Signed $true -PackageKind Full) -join ',') -eq 'check,copy,config,sign,catalog,pack,detection,rules,guide,finish') 'progress list of the signed full package keeps the catalog step'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false -ServerPackage $true) -join ',') -eq 'check,copy,config,detection,rules,guide,finish') 'progress list of a package for Windows Server has no step pack'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false -Signed $true -PackageKind Full -ServerPackage $true) -join ',') -eq 'check,copy,config,sign,catalog,detection,rules,guide,finish') 'progress list of the signed server package keeps signing and the catalog, no pack'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $false -Signed $true -PackageKind ConfigOnly -ServerPackage $true) -join ',') -eq 'check,copy,config,sign,detection,rules,guide,finish') 'progress list of the signed server configuration package has neither catalog nor pack'
    Assert (((Get-WizardGuiBuildSteps -ConfigureOnly $true -ServerPackage $true) -join ',') -eq 'check,copy,config,guide,finish') 'progress list of a server package that is only configured is unchanged'
    $kindQuestion = @($script:WizardGuiBuildQuestions | Where-Object { $_.Id -eq 'PackageKind' })
    Assert ($kindQuestion.Count -eq 1 -and ($kindQuestion[0].Choices -join ',') -eq 'Full,FullSeparateConfig,ConfigOnly') 'the summary page asks for the package kind with the three kinds'

    # ---------------------------------------------------------- shared styles
    Write-Host 'Shared styles'
    $selfx = Join-Path $RepositoryRoot 'SelfX Service\Sources\Self_X.ps1'
    $styles = Get-WizardGuiSharedStyles -SelfXScript $selfx
    foreach ($key in 'Card', 'BaseButton', 'PrimaryButton', 'Switch', 'SubText', 'PageTitle', 'Glyph') { Assert ($styles -match "x:Key=`"$key`"") "Self_X.ps1 provides the style $key" }
    $xaml = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.xaml'))
    Assert ($xaml -notmatch 'x:Key="(Card|BaseButton|PrimaryButton|Switch|SubText|PageTitle|Glyph)"') 'the window does not copy the styles of Self_X.ps1'
    Assert ($xaml -notmatch '#[0-9A-Fa-f]{6}') 'the window XAML has no fixed color (all colors come from Branding.ps1)'
    # Step 26d: the styles of the foldable explanation are part of the wizard window; the shared resource file keeps colors and shapes only.
    Assert ($xaml -match 'x:Key="HelpToggle"' -and $xaml -match 'x:Key="HelpPanel"') 'the window XAML has the styles HelpToggle and HelpPanel'
    $sharedFile = [IO.File]::ReadAllText((Join-Path $RepositoryRoot 'SelfX Service\Sources\SelfX_Styles.xaml'))
    Assert ($sharedFile -notmatch 'HelpToggle|HelpPanel|<Style[\s>]|ControlTemplate') 'the shared resource file SelfX_Styles.xaml has no style and no template (colors and shapes only)'
    $guiSource = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1'))
    $foldoutSource = [regex]::Match($guiSource, '(?s)function New-WizardGuiFoldout .*?\r?\n\}\r?\n').Value
    Assert ($foldoutSource.Length -gt 300 -and $foldoutSource -notmatch 'Start-Process|XamlReader|Invoke-Expression|Invoke-Item|Hyperlink|NavigateUri|Get-Content|ReadAllText|\.Inlines') 'New-WizardGuiFoldout only writes plain text into text blocks (no markup, no link, no file, no process)'
    $foldoutTextSource = [regex]::Match($guiSource, '(?s)function Set-WizardGuiFoldoutText .*?\r?\n\}\r?\n').Value
    Assert ($foldoutTextSource.Length -gt 200 -and $foldoutTextSource -match '\.Text = ' -and $foldoutTextSource -notmatch 'Start-Process|XamlReader|Invoke-Expression|Hyperlink|\.Inlines|\.Content = ') 'the explanations are set with the property Text only'
    $termsSource = [regex]::Match($guiSource, '(?s)function Add-WizardGuiTerms .*?\r?\n\}\r?\n').Value
    foreach ($pair in @(@('New-WizardGuiFoldout', $foldoutSource), @('Set-WizardGuiFoldoutText', $foldoutTextSource), @('Add-WizardGuiTerms', $termsSource))) {
        Assert ($pair[1].Length -gt 150 -and $pair[1] -notmatch 'add_|AddHandler|Start-Process|\bProcess\b|Invoke-Item|XamlReader|Invoke-Expression|Get-Content|ReadAllText|\[IO\.File\]|\[System\.IO|Test-Path|Import-|Hyperlink|NavigateUri') ('the explanation function ' + $pair[0] + ' has no event handler, no process, no XamlReader and no file access')
    }
    # Field help (step 26e): the new functions and the events of the switch neither write (registry, file) nor start anything.
    $writeSources = @(
        @('Write-WizardHelp', [regex]::Match([IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizard.ps1')), '(?s)function Write-WizardHelp .*?\r?\n\}\r?\n').Value),
        @('Get-WizardHelpFacts', [regex]::Match([IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizard.ps1')), '(?s)function Get-WizardHelpFacts .*?\r?\n\}\r?\n').Value),
        @('New-WizardGuiFoldout', $foldoutSource),
        @('Set-WizardGuiFoldoutText', $foldoutTextSource),
        @('ShowAllHelp events', (@([regex]::Matches($guiSource, '(?m)^.*ShowAllHelp\.Add_.*$') | ForEach-Object { $_.Value }) -join "`n"))
    )
    foreach ($pair in $writeSources) {
        Assert ($pair[1].Length -gt 60 -and $pair[1] -notmatch 'Set-ItemProperty|New-ItemProperty|Registry|Set-Content|Out-File|Add-Content|WriteAllText|Start-Process|Invoke-Item') "field help: $($pair[0]) writes no registry value and no file and starts nothing"
    }
    $fake = Join-Path $work 'fake-selfx.ps1'
    [IO.File]::WriteAllText($fake, "`$x = 1`n`$Global:SelfX_StylesXaml = `"<Style x:Key='A'/> `$x`"`n")
    Assert-Throws { Get-WizardGuiSharedStyles -SelfXScript $fake } 'styles that are an expression (not a constant text) are refused'
    [IO.File]::WriteAllText($fake, "`$Global:SelfX_StylesXaml = 'a'`n`$Global:SelfX_StylesXaml = 'b'`n")
    Assert-Throws { Get-WizardGuiSharedStyles -SelfXScript $fake } 'two assignments of the styles are refused'
    [IO.File]::WriteAllText($fake, "`$Other = 'a'`n")
    Assert-Throws { Get-WizardGuiSharedStyles -SelfXScript $fake } 'a Self_X.ps1 without styles is refused'
    [IO.File]::WriteAllText($fake, "`$Global:SelfX_StylesXaml = @'`n<x/>`n")
    Assert-Throws { Get-WizardGuiSharedStyles -SelfXScript $fake } 'a Self_X.ps1 that cannot be parsed is refused'
    $marker = Join-Path $work 'marker.ps1'
    [IO.File]::WriteAllText($marker, "'not run'")
    [IO.File]::WriteAllText($fake, "`$Global:SelfX_StylesXaml = '<Style/>'`n& '$marker' > '$(Join-Path $work 'ran.txt')'`n")
    $null = Get-WizardGuiSharedStyles -SelfXScript $fake
    Assert (-not (Test-Path -LiteralPath (Join-Path $work 'ran.txt'))) 'Self_X.ps1 is parsed, never run'
    Assert ((Get-WizardGuiCodeFolder -ToolsFolder $ScriptFolder) -like '*SelfX Service\Sources') 'code folder of the repository found'
    Assert-Throws { Get-WizardGuiCodeFolder -ToolsFolder (Join-Path $work 'tools') } 'no code folder next to tools is an error'

    # ---------------------------------------------------------- the window
    foreach ($culture in 'en', 'de') {
        foreach ($theme in 'Light', 'Dark') {
            Write-Host "Window ($culture, $theme, PowerShell $($PSVersionTable.PSVersion.Major))"
            $context = New-WizardGuiWindow -Culture $culture -Theme $theme
            Assert ($null -ne $context.Window -and $context.Window.Title -eq (Get-WText 'title')) 'XAML loads, title from the language file'
            Assert ($context.Window.Resources['Accent'] -is [System.Windows.Media.SolidColorBrush] -and $context.Window.Resources['WindowBg'].Color.ToString() -eq $(if ($theme -eq 'Dark') { '#FF1A1A1F' } else { '#FFF2F2F4' })) 'colors of the theme come from Branding.ps1'
            for ($i = 0; $i -lt $script:WizardGuiPages.Count; $i++) {
                $opened = $true
                try { Set-WizardGuiPage -Index $i -NoFocus } catch { $opened = $false; Write-Host "    $($_.Exception.Message)" }
                Assert ($opened -and $context.Ui["Page_$($script:WizardGuiPages[$i].Id)"].Visibility -eq 'Visible' -and $context.Ui.PageTitle.Text -notmatch '^\[') "page $($script:WizardGuiPages[$i].Id) opens with its title"
            }
            $unnamed = @($context.Fields.Values | Where-Object { -not [System.Windows.Automation.AutomationProperties]::GetName($_.Control) -or [System.Windows.Automation.AutomationProperties]::GetName($_.Control) -match '^\[' })
            Assert ($unnamed.Count -eq 0) 'every input has a name for screen readers'
            $noHelp = @($context.Fields.Values | Where-Object { -not [System.Windows.Automation.AutomationProperties]::GetHelpText($_.Control) })
            Assert ($noHelp.Count -eq 0) 'every input has the recommendation as help text'
            $buttons = @('BackButton', 'NextButton', 'LoadButton', 'SaveButton', 'AddUnitButton', 'RemoveUnitButton', 'AddTargetButton', 'RemoveTargetButton', 'BuildButton', 'CancelBuildButton', 'OpenFolderButton', 'CopyGuideButton',
                'SignNone', 'SignStore', 'SignFile', 'RefreshCertsButton', 'PfxBrowseButton', 'PfxOpenButton', 'CertList', 'PfxPathBox', 'PfxPasswordBox')
            Assert (@($buttons | Where-Object { -not [System.Windows.Automation.AutomationProperties]::GetName($context.Ui[$_]) }).Count -eq 0) 'every button has a name for screen readers'
            # B4: every button of the XAML has a name for screen readers, and the sample button of the preview says that it is a preview
            # (its text is only "Button" in English or its German word; a screen reader read that as the name of a button that does nothing).
            $xamlButtons = @([regex]::Matches([IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.xaml')), '<Button\s+Name="(\w+)"') | ForEach-Object { $_.Groups[1].Value })
            Assert ($xamlButtons.Count -ge 15 -and $xamlButtons -contains 'AccentSample') "B4: the check finds the buttons of the XAML ($($xamlButtons.Count))"
            $unnamedButtons = @($xamlButtons | Where-Object { -not [System.Windows.Automation.AutomationProperties]::GetName($context.Window.FindName($_)) })
            Assert ($unnamedButtons.Count -eq 0) "B4: no button of the XAML is without a name for screen readers ($($unnamedButtons -join ', '))"
            $sampleName = [string][System.Windows.Automation.AutomationProperties]::GetName($context.Ui.AccentSample)
            Assert ($sampleName -eq (Get-WText 'gui.accent.sample.name') -and $sampleName -ne [string]$context.Ui.AccentSample.Content -and $sampleName -notmatch '^\[') 'B4: the sample button of the preview is named as a preview, not only "Button"'
            Assert ($context.Ui.NextButton.Content -is [System.Windows.Controls.AccessText] -and $context.Ui.NextButton.Content.Text.Contains('_')) 'buttons have an access key'
            $missingText = @($context.Fields.Values | Where-Object { $_.Label.Text -match '^\[' -or $_.Hint.Text -match '\[' })
            Assert ($missingText.Count -eq 0) 'no field shows a missing text'
            $context.Window.Close()
        }
    }

    # ---------------------------------------------------------- checks at the field
    Write-Host 'Checks at the field'
    $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    Set-WizardGuiPage -Index 1 -NoFocus
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 1 -and $context.Ui.PageMessage.Visibility -eq 'Visible') 'required organisation name missing: the next page is blocked'
    Assert ($context.Fields['OrgName'].Error.Text -eq (Get-WText 'required') -and $context.Fields['OrgName'].Error.Visibility -eq 'Visible') 'the error is shown at the field'
    Set-Field 'OrgName' 'Contoso'
    Assert ($context.Fields['OrgName'].Error.Visibility -eq 'Collapsed') 'a valid value removes the error at once'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 2) 'with valid values the next page opens'
    Set-Field 'SupportMail' 'a@b'
    Assert ($context.Fields['SupportMail'].Error.Text -eq (Get-WText 'gui.kind.mail') -and $context.Fields['SupportMail'].Control.Tag -eq 'Error') 'a wrong e-mail address is shown at the field in the language of the window'
    Assert ([System.Windows.Automation.AutomationProperties]::GetHelpText($context.Fields['SupportMail'].Control) -like "$(Get-WText 'gui.kind.mail')*") 'the error is the help text for screen readers'
    Set-Field 'SupportMail' "a@example.com`nBcc: x@example.com"
    Assert ($context.Fields['SupportMail'].Error.Visibility -eq 'Visible') 'a header injection in the e-mail address is refused'
    Set-Field 'SupportMail' 'support@contoso.example'
    Assert ($context.Fields['SupportMail'].Error.Visibility -eq 'Collapsed') 'a valid e-mail address is accepted'
    Set-Field 'SupportWebsite' 'javascript:alert(1)'
    Assert ($context.Fields['SupportWebsite'].Error.Visibility -eq 'Visible') 'a script address is refused'
    Set-Field 'SupportWebsite' ''
    foreach ($badAgent in 'team@contoso.example', 'https://m365.cloud.microsoft/chat/agent/P_1.2', 'P_1.2?q=x') {
        Set-Field 'SupportAgent' $badAgent
        Assert ($context.Fields['SupportAgent'].Error.Visibility -eq 'Visible' -and $context.Fields['SupportAgent'].Error.Text -eq (Get-WText 'gui.kind.agent')) "SupportAgent: '$badAgent' is refused at the field"
    }
    Set-Field 'SupportAgent' 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD'
    Assert ($context.Fields['SupportAgent'].Error.Visibility -eq 'Collapsed') 'SupportAgent: an agent ID is accepted'
    Set-Field 'SupportAgent' ''
    Assert ($context.Fields['SupportAgent'].Error.Visibility -eq 'Collapsed') 'SupportAgent: the field may stay empty'
    $oldTeamsFile = Join-Path $work 'answers-teams.json'
    [IO.File]::WriteAllText($oldTeamsFile, '{ "OrgName": "Contoso", "SupportTeams": "team@contoso.example" }')
    $oldTeamsMessage = ''; try { $null = Import-WizardGuiAnswers -State (New-WizardGuiState -ToolsFolder $ScriptFolder) -Path $oldTeamsFile } catch { $oldTeamsMessage = "$($_.Exception.Message)" }
    Assert ($oldTeamsMessage -ceq (Get-WText 'err.retired.teams')) 'the window refuses an answer file with SupportTeams with the reason, without the value'
    foreach ($emptyTeams in '""', '"  "', 'null') {
        [IO.File]::WriteAllText($oldTeamsFile, ('{ "OrgName": "Contoso Teams", "SupportTeams": ' + $emptyTeams + ' }'))
        $emptyState = New-WizardGuiState -ToolsFolder $ScriptFolder
        $emptyMessage = ''; try { $null = Import-WizardGuiAnswers -State $emptyState -Path $oldTeamsFile } catch { $emptyMessage = "$($_.Exception.Message)" }
        Assert ($emptyMessage -eq '' -and (Get-WizardGuiAnswers -State $emptyState).OrgName -eq 'Contoso Teams') "the window loads an answer file with the empty SupportTeams $emptyTeams ($emptyMessage)"
    }
    Set-WizardGuiPage -Index 3 -NoFocus
    $badLogo = Join-Path $work 'fake.png'
    [IO.File]::WriteAllText($badLogo, 'not an image')
    Set-Field 'LogoPath' $badLogo
    Assert ($context.Fields['LogoPath'].Error.Text -eq (Get-WText 'gui.logo.invalid') -and $null -eq $context.Ui.LogoPreview.Source) 'a file that is no image is refused at the field, no preview'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 3) 'a wrong logo blocks the next page'
    $png = Join-Path $work 'logo.png'
    $bitmap = [System.Windows.Media.Imaging.BitmapSource]::Create(2, 2, 96, 96, [System.Windows.Media.PixelFormats]::Bgra32, $null, [byte[]](0..15 | ForEach-Object { 200 }), 8)
    $encoder = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create($png); $encoder.Save($stream); $stream.Dispose()
    Set-Field 'LogoPath' $png
    Assert ($context.Fields['LogoPath'].Error.Visibility -eq 'Collapsed' -and $null -ne $context.Ui.LogoPreview.Source) 'a valid logo is shown in the preview'
    Set-Field 'AccentColor' '#E20074'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFE20074') 'a valid company color is shown at once'
    Set-Field 'AccentColor' 'red'
    Assert ($context.Fields['AccentColor'].Error.Visibility -eq 'Visible' -and $context.Window.Resources['Accent'].Color.ToString() -eq '#FFD6336C') 'a wrong color is refused, the window keeps the color variant Pink'
    Set-Field 'AccentColor' ''
    # The preview checks need a fixed tone of the taskbar (the real one is read from this PC): Light, restored afterwards.
    $realTaskbarFixed = ${function:Get-SelfXTaskbarTheme}
    try {
    Set-Item -Path Function:\Get-SelfXTaskbarTheme -Value { 'Light' }
    $pinkLight = (Get-SelfXAccentPalette -Name 'Pink').TrayLightTaskbar.ToString()
    $blueLight = (Get-SelfXAccentPalette -Name 'Blue').TrayLightTaskbar.ToString()
    Set-WizardGuiAccentPreview
    # Color variant (step 26d): Pink is the default; the window shows a valid company color, else the variant; the status icon always shows the variant.
    $uiAccent = $script:Gui.Fields['UiAccent']
    Assert ($uiAccent.Control.SelectedItem.Tag -eq 'Pink' -and @($uiAccent.Control.Items).Count -eq 2 -and (Get-WizardGuiAnswers -State $context.State).UiAccent -eq 'Pink') 'color variant: Pink is the default, the list offers Pink and Blue'
    Assert ($uiAccent.Control.Items[1].Content -eq (Get-WText 'UiAccent.choice.Blue') -and $uiAccent.Control.Items[1].Tag -eq 'Blue') 'color variant: the list shows the text of the language, the value is the tag'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFD6336C' -and $context.Ui.IconSwatch.Background.Color.ToString() -eq $pinkLight -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.variant' @((Get-WText 'UiAccent.choice.Pink')))) 'preview: Pink colors the window and the status icon, the note says so'
    Set-Field 'UiAccent' 'Blue'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FF2F5DA8' -and $context.Ui.IconSwatch.Background.Color.ToString() -eq $blueLight -and (Get-WizardGuiAnswers -State $context.State).UiAccent -eq 'Blue') 'preview: Blue colors the window and the status icon'
    Set-Field 'AccentColor' '#E20074'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFE20074' -and $context.Ui.IconSwatch.Background.Color.ToString() -eq $blueLight -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.company' @((Get-WText 'UiAccent.choice.Blue')))) 'preview: with a company color the window has it and the status icon keeps the variant, the note says so'
    Set-Field 'AccentColor' 'red'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FF2F5DA8') 'a wrong company color is refused, the window shows the variant'
    # High contrast (step 26d): the system colors as in SelfX, no company color and no variant; the note names the variant of the status icon.
    $realContrast = ${function:Get-WizardGuiHighContrast}
    try {
        Set-Field 'AccentColor' '#E20074'
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $true }
        Update-WizardGuiView
        $system = New-SelfXHighContrastColors
        Assert ($context.Window.Resources['Accent'].Color.ToString() -eq $system['Accent'].ToString() -and $context.Window.Resources['Accent'].Color.ToString() -ne '#FFE20074' -and $context.Window.Resources['WindowBg'].Color.ToString() -eq $system['WindowBg'].ToString()) 'high contrast: the window has the system colors, not the company color'
        Assert ($context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.contrast' @((Get-WText 'UiAccent.choice.Blue'))) -and $context.Ui.IconSwatch.Background.Color.ToString() -eq $blueLight) 'high contrast: the note says so and the status icon keeps the color variant'
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $false }
        Update-WizardGuiView
        Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFE20074' -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.company' @((Get-WText 'UiAccent.choice.Blue')))) 'high contrast off: the company color is shown again'
        Set-Field 'AccentColor' 'red'
    } finally { Set-Item -Path Function:\Get-WizardGuiHighContrast -Value $realContrast }
    # No usable SelfX_Styles.xaml (step 26d): no palette, so the icon preview stays empty and the note says the colors are not available.
    $realPalette = ${function:Get-SelfXAccentPalette}
    try {
        Set-Item -Path Function:\Get-SelfXAccentPalette -Value { $null }
        Set-WizardGuiAccentPreview
        Assert ($context.Ui.IconSwatch.Background.Color.A -eq 0 -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.fallback') -and $context.Ui.AccentNote.Text -notmatch '[\\/]') 'no shared colors: the icon preview stays empty, the note says so and names no path'
        Assert ((Get-SelfXWindowAccent -BrandColor '' -ToolColor '' -AccentName 'Pink').Source -eq 'Fallback') 'no shared colors: the window color is the fallback color'
        Set-Field 'AccentColor' '#E20074'
        Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFE20074' -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.company' @((Get-WText 'UiAccent.choice.Blue')))) 'no shared colors but a company color: the window has the company color and the note says so, not the fallback'
        Set-Field 'AccentColor' 'red'
    } finally { Set-Item -Path Function:\Get-SelfXAccentPalette -Value $realPalette }
    Set-WizardGuiAccentPreview
    # One color of the palette is missing but the palette exists (step 26d review): the icon preview stays empty, so the note must not claim a normal state.
    try {
        Set-Item -Path Function:\Get-SelfXAccentPalette -Value { [pscustomobject]@{ Name = 'Pink' } }
        Set-WizardGuiAccentPreview
        Assert ($context.Ui.IconSwatch.Background.Color.A -eq 0 -and $context.Ui.AccentNote.Text -eq (Get-WText 'gui.accent.note.fallback')) 'one palette color missing: the icon preview stays empty and the note says the colors are not available'
    } finally { Set-Item -Path Function:\Get-SelfXAccentPalette -Value $realPalette }
    Set-WizardGuiAccentPreview
    Assert ($context.Ui.AccentNote.Text -ne (Get-WText 'gui.accent.note.fallback')) 'palette restored: the normal note is back'
    } finally { Set-Item -Path Function:\Get-SelfXTaskbarTheme -Value $realTaskbarFixed }
    # the status icon preview follows the taskbar (SystemUsesLightTheme), not the app mode of the window
    $realTaskbar = ${function:Get-SelfXTaskbarTheme}
    try {
        $bluePalette = Get-SelfXAccentPalette -Name 'Blue'
        foreach ($tone in 'Dark', 'Light') {
            Set-Item -Path Function:\Get-SelfXTaskbarTheme -Value ([scriptblock]::Create("'$tone'"))
            $script:Gui.Theme = $(if ($tone -eq 'Dark') { 'Light' } else { 'Dark' })
            Set-WizardGuiAccentPreview
            $expected = $(if ($tone -eq 'Dark') { $bluePalette.TrayDarkTaskbar } else { $bluePalette.TrayLightTaskbar })
            Assert ($context.Ui.IconSwatch.Background.Color.ToString() -eq $expected.ToString()) "preview: the status icon has the $tone taskbar tone although the app mode is the other one"
        }
    } finally { Set-Item -Path Function:\Get-SelfXTaskbarTheme -Value $realTaskbar }
    Set-Field 'AccentColor' ''
    $context.State.Raw['UiAccent'] = 'Green'
    Update-WizardGuiView
    Assert ((Get-WizardGuiEvaluation -State $context.State).Errors.ContainsKey('UiAccent')) 'a value that is neither Pink nor Blue is an error of the field'
    Assert ($context.Window.Resources['Accent'].Color.ToString() -eq '#FFD6336C') 'a wrong variant shows Pink in the window'
    foreach ($badVariant in 'pink; calc', '..\x', '#E20074', '') { Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value $badVariant -Choices @('Pink', 'Blue') } "color variant: '$badVariant' is refused" }
    $context.State.Raw.Remove('UiAccent')
    Update-WizardGuiView
    Set-Field 'UiAccent' 'Pink'
    # Foldable explanations of technical terms (step 26d): at the top of their pages, closed at the start, texts of the language of the window.
    Assert ($context.Foldouts.Count -eq (@($script:WizardGuiTerms.Values | ForEach-Object { $_ } | ForEach-Object { $_ })).Count) 'foldouts: one for every term of the table'
    foreach ($pageId in $script:WizardGuiTerms.Keys) {
        $holder = $context.Ui["Page_$pageId"].Children[0]
        Assert ($holder.Name -eq "Terms_$pageId" -and $holder.Children.Count -eq @($script:WizardGuiTerms[$pageId]).Count) "foldouts: page $pageId starts with its terms"
    }
    $hash = @($context.Foldouts | Where-Object { $_.TitleId -eq 'gui.term.hash.title' })[0]
    Assert ($hash.Title.Text -eq (Get-WText 'gui.term.hash.title') -and $hash.Blocks[0].Text -eq (Get-WText 'gui.term.hash.text') -and $hash.Panel.Visibility -eq 'Collapsed' -and -not $hash.Toggle.IsChecked) 'foldout: closed at the start, with the texts of the window language'
    Assert ([System.Windows.Automation.AutomationProperties]::GetName($hash.Toggle) -eq (Get-WText 'gui.term.hash.title')) 'foldout: the toggle has a name for screen readers'
    Assert ([System.Windows.Automation.AutomationProperties]::GetHelpText($hash.Toggle) -eq (Get-WText 'gui.foldout.help')) 'foldout: the toggle has a help text for screen readers (what it switches)'
    $hash.Toggle.IsChecked = $true
    Assert ($hash.Panel.Visibility -eq 'Visible') 'foldout: opening the toggle shows the explanation'
    $hash.Toggle.IsChecked = $false
    Assert ($hash.Panel.Visibility -eq 'Collapsed') 'foldout: closing the toggle hides the explanation'
    Assert ($hash.Blocks[0] -is [System.Windows.Controls.TextBlock] -and $hash.Panel.Child.Children.Count -eq 1 -and $hash.Panel.Child.Children[0] -is [System.Windows.Controls.TextBlock]) 'foldout: the explanation is a plain text block'
    $numbered = New-WizardGuiFoldout -TitleId 'gui.term.hash.title' -TextIds @('gui.term.hash.text', 'gui.term.timestamp.text', 'gui.term.certificate.text') -Numbered
    $numberedFoldout = $context.Foldouts[$context.Foldouts.Count - 1]
    Assert ($numberedFoldout.Blocks.Count -eq 3 -and $numberedFoldout.Blocks[0].Text -eq ('1. ' + (Get-WText 'gui.term.hash.text')) -and $numberedFoldout.Blocks[2].Text -eq ('3. ' + (Get-WText 'gui.term.certificate.text'))) 'foldout: -Numbered shows a numbered list of the texts'
    Assert-Throws { New-WizardGuiFoldout -TitleId 'bad id <b>' -TextIds @('gui.term.hash.text') } 'foldout: a title that is no plain text id is refused'
    Assert-Throws { New-WizardGuiFoldout -TitleId 'gui.term.hash.title' -TextIds @('gui.term.hash.text; calc') } 'foldout: a text that is no plain text id is refused'
    Assert-Throws { New-WizardGuiFoldout -TitleId 'gui.term.hash.title' -TextIds @() } 'foldout: no text is refused'
    Assert-Throws { New-WizardGuiFoldout -TitleId 'gui.term.hash.title' -TextIds @(1..21 | ForEach-Object { 'gui.term.hash.text' }) } 'foldout: more than 20 texts are refused'
    $null = New-WizardGuiFoldout -TitleId 'gui.term.hash.title' -TextIds @(1..20 | ForEach-Object { 'gui.term.hash.text' })
    Assert ($context.Foldouts[$context.Foldouts.Count - 1].Blocks.Count -eq 20) 'foldout: exactly 20 texts are accepted'
    Assert-Throws { New-WizardGuiFoldout -TitleId ('a' * 81) -TextIds @('gui.term.hash.text') } 'foldout: a title id of 81 characters is refused'
    $null = New-WizardGuiFoldout -TitleId ('a' * 80) -TextIds @('gui.term.hash.text')
    Assert ($context.Foldouts[$context.Foldouts.Count - 1].Title.Text -eq ('[' + ('a' * 80) + ']')) 'foldout: a title id of 80 characters is accepted'
    $null = New-WizardGuiFoldout -TitleId 'gui.test.missing.title' -TextIds @('gui.term.hash.text', 'gui.test.missing.text', 'gui.term.hash.text') -Numbered
    $missingFoldout = $context.Foldouts[$context.Foldouts.Count - 1]
    Assert ($missingFoldout.Title.Text -eq '[gui.test.missing.title]' -and $missingFoldout.Blocks[1].Text -eq '2. [gui.test.missing.text]' -and $missingFoldout.Blocks[2].Text -match '^3\. \S') 'foldout: a text id that is not in the language file shows [id], never an empty line or a number without text'
    $before = $hash.Title.Text
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    Set-WizardGuiTexts
    Assert ($hash.Title.Text -eq 'What is a hash?' -and $hash.Title.Text -ne $before -and $numberedFoldout.Blocks[0].Text.StartsWith('1. A hash')) 'foldout: the texts follow a change of the language'
    Assert ([System.Windows.Automation.AutomationProperties]::GetHelpText($hash.Toggle) -eq 'Shows or hides the explanation.') 'foldout: the help text follows a change of the language'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    Set-WizardGuiTexts
    # Explanations of the fields (step 26e): under every recommendation, closed at the start, only the parts that have a text, the facts from the metadata.
    Assert ($context.HelpFoldouts.Count -gt 0 -and @($context.Foldouts | Where-Object { $_.HelpFor }).Count -eq 0 -and @($context.HelpFoldouts | Where-Object { -not $_.HelpFor }).Count -eq 0) 'field help: its foldouts are a separate list, the term foldouts are not touched'
    $withoutHelp = @($context.Fields.Values | Where-Object { $_.Question.ContainsKey('File') -and $null -eq $_.Help } | ForEach-Object { $_.Id })
    Assert ($withoutHelp.Count -eq 0) ('field help: every field with metadata has an explanation' + $(if ($withoutHelp) { ': ' + ($withoutHelp -join ',') }))
    $toolHelp = $context.Fields['ToolName'].Help
    Assert ($toolHelp.Blocks.Count -eq 4 -and $toolHelp.Headings.Count -eq 4 -and -not [bool]$toolHelp.Toggle.IsChecked) 'field help: four parts with headings, closed at the start'
    Assert ($toolHelp.Blocks[0].Text -eq (Get-WText 'ToolName.help.for') -and $toolHelp.Headings[0].Text -eq (Get-WText 'help.part.for') -and $toolHelp.Headings[3].Text -eq (Get-WText 'help.part.empty')) 'field help: the order is for, where, example, empty'
    Assert ($toolHelp.Facts.Text -match 'Tool_Config\.xml' -and $toolHelp.Facts.Text -match 'Tool_Name' -and $toolHelp.Facts.Text -match 'docs/de/Configuration\.md') 'field help: the facts name file, settings and document'
    Assert ([System.Windows.Automation.AutomationProperties]::GetAutomationId($toolHelp.Toggle) -eq 'Help_ToolName') 'field help: automation id Help_<question id>'
    Assert ([System.Windows.Automation.AutomationProperties]::GetName($toolHelp.Toggle) -eq (Get-WText 'help.toggle.name' @((Get-WText 'ToolName.ask')))) 'field help: the name for screen readers names the field'
    Assert ($toolHelp.Title.Text -eq (Get-WText 'help.title') -and $toolHelp.OpenTitle.Text -eq (Get-WText 'help.title.hide') -and $toolHelp.Title.Text -cne 'What do I enter here?') 'field help: both titles of the toggle'
    $networkHelp = $context.Fields['NetworkEnabled'].Help
    Assert ($networkHelp.Blocks.Count -eq 4 -and $networkHelp.Facts.Text -match 'Network_Test_Config\.xml' -and $networkHelp.Facts.Text -notmatch '\[') 'field help: a field of the network section (step 26e-2) shows four texts and the facts, no [id]'
    $orgHelp = $context.Fields['OrgName'].Help
    Assert ($orgHelp.Facts.Text -match [regex]::Escape((Get-WText 'help.buildonly'))) 'field help: a build setting says that it is only used when building'
    foreach ($entry in $context.HelpFoldouts) { Assert (@($entry.Blocks | Where-Object { $_.Text -match '^\[' }).Count -eq 0 -and $entry.Facts.Text -notmatch '\[[A-Za-z0-9._-]+\]') "field help $($entry.HelpFor): no text shows an id in brackets" }
    # Fallback of a field without texts (step 26e-2): the four texts of NetworkEnabled are taken out of the language table in memory only;
    # the explanation then has no text block, shows the facts and no id in brackets.
    $savedHelpTexts = @{}
    foreach ($part in $script:WizardHelpParts) { $key = "NetworkEnabled.help.$part"; $savedHelpTexts[$key] = $script:WizardTexts[$key]; $script:WizardTexts.Remove($key) }
    try {
        $bareField = New-WizardGuiFieldRow -Question $questions['NetworkEnabled'] -Scope 'answer'
        Assert (-not (Test-WizardTextExists 'NetworkEnabled.help.for')) 'field help fallback: the four texts are removed from the table'
        Assert ($bareField.Help.Blocks.Count -eq 0) 'field help fallback: a field without its four texts shows no text block'
        Assert ($bareField.Help.Facts.Text -match 'Network_Test_Config\.xml' -and $bareField.Help.Facts.Text -match 'Enabled') 'field help fallback: the facts are still shown'
        Assert ($bareField.Help.Facts.Text -notmatch '\[[A-Za-z0-9._-]+\]' -and @($bareField.Help.Headings | Where-Object { $_.Text -match '^\[' }).Count -eq 0) 'field help fallback: no id in brackets'
    } finally { foreach ($key in $savedHelpTexts.Keys) { $script:WizardTexts[$key] = $savedHelpTexts[$key] } }
    Assert ((Test-WizardTextExists 'NetworkEnabled.help.for') -and (Test-WizardTextExists 'NetworkEnabled.help.empty')) 'field help fallback: the texts are back in the table'
    # The switch in the header: opens and closes all, lives in the window only.
    $context.Ui.ShowAllHelp.IsChecked = $true
    Assert (@($context.HelpFoldouts | Where-Object { -not $_.Toggle.IsChecked }).Count -eq 0 -and $context.Ui.ShowAllHelp.Content -eq (Get-WText 'help.showall') -and $context.Ui.ShowAllHelp.Content -cne 'Show all explanations') 'show all: opens every explanation'
    Assert (@($context.State.Raw.Keys | Where-Object { $_ -match 'Help' }).Count -eq 0) 'show all: the state of the switch is not part of the answers'
    $context.Ui.ShowAllHelp.IsChecked = $false
    Assert (@($context.HelpFoldouts | Where-Object { $_.Toggle.IsChecked }).Count -eq 0) 'show all: closes every explanation'
    # The switch is not part of the saved answers: the answer file has no key for it.
    $savedFolder = Join-Path $work 'help-switch'
    $null = New-Item -ItemType Directory -Path $savedFolder -Force
    $switchState = New-WizardGuiState -ToolsFolder $ScriptFolder
    $switchState.Raw['OrgName'] = 'Contoso Test'
    $context.Ui.ShowAllHelp.IsChecked = $true
    $switchAnswers = Get-WizardGuiAnswers -State $switchState
    $switchFile = Join-Path $savedFolder 'selfx-answers.json'
    Save-WizardAnswers -Path $switchFile -Answers $switchAnswers -Language 'de'
    $switchText = [IO.File]::ReadAllText($switchFile)
    Assert ($switchText -notmatch '(?i)help|explanation|ShowAll|Erkl') 'show all: the answer file has no key for the switch (switch on)'
    $context.Ui.ShowAllHelp.IsChecked = $false
    # The default line of a field is the start value of the window: no default line without a Default key (build and signature fields).
    $startState = New-WizardGuiState -ToolsFolder $ScriptFolder -Culture 'de'
    $noDefaultIds = @('Payload', 'Output', 'Tool', 'ConfigureOnly', 'PackageKind', 'NoTimestamp')
    $mismatch = New-Object System.Collections.Generic.List[string]
    foreach ($entry in $startState.Questions.GetEnumerator()) {
        $question = $entry.Value
        $line = if ($question.ContainsKey('File')) { Format-WizardHelpDefault -Question $question } else { $null }
        if ($noDefaultIds -contains $question.Id -and $line) { $mismatch.Add("$($question.Id): has a default line") }
        if ($line -and -not $question.ContainsKey('Default')) { $mismatch.Add("$($question.Id): default line without a Default key") }
        if ($line -and $question.Default -isnot [scriptblock]) {
            $start = $null; $known = $false
            if ($startState.Build.ContainsKey($question.Id)) { $start = $startState.Build[$question.Id]; $known = $true }
            elseif ($startState.Signing.ContainsKey($question.Id)) { $start = $startState.Signing[$question.Id]; $known = $true }
            if ($known -and "$start" -ne "$($question.Default)") { $mismatch.Add("$($question.Id): the default line differs from the start value") }
        }
    }
    Assert ($mismatch.Count -eq 0) ('field help: the default line matches the start value of the window' + $(if ($mismatch.Count) { ': ' + ($mismatch -join '; ') }))
    foreach ($id in $noDefaultIds) {
        $field = $context.Fields[$id]
        if ($null -ne $field -and $null -ne $field.Help) { Assert ($field.Help.Facts.Text -notmatch '(?m)^Standard:') "field help: $id shows no line Standard" }
    }
    # F1 in the field of the question toggles its explanation.
    $keySource = New-Object System.Windows.Interop.HwndSource(0, 0, 0, 0, 0, 'SelfXHelpKeyTest', [IntPtr]::Zero)
    try {
        $f1 = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $keySource, 0, [System.Windows.Input.Key]::F1)
        $f1.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
        $context.Fields['ToolName'].Control.RaiseEvent($f1)
        Assert ($toolHelp.Toggle.IsChecked -eq $true -and $f1.Handled) 'F1 in the field opens its explanation'
        $f1b = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $keySource, 0, [System.Windows.Input.Key]::F1)
        $f1b.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
        $context.Fields['ToolName'].Control.RaiseEvent($f1b)
        Assert ($toolHelp.Toggle.IsChecked -eq $false) 'F1 in the field closes it again'
        $other = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $keySource, 0, [System.Windows.Input.Key]::F2)
        $other.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
        $context.Fields['ToolName'].Control.RaiseEvent($other)
        Assert ($toolHelp.Toggle.IsChecked -eq $false -and -not $other.Handled) 'another key does not touch the explanation'
    } finally { $keySource.Dispose() }
    # The texts follow the language.
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    Set-WizardGuiTexts
    Assert ($toolHelp.Facts.Text -match 'Writes: Tool_Config\.xml' -and $toolHelp.Facts.Text -match 'docs/Configuration\.md' -and $toolHelp.Title.Text -eq 'What do I enter here?') 'field help: the texts follow a change of the language'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    Set-WizardGuiTexts
    # Texts are data: a question mark of the field and control characters are shown as text, nothing is interpreted.
    Assert ((Format-WizardHelpText ('a' + [char]27 + '[31mb' + [char]7)) -ceq 'a[31mb') 'field help: control characters are removed from a text'
    Set-WizardGuiPage -Index 4 -NoFocus
    Assert ($context.Fields['TicketMail'].Row.Visibility -eq 'Collapsed') 'ticket questions are hidden while the ticket function is off'
    Set-Field 'TicketEnabled' $true
    Assert ($context.Fields['TicketMail'].Row.Visibility -eq 'Visible' -and $context.Fields['TicketMail'].Control.Text -eq 'support@contoso.example') 'the ticket recipient shows the support address as default'
    Set-Field 'MultiOrg' $true
    Assert ($context.Ui.UnitsPanel.Visibility -eq 'Visible') 'the list of assignments appears for several mailboxes'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 4 -and $context.Ui.UnitsError.Visibility -eq 'Visible') 'without an assignment the next page is blocked'
    Click $context.Ui.AddUnitButton
    Assert ([object]::ReferenceEquals($context.FocusTarget, $context.Fields['AssignmentKind'].Control)) 'after adding, the kind field gets the focus'
    Assert ($context.Fields['AssignmentKind'].Control -is [System.Windows.Controls.ComboBox] -and @($context.Fields['AssignmentKind'].Control.Items).Count -eq 2) 'the kind is a choice of two (no free text)'
    foreach ($id in @((Get-WizardAssignmentQuestions) | ForEach-Object { $_.Id })) {
        $name = [System.Windows.Automation.AutomationProperties]::GetName($context.Fields[$id].Control)
        Assert ($name -and $name -notmatch '^\[') "the field $id has a name for screen readers"
    }
    Set-Field 'AssignmentValue' 'DE;BER'; Set-Field 'AssignmentMail' 'it-berlin@contoso.example'
    Assert ($context.Fields['AssignmentValue'].Error.Visibility -eq 'Visible') 'a group tag with ; is refused at the field'
    Set-Field 'AssignmentValue' 'DE-IT1-BER, DE-IT1-MUC'
    Assert ($context.Fields['AssignmentValue'].Error.Visibility -eq 'Visible') 'two group tags in one assignment are refused at the field'
    Set-Field 'AssignmentValue' 'DE-IT1-BER'
    Set-Field 'AssignmentMail' ''
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 4 -and $context.Fields['AssignmentMail'].Error.Text -eq (Get-WText 'required') -and $context.Fields['AssignmentMail'].Error.Visibility -eq 'Visible') 'the support mail is required (error at the field, next page blocked)'
    Set-Field 'AssignmentMail' 'it-berlin@contoso.example'
    Set-Field 'AssignmentCategory' 'Kiosk;Tablet'
    Assert ($context.Fields['AssignmentCategory'].Error.Visibility -eq 'Visible') 'a category with ; is refused at the field'
    Set-Field 'AssignmentCategory' ''
    Click $context.Ui.AddUnitButton
    Set-Field 'AssignmentValue' 'de-it1-ber'; Set-Field 'AssignmentMail' 'other@contoso.example'
    Assert ($context.Fields['AssignmentValue'].Error.Text -eq (Get-WText 'gui.units.duplicate')) 'the same assignment twice is refused at the value'
    Set-Field 'AssignmentCategory' 'Kiosk'
    Assert ($context.Fields['AssignmentValue'].Error.Visibility -eq 'Collapsed') 'the same group tag with a category is another assignment'
    Set-Field 'AssignmentKind' 'OU'
    Set-Field 'AssignmentValue' 'DC=contoso,DC=example'
    Assert ($context.Fields['AssignmentValue'].Error.Visibility -eq 'Visible') 'an OU of DC= parts only is refused at the field'
    Set-Field 'AssignmentValue' 'OU=Hamburg,OU=Sites'
    Assert ($context.Fields['AssignmentValue'].Error.Visibility -eq 'Collapsed') 'an OU with two components is accepted'
    Assert ("$($context.Ui.UnitList.Items[1].Content)" -match '^OU OU=Hamburg,OU=Sites \+ Kiosk') 'the row names kind, value and category'
    Click $context.Ui.AddUnitButton
    Assert ($context.State.Units.Count -eq 3 -and $context.Ui.UnitList.SelectedIndex -eq 2) 'a third assignment is added and selected'
    # Script name collision and support hours with a direction mark: errors at the field of the later row.
    Set-Field 'AssignmentValue' 'Kiosk 1'; Set-Field 'AssignmentMail' 'k1@contoso.example'
    Click $context.Ui.AddUnitButton
    Set-Field 'AssignmentValue' 'Kiosk_1'; Set-Field 'AssignmentMail' 'k2@contoso.example'
    Assert ($context.Fields['AssignmentValue'].Error.Text -eq (Get-WText 'gui.units.collision' @(3)) -and $context.Fields['AssignmentValue'].Error.Visibility -eq 'Visible') 'a value with the same script name as row 3 is refused at the value of the later row'
    Set-Field 'AssignmentHours' ('Mo-Fr ' + [char]0x202E + '08-16')
    Assert ($context.Fields['AssignmentHours'].Error.Visibility -eq 'Visible') 'support hours with a direction mark are refused at the field'
    Set-Field 'AssignmentHours' ''
    Click $context.Ui.RemoveUnitButton
    Click $context.Ui.RemoveUnitButton
    Assert ($context.State.Units.Count -eq 2 -and $context.Ui.UnitList.SelectedIndex -eq 1 -and [object]::ReferenceEquals($context.FocusTarget, $context.Ui.UnitList)) 'after removing, the next row is selected and the list gets the focus'
    Click $context.Ui.RemoveUnitButton
    Assert ($context.State.Units.Count -eq 1) 'an assignment can be removed'
    $context.Ui.UnitList.SelectedIndex = 0
    Click $context.Ui.RemoveUnitButton
    Assert ($context.State.Units.Count -eq 0 -and [object]::ReferenceEquals($context.FocusTarget, $context.Ui.AddUnitButton)) 'after removing the last assignment, the add button gets the focus'
    Click $context.Ui.AddUnitButton
    Set-Field 'AssignmentValue' 'DE-IT1-BER'; Set-Field 'AssignmentMail' 'it-berlin@contoso.example'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 5) 'with one valid assignment the next page opens'
    $context.Window.Close()

    # ---------------------------------------------------------- network targets
    Write-Host 'Network targets'
    $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    $networkPage = Get-WizardGuiPageIndex 'network'
    Assert ($networkPage -eq 5 -and (Get-WizardGuiPageIndex 'ticket') -eq 4 -and (Get-WizardGuiPageIndex 'more') -eq 6) 'the page Network targets is between the ticket and the further settings page'
    Set-WizardGuiPage -Index $networkPage -NoFocus
    Assert ($context.Ui.TargetsPanel.Visibility -eq 'Collapsed' -and $context.Fields['NetworkMicrosoft'].Row.Visibility -eq 'Collapsed' -and $context.Fields['NetworkEnabled'].Row.Visibility -eq 'Visible') 'while the measurement is off only its switch is shown'
    Assert ($context.Fields['NetworkDrives'].Row.Visibility -eq 'Collapsed' -and $context.Fields['NetworkDrivePaths'].Row.Visibility -eq 'Visible') 'F5: the check of the network drives belongs to the measurement, their paths do not'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 6) 'the page can be left with the measurement off (nothing is required)'
    Set-WizardGuiPage -Index $networkPage -NoFocus
    Set-Field 'NetworkEnabled' $true
    Assert ($context.Ui.TargetsPanel.Visibility -eq 'Visible' -and $context.Fields['NetworkMicrosoft'].Row.Visibility -eq 'Visible' -and $context.Fields['NetworkHostNames'].Row.Visibility -eq 'Visible') 'with the measurement on the switches and the list of targets appear'
    Assert ($context.Fields['NetworkDrives'].Row.Visibility -eq 'Visible') 'F5: with the measurement on the switch of the network drives appears'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq 6) 'the page can be left with the measurement on and no own target (the delivered Microsoft targets are enough)'
    Set-WizardGuiPage -Index $networkPage -NoFocus
    Click $context.Ui.AddTargetButton
    Assert ($context.State.Targets.Count -eq 1 -and $context.Ui.TargetEditor.Visibility -eq 'Visible' -and $context.Fields['TargetKind'].Row.Visibility -eq 'Visible') 'a target is added, group Company shows the kind'
    Set-Field 'TargetLabel' 'VPN gateway'; Set-Field 'TargetHost' 'https://vpn.contoso.example'
    Assert ($context.Fields['TargetHost'].Error.Visibility -eq 'Visible') 'a host with a scheme is refused at the field'
    Set-Field 'TargetHost' 'vpn.contoso.example/x'
    Assert ($context.Fields['TargetHost'].Error.Visibility -eq 'Visible') 'a host with a path is refused at the field'
    Set-Field 'TargetHost' 'vpn.contoso.example'
    Assert ($context.Fields['TargetHost'].Error.Visibility -eq 'Collapsed') 'a valid host removes the error at once'
    Set-Field 'TargetPort' '65536'
    Assert ($context.Fields['TargetPort'].Error.Visibility -eq 'Visible') 'port 65536 is refused at the field'
    Set-Field 'TargetPort' 'abc'
    Assert ($context.Fields['TargetPort'].Error.Visibility -eq 'Visible') 'a port that is no number is refused at the field'
    Set-Field 'TargetPort' '443'
    Set-Field 'TargetGroup' 'Internet'
    Assert ($context.Fields['TargetKind'].Row.Visibility -eq 'Collapsed') 'the kind is hidden outside the group Company'
    Assert ((Get-WizardGuiEvaluation -State $context.State).TargetErrors[0].Count -eq 0) 'a hidden kind never causes an error'
    Set-Field 'TargetGroup' 'Company'
    Click $context.Ui.AddTargetButton
    Set-Field 'TargetLabel' 'vpn gateway'; Set-Field 'TargetHost' 'other.contoso.example'
    Assert ($context.Fields['TargetLabel'].Error.Text -eq (Get-WText 'gui.targets.duplicate')) 'the same target name twice is refused (upper and lower case count as equal)'
    Set-Field 'TargetLabel' 'Intranet'; Set-Field 'TargetKind' 'Intranet'
    Assert ((Get-WizardGuiPageErrors -State $context.State -PageId 'network').Count -eq 0) 'two valid targets: the page has no error'
    Click $context.Ui.RemoveTargetButton
    Assert ($context.State.Targets.Count -eq 1) 'a target can be removed'
    while ($context.State.Targets.Count -lt $script:NetMaxOwnTargets) { Click $context.Ui.AddTargetButton; Set-Field 'TargetLabel' ("T" + $context.State.Targets.Count); Set-Field 'TargetHost' ("h" + $context.State.Targets.Count + '.contoso.example') }
    Assert ($context.State.Targets.Count -eq 8 -and -not $context.Ui.AddTargetButton.IsEnabled) 'at most 8 own targets (12 in the file, 4 of them delivered): the add button is switched off'
    Click $context.Ui.AddTargetButton
    Assert ($context.State.Targets.Count -eq 8) 'the limit holds against a click'
    $context.State.Targets.Add((New-WizardGuiTarget))
    Assert ((Get-WizardGuiEvaluation -State $context.State).TargetsError -and (Get-WizardGuiPageErrors -State $context.State -PageId 'network') -contains 'Targets') 'a ninth target is reported as an error of the list'
    $context.State.Targets.RemoveAt(8)
    Set-Field 'NetworkEnabled' $false
    Assert (-not (Get-WizardGuiSource -State $context.State).ContainsKey('NetworkTargets') -and (Get-WizardGuiPageErrors -State $context.State -PageId 'network').Count -eq 0) 'the measurement off: the targets are not in the answers and cause no error'
    $context.Window.Close()

    # ---------------------------------------------------------- B-7: hint under a switch, red page hint, network targets after Back and Next
    Write-Host 'Page hint, focus frame, targets after Back and Next (B-7)'
    $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    # B3: the red hint of the page disappears when the cause is corrected (not only on a page change).
    Set-WizardGuiPage -Index 1 -NoFocus
    Click $context.Ui.NextButton
    Assert ($context.Ui.PageMessage.Visibility -eq 'Visible') 'B3: the red page hint is shown after Next with a missing required value'
    Set-Field 'OrgName' 'Contoso'
    Assert ($context.Ui.PageMessage.Visibility -eq 'Collapsed') 'B3: the red page hint disappears when the value is corrected'
    Set-Field 'OrgName' ''
    Assert ($context.Ui.PageMessage.Visibility -eq 'Collapsed') 'B3: a new empty value alone does not bring the page hint back before the next click'
    Click $context.Ui.NextButton
    Assert ($context.Ui.PageMessage.Visibility -eq 'Visible') 'B3: the next click shows the page hint again'
    # B3 (review): the hint follows a change of the language and still goes when the cause is corrected.
    $germanHint = $context.Ui.PageMessageText.Text
    foreach ($item in $context.Ui.WizardLanguageBox.Items) { if ($item.Tag -eq 'en') { $context.Ui.WizardLanguageBox.SelectedItem = $item } }
    $englishHint = Get-WText 'gui.page.errors'
    Assert ($englishHint -ne $germanHint -and $context.Ui.PageMessage.Visibility -eq 'Visible' -and $context.Ui.PageMessageText.Text -ceq $englishHint) ("B3: after a change of the language the hint is shown in the new language (de '$germanHint', en '$englishHint', now '$($context.Ui.PageMessageText.Text)', visible $($context.Ui.PageMessage.Visibility), kind '$($script:Gui.PageMessageKind)', culture '$($context.State.Culture)')")
    Set-Field 'OrgName' 'Contoso'
    Assert ($context.Ui.PageMessage.Visibility -eq 'Collapsed') 'B3: after a change of the language the hint still goes when the field is corrected'
    foreach ($item in $context.Ui.WizardLanguageBox.Items) { if ($item.Tag -eq 'de') { $context.Ui.WizardLanguageBox.SelectedItem = $item } }
    Assert ($context.Ui.PageMessage.Visibility -eq 'Collapsed') 'B3: a change of the language does not bring a gone hint back'
    $context.Window.Close()

    # B2: the focus frame of a switch (4 px outside) does not cover the hint under it.
    $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    Set-WizardGuiPage -Index (Get-WizardGuiPageIndex 'network') -NoFocus
    $switchField = $context.Fields['NetworkEnabled']
    Assert ($switchField.Control -is [System.Windows.Controls.CheckBox] -and $switchField.Hint.Margin.Bottom -ge 4) "B2: the hint under a switch keeps room for the focus frame (bottom margin $($switchField.Hint.Margin.Bottom), frame 4)"
    $context.Window.Close()

    # W1: a yes/no question wraps instead of being cut off. The content of every switch is a text block with wrapping, the switch takes the
    # width of its column, the name for screen readers is the whole question; at 700 px the long question HealthRemediation takes more than
    # one line. A change of the language puts the new question into the same text block.
    foreach ($culture in 'de', 'en') {
        $context = New-WizardGuiWindow -Culture $culture -Theme 'Light'
        $switches = @($context.Fields.Values | Where-Object { $_.Control -is [System.Windows.Controls.CheckBox] })
        $notWrapped = @($switches | Where-Object {
                $ask = Get-WText "$($_.Id).ask"
                $content = $_.Control.Content
                -not ($content -is [System.Windows.Controls.TextBlock] -and $content.TextWrapping -eq [System.Windows.TextWrapping]::Wrap -and $content.Text -ceq $ask -and
                    [System.Windows.Automation.AutomationProperties]::GetName($_.Control) -ceq $ask -and $_.Control.HorizontalAlignment -eq [System.Windows.HorizontalAlignment]::Stretch -and
                    [double]::IsNaN($_.Control.Width))
            } | ForEach-Object { $_.Id })
        Assert ($switches.Count -ge 5 -and $notWrapped.Count -eq 0) "W1 ($culture): every yes/no question ($($switches.Count)) is a wrapping text block in a switch of full width, named with the whole question (not so: $($notWrapped -join ', '))"
        $remediation = $context.Fields['HealthRemediation'].Control
        $remediation.Measure([System.Windows.Size]::new(700, [double]::PositiveInfinity))
        $lineProbe = New-Object System.Windows.Controls.TextBlock
        $lineProbe.Text = 'Xg'
        $wrappedHeight = 0
        if ($remediation.Content -is [System.Windows.Controls.TextBlock]) {
            $lineProbe.FontFamily = $remediation.Content.FontFamily
            $lineProbe.FontSize = $remediation.Content.FontSize
            $wrappedHeight = $remediation.Content.DesiredSize.Height
        }
        $lineProbe.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
        $lineHeight = $lineProbe.DesiredSize.Height
        Assert ($lineHeight -gt 0 -and $wrappedHeight -gt ($lineHeight * 1.5) -and $remediation.DesiredSize.Width -le 700) "W1 ($culture): at 700 px the question HealthRemediation takes more than one line (height $wrappedHeight, one line $lineHeight)"
        $block = $remediation.Content
        $other = $(if ($culture -eq 'de') { 'en' } else { 'de' })
        Initialize-WizardTexts -Folder $WizardFolder -Culture $other
        Set-WizardGuiTexts
        $askOther = Get-WText 'HealthRemediation.ask'
        Assert ([object]::ReferenceEquals($remediation.Content, $block) -and $block -is [System.Windows.Controls.TextBlock] -and $block.Text -ceq $askOther -and [System.Windows.Automation.AutomationProperties]::GetName($remediation) -ceq $askOther) "W1 ($culture to $other): a change of the language puts the new question into the same text block and the name"
        Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
        $context.Window.Close()
    }

    # B13: the three buttons that copy the output folder have three different names, in both languages.
    foreach ($culture in 'de', 'en') {
        $context = New-WizardGuiWindow -Culture $culture -Theme 'Light'
        $labels = @('gui.copy.folder.rules', 'gui.copy.folder.monitoring', 'gui.copy.folder.routing' | ForEach-Object { Get-WText $_ })
        $expected = $(if ($culture -eq 'de') { @('Pfad des Ordners mit den Regeldateien kopieren', 'Pfad des Ordners mit den Überwachungsdateien kopieren', 'Pfad des Ordners mit den Plattformskripten kopieren') } else { @('Copy path of the folder with the rule files', 'Copy path of the folder with the monitoring files', 'Copy path of the folder with the platform scripts') })
        Assert (($labels -join '|') -ceq ($expected -join '|')) "B13 ($culture): the copy buttons say that they copy the path of the folder"
        Assert (@($labels | Where-Object { $_ -match '^\[' }).Count -eq 0 -and @($labels | Sort-Object -Unique).Count -eq 3) "B13 ($culture): three different texts for the three copy buttons ($($labels -join ' | '))"
        $context.Window.Close()
    }

    # B6: the network targets stay after repeated Next and Back.
    $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    $networkPage = Get-WizardGuiPageIndex 'network'
    Set-Field 'OrgName' 'Contoso'
    Set-WizardGuiPage -Index $networkPage -NoFocus
    Set-Field 'NetworkEnabled' $true
    foreach ($spec in @(@('Gateway', 'vpn.contoso.example', 'Company', 'Vpn'), @('Intranet', 'intranet.contoso.example', 'Company', 'Intranet'), @('Extern', 'www.contoso.example', 'Internet', ''))) {
        Click $context.Ui.AddTargetButton
        Set-Field 'TargetLabel' $spec[0]; Set-Field 'TargetHost' $spec[1]; Set-Field 'TargetPort' '443'; Set-Field 'TargetGroup' $spec[2]
        if ($spec[3]) { Set-Field 'TargetKind' $spec[3] }
    }
    $before = @($context.State.Targets | ForEach-Object { "$($_.TargetLabel)|$($_.TargetHost)|$($_.TargetPort)|$($_.TargetGroup)|$($_.TargetKind)" })
    Assert ($before.Count -eq 3 -and $context.Ui.TargetList.Items.Count -eq 3) 'B6: three targets are entered'
    for ($round = 1; $round -le 4; $round++) {
        Click $context.Ui.NextButton
        Assert ($context.Page -eq ($networkPage + 1)) "B6 round ${round}: Next leaves the page of the network targets"
        Click $context.Ui.BackButton
        Assert ($context.Page -eq $networkPage) "B6 round ${round}: Back returns to the page of the network targets"
        $after = @($context.State.Targets | ForEach-Object { "$($_.TargetLabel)|$($_.TargetHost)|$($_.TargetPort)|$($_.TargetGroup)|$($_.TargetKind)" })
        Assert (($after -join ';') -ceq ($before -join ';')) "B6 round ${round}: the targets in the state are unchanged ($($after -join ';'))"
        Assert ($context.Ui.TargetList.Items.Count -eq 3 -and $context.Ui.TargetsPanel.Visibility -eq 'Visible') "B6 round ${round}: the list shows all three targets"
        $listed = @($context.Ui.TargetList.Items | ForEach-Object { "$($_.Content)" })
        Assert ($listed[0] -match 'Gateway' -and $listed[0] -match 'Firma' -and $listed[2] -match 'Internet') "B6 round ${round}: the list shows the texts of the groups ($($listed -join ' | '))"
        $context.Ui.TargetList.SelectedIndex = 1
        Assert ($context.Fields['TargetLabel'].Control.Text -ceq 'Intranet' -and $context.Fields['TargetGroup'].Control.SelectedItem.Tag -ceq 'Company' -and $context.Fields['TargetKind'].Control.SelectedItem.Tag -ceq 'Intranet') "B6 round ${round}: the editor shows the selected target"
    }
    # B6 (review), case a: Next is blocked by an invalid target; after the correction Next and Back keep the list.
    $context.Ui.TargetList.SelectedIndex = 0
    Set-Field 'TargetHost' ''
    Click $context.Ui.NextButton
    Assert ($context.Page -eq $networkPage -and $context.Ui.PageMessage.Visibility -eq 'Visible') 'B6a: an invalid target blocks Next and shows the page hint'
    Set-Field 'TargetHost' 'vpn.contoso.example'
    Click $context.Ui.NextButton
    Assert ($context.Page -eq ($networkPage + 1)) 'B6a: after the correction Next leaves the page'
    Click $context.Ui.BackButton
    $after = @($context.State.Targets | ForEach-Object { "$($_.TargetLabel)|$($_.TargetHost)|$($_.TargetPort)|$($_.TargetGroup)|$($_.TargetKind)" })
    Assert (($after -join ';') -ceq ($before -join ';') -and $context.Ui.TargetList.Items.Count -eq 3) "B6a: the targets are unchanged after the blocked Next, the correction, Next and Back ($($after -join ';'))"
    # Case b: the measurement off and on again.
    Set-Field 'NetworkEnabled' $false
    Set-Field 'NetworkEnabled' $true
    $after = @($context.State.Targets | ForEach-Object { "$($_.TargetLabel)|$($_.TargetHost)|$($_.TargetPort)|$($_.TargetGroup)|$($_.TargetKind)" })
    Assert (($after -join ';') -ceq ($before -join ';') -and $context.Ui.TargetList.Items.Count -eq 3 -and $context.Ui.TargetsPanel.Visibility -eq 'Visible') "B6b: the targets stay when the measurement is switched off and on again ($($after -join ';'))"
    # Case c: change of the language with a filled list; the values stay English.
    foreach ($item in $context.Ui.WizardLanguageBox.Items) { if ($item.Tag -eq 'en') { $context.Ui.WizardLanguageBox.SelectedItem = $item } }
    $after = @($context.State.Targets | ForEach-Object { "$($_.TargetLabel)|$($_.TargetHost)|$($_.TargetPort)|$($_.TargetGroup)|$($_.TargetKind)" })
    Assert (($after -join ';') -ceq ($before -join ';') -and $context.Ui.TargetList.Items.Count -eq 3) "B6c: the targets are unchanged after a change of the language ($($after -join ';'))"
    $context.Ui.TargetList.SelectedIndex = 1
    Assert ($context.Fields['TargetGroup'].Control.SelectedItem.Tag -ceq 'Company' -and $context.Fields['TargetKind'].Control.SelectedItem.Tag -ceq 'Intranet' -and $context.Fields['TargetGroup'].Control.SelectedItem.Content -ceq (Get-WText 'TargetGroup.choice.Company')) 'B6c: the editor shows the texts of the new language, the tags are English values'
    foreach ($item in $context.Ui.WizardLanguageBox.Items) { if ($item.Tag -eq 'de') { $context.Ui.WizardLanguageBox.SelectedItem = $item } }
    $answers = Get-WizardGuiSource -State $context.State
    Assert (@($answers.NetworkTargets).Count -eq 3 -and @($answers.NetworkTargets)[0].Group -ceq 'Company') 'B6: the answers carry the three targets with the English values'
    $context.Window.Close()

    # ---------------------------------------------------------- no AI help page (on-premises AI interface removed)
    Write-Host 'No AI help page'
    Assert (@($script:WizardGuiPages | Where-Object { $_.Id -eq 'assist' }).Count -eq 0) 'there is no page assist'
    Assert (@($script:WizardGuiPages | ForEach-Object { $_.Questions } | Where-Object { $_ -like 'Assist*' -or $_ -eq 'AiEntryMode' }).Count -eq 0) 'no page has a question of the AI interface'
    $xamlText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.xaml'))
    Assert ($xamlText -notmatch 'Page_assist|Fields_assist') 'the window has no panel of the AI help page'

    # ---------------------------------------------------------- signature
    Write-Host 'Signature'
    $unique = [guid]::NewGuid().ToString('N').Substring(0, 10)
    $valid = New-SelfXTestCertificate -Name 'Gui'
    $expired = New-SelfSignedCertificate -Type CodeSigningCert -Subject "CN=SelfX Gui Expired $unique" -CertStoreLocation 'Cert:\CurrentUser\My' `
        -NotBefore (Get-Date).AddDays(-30) -NotAfter (Get-Date).AddDays(-1) -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -KeyExportPolicy Exportable -KeyUsage DigitalSignature
    $testSecret = 'SxPw-' + [guid]::NewGuid().ToString('N')
    $secure = New-Object System.Security.SecureString
    foreach ($character in $testSecret.ToCharArray()) { $secure.AppendChar($character) }
    $pfx = Join-Path $work 'test-signing.pfx'
    [IO.File]::WriteAllBytes($pfx, $valid.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Pfx, $secure))
    $secure.Dispose()
    try {
        $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
        $signingPage = Get-WizardGuiPageIndex 'signing'
        Assert ($signingPage -eq 7 -and (Get-WizardGuiPageIndex 'summary') -eq 8 -and (Get-WizardGuiPageIndex 'result') -eq 10) 'the page Signature comes after the further settings and before the summary'
        Set-WizardGuiPage -Index $signingPage -NoFocus
        Assert ($context.Ui.SignNone.IsChecked -and (Get-WizardGuiPageErrors -State $context.State -PageId 'signing').Count -eq 0 -and $context.Ui.SignNoneInfo.Visibility -eq 'Visible') 'default: no certificate, the consequences are explained, nothing is required'
        Assert ($null -eq (Get-WizardGuiSigning -State $context.State).Certificate) 'without a certificate nothing is signed'
        $context.Ui.SignStore.IsChecked = $true
        $tags = @($context.Ui.CertList.Items | ForEach-Object { $_.Tag })
        Assert ($tags -contains $valid.Thumbprint) 'a valid code signing certificate of the store is offered'
        Assert ($tags -notcontains $expired.Thumbprint) 'an expired certificate is not offered (not selectable)'
        Click $context.Ui.NextButton
        Assert ($context.Page -eq $signingPage -and $context.Ui.CertListError.Visibility -eq 'Visible') 'store without a selection: the next page is blocked, the error is shown at the list'
        $context.Ui.CertList.SelectedItem = @($context.Ui.CertList.Items | Where-Object { $_.Tag -eq $valid.Thumbprint })[0]
        Assert ($context.State.StoreCertificate.Thumbprint -eq $valid.Thumbprint -and $context.Ui.CertThumbprint.Text -match $valid.Thumbprint) 'the selected certificate is shown with its thumbprint'
        Assert ($context.Ui.CertCrlWarningBox.Visibility -eq 'Visible' -and $context.Ui.CertCrlWarning.Text -match [regex]::Escape((Get-WText 'gui.crl.none'))) 'a certificate without revocation list is warned about'
        Click $context.Ui.NextButton
        Assert ($context.Page -eq $signingPage -and $context.Fields['Timestamp'].Error.Text -eq (Get-WText 'gui.kind.timestamp')) 'without a time stamp service the next page is blocked'
        foreach ($badUrl in 'file://server/ts', 'https://user:pw@ts.example.com', 'ftp://ts.example.com', 'http://ts .example.com') {
            Set-Field 'Timestamp' $badUrl
            Assert ($context.Fields['Timestamp'].Error.Visibility -eq 'Visible') "time stamp service '$badUrl' is refused"
        }
        Set-Field 'Timestamp' ('https://ts.example.com/' + ('a' * 278))
        Assert ($context.Fields['Timestamp'].Error.Visibility -eq 'Visible') 'a time stamp address of 301 characters is refused at the field'
        Set-Field 'Timestamp' ('https://ts.example.com/' + ('a' * 277))
        Assert ($context.Fields['Timestamp'].Error.Visibility -eq 'Collapsed') 'a time stamp address of 300 characters is accepted'
        Assert (@($context.Ui.Fields_signing.Children) -contains $context.Fields['Timestamp'].Row) 'the field of the time stamp service is on the page Signature'
        $stampRows = 0
        foreach ($page in $script:WizardGuiPages) { $panel = $context.Ui["Fields_$($page.Id)"]; if ($null -ne $panel -and @($panel.Children) -contains $context.Fields['Timestamp'].Row) { $stampRows++ } }
        Assert ($stampRows -eq 1) 'the field of the time stamp service is on exactly one page'
        Set-Field 'Timestamp' 'http://timestamp.example.com'
        Assert ($context.Fields['Timestamp'].Error.Visibility -eq 'Collapsed') 'an http time stamp service is accepted'
        foreach ($badSigner in 'abc', ('AB' * 20 + ';calc'), (@(1..10 | ForEach-Object { 'AB' * 20 }) -join ',')) {
            Set-Field 'Additional' $badSigner
            Assert ($context.Fields['Additional'].Error.Visibility -eq 'Visible') 'an additional signer that is not a thumbprint (or more than 9) is refused'
        }
        Set-Field 'Additional' (('ab' * 20) + ', ' + ('CD' * 20))
        $signing = Get-WizardGuiSigning -State $context.State
        Assert ($signing.Certificate.Thumbprint -eq $valid.Thumbprint -and $signing.TimestampServer -eq 'http://timestamp.example.com' -and @($signing.AdditionalSigner).Count -eq 2) 'the build gets the certificate, the time stamp service and the additional signers'
        Set-Field 'Timestamp' ''
        Set-Field 'NoTimestamp' $true
        Assert ((Get-WizardGuiPageErrors -State $context.State -PageId 'signing').Count -eq 0 -and -not $context.Fields['Timestamp'].Control.IsEnabled) 'signing without a time stamp must be switched on explicitly'
        $noStamp = Get-WizardGuiSigning -State $context.State
        Assert ($noStamp.NoTimestamp -and $noStamp.TimestampServer -eq '') 'the switch reaches the build as -NoTimestamp, without an address'
        Assert ((Get-WizardGuiSavedTimestamp -State $context.State) -eq '') 'with the switch no address is saved'
        Set-Field 'NoTimestamp' $false
        Set-Field 'Timestamp' 'http://timestamp.example.com'
        Assert (-not (Get-WizardGuiSigning -State $context.State).NoTimestamp -and (Get-WizardGuiSavedTimestamp -State $context.State) -eq 'http://timestamp.example.com') 'with an address the build gets no -NoTimestamp and the address is saved'
        $context.State.Raw['OrgName'] = 'Contoso'
        Click $context.Ui.NextButton
        Assert ($context.Page -eq (Get-WizardGuiPageIndex 'summary') -and $context.Ui.SummaryBox.Text -match $valid.Thumbprint) 'with a certificate and a time stamp the summary names the certificate'
        Set-Field 'ConfigureOnly' $true
        Assert ($context.Fields['ConfigureOnly'].Error.Text -eq (Get-WText 'gui.sign.configureonly')) 'only configure and sign at the same time is refused at the field'
        Set-Field 'ConfigureOnly' $false
        Set-WizardGuiProgress
        Assert ((@($context.ProgressRows.Keys) -contains 'sign') -and (@($context.ProgressRows.Keys) -contains 'catalog')) 'the progress list shows signing and the catalog'
        # The certificate reaches the background build: with a missing IntuneWinAppUtil.exe the build stops after the check of the certificate.
        $context.State.Build.Payload = Join-Path $work 'no-payload'
        New-Item -ItemType Directory -Path $context.State.Build.Payload -Force | Out-Null
        $context.State.Build.Tool = Join-Path $work 'missing\IntuneWinAppUtil.exe'
        $context.State.Build.Output = Join-Path $work 'signed-out'
        $build = Start-WizardGuiBuild -State $context.State
        Wait-GuiBuild -Build $build -Seconds 60
        Assert ("$($build.Sync.Error)" -match 'IntuneWinAppUtil' -and -not (Test-Path -LiteralPath $context.State.Build.Output)) 'the background build receives the signing values and stops before anything is written'
        $context.Window.Close()

        # PFX file: wrong password, right password. The password is a test value; it must not appear anywhere.
        $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
        Set-WizardGuiPage -Index $signingPage -NoFocus
        $context.Ui.SignFile.IsChecked = $true
        $context.Ui.PfxPathBox.Text = $pfx
        $context.Ui.PfxPasswordBox.Password = 'wrong-' + $testSecret
        Click $context.Ui.PfxOpenButton
        Assert ($null -eq $context.State.PfxCertificate -and $context.Ui.PfxError.Visibility -eq 'Visible' -and $context.Ui.PfxPasswordBox.SecurePassword.Length -eq 0) 'a wrong password is refused; the box is emptied'
        $wrongText = Get-AllWindowText -Root $context.Window
        Assert ($wrongText -notmatch [regex]::Escape($testSecret)) 'the password is not in any text after a wrong password (error, help texts, title)'
        $context.Ui.PfxPasswordBox.Password = $testSecret
        $keySource = New-Object System.Windows.Interop.HwndSource(0, 0, 0, 0, 0, 'SelfXTestKeys', [IntPtr]::Zero)
        try {
            $enter = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $keySource, 0, [System.Windows.Input.Key]::Return)
            $enter.RoutedEvent = [System.Windows.Input.Keyboard]::KeyDownEvent
            $context.Ui.PfxPasswordBox.RaiseEvent($enter)
        }
        finally { $keySource.Dispose() }
        Assert ($null -ne $context.State.PfxCertificate -and $context.State.PfxCertificate.Thumbprint -eq $valid.Thumbprint -and $context.State.PfxCertificate.HasPrivateKey) 'Enter in the password box opens the PFX file (with the private key)'
        Assert ($context.Ui.PfxPasswordBox.SecurePassword.Length -eq 0 -and $context.Ui.PfxStatus.Visibility -eq 'Visible') 'after opening the password box is empty'
        $context.State.Raw['OrgName'] = 'Contoso'
        Set-Field 'Timestamp' 'http://timestamp.example.com'
        Set-WizardGuiPage -Index (Get-WizardGuiPageIndex 'summary') -NoFocus
        $allText = Get-AllWindowText -Root $context.Window
        $stateText = (@($context.State.Raw, $context.State.Signing, $context.State.Build) | ConvertTo-Json -Depth 4)
        $answerPath = Join-Path $work 'signed-answers.json'
        Save-WizardAnswers -Path $answerPath -Answers (Get-WizardGuiAnswers -State $context.State) -Language 'de'
        $answerText = [IO.File]::ReadAllText($answerPath)
        Assert ($allText -notmatch [regex]::Escape($testSecret)) 'the password is in no text of the window, no help text and not in the window title'
        Assert ($stateText -notmatch [regex]::Escape($testSecret) -and $answerText -notmatch [regex]::Escape($testSecret)) 'the password is not in the state and not in the answer file'
        Assert ($answerText -notmatch '(?i)pfx|password|kennwort|thumbprint|' + $valid.Thumbprint) 'the answer file has no certificate data'
        $context.Window.Close()
        Clear-WizardGuiCertificates -State $context.State
        Assert ($null -eq $context.State.PfxCertificate) 'the certificates are released when the window closes'

        # Details of a certificate and the revocation list addresses.
        $info = Get-WizardCertificateInfo -Certificate $valid
        Assert ($info.Thumbprint -eq $valid.Thumbprint -and @($info.Warnings) -contains 'gui.crl.none') 'certificate details: no revocation list is a warning'
        foreach ($hostName in 'ca01', 'pki.contoso.local', '10.1.2.3', '192.168.0.10', 'pki.corp', '') { Assert (Test-WizardInternalHost $hostName) "'$hostName' counts as internal" }
        foreach ($hostName in 'crl.contoso.example', 'pki.example.com') { Assert (-not (Test-WizardInternalHost $hostName)) "'$hostName' counts as public" }
    }
    finally {
        Remove-SelfXTestCertificate -Thumbprint $valid.Thumbprint
        Remove-SelfXTestCertificate -Thumbprint $expired.Thumbprint
    }

    # ---------------------------------------------------------- instructions as steps
    Write-Host 'Instructions as steps'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $signers = @(('AB' * 20), ('cd' * 20))
    $guideArgs = @{ Answers = @{ OrgName = 'Contoso'; Assignments = @() }; Version = '3.1.0'; PackageFile = 'p.intunewin'; DetectionFile = 'd.ps1'; TrustedSigner = $signers; RuleFiles = @('SelfX.AppLocker.xml') }
    $guide = Get-SelfXIntuneGuideSteps @guideArgs -OutputFolder 'C:\Out'
    $text = New-SelfXIntuneGuide @guideArgs
    $joined = (@($guide.Header) + @('') + @($guide.Steps | ForEach-Object { @($_.Lines) + @('') }) + @($guide.Footer)) -join "`r`n"
    Assert ($text -eq ($joined + "`r`n")) 'the text file of the instructions is the lines of the steps'
    $install = @($guide.Steps | ForEach-Object { $_.Copies } | Where-Object { $_.Label -eq 'gui.copy.install' })[0].Value
    Assert ($install -match ('-TrustedSigner ' + ('AB' * 20) + ',' + ('CD' * 20) + '$')) 'copy value: install command with both signers, comma without a space'
    Assert (@($guide.Steps | ForEach-Object { $_.Copies } | Where-Object { $_.Label -eq 'gui.copy.detection' })[0].Value -eq 'C:\Out\d.ps1') 'copy value: full path of the detection script'
    Assert ((@($guide.Steps | ForEach-Object { $_.Id }) -join ',') -eq 'app,program,requirements,detection,dependency,assignment,trust,certchange,rules,asr,test') 'steps in the mode Signature: trust and change of the certificate before the rules'
    Assert ($text -match '4006' -and $text -match '4007' -and $text -match 'Install\.log' -and $text -match '60 minutes') 'instructions: events 4006/4007, refused signature without Install.log, 60 minutes'
    Assert-Throws { Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; Assignments = @() } -Version '1' -TrustedSigner @(1..11 | ForEach-Object { '{0:X40}' -f $_ }) } 'more than 10 signers are refused'
    $hashGuide = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; Assignments = @() } -Version '1' -PackageFile 'p' -DetectionFile 'd'
    Assert (@($hashGuide.Steps | Where-Object { $_.Id -in 'trust', 'certchange' }).Count -eq 0) 'mode Hash: no trust and no certificate steps'

    # ---------------------------------------------------------- answers of the window = answers of the console
    Write-Host 'Answers of the window and the console'
    $payload = New-FakePayload -Folder (Join-Path $work 'fake')
    $inputValues = [ordered]@{
        ToolLanguage = 'de'; ShowLanguageSetting = $false; OrgName = 'Contoso <&> Test'; ToolName = 'SelfX'
        SupportMail = 'it-support@contoso.example'; SupportPhone = '+49 30 1234'; ShowSupportPhone = $false; SupportHours = 'Mo.-Fr. 08:00-17:00'
        SupportWebsite = 'https://support.contoso.example'; SupportAgent = 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD'; LogoPath = $png; AccentColor = '#e20074'
        TicketEnabled = $true; TicketMail = 'servicedesk@contoso.example'; TicketSubjectTag = 'SelfX'; MultiOrg = $true
        CopilotEnabled = $true; CopilotAudience = 'Admin'; CopilotClearClipboard = $false
        WikiEnabled = $true; WikiUrl = 'https://wiki.contoso.example/start'; WikiName = 'Contoso <Wiki>'
        ProviderName = 'Contoso IT'; ProviderUrl = 'https://it.contoso.example'
        TrayIcon = $true; ShortcutDesktop = $false; ShortcutStartMenu = $true; Expert = $true; LogRetention = '30'; FileCheck = 'Audit'; Privileges = 'Restricted'
        AppLockerRules = $false; WdacBasePolicyId = ''
        NetworkEnabled = $true; NetworkMicrosoft = $true; NetworkHostNames = $false; NetworkDrives = $true; NetworkDrivePaths = $true
    }
    $netTargets = @(
        [ordered]@{ TargetLabel = 'VPN gateway'; TargetHost = 'vpn.contoso.example'; TargetPort = '443'; TargetGroup = 'Company'; TargetKind = 'Vpn' },
        [ordered]@{ TargetLabel = 'Router printer'; TargetHost = '192.168.1.20'; TargetPort = '9100'; TargetGroup = 'Local'; TargetKind = 'None' }
    )
    # Contoso: GroupTag DE-BER, GroupTag DE-BER + Kiosk, OU=Hamburg, OU=Hamburg + Kiosk (the same example as the result of the routing fix).
    $units = @(
        [ordered]@{ AssignmentKind = 'GroupTag'; AssignmentValue = 'DE-BER'; AssignmentCategory = ''; AssignmentMail = 'ber@contoso.example'; AssignmentCc = ''; AssignmentPhone = '+49 30 5555'; AssignmentHours = 'Mo.-Fr. 08:00-16:00' },
        [ordered]@{ AssignmentKind = 'GroupTag'; AssignmentValue = 'DE-BER'; AssignmentCategory = 'Kiosk'; AssignmentMail = 'kiosk@contoso.example'; AssignmentCc = 'service@contoso.example'; AssignmentPhone = ''; AssignmentHours = '' },
        [ordered]@{ AssignmentKind = 'OU'; AssignmentValue = 'OU=Hamburg'; AssignmentCategory = ''; AssignmentMail = 'hh@contoso.example'; AssignmentCc = ''; AssignmentPhone = ''; AssignmentHours = '' },
        [ordered]@{ AssignmentKind = 'OU'; AssignmentValue = 'OU=Hamburg'; AssignmentCategory = 'Kiosk'; AssignmentMail = 'kiosk-hh@contoso.example'; AssignmentCc = ''; AssignmentPhone = ''; AssignmentHours = '' }
    )
    $cases = @(
        @{ Name = 'all answers'; Input = $inputValues; Units = $units; Targets = $netTargets },
        @{ Name = 'only the required answer (defaults)'; Input = [ordered]@{ OrgName = 'Contoso' }; Units = @(); Targets = @() }
    )
    for ($caseIndex = 0; $caseIndex -lt $cases.Count; $caseIndex++) {
        $case = $cases[$caseIndex]
        $context = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
        foreach ($key in $case.Input.Keys) { Set-Field $key $case.Input[$key] }
        foreach ($unit in $case.Units) {
            Click $context.Ui.AddUnitButton
            foreach ($key in $unit.Keys) { Set-Field $key $unit[$key] }
        }
        foreach ($target in $case.Targets) {
            Click $context.Ui.AddTargetButton
            foreach ($key in 'TargetLabel', 'TargetHost', 'TargetPort', 'TargetGroup', 'TargetKind') { Set-Field $key $target[$key] }
        }
        $context.State.Build.Payload = $payload
        $context.State.Build.ConfigureOnly = $true
        $context.State.Build.Output = Join-Path $work ("gui-" + $caseIndex)
        $evaluation = Get-WizardGuiEvaluation -State $context.State
        Assert ($evaluation.Errors.Count -eq 0 -and @($evaluation.UnitErrors | Where-Object { $_.Count }).Count -eq 0 -and @($evaluation.TargetErrors | Where-Object { $_.Count }).Count -eq 0 -and $evaluation.BuildErrors.Count -eq 0) "$($case.Name): the window reports no error"
        $guiAnswers = Get-WizardGuiAnswers -State $context.State

        # Console: the same input as an answer file (lists as arrays, as a saved file has them).
        $file = [ordered]@{ WizardLanguage = 'de' }
        foreach ($key in $case.Input.Keys) { $file[$key] = $case.Input[$key] }
        if ($case.Units.Count) { $file['Assignments'] = @($case.Units | ForEach-Object { [ordered]@{ Kind = $_.AssignmentKind; Value = $_.AssignmentValue; Category = $_.AssignmentCategory; Mail = $_.AssignmentMail; Cc = $_.AssignmentCc; Phone = $_.AssignmentPhone; Hours = $_.AssignmentHours } }) }
        if ($case.Targets.Count) { $file['NetworkTargets'] = @($case.Targets | ForEach-Object { [ordered]@{ Label = $_.TargetLabel; Host = $_.TargetHost; Port = [int]$_.TargetPort; Group = $_.TargetGroup; Kind = $(if ($_.TargetKind -eq 'None') { '' } else { $_.TargetKind }) } }) }
        $answerFile = Join-Path $work ("answers-" + $caseIndex + '.json')
        [IO.File]::WriteAllText($answerFile, ($file | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
        $source = @{}; foreach ($property in (Get-Content -LiteralPath $answerFile -Raw | ConvertFrom-Json).PSObject.Properties) { $source[$property.Name] = $property.Value }
        $script:WizardInteractive = $false
        $consoleAnswers = Read-WizardAnswers -Source $source
        $guiSaved = Join-Path $work 'gui.json'; $consoleSaved = Join-Path $work 'console.json'
        Save-WizardAnswers -Path $guiSaved -Answers $guiAnswers -Language 'de'
        Save-WizardAnswers -Path $consoleSaved -Answers $consoleAnswers -Language 'de'
        Assert ((Get-FileHash $guiSaved).Hash -eq (Get-FileHash $consoleSaved).Hash) "$($case.Name): the answer object of the window is identical to the console"

        # Same input, two builds with -ConfigureOnly: the console script and the background runspace of the window.
        $consoleOut = Join-Path $work ("console-" + $caseIndex)
        $output = & $hostExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ScriptFolder 'New-SelfXPackage.ps1') -AnswerFile $answerFile -OutputFolder $consoleOut -PayloadFolder $payload -ConfigureOnly -Language de 2>&1
        Assert ($LASTEXITCODE -eq 0) ("$($case.Name): console build exits with 0" + $(if ($LASTEXITCODE -ne 0) { ': ' + ($output | Out-String) }))
        $build = Start-WizardGuiBuild -State $context.State
        Wait-GuiBuild -Build $build
        Assert ($null -ne $build.Sync.Result -and -not $build.Sync.Error) ("$($case.Name): build of the window in the background runspace succeeded" + $(if ($build.Sync.Error) { ': ' + $build.Sync.Error }))
        Assert ((@($build.Steps) -join ',') -eq 'check,copy,config,guide,finish') "$($case.Name): the window received every step of the progress"
        $answersName = 'selfx-answers-' + (Get-SelfXVersionFromFile -Path (Join-Path $RepositoryRoot 'SelfX Service\Version.txt')) + '.json'
        Assert ("$($build.Sync.Result.AnswersFile)" -ceq $answersName -and -not (Test-Path -LiteralPath (Join-Path $context.State.Build.Output 'selfx-answers.json'))) "$($case.Name): W1: the answer file of the window carries the version ($($build.Sync.Result.AnswersFile))"
        foreach ($name in $answersName, 'package\Config\Tool_Config.xml', 'package\Config\Ticket_Config.xml', 'package\Config\Network_Test_Config.xml', 'SelfX-Intune-Guide.de.txt') {
            $a = Join-Path $consoleOut $name; $b = Join-Path $context.State.Build.Output $name
            Assert ((Test-Path -LiteralPath $a) -and (Test-Path -LiteralPath $b) -and (Get-FileHash $a).Hash -eq (Get-FileHash $b).Hash) "$($case.Name): $name of the window is identical to the console"
        }
        if ($case.Units.Count) {
            $guide = Get-Content -LiteralPath (Join-Path $context.State.Build.Output 'SelfX-Intune-Guide.de.txt') -Raw
            $scripts = @($build.Sync.Result.ScriptFiles)
            Assert ((($scripts | Sort-Object) -join ',') -eq 'Set-SelfXCategory-Kiosk.ps1,Set-SelfXGroupTag-DE-BER.ps1' -and @($scripts | Where-Object { $guide -match ('(?m)^   - ' + [regex]::Escape($_) + '\r?$') }).Count -eq 2) "$($case.Name): one script per group tag and per category, each its own line of the instructions"
            $routingStep = @($build.Sync.Result.GuideSteps.Steps | Where-Object { $_.Id -eq 'routing' })[0]
            Assert (@($routingStep.Copies | Where-Object { $_.Label -eq 'gui.copy.rule' }).Count -eq 2 -and (Get-WText 'gui.copy.rule' @('x')) -match 'x') "$($case.Name): the guide offers the group rule of each script to copy"
        }
        # R4: the question ShowSupportPhone of the window: no in the case with all answers, the default yes in the other.
        $guiTool = New-Object Xml.XmlDocument; $guiTool.XmlResolver = $null; $guiTool.Load((Join-Path $context.State.Build.Output 'package\Config\Tool_Config.xml'))
        $expectedPhone = $(if ($case.Input.Contains('ShowSupportPhone')) { "$([bool]$case.Input['ShowSupportPhone'])" } else { 'True' })
        Assert ("$($guiTool.GUI_Config.Show_Support_Phone)" -ceq $expectedPhone) "$($case.Name): the window writes Show_Support_Phone $expectedPhone"
        Assert ("$($guiTool.GUI_Config.Support_Agent)" -ceq "$($case.Input['SupportAgent'])") "$($case.Name): the window writes the agent ID (empty by default)"
        Assert ("$($guiTool.GUI_Config.SystemInfo_Drive_Paths)" -ceq "$([bool]$case.Input['NetworkDrivePaths'])") "$($case.Name): F5: the window writes SystemInfo_Drive_Paths (off by default)"
        $saved = Get-Content -LiteralPath (Join-Path $context.State.Build.Output $answersName) -Raw
        Assert ($saved -notmatch '(?i)password|pfx|secret|privatekey|thumbprint') "$($case.Name): the answer file of the window has no password, key or certificate"
        if ($caseIndex -eq 0) {
            # W1: the result page lists the answer file with the version; the save dialog suggests that name, after a build (version of the
            # result) and before one (version of the payload folder); without a readable version the old name.
            $script:Gui.Result = $build.Sync.Result
            Show-WizardGuiResult
            $listed = @($context.Ui.ResultFilesBox.Text -split '\r?\n')
            Assert ($listed -ccontains $answersName -and $listed -notcontains 'selfx-answers.json') "W1: the result page lists $answersName"
            $originalSelect = ${function:Select-WizardGuiFile}
            $script:DialogCalls = New-Object System.Collections.Generic.List[object]
            try {
                Set-Item -Path Function:\Select-WizardGuiFile -Value { param([string]$FilterTextId, [string]$Current, [switch]$Save, [string]$FileName) $script:DialogCalls.Add([pscustomobject]@{ Filter = $FilterTextId; Current = $Current; Save = [bool]$Save; FileName = $FileName }); return $null }
                Invoke-WizardGuiSave
                Assert ($script:DialogCalls.Count -eq 1 -and $script:DialogCalls[0].Save -and $script:DialogCalls[0].FileName -ceq $answersName -and $script:DialogCalls[0].Current -ceq "$($context.State.Build.Output)\$answersName") "W1: after a build the save dialog suggests $answersName in the output folder"
                $script:Gui.Result = $null
                $script:DialogCalls.Clear()
                Invoke-WizardGuiSave
                Assert ($script:DialogCalls.Count -eq 1 -and $script:DialogCalls[0].FileName -ceq $answersName) 'W1: before a build the save dialog suggests the name with the version of the payload folder'
                $context.State.Build.Payload = Join-Path $work 'no-payload-here'
                Assert ((Get-WizardGuiAnswersFileName) -ceq 'selfx-answers.json') 'W1: without a readable version the save dialog suggests selfx-answers.json'
                $script:Gui.Result = [pscustomobject]@{ Version = '9.9.9' }
                Assert ((Get-WizardGuiAnswersFileName) -ceq 'selfx-answers-9.9.9.json') 'W1: without a readable payload folder the version of the last build is used'
                $script:Gui.Result = $null
                $context.State.Build.Payload = $payload
                $script:DialogCalls.Clear()
                Invoke-WizardGuiLoad
                Assert ($script:DialogCalls.Count -eq 1 -and -not $script:DialogCalls[0].Save -and -not $script:DialogCalls[0].FileName -and (Get-WText $script:DialogCalls[0].Filter) -match '\|\*\.json$') 'W1: loading offers every *.json file (no fixed name)'
            }
            finally { Set-Item -Path Function:\Select-WizardGuiFile -Value $originalSelect }
        }
        $context.Window.Close()
    }

    # ---------------------------------------------------------- answer files
    Write-Host 'Answer files'
    $state = New-WizardGuiState -ToolsFolder $ScriptFolder
    $language = Import-WizardGuiAnswers -State $state -Path (Join-Path $work 'answers-0.json')
    Assert ($language -eq 'de' -and $state.Raw['OrgName'] -eq 'Contoso <&> Test' -and $state.Units.Count -eq 4 -and $state.Units[1].AssignmentValue -eq 'DE-BER' -and $state.Units[1].AssignmentCategory -eq 'Kiosk' -and $state.Units[3].AssignmentKind -eq 'OU') 'an answer file is loaded with its assignments and language'
    $bad = Join-Path $work 'bad.json'
    foreach ($oldJson in '{ "OrgName": "x", "Units": [ { "UnitId": "IT1", "UnitMail": "it1@contoso.example" } ] }', '{ "OrgName": "x", "UseGroupTags": true }') {
        [IO.File]::WriteAllText($bad, $oldJson)
        $thrown = ''; try { $null = Import-WizardGuiAnswers -State (New-WizardGuiState -ToolsFolder $ScriptFolder) -Path $bad } catch { $thrown = $_.Exception.Message }
        Assert ($thrown -match 'früheren Assistenten|earlier wizard') 'an answer file of the unit model is refused with a plain message'
    }
    [IO.File]::WriteAllText($bad, '{ "OrgName": "x", "Assignments": [ { "Kind": "GroupTag", "Value": "T", "Mail": "a@contoso.example", "Unit": "U1" } ] }')
    Assert-Throws { Import-WizardGuiAnswers -State (New-WizardGuiState -ToolsFolder $ScriptFolder) -Path $bad } 'an assignment with an unknown key is refused'
    foreach ($missing in 'Kind', 'Value', 'Mail') {
        $entry = [ordered]@{ Kind = 'GroupTag'; Value = 'T'; Mail = 'a@contoso.example' }
        $entry.Remove($missing)
        [IO.File]::WriteAllText($bad, ([ordered]@{ OrgName = 'x'; TicketEnabled = $true; MultiOrg = $true; Assignments = @($entry) } | ConvertTo-Json -Depth 4))
        $thrown = ''; try { $null = Import-WizardGuiAnswers -State (New-WizardGuiState -ToolsFolder $ScriptFolder) -Path $bad } catch { $thrown = $_.Exception.Message }
        Assert ($thrown -match "the key '$missing' is required") "an assignment without $missing is refused like in the console"
    }
    $lowState = New-WizardGuiState -ToolsFolder $ScriptFolder
    [IO.File]::WriteAllText($bad, '{ "OrgName": "x", "TicketEnabled": true, "MultiOrg": true, "Assignments": [ { "Kind": "grouptag", "Value": "T", "Mail": "a@contoso.example" }, { "Kind": "ou", "Value": "OU=A", "Mail": "b@contoso.example" } ] }')
    $null = Import-WizardGuiAnswers -State $lowState -Path $bad
    $lowEvaluation = Get-WizardGuiEvaluation -State $lowState
    $lowSource = Get-WizardGuiSource -State $lowState
    Assert (@($lowEvaluation.UnitErrors | Where-Object { $_.Count }).Count -eq 0 -and (@($lowSource.Assignments | ForEach-Object { $_.Kind }) -join ',') -ceq 'GroupTag,OU') 'a kind in small letters is normalized like in the console (no error, GroupTag and OU in the answers)'

    # Answer file and window give the same verdict for every entry (the console reads the file, the window imports it and checks the rows).
    Write-Host 'Answer file and window: the same verdict'
    $cmp = { param([hashtable]$Change, [string[]]$Drop = @()) $e = [ordered]@{ Kind = 'GroupTag'; Value = 'DE-BER'; Category = ''; Mail = 'ber@contoso.example'; Cc = ''; Phone = ''; Hours = '' }; foreach ($k in $Change.Keys) { $e[$k] = $Change[$k] }; foreach ($k in $Drop) { $e.Remove($k) }; $e }
    $cases = [ordered]@{
        'group tag'                  = @(& $cmp @{})
        'OU'                         = @(& $cmp @{ Kind = 'OU'; Value = 'OU=Hamburg' })
        'OU with CN'                 = @(& $cmp @{ Kind = 'OU'; Value = 'CN=Computers,OU=Hamburg' })
        'nested OU'                  = @(& $cmp @{ Kind = 'OU'; Value = 'OU=Kiosk,OU=Hamburg,OU=Sites' })
        'OU with escaped comma'      = @(& $cmp @{ Kind = 'OU'; Value = 'OU=Smith\, Miller' })
        'kind grouptag'              = @(& $cmp @{ Kind = 'grouptag' })
        'kind ou'                    = @(& $cmp @{ Kind = 'ou'; Value = 'OU=Hamburg' })
        'kind Category'              = @(& $cmp @{ Kind = 'Category'; Value = 'Kiosk' })
        'kind empty'                 = @(& $cmp @{ Kind = '' })
        'without Kind'               = @(& $cmp @{} @('Kind'))
        'without Value'              = @(& $cmp @{} @('Value'))
        'without Mail'               = @(& $cmp @{} @('Mail'))
        'empty value'                = @(& $cmp @{ Value = '' })
        'two group tags'             = @(& $cmp @{ Value = 'DE-BER, DE-MUC' })
        'group tag with ;'           = @(& $cmp @{ Value = 'DE;BER' })
        'group tag of 65'            = @(& $cmp @{ Value = ('A' * 65) })
        'OU of DC= only'             = @(& $cmp @{ Kind = 'OU'; Value = 'DC=contoso,DC=example' })
        'OU without ='               = @(& $cmp @{ Kind = 'OU'; Value = 'Hamburg' })
        'OU of 401'                  = @(& $cmp @{ Kind = 'OU'; Value = ('OU=' + ('a' * 398)) })
        'OU with a tab'              = @(& $cmp @{ Kind = 'OU'; Value = "OU=Ham`tburg" })
        'category'                   = @(& $cmp @{ Category = 'Kiosk' })
        'category with ;'            = @(& $cmp @{ Category = 'Kiosk;Tablet' })
        'category of 65'             = @(& $cmp @{ Category = ('k' * 65) })
        'mail not valid'             = @(& $cmp @{ Mail = 'ber@' })
        'two mails'                  = @(& $cmp @{ Mail = 'a@contoso.example;b@contoso.example' })
        'Cc not valid'               = @(& $cmp @{ Cc = 'x' })
        'phone not valid'            = @(& $cmp @{ Phone = '+49 30; 1' })
        'phone'                      = @(& $cmp @{ Phone = '+49 30 1234' })
        'hours of 61'                = @(& $cmp @{ Hours = ('h' * 61) })
        'hours with U+202E'          = @(& $cmp @{ Hours = ('Mo ' + [char]0x202E + 'Fr') })
        'unknown key'                = @(& $cmp @{ Unit = 'U1' })
        'the same assignment twice'  = @((& $cmp @{}), (& $cmp @{ Value = 'de-ber'; Mail = 'other@contoso.example' }))
        'same script name'           = @((& $cmp @{ Value = 'Kiosk 1' }), (& $cmp @{ Value = 'Kiosk_1'; Mail = 'other@contoso.example' }))
        'with and without category'  = @((& $cmp @{}), (& $cmp @{ Category = 'Kiosk'; Mail = 'kiosk@contoso.example' }))
    }
    $differences = New-Object System.Collections.Generic.List[string]
    foreach ($name in $cases.Keys) {
        $file = [ordered]@{ OrgName = 'Contoso'; TicketEnabled = $true; TicketMail = 'servicedesk@contoso.example'; MultiOrg = $true; Assignments = @($cases[$name]) }
        [IO.File]::WriteAllText($bad, ($file | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
        $source = @{}; foreach ($property in (Get-Content -LiteralPath $bad -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties) { $source[$property.Name] = $property.Value }
        $consoleOk = $true; try { $null = Test-WizardAnswerSet -Answers $source } catch { $consoleOk = $false }
        $windowOk = $true
        try {
            $caseState = New-WizardGuiState -ToolsFolder $ScriptFolder
            $null = Import-WizardGuiAnswers -State $caseState -Path $bad
            $caseEvaluation = Get-WizardGuiEvaluation -State $caseState
            if ($caseEvaluation.Errors.Count -or $caseEvaluation.UnitsError -or @($caseEvaluation.UnitErrors | Where-Object { $_.Count }).Count) { $windowOk = $false }
        } catch { $windowOk = $false }
        if ($consoleOk -ne $windowOk) { $differences.Add("$name (file $consoleOk, window $windowOk)") }
    }
    # Rows in the list, then the other mailboxes switched off: the answers carry no assignments and the build writes none.
    $offContext = New-WizardGuiWindow -Culture 'de' -Theme 'Light'
    $null = Import-WizardGuiAnswers -State $offContext.State -Path (Join-Path $work 'answers-0.json')
    $offContext.State.Raw['MultiOrg'] = $false
    $offContext.State.Build.Payload = $payload
    $offContext.State.Build.ConfigureOnly = $true
    $offContext.State.Build.Output = Join-Path $work 'gui-multiorg-off'
    $offSource = Get-WizardGuiSource -State $offContext.State
    $offAnswers = Get-WizardGuiAnswers -State $offContext.State
    Assert ($offContext.State.Units.Count -eq 4 -and -not $offSource.ContainsKey('Assignments') -and @($offAnswers.Assignments).Count -eq 0) 'MultiOrg off with rows: the answers carry no assignments (the rows stay in the window)'
    $offBuild = Start-WizardGuiBuild -State $offContext.State
    Wait-GuiBuild -Build $offBuild
    $offTicket = Join-Path $offContext.State.Build.Output 'package\Config\Ticket_Config.xml'
    $offRules = -1
    if (Test-Path -LiteralPath $offTicket) { $offXml = New-Object Xml.XmlDocument; $offXml.XmlResolver = $null; $offXml.Load($offTicket); $offRules = @($offXml.SelectNodes('/Ticket_Config/Rules/Rule')).Count }
    Assert ($null -ne $offBuild.Sync.Result -and -not $offBuild.Sync.Error -and $offRules -eq 0 -and @($offBuild.Sync.Result.ScriptFiles).Count -eq 0) ('MultiOrg off with rows: the build works and writes no assignment and no script' + $(if ($offBuild.Sync.Error) { ': ' + $offBuild.Sync.Error }))
    $offContext.Window.Close()
    Assert ($differences.Count -eq 0 -and $cases.Count -eq 34) ("answer file and window give the same verdict in all $($cases.Count) cases" + $(if ($differences.Count) { ': ' + ($differences -join '; ') }))
    Assert ($state.Targets.Count -eq 2 -and $state.Targets[0].TargetHost -eq 'vpn.contoso.example' -and $state.Targets[1].TargetKind -eq 'None' -and $state.Targets[1].TargetPort -eq '9100') 'an answer file is loaded with its network targets'
    Assert ((Get-FileHash $guiSaved).Hash -ne '' -and @((Get-WizardGuiEvaluation -State $state).Errors.Keys).Count -eq 0) 'the loaded answers are valid'
    $bad = Join-Path $work 'bad.json'
    [IO.File]::WriteAllText($bad, '{ "OrgName": "x", "PfxPassword": "secret" }')
    Assert-Throws { Import-WizardGuiAnswers -State $state -Path $bad } 'an unknown answer (for example a password) is refused'
    [IO.File]::WriteAllText($bad, 'this is not json')
    Assert-Throws { Import-WizardGuiAnswers -State $state -Path $bad } 'a file that is not JSON is refused'
    [IO.File]::WriteAllText($bad, ('{ "OrgName": "' + ('x' * 1100000) + '" }'))
    Assert-Throws { Import-WizardGuiAnswers -State $state -Path $bad } 'an answer file over 1 MB is refused'
    # The time stamp service of an answer file goes to the page Signature, never into the answers of the settings.
    $stampFile = Join-Path $work 'answers-stamp.json'
    $stampJson = Get-Content -LiteralPath (Join-Path $work 'answers-0.json') -Raw | ConvertFrom-Json
    $stampJson | Add-Member -NotePropertyName 'TimestampServer' -NotePropertyValue 'https://timestamp.contoso.example/tsa'
    [IO.File]::WriteAllText($stampFile, ($stampJson | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
    $stampState = New-WizardGuiState -ToolsFolder $ScriptFolder
    $stampState.Signing.NoTimestamp = $true
    $null = Import-WizardGuiAnswers -State $stampState -Path $stampFile
    Assert ($stampState.Signing.Timestamp -eq 'https://timestamp.contoso.example/tsa' -and -not $stampState.Signing.NoTimestamp -and -not $stampState.Raw.ContainsKey('TimestampServer')) 'a loaded TimestampServer fills the field of the page Signature, not the answers'
    Assert ((Get-WizardGuiSource -State $stampState).Keys -notcontains 'TimestampServer') 'the answers for the build do not carry the address'
    $stampSaved = Join-Path $work 'answers-stamp-saved.json'
    Save-WizardAnswers -Path $stampSaved -Answers (Get-WizardGuiAnswers -State $stampState) -Language 'de' -TimestampServer (Get-WizardGuiSavedTimestamp -State $stampState)
    Assert ((Get-Content -LiteralPath $stampSaved -Raw | ConvertFrom-Json).TimestampServer -eq 'https://timestamp.contoso.example/tsa') 'saving from the window keeps the address in selfx-answers.json'
    $stampJson.TimestampServer = 'https://admin:secret@timestamp.contoso.example/'
    [IO.File]::WriteAllText($stampFile, ($stampJson | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
    $thrown = $null; try { $null = Import-WizardGuiAnswers -State (New-WizardGuiState -ToolsFolder $ScriptFolder) -Path $stampFile } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -like "*TimestampServer*" -and $thrown -notmatch 'secret') 'an answer file with an address with user information is refused without repeating it'
    $state.Raw['SupportMail'] = 'not a mail'
    Assert-Throws { Get-WizardGuiAnswers -State $state } 'answers with an error are not given to the build'

    # ---------------------------------------------------------- package for Windows Server: no packing tool
    Write-Host 'Package for Windows Server'
    $state = New-WizardGuiState -ToolsFolder $ScriptFolder
    $state.Raw['OrgName'] = 'Contoso'
    $state.Build.Payload = $payload; $state.Build.Output = Join-Path $work 'server\out'; $state.Build.Tool = ''
    $evaluation = Get-WizardGuiEvaluation -State $state
    Assert ($evaluation.BuildVisible['Tool'] -eq $true -and $evaluation.BuildErrors.ContainsKey('Tool')) 'Windows 11: the tool field is shown and an empty path is an error'
    $state.Raw['TargetOS'] = 'WindowsServer'
    $state.Raw['TerminalServerSupportMail'] = 'ts-support@contoso.example'
    $evaluation = Get-WizardGuiEvaluation -State $state
    Assert ($evaluation.BuildVisible['Tool'] -eq $false -and -not $evaluation.BuildErrors.ContainsKey('Tool') -and $evaluation.BuildErrors.Count -eq 0) 'Windows Server: the tool field is hidden and an empty path is no error'
    $state.Raw['TargetOS'] = 'Windows11'
    Assert ((Get-WizardGuiEvaluation -State $state).BuildErrors.ContainsKey('Tool')) 'back to Windows 11: the empty tool path is an error again'
    $state.Raw['TargetOS'] = 'WindowsServer'
    $state.Build.ConfigureOnly = $true
    Assert ((Get-WizardGuiEvaluation -State $state).BuildVisible['Tool'] -eq $false) 'only configure: the tool field stays hidden'
    $state.Build.ConfigureOnly = $false
    $build = Start-WizardGuiBuild -State $state
    Wait-GuiBuild -Build $build
    Assert ($null -ne $build.Sync.Result -and -not $build.Sync.Error) ('server package: the background build runs without a tool' + $(if ($build.Sync.Error) { ': ' + $build.Sync.Error }))
    Assert ((@($build.Steps) -join ',') -eq 'check,copy,config,detection,rules,guide,finish') 'server package: the window received the steps without pack'
    $serverFiles = @(Get-ChildItem -LiteralPath $state.Build.Output -Recurse -File -Force | Where-Object { $_.Extension -eq '.intunewin' })
    Assert ($serverFiles.Count -eq 0 -and $null -eq $build.Sync.Result.PackageFile -and (Test-Path -LiteralPath (Join-Path $state.Build.Output 'package\Install.ps1')) -and (Test-Path -LiteralPath (Join-Path $state.Build.Output $build.Sync.Result.DetectionFile)) -and (Test-Path -LiteralPath (Join-Path $state.Build.Output $build.Sync.Result.GuideFile))) 'server package: no .intunewin file; folder package, detection script and instructions exist'
    # A Windows 11 package still needs the tool: the same state without a tool path stops before anything is written.
    $state.Raw['TargetOS'] = 'Windows11'
    $state.Build.Output = Join-Path $work 'server\win11-out'
    $build = Start-WizardGuiBuild -State $state
    Wait-GuiBuild -Build $build
    Assert ($null -ne $build.Sync.Error -and "$($build.Sync.Error)" -ne '' -and -not (Test-Path -LiteralPath $state.Build.Output)) 'Windows 11 without a tool path: the build stops before anything is written'

    # ---------------------------------------------------------- cancel
    Write-Host 'Cancel'
    $cancelOut = Join-Path $work 'cancelled\out'
    $state = New-WizardGuiState -ToolsFolder $ScriptFolder
    $state.Raw['OrgName'] = 'Contoso'
    $state.Build.Payload = $payload; $state.Build.ConfigureOnly = $true; $state.Build.Output = $cancelOut
    $build = Start-WizardGuiBuild -State $state
    Stop-WizardGuiBuild -Build $build
    Wait-GuiBuild -Build $build
    $leftovers = @(Get-ChildItem -LiteralPath (Join-Path $work 'cancelled') -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '.selfx-*' })
    $complete = (Test-Path -LiteralPath (Join-Path $cancelOut $answersName))
    Assert ($build.Cancelled -and $leftovers.Count -eq 0) 'a cancelled build leaves no work folder'
    Assert ((-not (Test-Path -LiteralPath $cancelOut)) -or $complete) 'a cancelled build leaves no half-finished output folder'

    $after = @((Get-FileHash (Join-Path $RepositoryRoot 'SelfX Service\Sources\Tool_Config.xml')).Hash, (Get-FileHash (Join-Path $RepositoryRoot 'SelfX Service\Sources\Ticket_Config.xml')).Hash) -join ','
    Assert ($after -eq $repoDigest) 'repository files are unchanged'

    # ---------------------------------------------------------- static checks of the window script
    Write-Host 'Static checks'
    $guiText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1'))
    Assert ($guiText -notmatch '(?i)Invoke-Expression|\biex\b|Add-Type\s+-TypeDefinition') 'no Invoke-Expression and no compiled source text'
    Assert ($guiText -notmatch '(?i)ConvertTo-WizardValue\s+-Kind\s+''(mail|url)''.*-replace') 'the window does not change the checks'
    $addScript = @([regex]::Matches($guiText, '\.AddScript\((.+?)\)\.AddParameters\('))
    Assert ($addScript.Count -eq 1 -and $addScript[0].Groups[1].Value -eq '$script:WizardGuiBuildScript.ToString()' -and ([regex]::Matches($guiText, 'AddScript\(')).Count -eq 1) 'the runspace runs only the constant build script (values are parameters)'
    Assert ($guiText -cnotmatch '\.Password\b' -and $guiText -match '\.SecurePassword') 'the window reads the password box only as SecureString (never the property Password)'
    Assert ($guiText -notmatch '(?i)ConvertFrom-SecureString|PtrToString|SecureStringToBSTR|SecureStringToGlobalAlloc|NetworkCredential') 'the window never turns the password into text'
    $tokens = $null; $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $WizardFolder 'SelfXWizardGui.ps1'), [ref]$tokens, [ref]$errors)
    Assert (@($errors).Count -eq 0) 'SelfXWizardGui.ps1 parses'
    Assert ([IO.File]::ReadAllText((Join-Path $ScriptFolder 'Start-SelfXPackageWizard.cmd')) -match '%SystemRoot%\\System32\\WindowsPowerShell\\v1\.0\\powershell\.exe" -NoProfile -STA ') 'the start file runs Windows PowerShell by its full path with -NoProfile -STA'

    # ---------------------------------------------------------- start file and the module path of PowerShell 7 (B7)
    Write-Host 'Start file with the module path of PowerShell 7'
    $cmdText = [IO.File]::ReadAllText((Join-Path $ScriptFolder 'Start-SelfXPackageWizard.cmd'))
    $cmdLines = @($cmdText -split "`r?`n")
    $setLocalLine = @($cmdLines | Select-String -Pattern '^setlocal\b' | ForEach-Object { $_.LineNumber })
    $clearLine = @($cmdLines | Select-String -Pattern '^set "PSModulePath="\s*$' | ForEach-Object { $_.LineNumber })
    $startLine = @($cmdLines | Select-String -Pattern 'WindowsPowerShell\\v1\.0\\powershell\.exe' | Where-Object { $_.Line -notmatch '^\s*rem\b' } | ForEach-Object { $_.LineNumber })
    Assert ($setLocalLine.Count -eq 1 -and $clearLine.Count -eq 1 -and $startLine.Count -eq 1 -and $setLocalLine[0] -lt $clearLine[0] -and $clearLine[0] -lt $startLine[0]) 'the start file clears PSModulePath after setlocal (this process only) and before it starts Windows PowerShell'
    Assert ($cmdText -notmatch '(?i)setx\b|\breg\s+(add|delete)\b|HKLM|HKCU') 'the start file changes no setting of the machine or the user'
    $wizardStarts = @($cmdLines | Where-Object { $_ -notmatch '^\s*rem\b' -and $_.Contains('-File "%~dp0Wizard\SelfXWizardGui.ps1"') })
    Assert ($wizardStarts.Count -eq 2 -and @($wizardStarts | Where-Object { $_ -notmatch '^start "" "%(ProgramFiles|SystemRoot)%\\[^"]+\.exe" -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File ' }).Count -eq 0) 'the start file hands both starts to start "" with a hidden console, so no console window stays open'

    # The start file runs in a copy with a stand-in for the window script that reports what Windows PowerShell 5.1 sees: the edition, whether
    # Get-FileHash can be found (the cmdlet of the report B7) and the module path.
    $starter = Join-Path $work 'starter'
    New-Item -ItemType Directory -Path (Join-Path $starter 'Wizard') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $ScriptFolder 'Start-SelfXPackageWizard.cmd') -Destination $starter
    $probeScript = @'
$edition = $PSVersionTable.PSEdition
$found = $false
try { $found = [bool](Get-Command -Name Get-FileHash -ErrorAction Stop) } catch { $found = $false }
$hashWorks = $false
try { $null = (Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256 -ErrorAction Stop).Hash; $hashWorks = $true } catch { $hashWorks = $false }
$lines = @("edition=$edition", "command=$found", "hash=$hashWorks", "modulepath=$($env:PSModulePath)")
[IO.File]::WriteAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'probe.txt'), ($lines -join "`n"))
exit 0
'@
    [IO.File]::WriteAllText((Join-Path $starter 'Wizard\SelfXWizardGui.ps1'), $probeScript, (New-Object System.Text.UTF8Encoding($false)))

    # PSModulePath as a PowerShell 7 session hands it on: its own folders in front of the ones of Windows PowerShell. The fake folder holds a
    # module with the name of a core module that needs PowerShell 7, so the test reproduces the failure on a PC without PowerShell 7 too.
    $fakeSeven = Join-Path $work 'PowerShell7Modules'
    foreach ($coreName in @('Microsoft.PowerShell.Utility', 'Microsoft.PowerShell.Management', 'Microsoft.PowerShell.Security')) {
        $fakeModule = Join-Path $fakeSeven $coreName
        New-Item -ItemType Directory -Path $fakeModule -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $fakeModule "$coreName.psd1"), "@{ ModuleVersion = '7.0.0.0'; PowerShellVersion = '7.0'; CompatiblePSEditions = @('Core'); GUID = '$([guid]::NewGuid())'; RootModule = '$coreName.psm1' }", (New-Object System.Text.UTF8Encoding($false)))
        [IO.File]::WriteAllText((Join-Path $fakeModule "$coreName.psm1"), '# PowerShell 7 only', (New-Object System.Text.UTF8Encoding($false)))
    }
    $sevenPath = @($fakeSeven, (Join-Path $env:ProgramFiles 'PowerShell\7\Modules'), (Join-Path $env:ProgramFiles 'PowerShell\Modules'), (Join-Path $HOME 'Documents\PowerShell\Modules')) -join ';'
    $defaultPath = @((Join-Path $HOME 'Documents\WindowsPowerShell\Modules'), (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules'), (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules')) -join ';'

    function Invoke-StarterProbe {
        # Runs the start file in a cmd.exe whose environment has the given PSModulePath (null = the variable is not set, as after a double click
        # when the machine has none) and returns the lines of the stand-in as a table.
        param([AllowNull()][string]$ModulePath, [string]$ProgramFilesFolder)
        $probeFile = Join-Path $starter 'probe.txt'
        Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
        $info = New-Object System.Diagnostics.ProcessStartInfo
        $info.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
        $info.Arguments = '/d /c ""' + (Join-Path $starter 'Start-SelfXPackageWizard.cmd') + '""'
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.EnvironmentVariables.Remove('PSModulePath')
        if (-not [string]::IsNullOrEmpty($ModulePath)) { $info.EnvironmentVariables['PSModulePath'] = $ModulePath }
        # cmd.exe sets %ProgramFiles% from ProgramW6432 on 64-bit Windows, so both are handed over.
        if ($ProgramFilesFolder) { $info.EnvironmentVariables['ProgramFiles'] = $ProgramFilesFolder; $info.EnvironmentVariables['ProgramW6432'] = $ProgramFilesFolder }
        $process = [System.Diagnostics.Process]::Start($info)
        $null = $process.StandardOutput.ReadToEnd(); $null = $process.StandardError.ReadToEnd()
        if (-not $process.WaitForExit(120000)) { $process.Kill(); throw 'The start file did not end within 120 seconds.' }
        # The start file hands the window to start "" and ends at once: the stand-in writes its file a moment later.
        $deadline = (Get-Date).AddSeconds(120)
        while (-not (Test-Path -LiteralPath $probeFile) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200 }
        Start-Sleep -Milliseconds 300
        $table = [ordered]@{ ExitCode = $process.ExitCode }
        if (Test-Path -LiteralPath $probeFile) { foreach ($line in @([IO.File]::ReadAllText($probeFile) -split "`n")) { if ($line -match '^([a-z]+)=(.*)$') { $table[$Matches[1]] = $Matches[2] } } }
        return [pscustomobject]$table
    }

    $expectedEdition = $(if (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe') -PathType Leaf) { 'Core' } else { 'Desktop' })
    $inherited = Invoke-StarterProbe -ModulePath ($sevenPath + ';' + $defaultPath)
    Assert ($inherited.ExitCode -eq 0 -and $inherited.edition -eq $expectedEdition) 'started with the module path of PowerShell 7: the window script runs (PowerShell 7 when it is installed in its folder, else Windows PowerShell 5.1)'
    Assert ($inherited.command -eq 'True' -and $inherited.hash -eq 'True') 'started with the module path of PowerShell 7: Get-FileHash is found and works'
    # Only the folder handed over by the test must be gone. The default path of Windows PowerShell can hold a machine-wide PowerShell 7 folder (%ProgramFiles%\PowerShell\Modules, as on the CI runners); that is not inherited.
    Assert ($inherited.modulepath -notlike "*$fakeSeven*") 'started with the module path of PowerShell 7: no folder of PowerShell 7 is in the module path of the child'
    $doubleClick = Invoke-StarterProbe -ModulePath $null
    Assert ($doubleClick.ExitCode -eq 0 -and $doubleClick.edition -eq $expectedEdition -and $doubleClick.command -eq 'True' -and $doubleClick.hash -eq 'True') 'double click (no PSModulePath): the window script runs as before'
    $machinePath = Invoke-StarterProbe -ModulePath $defaultPath
    Assert ($machinePath.ExitCode -eq 0 -and $machinePath.command -eq 'True' -and $machinePath.hash -eq 'True') 'the module path of Windows PowerShell itself: the window script runs as before'
    Assert ($doubleClick.modulepath -eq $machinePath.modulepath -and $doubleClick.modulepath -eq $inherited.modulepath) 'the module path of the child is the same in all three cases (Windows PowerShell builds its default)'
    # B14: PowerShell 7 is taken from its fixed folder under %ProgramFiles% only; without it the start file falls back to Windows PowerShell 5.1.
    $noSeven = Join-Path $work 'no-powershell-7'
    New-Item -ItemType Directory -Path $noSeven -Force | Out-Null
    $fallback = Invoke-StarterProbe -ModulePath $null -ProgramFilesFolder $noSeven
    Assert ($fallback.ExitCode -eq 0 -and $fallback.edition -eq 'Desktop') 'no PowerShell 7 in %ProgramFiles%: the start file falls back to Windows PowerShell 5.1'
    $sevenLine = @($cmdLines | Select-String -Pattern '^start "" "%ProgramFiles%\\PowerShell\\7\\pwsh\.exe" -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Wizard\\SelfXWizardGui\.ps1"\s*$' | ForEach-Object { $_.LineNumber })
    Assert ($sevenLine.Count -eq 1 -and $clearLine.Count -eq 1 -and $clearLine[0] -lt $sevenLine[0] -and $sevenLine[0] -lt $startLine[0]) 'the start file runs PowerShell 7 from its fixed folder after PSModulePath is cleared and before the fallback'
    Assert (@($cmdLines | Select-String -Pattern '^\s*"?pwsh(\.exe)?"?\s' ).Count -eq 0 -and $cmdText -match '(?m)^if not exist "%ProgramFiles%\\PowerShell\\7\\pwsh\.exe" goto ') 'PowerShell 7 is never looked up on the search path (a folder a user can write)'

    # ---------------------------------------------------------- dark title bar and live change of the theme (B14)
    Write-Host 'Title bar and theme change (B14)'
    $saved = @{}
    function Set-TestFunction {
        param([string]$Name, [scriptblock]$Body)
        if (-not $saved.ContainsKey($Name)) { $item = Get-Item -LiteralPath "Function:\$Name" -ErrorAction SilentlyContinue; $saved[$Name] = $(if ($item) { $item.ScriptBlock } else { $null }) }
        Set-Item -Path "Function:\$Name" -Value $Body
    }
    function Restore-TestFunctions {
        foreach ($name in @($saved.Keys)) {
            if ($null -eq $saved[$name]) { Remove-Item -LiteralPath "Function:\$name" -ErrorAction SilentlyContinue } else { Set-Item -Path "Function:\$name" -Value $saved[$name] }
        }
        $saved.Clear()
    }
    function Invoke-Soft { param([scriptblock]$Script) try { & $Script } catch { $null } }
    $script:LogLines = New-Object System.Collections.Generic.List[string]
    $script:FrameCalls = New-Object System.Collections.Generic.List[object]
    try {
        # the value of Windows: 0 = dark, anything else (also no value) = light
        Assert ((Invoke-Soft { Get-WizardGuiThemeFromValue 0 }) -eq 'Dark' -and (Invoke-Soft { Get-WizardGuiThemeFromValue '0' }) -eq 'Dark') 'theme value 0 is dark'
        Assert ((Invoke-Soft { Get-WizardGuiThemeFromValue 1 }) -eq 'Light' -and (Invoke-Soft { Get-WizardGuiThemeFromValue $null }) -eq 'Light' -and (Invoke-Soft { Get-WizardGuiThemeFromValue '' }) -eq 'Light' -and (Invoke-Soft { Get-WizardGuiThemeFromValue 'abc' }) -eq 'Light') 'theme value 1, no value, empty and unreadable text are light'
        Assert ((Invoke-Soft { Get-WizardGuiFrameDark -Theme 'Dark' -HighContrast $false }) -eq $true) 'dark theme: dark frame'
        Assert ((Invoke-Soft { Get-WizardGuiFrameDark -Theme 'Light' -HighContrast $false }) -eq $false) 'light theme: light frame'
        Assert ((Invoke-Soft { Get-WizardGuiFrameDark -Theme 'Dark' -HighContrast $true }) -eq $false) 'high contrast: light frame whatever the theme'

        Set-TestFunction 'Write-WizardGuiLog' { param([string]$Message) $script:LogLines.Add($Message) }
        Set-TestFunction 'Invoke-WizardGuiSetDarkFrame' { param([IntPtr]$Handle, [bool]$Dark) $script:FrameCalls.Add([pscustomobject]@{ Handle = $Handle; Dark = $Dark }); return $true }
        $script:GuiNative = $true

        # the frame is asked for as soon as the window has a handle (SourceInitialized), before it is shown
        foreach ($theme in 'Dark', 'Light') {
            $script:FrameCalls.Clear()
            $context = New-WizardGuiWindow -Culture 'en' -Theme $theme
            $handle = ([System.Windows.Interop.WindowInteropHelper](New-Object System.Windows.Interop.WindowInteropHelper($context.Window))).EnsureHandle()
            Assert ($handle -ne [IntPtr]::Zero -and $script:FrameCalls.Count -ge 1 -and $script:FrameCalls[$script:FrameCalls.Count - 1].Dark -eq ($theme -eq 'Dark') -and $script:FrameCalls[$script:FrameCalls.Count - 1].Handle -eq $handle) "title bar: the window asks for the $theme frame when its handle exists"
            $context.Window.Close()
        }

        # change of Windows while the window is open: surface and title bar follow, no change = no work
        $script:FrameCalls.Clear()
        $context = New-WizardGuiWindow -Culture 'en' -Theme 'Light'
        $handle = ([System.Windows.Interop.WindowInteropHelper](New-Object System.Windows.Interop.WindowInteropHelper($context.Window))).EnsureHandle()
        $script:FrameCalls.Clear()
        $script:LogLines.Clear()
        Assert ((Invoke-Soft { Update-WizardGuiTheme }) -eq $false -and $script:FrameCalls.Count -eq 0) 'no change of Windows: nothing is repainted and the frame is not asked for again'
        Set-TestFunction 'Get-WizardGuiTheme' { 'Dark' }
        $changed = Invoke-Soft { Update-WizardGuiTheme }
        Assert ($changed -eq $true -and $context.Theme -eq 'Dark') 'Windows switches to dark while the window is open: the change is taken over'
        Assert ($context.Window.Resources['WindowBg'].Color.ToString() -eq '#FF1A1A1F') 'dark: the surface of the window is dark at once'
        Assert ($script:FrameCalls.Count -eq 1 -and $script:FrameCalls[0].Dark -eq $true -and $script:FrameCalls[0].Handle -eq $handle) 'dark: the title bar is switched to the dark frame'
        Assert ((Invoke-Soft { Update-WizardGuiTheme }) -eq $false -and $script:FrameCalls.Count -eq 1) 'the same value again: no second repaint'
        Set-TestFunction 'Get-WizardGuiTheme' { 'Light' }
        $changed = Invoke-Soft { Update-WizardGuiTheme }
        Assert ($changed -eq $true -and $context.Theme -eq 'Light' -and $script:FrameCalls.Count -eq 2 -and $script:FrameCalls[1].Dark -eq $false) 'Windows switches back to light: surface and title bar follow'
        Assert ($context.Window.Resources['WindowBg'].Color.ToString() -ne '#FF1A1A1F') 'light: the surface is not dark any more'
        # high contrast turned on while the window is open
        Set-TestFunction 'Get-WizardGuiTheme' { 'Dark' }
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $true }
        $changed = Invoke-Soft { Update-WizardGuiTheme }
        Assert ($changed -eq $true -and $context.AppliedAccent.HighContrast -eq $true -and $script:FrameCalls[$script:FrameCalls.Count - 1].Dark -eq $false) 'high contrast turned on while the window is open: system colors and the light frame'
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $false }
        $null = Invoke-Soft { Update-WizardGuiTheme }
        Assert ($context.AppliedAccent.HighContrast -eq $false -and $script:FrameCalls[$script:FrameCalls.Count - 1].Dark -eq $true) 'high contrast turned off again: the theme of Windows is back'

        # fallback: a refused or failing call must neither stop the window nor the repaint, and says why in one log line
        $script:FrameCalls.Clear(); $script:LogLines.Clear()
        Set-TestFunction 'Invoke-WizardGuiSetDarkFrame' { param([IntPtr]$Handle, [bool]$Dark) throw 'native call failed' }
        Set-TestFunction 'Get-WizardGuiTheme' { 'Light' }
        $thrown = $false
        try { $null = Update-WizardGuiTheme } catch { $thrown = $true }
        Assert (-not $thrown -and $context.Theme -eq 'Light') 'a failing native call does not stop the window and the theme is still taken over'
        Assert (@($script:LogLines | Where-Object { $_ -match '(?i)title bar' }).Count -eq 1) 'a failing native call leaves one log line about the title bar'
        $script:LogLines.Clear()
        Set-TestFunction 'Invoke-WizardGuiSetDarkFrame' { param([IntPtr]$Handle, [bool]$Dark) return $false }
        Set-TestFunction 'Get-WizardGuiTheme' { 'Dark' }
        $thrown = $false
        try { $null = Update-WizardGuiTheme } catch { $thrown = $true }
        Assert (-not $thrown -and @($script:LogLines | Where-Object { $_ -match '(?i)title bar' }).Count -eq 1) 'Windows refusing the value: no error, one log line'
        $script:LogLines.Clear(); $script:FrameCalls.Clear()
        Set-TestFunction 'Invoke-WizardGuiSetDarkFrame' { param([IntPtr]$Handle, [bool]$Dark) $script:FrameCalls.Add([pscustomobject]@{ Handle = $Handle; Dark = $Dark }); return $true }
        $script:GuiNative = $false
        Set-TestFunction 'Get-WizardGuiTheme' { 'Light' }
        $thrown = $false
        try { $null = Update-WizardGuiTheme } catch { $thrown = $true }
        Assert (-not $thrown -and $script:FrameCalls.Count -eq 0 -and $context.Theme -eq 'Light') 'without the native library the title bar stays as it is, the surface still follows, no error'
        $result = Invoke-Soft { Set-WizardGuiTitleBar -Window $context.Window -Theme 'Dark' -HighContrast $false }
        Assert ($null -ne $result -and $result.Applied -eq $false) 'without the native library Set-WizardGuiTitleBar reports that nothing was applied'
        $script:GuiNative = $true
        $context.Window.Close()
        Restore-TestFunctions
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $false }
        Set-TestFunction 'Write-WizardGuiLog' { param([string]$Message) $script:LogLines.Add($Message) }

        # loader: the library is taken from Bin (repository) or Native (payload) after a check against the list, only in PowerShell 7
        $loader = Join-Path $work 'loader'
        $loaderTools = Join-Path $loader 'tools'
        $loaderBin = Join-Path $loader 'SelfX Service\Bin'
        New-Item -ItemType Directory -Path $loaderTools, (Join-Path $loaderBin 'Native') -Force | Out-Null
        $standIn = Join-Path $loaderBin 'Native\SelfXNative.dll'
        [IO.File]::WriteAllBytes($standIn, [byte[]](1..64))
        $standInHash = (Get-FileHash -LiteralPath $standIn -Algorithm SHA256).Hash
        function Write-LoaderList {
            param([hashtable]$Binaries, $Version = 3, [string]$Section = 'Binaries', [string]$Folder = $loaderBin, [string]$Name = 'SelfX.Binaries.json')
            $data = [ordered]@{ ManifestVersion = $Version }
            if ($Section) { $data[$Section] = $Binaries }
            [IO.File]::WriteAllText((Join-Path $Folder $Name), ($data | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
        }
        $script:GuiNative = $false
        $script:LogLines.Clear()
        Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder (Join-Path $work 'no-such-package\tools') -Edition 'Core' }) -eq $false -and $script:LogLines.Count -ge 1) 'loader: no Bin folder next to tools is refused with a log line'
        Write-LoaderList @{ 'Native/SelfXNative.dll' = $standInHash }
        $script:LogLines.Clear()
        Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $loaderTools -Edition 'Desktop' }) -eq $false -and @($script:LogLines | Where-Object { $_ -match 'PowerShell 7' }).Count -eq 1 -and $script:GuiNative -eq $false) 'loader: Windows PowerShell 5.1 cannot load the library (net10.0): false and one log line'
        if ($PSVersionTable.PSEdition -eq 'Core') {
            Write-LoaderList @{ 'Native/SelfXNative.dll' = ('0' * 64) }
            $script:LogLines.Clear()
            Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $loaderTools }) -eq $false -and @($script:LogLines | Where-Object { $_ -match 'does not match' }).Count -eq 1) 'loader: a file that does not match the list is not loaded'
            Write-LoaderList @{ 'Other/Thing.dll' = $standInHash }
            $script:LogLines.Clear()
            Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $loaderTools }) -eq $false -and $script:LogLines.Count -eq 1) 'loader: a list without SelfXNative.dll is refused'
            [IO.File]::WriteAllText((Join-Path $loaderBin 'SelfX.Binaries.json'), '{ not json')
            $script:LogLines.Clear()
            Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $loaderTools }) -eq $false -and $script:LogLines.Count -eq 1) 'loader: a list that is not JSON is refused'
            Write-LoaderList @{ 'Native/SelfXNative.dll' = $standInHash }
            $script:LogLines.Clear()
            Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $loaderTools }) -eq $false -and $script:LogLines.Count -eq 1 -and $null -eq ('SelfX.SelfXNative' -as [type])) 'loader: a listed file that is no assembly gives false, one log line, no type'
            $removed = $true
            try { Remove-Item -LiteralPath $standIn -Force -ErrorAction Stop } catch { $removed = $false }
            Assert $removed 'loader: after a refusal no handle stays open on the file'

            # B-8 review: the wizard uses the check of the window (SelfXNative.ps1). Every refusal: false, exactly one log line with the reason, no
            # type SelfX.SelfXNative, no open handle on the file.
            function Assert-LoaderRefused {
                param([string]$Tools, [string]$Pattern, [string]$Message)
                $script:LogLines.Clear()
                $result = Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $Tools }
                $line = $(if ($script:LogLines.Count -eq 1) { $script:LogLines[0] } else { '' })
                Assert ($result -eq $false -and $script:LogLines.Count -eq 1 -and $line -match $Pattern -and $script:GuiNative -eq $false -and $null -eq ('SelfX.SelfXNative' -as [type]) -and $null -eq $script:SelfXNativeHandle) "loader: $Message (false, one log line with '$Pattern', no type, no handle; log: $($script:LogLines -join ' | '))"
            }
            function Remove-LoaderItem {
                param([string]$Path)
                $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
                if ($null -eq $item) { return }
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $item.Delete() } else { Remove-Item -LiteralPath $Path -Recurse -Force }
            }
            function Reset-LoaderBin {
                Remove-LoaderItem $loaderBin
                New-Item -ItemType Directory -Path (Join-Path $loaderBin 'Native') -Force | Out-Null
                [IO.File]::WriteAllBytes($standIn, [byte[]](1..64))
                Write-LoaderList @{ 'Native/SelfXNative.dll' = $standInHash }
            }
            # a) only SelfXNative.dll in the folder Native
            Reset-LoaderBin; [IO.File]::WriteAllBytes((Join-Path $loaderBin 'Native\other.dll'), [byte[]](1))
            Assert-LoaderRefused $loaderTools 'other\.dll is not expected' 'a foreign file in Native is refused'
            Reset-LoaderBin; New-Item -ItemType Directory -Path (Join-Path $loaderBin 'Native\sub') | Out-Null
            Assert-LoaderRefused $loaderTools 'sub is a folder' 'a sub folder in Native is refused'
            # d) the list itself
            Reset-LoaderBin; [IO.File]::WriteAllText((Join-Path $loaderBin 'SelfX.Binaries.json'), ('{"ManifestVersion":3,"Binaries":{"x":"' + ('A' * 1100000) + '"}}'))
            Assert-LoaderRefused $loaderTools 'too large' 'a list larger than 1 MB is refused'
            Reset-LoaderBin; Write-LoaderList @{ 'Native/SelfXNative.dll' = $standInHash } 1
            Assert-LoaderRefused $loaderTools 'unknown format' 'a list with the wrong ManifestVersion is refused'
            Reset-LoaderBin; Write-LoaderList @{} 3 ''
            Assert-LoaderRefused $loaderTools 'unknown format' 'a list without the section Binaries is refused'
            # b) junctions (no administrator rights needed)
            Reset-LoaderBin
            $nativeReal = Join-Path $loader 'native-real'
            Remove-LoaderItem $nativeReal; New-Item -ItemType Directory -Path $nativeReal | Out-Null
            Copy-Item -LiteralPath $standIn -Destination $nativeReal
            Remove-Item -LiteralPath (Join-Path $loaderBin 'Native') -Recurse -Force
            New-Item -ItemType Junction -Path (Join-Path $loaderBin 'Native') -Target $nativeReal | Out-Null
            Assert-LoaderRefused $loaderTools 'folder Native is a link' 'the folder Native as a junction is refused'
            Reset-LoaderBin
            $binReal = Join-Path $loader 'bin-real'
            Remove-LoaderItem $binReal
            Copy-Item -LiteralPath $loaderBin -Destination $binReal -Recurse
            Remove-LoaderItem $loaderBin
            New-Item -ItemType Junction -Path $loaderBin -Target $binReal | Out-Null
            Assert-LoaderRefused $loaderTools 'Bin is a link' 'the folder Bin as a junction is refused'
            # c) symbolic links of the list and the DLL: only where this account may create them (developer mode or administrator)
            Reset-LoaderBin
            $linkTarget = Join-Path $loader 'link-target'
            Remove-LoaderItem $linkTarget; New-Item -ItemType Directory -Path $linkTarget | Out-Null
            $symlinkOk = $true
            try { New-Item -ItemType SymbolicLink -Path (Join-Path $linkTarget 'probe.txt') -Target $standIn -ErrorAction Stop | Out-Null } catch { $symlinkOk = $false }
            if ($symlinkOk) {
                Move-Item -LiteralPath (Join-Path $loaderBin 'SelfX.Binaries.json') -Destination (Join-Path $linkTarget 'SelfX.Binaries.json')
                New-Item -ItemType SymbolicLink -Path (Join-Path $loaderBin 'SelfX.Binaries.json') -Target (Join-Path $linkTarget 'SelfX.Binaries.json') | Out-Null
                Assert-LoaderRefused $loaderTools 'SelfX\.Binaries\.json is a link' 'the list as a symbolic link is refused'
                Reset-LoaderBin
                Move-Item -LiteralPath $standIn -Destination (Join-Path $linkTarget 'SelfXNative.dll')
                New-Item -ItemType SymbolicLink -Path $standIn -Target (Join-Path $linkTarget 'SelfXNative.dll') | Out-Null
                Assert-LoaderRefused $loaderTools 'SelfXNative\.dll is a link' 'the DLL as a symbolic link is refused'
            }
            else { Write-Host '  skipped: list and DLL as symbolic links (this account may not create symbolic links: developer mode is off and the test is not elevated)' }
            Reset-LoaderBin
            # e) payload archive: tools next to App with SelfX.Code.json (ManifestVersion 1, section Files)
            $payload = Join-Path $work 'payload'
            $payloadTools = Join-Path $payload 'tools'
            $payloadApp = Join-Path $payload 'App'
            New-Item -ItemType Directory -Path $payloadTools, (Join-Path $payloadApp 'Native') -Force | Out-Null
            $payloadDll = Join-Path $payloadApp 'Native\SelfXNative.dll'
            [IO.File]::WriteAllBytes($payloadDll, [byte[]](1..64))
            $payloadHash = (Get-FileHash -LiteralPath $payloadDll -Algorithm SHA256).Hash
            Write-LoaderList @{ 'Native/SelfXNative.dll' = ('0' * 64) } 1 'Files' $payloadApp 'SelfX.Code.json'
            Assert-LoaderRefused $payloadTools 'does not match' 'payload: a file that does not match SelfX.Code.json is refused'
            Write-LoaderList @{ 'Native/SelfXNative.dll' = $payloadHash } 3 'Binaries' $payloadApp 'SelfX.Code.json'
            Assert-LoaderRefused $payloadTools 'unknown format' 'payload: SelfX.Code.json in the format of SelfX.Binaries.json is refused'
            Write-LoaderList @{ 'Native/SelfXNative.dll' = $payloadHash } 1 'Files' $payloadApp 'SelfX.Code.json'
            Assert-LoaderRefused $payloadTools 'Exception' 'payload: a matching file that is no assembly is refused'
            $appReal = Join-Path $work 'app-real'
            Copy-Item -LiteralPath $payloadApp -Destination $appReal -Recurse
            Remove-Item -LiteralPath $payloadApp -Recurse -Force
            New-Item -ItemType Junction -Path $payloadApp -Target $appReal | Out-Null
            Assert-LoaderRefused $payloadTools 'App is a link' 'payload: the folder App as a junction is refused'
            Remove-LoaderItem $payloadApp

            $built = Join-Path $RepositoryRoot 'SelfX Service\Bin\Native\SelfXNative.dll'
            if ((Test-Path -LiteralPath $built -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Bin\SelfX.Binaries.json') -PathType Leaf)) {
                $script:LogLines.Clear()
                Assert ((Invoke-Soft { Initialize-WizardGuiNative -ToolsFolder $ScriptFolder }) -eq $true -and $script:GuiNative -eq $true -and $null -ne ('SelfX.SelfXNative' -as [type])) 'loader: the built library of Bin is checked against SelfX.Binaries.json and loaded'
                $probe = New-WizardGuiWindow -Culture 'en' -Theme 'Dark'
                $probeHandle = (New-Object System.Windows.Interop.WindowInteropHelper($probe.Window)).EnsureHandle()
                $real = Invoke-Soft { Invoke-WizardGuiSetDarkFrame -Handle $probeHandle -Dark $true }
                Assert ($real -is [bool]) 'the real library answers true or false for a window of this process'
                $probe.Window.Close()
                # e) payload with the built library, in its own process (a loaded library cannot be unloaded from this one)
                $payloadBuilt = Join-Path $work 'payload-built'
                New-Item -ItemType Directory -Path (Join-Path $payloadBuilt 'tools'), (Join-Path $payloadBuilt 'App\Native') -Force | Out-Null
                Copy-Item -LiteralPath $built -Destination (Join-Path $payloadBuilt 'App\Native\SelfXNative.dll')
                Write-LoaderList @{ 'Native/SelfXNative.dll' = (Get-FileHash -LiteralPath (Join-Path $payloadBuilt 'App\Native\SelfXNative.dll') -Algorithm SHA256).Hash } 1 'Files' (Join-Path $payloadBuilt 'App') 'SelfX.Code.json'
                $child = Join-Path $work 'payload-child.ps1'
                [IO.File]::WriteAllText($child, @(
                        'param([string]$Wizard, [string]$Tools)'
                        '. $Wizard'
                        '$loaded = Initialize-WizardGuiNative -ToolsFolder $Tools'
                        '$window = New-Object System.Windows.Window'
                        '$handle = (New-Object System.Windows.Interop.WindowInteropHelper($window)).EnsureHandle()'
                        '$answer = [SelfX.SelfXNative]::SetDarkFrame($handle, $true)'
                        '$window.Close()'
                        '"RESULT=$loaded;$($answer -is [bool])"') -join "`n")
                $childOut = @(& $hostExe -NoProfile -STA -ExecutionPolicy Bypass -File $child -Wizard (Join-Path $WizardFolder 'SelfXWizardGui.ps1') -Tools (Join-Path $payloadBuilt 'tools') 2>&1 | ForEach-Object { "$_" })
                Assert ($childOut -contains 'RESULT=True;True') "loader: payload with the built library: App\SelfX.Code.json is used, the library is loaded and SetDarkFrame answers with a bool (output: $($childOut -join ' | '))"
            }
            else {
                Write-Host '  skipped: loader with the built library (SelfX Service\Bin is not built on this machine)'
                Write-Host '  skipped: payload with the built library (SelfX Service\Bin is not built on this machine)'
            }
        }
        else { Write-Host '  skipped: loader negative cases for PowerShell 7 (this is Windows PowerShell)' }
    }
    finally {
        Restore-TestFunctions
        Set-Item -Path Function:\Get-WizardGuiHighContrast -Value { $false }
        $script:GuiNative = $false
    }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:Failed -gt 0) { Write-Host "$($script:Failed) test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All tests passed.' -ForegroundColor Green
exit 0
