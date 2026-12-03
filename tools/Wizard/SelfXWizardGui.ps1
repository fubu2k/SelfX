<#<#
.SYNOPSIS
    Window of the SelfX package wizard: the same questions as tools\New-SelfXPackage.ps1 on pages, then one click builds the Intune package.

.DESCRIPTION
    Start: tools\Start-SelfXPackageWizard.cmd (PowerShell 7 from its folder under %ProgramFiles% when it is installed, else Windows PowerShell 5.1; -STA).
    Pages: language, basics, support, branding, ticket, network targets, further settings, signature, summary (with the build settings), build (progress
    list) and result (files and the instructions for Intune as steps with copy buttons).

    Signature: the certificate comes from the stores (Get-SelfXSigningCertificate lists only certificates with a private key, the key usage
    Code Signing and a valid period) or from a PFX file. The password of a PFX file is read from the password box as a SecureString only
    (PasswordBox.SecurePassword; the property Password is never read), used once to open the file and disposed; the box is emptied. It never
    reaches the state, the answers, a text, a log or the window title. The certificate lives in memory and is disposed when the window closes.

    The window only shows and collects: every value is checked with the functions of SelfXWizard.ps1 (ConvertTo-WizardValue,
    Get-WizardAssignmentProblems, Read-WizardLogo) as soon as it is typed, the error is shown at the field. The answers are the same object the
    console builds from an answer file (Test-WizardAnswerSet), and the build is Invoke-SelfXWizardBuild in a background runspace, so the
    window stays usable and the build can be cancelled (until the result is written). Answers can be loaded from and saved to
    selfx-answers-<version>.json (Save-WizardAnswers; never a password or a key; any *.json file can be loaded). Texts come from Wizard.<culture>.xml only.

    Look: the shared styles are read from Sources\Self_X.ps1 (the here-string $Global:SelfX_StylesXaml, parsed, not run) and the colors
    from Sources\Branding.ps1 (New-SelfXThemeColors), both from the package around this folder tools (payload: App, repository:
    "SelfX Service\Sources"). Light or dark follows Windows, also while the window is open (a timer reads the app mode and the high contrast
    setting every 2 seconds). A valid company color is shown at once.

    Title bar (B14): in the dark mode the title bar of Windows is dark as well (DWMWA_USE_IMMERSIVE_DARK_MODE). The call is SetDarkFrame of
    SelfXNative.dll, the library the SelfX window uses, loaded with the check of the window (Import-SelfXNative of Sources\SelfXNative.ps1,
    dot-sourced from the same folder as Branding.ps1) against Bin\SelfX.Binaries.json (repository) or App\SelfX.Code.json (payload). The library
    is built for .NET 10, so it loads only in PowerShell 7; in Windows PowerShell 5.1, without a built Bin or after a failed check the title bar
    keeps the colors of Windows, the window works as before and one line says why (console).

    The file only defines functions when it is dot-sourced (tools\Test-SelfXWizardGui.ps1 does this); run as a script it opens the window.

.NOTES
    Name    : SelfXWizardGui.ps1
    Package : tools
    Context : Build machine (administrator of the package, own user account; not installed, not shipped to devices)
    Version : 1.25.0
    Works in Windows PowerShell 5.1 and PowerShell 7 on Windows (WPF, single-threaded apartment). Sends nothing, starts no process
    except the Windows Explorer for the result folder (on request) and what Invoke-SelfXPackageBuild starts (IntuneWinAppUtil.exe and the
    rule scripts).

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-11-27  fubu2k               Initial version
    1.1.0    2026-11-27  fubu2k               Page Signature: no certificate (trust mode Hash), certificate from the store (suitable ones only) or a
                                              PFX file (password box, SecureString only, emptied after opening), time stamp service (required unless
                                              switched off), additional signers for a change of the certificate, revocation list addresses with
                                              warnings; result page with the instructions as steps and copy buttons
    1.2.0    2026-11-27  fubu2k               Summary page: choice of the package (full, full with separate configuration, configuration package)
    1.3.0    2026-11-27  fubu2k               Page Network targets (between ticket and further settings): switches for the measurement, the delivered
                                              Microsoft targets and host names in the report, list of own targets (label, host, port, group, kind)
    1.4.0    2026-11-27  fubu2k               Page Basics: question EnvironmentMode (Where does SelfX run?)
    1.5.0    2026-11-28  fubu2k               Page Basics: question TerminalServerHealth (device status on a terminal server)
    1.6.0    2026-11-28  fubu2k               Page Basics: question TargetOS (Windows 11 or Windows Server) instead of EnvironmentMode; result page:
                                              title of the instructions for a server package (installation without Intune)
    1.7.0    2026-11-28  fubu2k               Page Support: question TerminalServerSupportMail (only for Windows Server)
    1.8.0    2026-11-28  fubu2k               Windows Server: no field for IntuneWinAppUtil.exe on the page Summary, no step 'pack' in the progress list,
                                              no .intunewin file on the result page
    1.9.0    2026-11-28  fubu2k               Page More settings: question DisturbWarning (hint before disruptive actions)
    1.10.0   2026-11-28  fubu2k               Page Signature: time stamp service at most 300 characters, saved in and loaded from selfx-answers.json
                                              (build setting TimestampServer); the switch "without time stamp" is passed to the build as -NoTimestamp
    1.11.0   2026-11-28  fubu2k               Page More settings: questions HealthRemediation (Intune Remediations, not for Windows Server) and
                                              HealthInventory (inventory file); result page lists the files of the monitoring
    1.12.0   2026-11-28  fubu2k               Page Basics: question GreetingName (greeting with the first name)
    1.13.0   2026-11-28  fubu2k               Page Basics: questions ProviderName and ProviderUrl (publisher); units: optional fields UnitPhone and UnitHours
    1.14.0   2026-11-29  fubu2k               Page AI help (On-Premises): checks of the answers together; the error of the notice is shown at the notice field
    1.15.0   2026-11-29  fubu2k               Page AI help (On-Premises) removed with the on-premises AI interface
    1.16.0   2026-11-29  fubu2k               Page Basics: question GreetingName removed (neutral greeting); an answer file with GreetingName is still
                                              loaded (Remove-WizardRetiredAnswers)
    1.17.0   2026-11-30  fubu2k               Page Basics: question TerminalServerRemoteHelp (remote help on a terminal server)
    1.18.0   2026-11-30  fubu2k               Page Branding: question UiAccent (color variant Pink or Blue) next to the optional company color; the window takes its
                                              color like SelfX (company color, else the variant from SelfX_Styles.xaml); the preview shows the status icon and a
                                              note; every page intro names the purpose and the recommendation; foldable explanations of technical terms
                                              (New-WizardGuiFoldout, styles HelpToggle and HelpPanel; also a numbered list of texts for later use)
    1.19.0   2026-11-30  fubu2k               High contrast: the window takes the system colors (New-SelfXHighContrastColors) and ignores company color and variant;
                                              note and icon preview for it; note when SelfX_Styles.xaml is not usable; the state of the preview is an object;
                                              the toggle of a foldout has a help text (what it switches)
    1.20.0   2026-11-30  fubu2k               Step 26e: an explanation under the recommendation of every field (New-WizardGuiFoldout -HelpFor: four named parts and the facts
                                              of the metadata), F1 in a field opens and closes it, the switch "Show all explanations" in the page header (this
                                              session only), automation id Help_<question id>
    1.21.0   2026-12-01  fubu2k               Step 26e correction: headings and texts of an explanation go through Format-WizardHelpText
    1.22.0   2026-12-01  fubu2k               Step 26e-2: the four explanation texts of the build and signature fields are part of Get-WizardGuiTextIds
    1.22.1   2026-12-01  fubu2k               Preview of the branding page: when one color of the palette is missing (not the whole palette), the note says that the colors are not available instead of the normal note over an empty color area
    1.22.2   2026-12-01  fubu2k               No retired answers any more: GreetingName in an answer file is an unknown answer
    1.23.0   2026-12-01  fubu2k               Ticket page: list of assignments (kind, value, category, support mail, Cc, phone, hours) instead of units; the
                                              questions HybridJoin, UseGroupTags and UseDeviceClass are gone; every assignment is checked as a whole
                                              (Get-WizardAssignmentProblems, error at the field), the same assignment twice and more than 200 are errors;
                                              answer files with Assignments (Units and the retired questions are refused); focus after removing an
                                              assignment; copy buttons of the guide may carry an argument (group rule per script)
    1.23.0   2026-12-01  fubu2k               Assignments as the console takes them: an entry of an answer file without Kind, Value or Mail is refused, the
                                              kind is normalized (grouptag, ou) in ConvertFrom-WizardGuiUnit; script name collisions and support hours with
                                              direction marks are errors at the field; the rows go into the answers only with TicketEnabled and MultiOrg
    1.23.1   2026-12-02  fubu2k               B7: the window stops with a plain message when Windows PowerShell took its core modules from a PowerShell 7 module
                                              path (Assert-WizardCoreModules, before the window is built)
    1.23.2   2026-12-02  fubu2k               B-7: the package kind and the target list show the texts of the choices; the hint under a switch keeps room for the
                                              focus frame; the red page hint disappears when the cause is corrected; three copy buttons with their own names
    1.23.3   2026-12-02  fubu2k               B-7 review: the red page hint keeps its kind (PageMessageKind) and follows a change of the language
    1.23.4   2026-12-02  fubu2k               B4: the sample button of the accent color has a name (preview)
    1.24.0   2026-12-02  fubu2k               B14: dark title bar (SetDarkFrame of SelfXNative.dll after a check against the list of the programs, PowerShell 7 only)
                                              and a change of the app mode or the high contrast setting of Windows is taken over while the window is open
                                              (Get-WizardGuiThemeFromValue, Initialize-WizardGuiNative, Set-WizardGuiTitleBar, Update-WizardGuiTheme)
    1.24.1   2026-12-02  fubu2k               B-8 review: Initialize-WizardGuiNative uses the check of the window (Import-SelfXNative of SelfXNative.ps1,
                                              -List Binaries or Code) instead of an own check and refuses a linked folder Bin or App; a plain console
                                              line in Windows PowerShell 5.1
    1.24.2   2026-12-03  fubu2k               B-9b: console fallback of the error message uses the color table (Error) and the prefix error.prefix
    1.24.3   2026-12-03  fubu2k               B-9b review: history of 1.24.1 together again; console fallback through Write-WizardError, a plain line
                                              without the functions of the wizard
    1.24.4   2026-12-03  fubu2k               B54: questions HealthIme, HealthDefender and HealthBitLocker on the page "more" after HealthInventory
    1.25.0   2026-12-03  fubu2k               W1: the question of a switch is a text block that wraps (the switch takes the width of the column, the name for
                                              screen readers stays the whole question, a change of the language sets the same block); the answer file is
                                              selfx-answers-<version>.json on the result page and in the save dialog (Get-WizardGuiAnswersFileName)
#>

$ErrorActionPreference = 'Stop'
$script:GuiFolder = $(if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path })
$script:GuiToolsFolder = Split-Path -Parent $script:GuiFolder
$script:GuiIsDotSourced = ($MyInvocation.InvocationName -eq '.')
# Questions, validation, texts and Invoke-SelfXWizardBuild. The file only defines functions.
. (Join-Path $script:GuiFolder 'SelfXWizard.ps1')

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml

# ---------------------------------------------------------------- package around tools (styles, colors, languages of SelfX)

# The folder with Self_X.ps1 and Branding.ps1: App of the unpacked payload archive or "SelfX Service\Sources" of the repository.
function Get-WizardGuiCodeFolder {
    param([Parameter(Mandatory = $true)][string]$ToolsFolder)
    $root = Split-Path -Parent $ToolsFolder
    foreach ($candidate in @((Join-Path $root 'App'), (Join-Path $root 'SelfX Service\Sources'))) {
        if ((Test-Path -LiteralPath (Join-Path $candidate 'Self_X.ps1') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $candidate 'Branding.ps1') -PathType Leaf)) { return $candidate }
    }
    throw 'Self_X.ps1 and Branding.ps1 were not found next to the folder tools (App of the payload or "SelfX Service\Sources" of the repository).'
}

# The shared styles of the SelfX window: the constant text of $Global:SelfX_StylesXaml in Self_X.ps1. The file is parsed, never run; the value
# must be a plain single-quoted string (no expression), otherwise this is an error.
function Get-WizardGuiSharedStyles {
    param([Parameter(Mandatory = $true)][string]$SelfXScript)
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($SelfXScript, [ref]$tokens, [ref]$errors)
    if (@($errors).Count -gt 0) { throw 'Self_X.ps1 cannot be parsed; the shared styles are not available.' }
    $found = @($ast.FindAll({
                param($node)
                $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                $node.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
                $node.Left.VariablePath.UserPath -eq 'Global:SelfX_StylesXaml'
            }, $true))
    if ($found.Count -ne 1) { throw 'Self_X.ps1 must assign $Global:SelfX_StylesXaml exactly once.' }
    $right = $found[0].Right
    if ($right -is [System.Management.Automation.Language.CommandExpressionAst]) { $right = $right.Expression }
    if ($right -isnot [System.Management.Automation.Language.StringConstantExpressionAst]) { throw '$Global:SelfX_StylesXaml in Self_X.ps1 is not a constant text.' }
    return $right.Value
}

# Culture names of the SelfX language files (Languages\<culture>.xml) for the list of the question ToolLanguage.
function Get-WizardGuiToolCultures {
    param([Parameter(Mandatory = $true)][string]$CodeFolder)
    $folder = Join-Path $CodeFolder 'Languages'
    $names = @()
    if (Test-Path -LiteralPath $folder -PathType Container) {
        $names = @(Get-ChildItem -LiteralPath $folder -Filter '*.xml' -File | ForEach-Object { $_.BaseName } | Where-Object { $_ -match '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$' } | Sort-Object)
    }
    return , (@('Auto') + $names)
}

$script:GuiCodeFolder = Get-WizardGuiCodeFolder -ToolsFolder $script:GuiToolsFolder
# Colors of the themes (New-SelfXThemeColors, Set-SelfXThemeResources). The file only defines functions and two tables.
. (Join-Path $script:GuiCodeFolder 'Branding.ps1')
# The check of SelfXNative.dll of the SelfX window (Import-SelfXNative), from the same folder. The file only defines functions and a table; it
# reads nothing when it is loaded. Without it the title bar keeps the colors of Windows (Initialize-WizardGuiNative says why).
$script:GuiNativeScript = Join-Path $script:GuiCodeFolder 'SelfXNative.ps1'
if (Test-Path -LiteralPath $script:GuiNativeScript -PathType Leaf) { . $script:GuiNativeScript }

# ---------------------------------------------------------------- pages and questions

# Page ids in order and the questions of SelfXWizard.ps1 on each page. Every question of Get-WizardQuestions is on exactly one page
# (Test-SelfXWizardGui.ps1 checks this). The page 'summary' has the build settings, which are not answers (same as the console).
$script:WizardGuiPages = @(
    [pscustomobject]@{ Id = 'language'; Questions = @('ToolLanguage', 'ShowLanguageSetting') },
    [pscustomobject]@{ Id = 'basics'; Questions = @('OrgName', 'ToolName', 'TargetOS', 'TerminalServerHealth', 'TerminalServerRemoteHelp', 'ProviderName', 'ProviderUrl') },
    [pscustomobject]@{ Id = 'support'; Questions = @('SupportMail', 'TerminalServerSupportMail', 'SupportPhone', 'SupportHours', 'SupportWebsite', 'SupportTeams') },
    [pscustomobject]@{ Id = 'branding'; Questions = @('LogoPath', 'UiAccent', 'AccentColor') },
    [pscustomobject]@{ Id = 'ticket'; Questions = @('TicketEnabled', 'TicketMail', 'TicketSubjectTag', 'MultiOrg') },
    [pscustomobject]@{ Id = 'network'; Questions = @('NetworkEnabled', 'NetworkMicrosoft', 'NetworkHostNames') },
    [pscustomobject]@{ Id = 'more'; Questions = @('CopilotEnabled', 'CopilotAudience', 'CopilotClearClipboard', 'WikiEnabled', 'WikiUrl', 'WikiName', 'TrayIcon', 'DisturbWarning', 'HealthRemediation', 'HealthInventory', 'HealthIme', 'HealthDefender', 'HealthBitLocker', 'ShortcutDesktop', 'ShortcutStartMenu', 'Expert', 'LogRetention', 'FileCheck', 'Privileges', 'AppLockerRules', 'WdacBasePolicyId') },
    [pscustomobject]@{ Id = 'signing'; Questions = @() },
    [pscustomobject]@{ Id = 'summary'; Questions = @() },
    [pscustomobject]@{ Id = 'build'; Questions = @() },
    [pscustomobject]@{ Id = 'result'; Questions = @() }
)

# The build settings of the page summary. Payload and ConfigureOnly have texts of the window; Output and Tool use the texts of the console.
$script:WizardGuiBuildQuestions = @(
    # File = 'BuildOnly' (step 26e): the build settings and the signature only count while the package is built.
    @{ Id = 'Payload'; Kind = 'text'; Max = 260; Required = $true; Browse = 'folder'; File = 'BuildOnly'; Settings = @() },
    @{ Id = 'Output'; Kind = 'text'; Max = 260; Required = $true; Browse = 'folder'; File = 'BuildOnly'; Settings = @() },
    @{ Id = 'ConfigureOnly'; Kind = 'bool'; File = 'BuildOnly'; Settings = @() },
    @{ Id = 'PackageKind'; Kind = 'choice'; Choices = @('Full', 'FullSeparateConfig', 'ConfigOnly'); ChoiceTexts = $true; File = 'BuildOnly'; Settings = @() },
    # No tool for a package for Windows Server (it has no .intunewin file); $a are the answers so far.
    @{ Id = 'Tool'; Kind = 'text'; Max = 260; Required = $true; Browse = 'tool'; File = 'BuildOnly'; Settings = @(); When = { param($b, $a) -not $b.ConfigureOnly -and -not ($a -and $a.TargetOS -eq 'WindowsServer') } }
)

# The fields of the page signing (time stamp service, without time stamp, additional signers); the texts are <Id>.ask and <Id>.rec.
$script:WizardGuiSigningQuestions = @(
    @{ Id = 'Timestamp'; Kind = 'timestamp'; Max = 300; File = 'BuildOnly'; Settings = @() },
    @{ Id = 'NoTimestamp'; Kind = 'bool'; File = 'BuildOnly'; Settings = @() },
    @{ Id = 'Additional'; Kind = 'text'; Max = 500; File = 'BuildOnly'; Settings = @() }
)

# Foldable explanations of technical terms by page (New-WizardGuiFoldout): the texts are gui.term.<term>.title and gui.term.<term>.text.
$script:WizardGuiTerms = @{
    basics  = @('terminalserver')
    more    = @('detectionscript')
    signing = @('certificate', 'hash', 'timestamp')
}

# The index of a page by its id.
function Get-WizardGuiPageIndex {
    param([Parameter(Mandatory = $true)][string]$Id)
    for ($i = 0; $i -lt $script:WizardGuiPages.Count; $i++) { if ($script:WizardGuiPages[$i].Id -eq $Id) { return $i } }
    throw "Unknown page $Id."
}

# Step ids of Invoke-SelfXPackageBuild in the order of the progress list (sign and catalog only with a certificate).
function Get-WizardGuiBuildSteps {
    param([bool]$ConfigureOnly, [bool]$Signed, [string]$PackageKind = 'Full', [bool]$ServerPackage)
    if ($ConfigureOnly) { return , @('check', 'copy', 'config', 'guide', 'finish') }
    # A package for Windows Server is not packed (no .intunewin file).
    $steps = New-Object System.Collections.Generic.List[string]
    foreach ($step in @('check', 'copy', 'config', 'sign', 'catalog', 'pack', 'detection', 'rules', 'guide', 'finish')) {
        if ($step -in @('sign', 'catalog') -and -not $Signed) { continue }
        # The configuration package has no programs and so no code catalog.
        if ($step -eq 'catalog' -and $PackageKind -eq 'ConfigOnly') { continue }
        if ($step -eq 'pack' -and $ServerPackage) { continue }
        $steps.Add($step)
    }
    return , $steps.ToArray()
}

# Text ids of the window (labels of questions use <Id>.ask and <Id>.rec). Test-SelfXWizardGui.ps1 checks that de and en have all of them.
function Get-WizardGuiTextIds {
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($id in 'title', 'rec', 'required', 'gui.back', 'gui.next', 'gui.load', 'gui.save', 'gui.browse', 'gui.wizardLanguage.ask', 'gui.wizardLanguage.rec',
        'gui.preview', 'gui.logo.none', 'gui.logo.invalid', 'gui.accent.sample', 'gui.accent.link', 'gui.accent.icon', 'gui.accent.note.variant', 'gui.accent.note.company', 'gui.accent.note.contrast', 'gui.accent.note.fallback', 'gui.foldout.help', 'gui.units.title', 'gui.units.rec', 'gui.units.add', 'gui.units.remove',
        'gui.units.empty', 'gui.units.duplicate', 'gui.units.max', 'gui.units.collision', 'gui.unit.title', 'gui.unit.new', 'gui.unit.invalid', 'gui.targets.title', 'gui.targets.rec', 'gui.targets.add', 'gui.targets.remove', 'gui.targets.duplicate', 'gui.targets.max', 'gui.target.title', 'gui.target.new', 'gui.target.invalid', 'gui.summary.title', 'gui.summary.build', 'Payload.ask', 'Payload.rec', 'Payload.missing',
        'ConfigureOnly.ask', 'ConfigureOnly.rec', 'PackageKind.ask', 'PackageKind.rec', 'Output.ask', 'Output.rec', 'Tool.ask', 'Tool.rec', 'gui.build.start', 'gui.build.cancel', 'gui.build.running', 'gui.build.cancelling',
        'gui.build.cancelled', 'gui.build.failed', 'gui.build.done', 'gui.state.pending', 'gui.state.running', 'gui.state.done', 'gui.state.failed', 'gui.state.cancelled',
        'gui.result.text', 'gui.result.configured', 'gui.result.files', 'gui.result.open', 'gui.result.copy', 'gui.result.copied', 'gui.result.guide', 'gui.result.guide.server', 'gui.page.errors', 'gui.answers.loaded',
        'gui.answers.saved', 'gui.answers.invalid', 'gui.answers.unreadable', 'gui.answers.filter', 'gui.logo.filter', 'gui.tool.filter', 'gui.close.build', 'gui.finish',
        'gui.sign.none', 'gui.sign.store', 'gui.sign.file', 'gui.sign.none.info', 'gui.sign.store.rec', 'gui.sign.store.empty', 'gui.sign.store.none', 'gui.sign.refresh',
        'gui.sign.file.ask', 'gui.sign.file.rec', 'gui.sign.password.ask', 'gui.sign.password.rec', 'gui.sign.open', 'gui.sign.file.failed', 'gui.sign.file.notloaded',
        'gui.sign.file.loaded', 'gui.sign.pfx.filter', 'gui.sign.details', 'gui.sign.subject', 'gui.sign.issuer', 'gui.sign.valid', 'gui.sign.thumbprint', 'gui.sign.crl',
        'gui.crl.none', 'gui.crl.nohttp', 'gui.crl.internal', 'gui.kind.timestamp', 'gui.sign.additional.invalid', 'gui.sign.configureonly', 'gui.summary.sign.none',
        'gui.summary.sign', 'gui.summary.sign.notimestamp', 'gui.copy.name', 'gui.copy.package', 'gui.copy.install', 'gui.copy.uninstall', 'gui.copy.requirement',
        'gui.copy.detection', 'gui.copy.folder.rules', 'gui.copy.folder.monitoring', 'gui.copy.folder.routing', 'gui.copy.thumbprints', 'gui.copy.asr', 'gui.copy.packagefolder', 'gui.copy.rule', 'gui.result.copied.value') {
        $ids.Add($id)
    }
    foreach ($page in $script:WizardGuiPages) { $ids.Add("gui.page.$($page.Id)"); $ids.Add("gui.page.$($page.Id).intro") }
    # Step 26e: titles and headings of the explanations, the lines of the facts and the section titles doc.<key> (Wizard.<culture>.xml).
    foreach ($id in (Get-WizardHelpCommonIds -Questions @($script:WizardGuiBuildQuestions + $script:WizardGuiSigningQuestions))) { $ids.Add($id) }
    foreach ($question in @($script:WizardGuiBuildQuestions + $script:WizardGuiSigningQuestions)) { if ($question.ContainsKey('File')) { foreach ($id in (Get-WizardHelpTextIds -Id $question.Id)) { $ids.Add($id) } } }
    foreach ($pageTerms in $script:WizardGuiTerms.Values) { foreach ($term in $pageTerms) { $ids.Add("gui.term.$term.title"); $ids.Add("gui.term.$term.text") } }
    foreach ($kind in 'bool', 'text', 'mail', 'url', 'teams', 'guid', 'phone', 'color', 'culture', 'tag', 'category', 'int', 'choice') { $ids.Add("gui.kind.$kind") }
    foreach ($step in 'check', 'copy', 'config', 'sign', 'catalog', 'pack', 'detection', 'rules', 'guide', 'finish') { $ids.Add("step.$step") }
    return , $ids.ToArray()
}

# All questions the window shows, by id: the answers, the questions of an assignment and of a network target, and the build settings.
function Get-WizardGuiQuestionTable {
    $table = @{}
    foreach ($question in (Get-WizardQuestions)) { $table[$question.Id] = $question }
    foreach ($question in (Get-WizardAssignmentQuestions)) { $table[$question.Id] = $question }
    foreach ($question in (Get-WizardTargetQuestions)) { $table[$question.Id] = $question }
    foreach ($question in $script:WizardGuiBuildQuestions) { $table[$question.Id] = $question }
    foreach ($question in $script:WizardGuiSigningQuestions) { $table[$question.Id] = $question }
    return $table
}

# ---------------------------------------------------------------- state of the window (no WPF here: tested by Test-SelfXWizardGui.ps1)

# Raw = typed values by question id (a missing id means: the default, exactly as a missing answer in an answer file). Units = raw values of the
# assignments of the ticket routing (one hashtable per row, keys = the question ids Assignment*). Targets = raw values of the own network targets. Build = the build settings.
function New-WizardGuiState {
    param([Parameter(Mandatory = $true)][string]$ToolsFolder, [string]$Culture = 'en')
    $defaults = Get-WizardBuildDefaults -ToolsFolder $ToolsFolder
    return [pscustomobject]@{
        Culture   = $Culture
        Raw       = @{}
        Units     = (New-Object System.Collections.Generic.List[hashtable])
        Targets   = (New-Object System.Collections.Generic.List[hashtable])
        Build     = @{ Payload = $defaults.PayloadFolder; Output = $defaults.OutputFolder; Tool = $defaults.ToolPath; ConfigureOnly = $false; PackageKind = 'Full' }
        Questions = (Get-WizardGuiQuestionTable)
        ToolsFolder = $ToolsFolder
        # Signature: Mode None | Store | File. The certificates are objects in memory (never saved); no password is kept anywhere.
        Signing   = @{ Mode = 'None'; Timestamp = ''; NoTimestamp = $false; Additional = '' }
        StoreCertificate = $null
        StoreList        = @()
        PfxCertificate   = $null
    }
}

# The certificate of the chosen mode, or $null (mode None, nothing selected or opened).
function Get-WizardGuiCertificate {
    param([Parameter(Mandatory = $true)]$State)
    switch ($State.Signing.Mode) {
        'Store' { return $State.StoreCertificate }
        'File' { return $State.PfxCertificate }
    }
    return $null
}

# The additional signers as a list (comma separated text, empty entries ignored).
function Get-WizardGuiAdditionalSigners {
    param([Parameter(Mandatory = $true)]$State)
    return , @("$($State.Signing.Additional)".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

# The values of the signature for Invoke-SelfXPackageBuild: certificate, time stamp service, additional signers.
function Get-WizardGuiSigning {
    param([Parameter(Mandatory = $true)]$State)
    $certificate = Get-WizardGuiCertificate -State $State
    if ($null -eq $certificate) { return [pscustomobject]@{ Certificate = $null; TimestampServer = ''; NoTimestamp = $false; AdditionalSigner = @() } }
    return [pscustomobject]@{
        Certificate      = $certificate
        TimestampServer  = $(if ($State.Signing.NoTimestamp) { '' } else { "$($State.Signing.Timestamp)".Trim() })
        # The switch "without time stamp" is the explicit confirmation that Invoke-SelfXPackageBuild needs (-NoTimestamp).
        NoTimestamp      = [bool]$State.Signing.NoTimestamp
        AdditionalSigner = (Get-WizardGuiAdditionalSigners -State $State)
    }
}

# The address of the time stamp service for selfx-answers.json: the typed address when it is valid and signing without a time stamp is off,
# else ''. Also kept when no certificate is chosen, so a loaded answer file suggests it again.
function Get-WizardGuiSavedTimestamp {
    param([Parameter(Mandatory = $true)]$State)
    if ($State.Signing.NoTimestamp) { return '' }
    $text = "$($State.Signing.Timestamp)".Trim()
    if (Test-SelfXTimestampUrl $text) { return $text }
    return ''
}

# Disposes the certificates of the window (store selection and PFX file).
function Clear-WizardGuiCertificates {
    param([Parameter(Mandatory = $true)]$State, [switch]$StoreOnly)
    if ($null -ne $State.StoreCertificate) { $State.StoreCertificate = $null }
    foreach ($certificate in @($State.StoreList)) { if ($null -ne $certificate) { $certificate.Dispose() } }
    $State | Add-Member -NotePropertyName StoreList -NotePropertyValue @() -Force
    if (-not $StoreOnly -and $null -ne $State.PfxCertificate) { $State.PfxCertificate.Dispose(); $State.PfxCertificate = $null }
}

# A new assignment with the values the questions start with (kind Group Tag).
function New-WizardGuiUnit {
    return @{ AssignmentKind = 'GroupTag'; AssignmentValue = ''; AssignmentCategory = ''; AssignmentMail = ''; AssignmentCc = ''; AssignmentPhone = ''; AssignmentHours = '' }
}

# An assignment of the window (raw values by question id) as the object Get-WizardAssignmentProblems checks. The one place where the window turns
# its rows into assignments (evaluation, list, answers): the kind is normalized like the choice of the console (grouptag -> GroupTag, ou -> OU).
function ConvertFrom-WizardGuiUnit {
    param([Parameter(Mandatory = $true)][hashtable]$Unit)
    $kind = "$($Unit.AssignmentKind)".Trim()
    foreach ($choice in $script:WizardAssignmentKinds) { if ($choice -ieq $kind) { $kind = $choice } }
    return [pscustomobject]@{
        Kind = $kind; Value = "$($Unit.AssignmentValue)".Trim(); Category = "$($Unit.AssignmentCategory)".Trim(); Mail = "$($Unit.AssignmentMail)".Trim()
        Cc = "$($Unit.AssignmentCc)".Trim(); Phone = "$($Unit.AssignmentPhone)".Trim(); Hours = "$($Unit.AssignmentHours)".Trim()
    }
}

# A new own network target with the values the questions start with.
function New-WizardGuiTarget {
    return @{ TargetLabel = ''; TargetHost = ''; TargetPort = '443'; TargetGroup = 'Company'; TargetKind = 'Vpn' }
}

# The text of a failed check, in the language of the window. The message of ConvertTo-WizardValue is English, so the window shows the text of
# the kind instead (same rule, own words).
function Get-WizardGuiErrorText {
    param([Parameter(Mandatory = $true)][hashtable]$Question)
    switch ($Question.Kind) {
        'text' { return (Get-WText 'gui.kind.text' @($Question.Max)) }
        'int' { return (Get-WText 'gui.kind.int' @($Question.Min, $Question.Max)) }
        'choice' { return (Get-WText 'gui.kind.choice' @((@($Question.Choices) -join ', '))) }
        default { return (Get-WText "gui.kind.$($Question.Kind)") }
    }
}

# Checks one raw value against its question like Get-WizardAnswer does (ConvertTo-WizardValue, then Required). Returns the error text or $null.
function Test-WizardGuiValue {
    param([Parameter(Mandatory = $true)][hashtable]$Question, [AllowNull()]$Value)
    $choices = if ($Question.Choices) { [string[]]$Question.Choices } else { @() }
    $min = if ($Question.Min) { [int]$Question.Min } else { 0 }
    $max = if ($Question.Max) { [int]$Question.Max } else { 0 }
    try { $normalized = ConvertTo-WizardValue -Kind $Question.Kind -Value $Value -Choices $choices -Min $min -Max $max }
    catch { return (Get-WizardGuiErrorText -Question $Question) }
    if ($Question.Required -and ($null -eq $normalized -or "$normalized" -eq '')) { return (Get-WText 'required') }
    if ($Question.MustBeTrue -and $normalized -ne $true) { return (Get-WText "$($Question.Id).required") }
    return $null
}

# The value the window shows for a question: the typed value, else the default (a scriptblock default is computed from the answers so far).
function Get-WizardGuiShownValue {
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$Id, [hashtable]$Answers = @{})
    if ($State.Raw.ContainsKey($Id)) { return $State.Raw[$Id] }
    $default = $State.Questions[$Id].Default
    if ($default -is [scriptblock]) { $default = & $default $Answers }
    return $default
}

# Goes through the questions in the order of Read-WizardAnswers: which are shown (When), which have an error, the normalized answers so far.
# Assignments: an error list per assignment (field by field, then the assignment as a whole), at least one when they are asked, at most
# WizardAssignmentMax, no assignment twice (kind, value and category; as Test-WizardAssignmentList).
function Get-WizardGuiEvaluation {
    param([Parameter(Mandatory = $true)]$State)
    $answers = @{}
    $errors = @{}
    $visible = @{}
    foreach ($question in (Get-WizardQuestions)) {
        if ($question.When -and -not (& $question.When $answers)) { $visible[$question.Id] = $false; continue }
        $visible[$question.Id] = $true
        $raw = Get-WizardGuiShownValue -State $State -Id $question.Id -Answers $answers
        $problem = Test-WizardGuiValue -Question $question -Value $raw
        if ($null -ne $problem) { $errors[$question.Id] = $problem; continue }
        $choices = if ($question.Choices) { [string[]]$question.Choices } else { @() }
        $min = if ($question.Min) { [int]$question.Min } else { 0 }
        $max = if ($question.Max) { [int]$question.Max } else { 0 }
        $answers[$question.Id] = ConvertTo-WizardValue -Kind $question.Kind -Value $raw -Choices $choices -Min $min -Max $max
    }
    $unitsShown = [bool]($answers.TicketEnabled -and $answers.MultiOrg)
    # Get-WizardAssignmentQuestions returns one array (return , ...): not wrapped in @() again.
    $unitQuestions = Get-WizardAssignmentQuestions
    $unitErrors = New-Object System.Collections.Generic.List[hashtable]
    $unitsError = $null
    if ($unitsShown) {
        $keys = @{}
        foreach ($unit in $State.Units) {
            $problems = @{}
            foreach ($question in $unitQuestions) {
                $problem = Test-WizardGuiValue -Question $question -Value $unit[$question.Id]
                if ($null -ne $problem) { $problems[$question.Id] = $problem }
            }
            # The value depends on the kind (one group tag or one OU): the assignment as a whole, the error at its field.
            $assignment = ConvertFrom-WizardGuiUnit -Unit $unit
            $whole = Get-WizardAssignmentProblems -Assignment $assignment
            foreach ($id in @($whole.Keys)) { if (-not $problems.ContainsKey($id)) { $problems[$id] = (Get-WText 'gui.unit.invalid' @((Get-WText "$id.rec"))) } }
            if ($assignment.Value) {
                $key = Get-WizardAssignmentKey -Assignment $assignment
                if ($keys.ContainsKey($key) -and -not $problems.ContainsKey('AssignmentValue')) { $problems['AssignmentValue'] = (Get-WText 'gui.units.duplicate') }
                $keys[$key] = $true
            }
            $unitErrors.Add($problems)
        }
        # Two values with the same script name: the error stands at the later row (value or category), the message names the earlier row.
        $converted = @($State.Units | ForEach-Object { ConvertFrom-WizardGuiUnit -Unit $_ })
        foreach ($collision in (Get-WizardAssignmentScriptCollisions -Assignments $converted)) {
            if (-not $unitErrors[$collision.Index].ContainsKey($collision.Field)) { $unitErrors[$collision.Index][$collision.Field] = (Get-WText 'gui.units.collision' @($collision.Other + 1)) }
        }
        if ($State.Units.Count -eq 0) { $unitsError = (Get-WText 'gui.units.empty') }
        elseif ($State.Units.Count -gt $script:WizardAssignmentMax) { $unitsError = (Get-WText 'gui.units.max' @($script:WizardAssignmentMax)) }
    }
    # Own network targets: an error list per target (field by field, then the whole target as Set-SelfXNetworkTestConfig takes it), no label
    # twice, at most NetMaxTargets (the delivered Microsoft targets in the file count too).
    $targetsShown = [bool]$answers.NetworkEnabled
    $targetErrors = New-Object System.Collections.Generic.List[hashtable]
    $targetsError = $null
    $targetQuestions = Get-WizardTargetQuestions
    if ($targetsShown) {
        $labels = @{}
        foreach ($target in $State.Targets) {
            $problems = @{}
            $isCompany = ("$($target.TargetGroup)" -ieq 'Company')
            foreach ($question in $targetQuestions) {
                if ($question.Id -eq 'TargetKind' -and -not $isCompany) { continue }
                $problem = Test-WizardGuiValue -Question $question -Value $target[$question.Id]
                if ($null -ne $problem) { $problems[$question.Id] = $problem }
            }
            if ($problems.Count -eq 0) {
                try { $null = ConvertTo-WizardValue -Kind 'netTarget' -Value ([pscustomobject]@{ Label = $target.TargetLabel; Host = $target.TargetHost; Port = $target.TargetPort; Group = $target.TargetGroup; Kind = $(if ($isCompany) { $target.TargetKind } else { '' }) }) }
                catch {
                    $field = switch -Regex ($_.Exception.Message) { '^label' { 'TargetLabel' } '^(host|an IPv4)' { 'TargetHost' } '^port' { 'TargetPort' } '^group' { 'TargetGroup' } default { 'TargetKind' } }
                    $problems[$field] = (Get-WText 'gui.target.invalid' @((Get-WText "$field.rec")))
                }
            }
            $key = "$($target.TargetLabel)".Trim().ToLowerInvariant()
            if ($key -and $labels.ContainsKey($key)) { $problems['TargetLabel'] = (Get-WText 'gui.targets.duplicate') }
            if ($key) { $labels[$key] = $true }
            $targetErrors.Add($problems)
        }
        if ($State.Targets.Count -gt $script:NetMaxOwnTargets) { $targetsError = (Get-WText 'gui.targets.max' @($script:NetMaxOwnTargets)) }
    }
    $buildErrors = @{}
    $buildVisible = @{}
    foreach ($question in $script:WizardGuiBuildQuestions) {
        if ($question.When -and -not (& $question.When $State.Build $answers)) { $buildVisible[$question.Id] = $false; continue }
        $buildVisible[$question.Id] = $true
        $problem = Test-WizardGuiValue -Question $question -Value $State.Build[$question.Id]
        if ($null -ne $problem) { $buildErrors[$question.Id] = $problem }
    }
    if (-not $buildErrors.ContainsKey('Payload') -and -not (Test-Path -LiteralPath $State.Build.Payload -PathType Container)) { $buildErrors['Payload'] = (Get-WText 'Payload.missing') }
    # Signature: a certificate for the mode, a time stamp service (or the switch without), valid additional signers.
    $signingErrors = @{}
    $signing = $State.Signing
    if ($signing.Mode -ne 'None') {
        if ($null -eq (Get-WizardGuiCertificate -State $State)) { $signingErrors[$signing.Mode] = (Get-WText $(if ($signing.Mode -eq 'Store') { 'gui.sign.store.none' } else { 'gui.sign.file.notloaded' })) }
        if (-not $signing.NoTimestamp -and -not (Test-SelfXTimestampUrl "$($signing.Timestamp)".Trim())) { $signingErrors['Timestamp'] = (Get-WText 'gui.kind.timestamp') }
        $additional = Get-WizardGuiAdditionalSigners -State $State
        $badAdditional = ($additional.Count -gt 9) -or "$($signing.Additional)".Length -gt 500 -or (@($additional | Where-Object { $_ -notmatch '^[0-9A-Fa-f]{40}\z' }).Count -gt 0)
        if ($badAdditional) { $signingErrors['Additional'] = (Get-WText 'gui.sign.additional.invalid') }
        if ($State.Build.ConfigureOnly -and -not $buildErrors.ContainsKey('ConfigureOnly')) { $buildErrors['ConfigureOnly'] = (Get-WText 'gui.sign.configureonly') }
    }
    return [pscustomobject]@{
        Answers       = $answers
        Errors        = $errors
        Visible       = $visible
        UnitsShown    = $unitsShown
        UnitQuestions = @($unitQuestions | ForEach-Object { $_.Id })
        UnitErrors    = $unitErrors
        UnitsError    = $unitsError
        TargetsShown  = $targetsShown
        TargetQuestions = @($targetQuestions | ForEach-Object { $_.Id })
        TargetErrors  = $targetErrors
        TargetsError  = $targetsError
        BuildErrors   = $buildErrors
        BuildVisible  = $buildVisible
        SigningErrors = $signingErrors
    }
}

# Errors of one page as a list of ids ('Units' for the unit list, 'Unit<n>' for a unit, build setting ids). Empty = the page may be left.
function Get-WizardGuiPageErrors {
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$PageId, $Evaluation, [hashtable]$ExtraErrors = @{})
    if ($null -eq $Evaluation) { $Evaluation = Get-WizardGuiEvaluation -State $State }
    $page = @($script:WizardGuiPages | Where-Object { $_.Id -eq $PageId })[0]
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($id in $page.Questions) { if ($Evaluation.Visible[$id] -and ($Evaluation.Errors.ContainsKey($id) -or $ExtraErrors.ContainsKey($id))) { $list.Add($id) } }
    if ($PageId -eq 'ticket' -and $Evaluation.UnitsShown) {
        if ($Evaluation.UnitsError) { $list.Add('Units') }
        for ($i = 0; $i -lt $Evaluation.UnitErrors.Count; $i++) { if ($Evaluation.UnitErrors[$i].Count -gt 0) { $list.Add("Unit$i") } }
    }
    if ($PageId -eq 'network' -and $Evaluation.TargetsShown) {
        if ($Evaluation.TargetsError) { $list.Add('Targets') }
        for ($i = 0; $i -lt $Evaluation.TargetErrors.Count; $i++) { if ($Evaluation.TargetErrors[$i].Count -gt 0) { $list.Add("Target$i") } }
    }
    if ($PageId -eq 'signing') { foreach ($id in $Evaluation.SigningErrors.Keys) { $list.Add($id) } }
    if ($PageId -eq 'summary') { foreach ($id in $Evaluation.BuildErrors.Keys) { $list.Add($id) } }
    return , $list.ToArray()
}

# The answers in the shape of an answer file (selfx-answers.json): only typed values; the assignments with their raw values.
function Get-WizardGuiSource {
    param([Parameter(Mandatory = $true)]$State)
    $source = @{}
    foreach ($key in $State.Raw.Keys) { $source[$key] = $State.Raw[$key] }
    # Assignments only when the list is shown (ticket on and other mailboxes on), as the own network targets below: an answer file with assignments
    # and MultiOrg off is refused.
    $listShown = $true
    foreach ($name in 'TicketEnabled', 'MultiOrg') {
        $on = $false
        if ($State.Raw.ContainsKey($name)) { try { $on = [bool](ConvertTo-WizardValue -Kind 'bool' -Value $State.Raw[$name]) } catch { $on = $false } }
        if (-not $on) { $listShown = $false }
    }
    if ($listShown) { $source['Assignments'] = @($State.Units | ForEach-Object { ConvertFrom-WizardGuiUnit -Unit $_ }) }
    # Own targets only with the measurement switched on (an answer file with targets and the measurement off is refused).
    $enabled = $false
    if ($State.Raw.ContainsKey('NetworkEnabled')) {
        # A value that is not yes or no is reported by the check of NetworkEnabled itself.
        try { $enabled = [bool](ConvertTo-WizardValue -Kind 'bool' -Value $State.Raw['NetworkEnabled']) } catch { $enabled = $false }
    }
    if ($enabled) {
        $source['NetworkTargets'] = @($State.Targets | ForEach-Object {
                [pscustomobject]@{ Label = $_.TargetLabel; Host = $_.TargetHost; Port = $_.TargetPort; Group = $_.TargetGroup; Kind = $(if ("$($_.TargetGroup)" -ieq 'Company') { $_.TargetKind } else { '' }) }
            })
    }
    return $source
}

# The normalized answers, exactly as the console makes them from an answer file. Throws the message of the check when an answer is not valid.
function Get-WizardGuiAnswers {
    param([Parameter(Mandatory = $true)]$State)
    return (Test-WizardAnswerSet -Answers (Get-WizardGuiSource -State $State))
}

# Loads selfx-answers.json into the state (as the console reads it: unknown answers refused). Values are kept as typed; they are checked like
# typed values. Returns the language of the file (WizardLanguage) or ''.
function Import-WizardGuiAnswers {
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$Path)
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.PSIsContainer -or $item.Length -gt 1MB) { throw 'The answer file must be a JSON file of at most 1 MB.' }
    $json = [IO.File]::ReadAllText($item.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($null -eq $json -or $json -isnot [psobject]) { throw 'The answer file is not a JSON object.' }
    $names = @{}
    foreach ($property in $json.PSObject.Properties) { $names[$property.Name] = $true }
    Assert-WizardNoRetiredAnswers -Source $names
    $known = @((Get-WizardQuestions) | ForEach-Object { $_.Id }) + $script:WizardAnswerFileExtraKeys
    foreach ($property in $json.PSObject.Properties) { if ($known -notcontains $property.Name) { throw "Unknown answer '$($property.Name)' in the answer file." } }
    # The time stamp service is a build setting of the page Signature (checked like the other answers before anything is changed).
    $timestamp = $null
    if ($null -ne $json.PSObject.Properties['TimestampServer']) { $timestamp = Get-WizardAnswerFileTimestamp -Source @{ TimestampServer = $json.TimestampServer } }
    $raw = @{}
    $units = New-Object System.Collections.Generic.List[hashtable]
    $targets = New-Object System.Collections.Generic.List[hashtable]
    $language = ''
    $join = { param($v) if ($v -is [System.Collections.IEnumerable] -and $v -isnot [string]) { (@($v | ForEach-Object { "$_" }) -join ', ') } elseif ($null -eq $v) { '' } else { "$v" } }
    foreach ($property in $json.PSObject.Properties) {
        if ($property.Name -eq 'WizardLanguage') { $language = "$($property.Value)"; continue }
        if ($property.Name -eq 'TimestampServer') { continue }
        if ($property.Name -eq 'Assignments') {
            $pairs = @((Get-WizardAssignmentQuestions) | ForEach-Object { , @($_.Id, $_.Key) })
            foreach ($entry in @($property.Value)) {
                if ($null -eq $entry) { continue }
                if ($entry -isnot [psobject] -or $entry -is [string]) { throw "Answer 'Assignments': every entry must be an object with Kind, Value, Category, Mail, Cc, Phone and Hours." }
                foreach ($name in @($entry.PSObject.Properties | ForEach-Object { $_.Name })) { if (@($pairs | Where-Object { $_[1] -eq $name }).Count -eq 0) { throw "Answer 'Assignments': unknown key '$name'." } }
                # As the console: the kind, the value and the mailbox are never taken from a default (the default kind is only for a new row).
                foreach ($name in 'Kind', 'Value', 'Mail') { if ($null -eq $entry.PSObject.Properties[$name]) { throw "Answer 'Assignments' entry $($units.Count + 1): the key '$name' is required." } }
                $unit = New-WizardGuiUnit
                foreach ($pair in $pairs) { if ($null -ne $entry.PSObject.Properties[$pair[1]]) { $unit[$pair[0]] = & $join $entry.($pair[1]) } }
                $units.Add($unit)
            }
            if ($units.Count -gt $script:WizardAssignmentMax) { throw "Answer 'Assignments': at most $($script:WizardAssignmentMax) assignments are possible." }
            continue
        }
        if ($property.Name -eq 'NetworkTargets') {
            foreach ($entry in @($property.Value)) {
                if ($null -eq $entry) { continue }
                $target = New-WizardGuiTarget
                foreach ($pair in @(@('TargetLabel', 'Label'), @('TargetHost', 'Host'), @('TargetPort', 'Port'), @('TargetGroup', 'Group'), @('TargetKind', 'Kind'))) {
                    if ($null -ne $entry.PSObject.Properties[$pair[1]]) { $target[$pair[0]] = & $join $entry.($pair[1]) }
                }
                if ($target.TargetKind -eq '') { $target.TargetKind = 'None' }
                $targets.Add($target)
            }
            continue
        }
        $value = $property.Value
        if ($value -is [bool]) { $raw[$property.Name] = $value } else { $raw[$property.Name] = & $join $value }
    }
    $State.Raw = $raw
    $State.Units = $units
    $State.Targets = $targets
    if ($null -ne $timestamp) { $State.Signing.Timestamp = $timestamp; $State.Signing.NoTimestamp = $false }
    return $language
}

# ---------------------------------------------------------------- window

# The XAML of the window with the shared styles of Self_X.ps1 in place of the marker. The styles text is a constant of the SelfX code.
function Get-WizardGuiXaml {
    $xaml = [IO.File]::ReadAllText((Join-Path $script:GuiFolder 'SelfXWizardGui.xaml'), [Text.Encoding]::UTF8)
    $marker = '<!--SELFX-SHARED-STYLES-->'
    if (([regex]::Matches($xaml, [regex]::Escape($marker))).Count -ne 1) { throw 'SelfXWizardGui.xaml must contain the marker of the shared styles once.' }
    $styles = Get-WizardGuiSharedStyles -SelfXScript (Join-Path $script:GuiCodeFolder 'Self_X.ps1')
    return $xaml.Replace($marker, $styles)
}

# The value AppsUseLightTheme as a theme: 0 = dark; no value, 1 or anything else = light (what Windows does without the value).
function Get-WizardGuiThemeFromValue {
    param([AllowNull()]$Value)
    if ("$Value" -eq '0') { return 'Dark' }
    return 'Light'
}

# Light or dark as the app mode of Windows (Settings > Personalization > Colors); without the value Windows uses light.
function Get-WizardGuiTheme {
    $value = $null
    try { $value = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'AppsUseLightTheme' -ErrorAction Stop).AppsUseLightTheme } catch { $value = $null }
    return (Get-WizardGuiThemeFromValue -Value $value)
}

# One line for the console of the start file (the window has no log file). Tests replace it. Only reasons the code wrote itself or the type of an exception.
function Write-WizardGuiLog {
    param([string]$Message)
    Write-Host "SelfX package wizard: $Message"
}

# ---------------------------------------------------------------- title bar of the window (B14)

# $true when [SelfX.SelfXNative] is loaded (Initialize-WizardGuiNative); without it the title bar keeps the colors of Windows.
$script:GuiNative = $false

# The text of an exception the code threw itself (throw 'text'), otherwise only its type: no path or system text goes to the console.
function Get-WizardGuiReason {
    param([Parameter(Mandatory = $true)]$ErrorRecord)
    $exception = $ErrorRecord.Exception
    if ($exception.GetType().FullName -eq 'System.Management.Automation.RuntimeException') { return $exception.Message }
    return $exception.GetType().Name
}

# Loads SelfXNative.dll for the calls of the window. It is the library of the SelfX window (built for .NET 10, so PowerShell 7 only). The check is
# the one of the window (Import-SelfXNative of SelfXNative.ps1): the list must name the file with its SHA256, the folder Native holds only
# SelfXNative.dll, no list, folder or file is a link, and the file stays open for reading until the process ends. Candidates in this order: Bin of the
# repository ("SelfX Service\Bin", SelfX.Binaries.json), Bin next to tools (SelfX.Binaries.json), App of the payload (SelfX.Code.json); the first
# folder whose list exists is used. That folder itself must not be a link either. Any problem gives $false and one log line, never an error: the
# window works without the library.
function Initialize-WizardGuiNative {
    param([Parameter(Mandatory = $true)][string]$ToolsFolder, [string]$Edition = $PSVersionTable.PSEdition)
    $script:GuiNative = $false
    if ($Edition -ne 'Core') {
        Write-WizardGuiLog 'Title bar: Windows PowerShell 5.1 cannot load SelfXNative.dll (.NET 10). Install PowerShell 7 for a dark title bar; the wizard works as before.'
        return $false
    }
    if ('SelfX.SelfXNative' -as [type]) { $script:GuiNative = $true; return $true }
    try {
        if (-not (Get-Command -Name 'Import-SelfXNative' -CommandType Function -ErrorAction SilentlyContinue)) { throw 'SelfXNative.ps1 is missing next to Self_X.ps1' }
        $root = Split-Path -Parent $ToolsFolder
        $found = $null
        foreach ($candidate in @(
                @{ Folder = (Join-Path $root 'SelfX Service\Bin'); Name = 'Bin'; List = 'Binaries'; File = 'SelfX.Binaries.json' },
                @{ Folder = (Join-Path $root 'Bin'); Name = 'Bin'; List = 'Binaries'; File = 'SelfX.Binaries.json' },
                @{ Folder = (Join-Path $root 'App'); Name = 'App'; List = 'Code'; File = 'SelfX.Code.json' })) {
            if (Test-Path -LiteralPath (Join-Path $candidate.Folder $candidate.File) -PathType Leaf) { $found = $candidate; break }
        }
        if ($null -eq $found) { throw 'no list of the programs next to the folder tools (Bin\SelfX.Binaries.json or App\SelfX.Code.json; the programs are not built)' }
        $folder = Get-Item -LiteralPath $found.Folder -Force
        if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "the folder $($found.Name) is a link" }
        Import-SelfXNative -InstallFolder $found.Folder -List $found.List
        if (-not ('SelfX.SelfXNative' -as [type])) { throw 'the library has no type SelfX.SelfXNative' }
        $script:GuiNative = $true
        return $true
    }
    catch {
        # A file that passed the check but did not load: its handle is closed again, so nothing stays open after a refusal.
        if ($null -ne $script:SelfXNativeHandle) { $script:SelfXNativeHandle.Dispose(); $script:SelfXNativeHandle = $null }
        Write-WizardGuiLog "Title bar: the native library is not used ($(Get-WizardGuiReason -ErrorRecord $_)); the title bar keeps the colors of Windows."
        return $false
    }
}

# Dark frame only in the dark mode and never with a high contrast theme (Windows draws the system colors then).
function Get-WizardGuiFrameDark {
    param([string]$Theme, [bool]$HighContrast)
    return ($Theme -eq 'Dark' -and -not $HighContrast)
}

# The one call of the library (SetDarkFrame touches only a window of this process); tests replace it.
function Invoke-WizardGuiSetDarkFrame {
    param([Parameter(Mandatory = $true)][IntPtr]$Handle, [Parameter(Mandatory = $true)][bool]$Dark)
    return [bool][SelfX.SelfXNative]::SetDarkFrame($Handle, $Dark)
}

# Puts the frame of the title bar (dark or light caption and caption buttons) in line with the theme. Never throws: without the library, without a handle
# (the event SourceInitialized applies it later), with a refusal of Windows or an error the title bar stays as it is and one log line says why.
function Set-WizardGuiTitleBar {
    param([Parameter(Mandatory = $true)]$Window, [string]$Theme, [bool]$HighContrast)
    $dark = Get-WizardGuiFrameDark -Theme $Theme -HighContrast $HighContrast
    $result = [pscustomobject]@{ Applied = $false; Dark = $dark; Reason = '' }
    if (-not $script:GuiNative) { $result.Reason = 'native library not loaded'; return $result }
    try {
        $handle = (New-Object System.Windows.Interop.WindowInteropHelper($Window)).Handle
        if ($handle -eq [IntPtr]::Zero) { $result.Reason = 'no window handle yet'; return $result }
        if (Invoke-WizardGuiSetDarkFrame -Handle $handle -Dark $dark) { $result.Applied = $true }
        else { $result.Reason = 'Windows did not accept the value' }
    }
    catch { $result.Reason = "the call failed ($($_.Exception.GetType().Name))" }
    if (-not $result.Applied -and $result.Reason -ne 'no window handle yet') { Write-WizardGuiLog "Title bar: $($result.Reason); the title bar keeps its colors." }
    return $result
}

# Takes over a change of Windows (app mode or high contrast) while the window is open: surface, preview and title bar. $true when something changed.
# A timer calls it every 2 seconds, as the SelfX window does; without a change it reads two values and does nothing else.
function Update-WizardGuiTheme {
    $gui = $script:Gui
    if ($null -eq $gui) { return $false }
    $theme = Get-WizardGuiTheme
    $contrast = Get-WizardGuiHighContrast
    $applied = $gui.AppliedAccent
    if ($theme -ceq $gui.Theme -and $applied.HighContrast -eq $contrast) { return $false }
    $gui.Theme = $theme
    Set-WizardGuiColors -Window $gui.Window -AccentColor $applied.Company -AccentName $applied.Variant -Theme $theme -HighContrast $contrast
    $gui.AppliedAccent = [pscustomobject]@{ Company = $applied.Company; Variant = $applied.Variant; HighContrast = $contrast }
    Set-WizardGuiAccentPreview
    $null = Set-WizardGuiTitleBar -Window $gui.Window -Theme $theme -HighContrast $contrast
    return $true
}

# Is Windows showing a high contrast theme? The only place that reads the setting, so a test can replace it.
function Get-WizardGuiHighContrast {
    return [bool][System.Windows.SystemParameters]::HighContrast
}

# Colors of the window: with a high contrast theme the system colors, as in SelfX (New-SelfXHighContrastColors; a company color and the variant are
# ignored). Otherwise the theme of Windows and the accent as in SelfX (Get-SelfXWindowAccent): a valid company color, else the color variant
# Pink or Blue from SelfX_Styles.xaml (the dark surfaces of Blue are night blue). Without a usable shared file the former default color is used.
function Set-WizardGuiColors {
    param([Parameter(Mandatory = $true)]$Window, [string]$AccentColor, [string]$AccentName = 'Pink', [string]$Theme, [bool]$HighContrast = (Get-WizardGuiHighContrast))
    if ($HighContrast) {
        Set-SelfXThemeResources -Dictionary $Window.Resources -Colors (New-SelfXHighContrastColors)
        return
    }
    if (-not $Theme) { $Theme = Get-WizardGuiTheme }
    $accent = Get-SelfXWindowAccent -BrandColor $AccentColor -ToolColor '' -AccentName $AccentName
    $colors = New-SelfXThemeColors -Theme $Theme -Accent $accent.Color -DarkSurfaces $accent.DarkSurfaces
    Set-SelfXThemeResources -Dictionary $Window.Resources -Colors $colors
}
# Preview of the branding page: the status icon always has the color variant (a company color never reaches it) in the tone for the taskbar
# (Get-SelfXTaskbarTheme as the real icon, not the app mode of the window), and one note says which color the window has. The state is the object
# AppliedAccent (Company, Variant, HighContrast). The tone of the taskbar is read at every call; a change of the taskbar shows when the page is opened again.
function Set-WizardGuiAccentPreview {
    $ui = $script:Gui.Ui
    $applied = $script:Gui.AppliedAccent
    $company = "$($applied.Company)"
    $variant = $(if ("$($applied.Variant)" -cin @('Pink', 'Blue')) { "$($applied.Variant)" } else { 'Pink' })
    $palette = Get-SelfXAccentPalette -Name $variant
    $color = $null
    if ($null -ne $palette) { $color = $(if ((Get-SelfXTaskbarTheme) -eq 'Dark') { $palette.TrayDarkTaskbar } else { $palette.TrayLightTaskbar }) }
    $ui.IconSwatch.Background = $(if ($color -is [System.Windows.Media.Color]) { New-Object System.Windows.Media.SolidColorBrush($color) } else { [System.Windows.Media.Brushes]::Transparent })
    $name = Get-WText "UiAccent.choice.$variant"
    $note = $(if ($applied.HighContrast) { Get-WText 'gui.accent.note.contrast' @($name) }
        elseif ($null -ne (ConvertTo-SelfXColor $company)) { Get-WText 'gui.accent.note.company' @($name) }
        elseif ($null -eq $palette -or $color -isnot [System.Windows.Media.Color]) { Get-WText 'gui.accent.note.fallback' }
        else { Get-WText 'gui.accent.note.variant' @($name) })
    $ui.AccentNote.Text = $note
}
# A foldable explanation. The toggle (style HelpToggle) shows the text TitleId, the panel (style HelpPanel) the texts TextIds: one paragraph each, or
# with -Numbered a numbered list. Every text goes only into TextBlock.Text (no markup, no link, nothing is started or read from a file). The panel
# follows the toggle by a binding, so no event handler is needed. The texts are written again by Set-WizardGuiFoldoutText when the language changes.
# Step 26e, the explanation of a field (-HelpFor <question id>): -HeadingIds gives every text a heading, -OpenTitleId is the title of the open
# toggle (both titles are bound to the toggle, no handler), and the facts of the question (where it is written, default, document) follow the texts.
# The name for screen readers is "Explanation for <label of the field>" and the automation id Help_<question id>. Returns the element to put into a page.
function New-WizardGuiFoldout {
    param([Parameter(Mandatory = $true)][string]$TitleId, [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$TextIds, [switch]$Numbered,
        [string[]]$HeadingIds = @(), [string]$OpenTitleId = '', [string]$HelpFor = '')
    $idPattern = '^[A-Za-z0-9._-]{1,80}$'
    if ($TitleId -notmatch $idPattern) { throw 'A foldout needs a plain text id as its title.' }
    if ($TextIds.Count -gt 20 -or ($TextIds.Count -lt 1 -and -not $HelpFor)) { throw 'A foldout shows 1 to 20 texts.' }
    foreach ($id in $TextIds) { if ($id -notmatch $idPattern) { throw 'A foldout shows plain text ids only.' } }
    foreach ($id in $HeadingIds) { if ($id -notmatch $idPattern) { throw 'A foldout shows plain text ids only.' } }
    if ($HeadingIds.Count -ne 0 -and $HeadingIds.Count -ne $TextIds.Count) { throw 'A foldout needs one heading for every text or none.' }
    if ($OpenTitleId -and $OpenTitleId -notmatch $idPattern) { throw 'A foldout needs a plain text id as its title.' }
    if ($HelpFor -and $HelpFor -notmatch $idPattern) { throw 'A foldout needs a plain question id.' }
    $window = $script:Gui.Window
    $toggle = New-Object System.Windows.Controls.Primitives.ToggleButton
    $toggle.Style = $window.FindResource('HelpToggle')
    $title = New-Object System.Windows.Controls.TextBlock
    $title.TextWrapping = 'Wrap'
    $openTitle = $null
    if ($OpenTitleId) {
        # Two titles in the toggle: this one is hidden while the toggle is checked, the other one is shown (bindings and a trigger, no event).
        $openTitle = New-Object System.Windows.Controls.TextBlock
        $openTitle.TextWrapping = 'Wrap'
        $shownWhenChecked = New-Object System.Windows.Data.Binding('IsChecked')
        $shownWhenChecked.Source = $toggle
        $shownWhenChecked.Converter = New-Object System.Windows.Controls.BooleanToVisibilityConverter
        $null = $openTitle.SetBinding([System.Windows.UIElement]::VisibilityProperty, $shownWhenChecked)
        $hiddenWhenChecked = New-Object System.Windows.DataTrigger
        $hiddenWhenChecked.Binding = New-Object System.Windows.Data.Binding('IsChecked') -Property @{ Source = $toggle }
        $hiddenWhenChecked.Value = $true
        $hiddenWhenChecked.Setters.Add((New-Object System.Windows.Setter([System.Windows.UIElement]::VisibilityProperty, [System.Windows.Visibility]::Collapsed)))
        $titleStyle = New-Object System.Windows.Style([System.Windows.Controls.TextBlock])
        $titleStyle.Triggers.Add($hiddenWhenChecked)
        $title.Style = $titleStyle
        $titles = New-Object System.Windows.Controls.StackPanel
        $null = $titles.Children.Add($title)
        $null = $titles.Children.Add($openTitle)
        $toggle.Content = $titles
    }
    else { $toggle.Content = $title }
    $stack = New-Object System.Windows.Controls.StackPanel
    $blocks = New-Object System.Collections.Generic.List[object]
    $headings = New-Object System.Collections.Generic.List[object]
    foreach ($id in $TextIds) {
        if ($HeadingIds.Count -gt 0) {
            $heading = New-WizardGuiTextBlock 'FieldLabel'
            $heading.TextWrapping = 'Wrap'
            $heading.Margin = [System.Windows.Thickness]::new(0, 0, 0, 2)
            $null = $stack.Children.Add($heading)
            $headings.Add($heading)
        }
        $block = New-WizardGuiTextBlock 'SubText'
        $block.TextWrapping = 'Wrap'
        $block.Margin = [System.Windows.Thickness]::new(0, 0, 0, 6)
        $null = $stack.Children.Add($block)
        $blocks.Add($block)
    }
    $facts = $null
    if ($HelpFor) {
        $facts = New-WizardGuiTextBlock 'FieldHint'
        $facts.TextWrapping = 'Wrap'
        $facts.Margin = [System.Windows.Thickness]::new(0, 4, 0, 0)
        $null = $stack.Children.Add($facts)
        [System.Windows.Automation.AutomationProperties]::SetAutomationId($toggle, "Help_$HelpFor")
    }
    $panel = New-Object System.Windows.Controls.Border
    $panel.Style = $window.FindResource('HelpPanel')
    $panel.Child = $stack
    $binding = New-Object System.Windows.Data.Binding('IsChecked')
    $binding.Source = $toggle
    $binding.Converter = New-Object System.Windows.Controls.BooleanToVisibilityConverter
    $null = $panel.SetBinding([System.Windows.UIElement]::VisibilityProperty, $binding)
    $holder = New-Object System.Windows.Controls.StackPanel
    $null = $holder.Children.Add($toggle)
    $null = $holder.Children.Add($panel)
    $foldout = [pscustomobject]@{ Holder = $holder; Toggle = $toggle; Panel = $panel; Title = $title; OpenTitle = $openTitle; TitleId = $TitleId; OpenTitleId = $OpenTitleId; TextIds = @($TextIds); HeadingIds = @($HeadingIds); Headings = $headings.ToArray(); Blocks = $blocks.ToArray(); Facts = $facts; HelpFor = $HelpFor; Numbered = [bool]$Numbered }
    if ($HelpFor) { $script:Gui.HelpFoldouts.Add($foldout) } else { $script:Gui.Foldouts.Add($foldout) }
    Set-WizardGuiFoldoutText -Foldout $foldout
    return $holder
}

# Writes the texts of one foldout in the current language.
function Set-WizardGuiFoldoutText {
    param([Parameter(Mandatory = $true)]$Foldout)
    $title = Get-WText $Foldout.TitleId
    $Foldout.Title.Text = $title
    if ($null -ne $Foldout.OpenTitle) { $Foldout.OpenTitle.Text = (Get-WText $Foldout.OpenTitleId) }
    $name = $title
    if ($Foldout.HelpFor) { $name = Get-WText 'help.toggle.name' @((Get-WText "$($Foldout.HelpFor).ask")) }
    [System.Windows.Automation.AutomationProperties]::SetName($Foldout.Toggle, $name)
    [System.Windows.Automation.AutomationProperties]::SetHelpText($Foldout.Toggle, (Get-WText 'gui.foldout.help'))
    for ($i = 0; $i -lt $Foldout.TextIds.Count; $i++) {
        $text = Format-WizardHelpText (Get-WText $Foldout.TextIds[$i])
        $Foldout.Blocks[$i].Text = $(if ($Foldout.Numbered) { '{0}. {1}' -f ($i + 1), $text } else { $text })
        if ($Foldout.Headings.Count -gt $i) { $Foldout.Headings[$i].Text = (Format-WizardHelpText (Get-WText $Foldout.HeadingIds[$i])) }
    }
    if ($null -ne $Foldout.Facts) {
        $lines = @(Get-WizardHelpFacts -Question $script:Gui.State.Questions[$Foldout.HelpFor])
        $Foldout.Facts.Text = (($lines | ForEach-Object { Format-WizardHelpText $_ }) -join [Environment]::NewLine)
        $Foldout.Facts.Visibility = $(if ($lines.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    }
}

# The foldable explanations of the technical terms (table WizardGuiTerms) at the top of their pages.
function Add-WizardGuiTerms {
    foreach ($page in $script:WizardGuiPages) {
        if (-not $script:WizardGuiTerms.ContainsKey($page.Id)) { continue }
        $holder = New-Object System.Windows.Controls.StackPanel
        $holder.Margin = [System.Windows.Thickness]::new(0, 0, 0, 12)
        $holder.Name = "Terms_$($page.Id)"
        foreach ($term in $script:WizardGuiTerms[$page.Id]) { $null = $holder.Children.Add((New-WizardGuiFoldout -TitleId "gui.term.$term.title" -TextIds @("gui.term.$term.text"))) }
        $script:Gui.Ui["Page_$($page.Id)"].Children.Insert(0, $holder)
    }
}

function New-WizardGuiTextBlock {
    param([string]$Style)
    $block = New-Object System.Windows.Controls.TextBlock
    if ($Style) { $block.Style = $script:Gui.Window.FindResource($Style) }
    return $block
}

# One input row: label, recommendation, input (switch, list or text field with an optional browse button) and the error line below.
function New-WizardGuiFieldRow {
    param([Parameter(Mandatory = $true)][hashtable]$Question, [Parameter(Mandatory = $true)][string]$Scope)
    $window = $script:Gui.Window
    $row = New-Object System.Windows.Controls.StackPanel
    $row.Margin = [System.Windows.Thickness]::new(0, 0, 0, 18)
    $label = New-WizardGuiTextBlock 'FieldLabel'
    $hint = New-WizardGuiTextBlock 'FieldHint'
    $errorLine = New-WizardGuiTextBlock 'FieldError'
    $browse = $null
    if ($Question.Kind -eq 'bool') {
        $control = New-Object System.Windows.Controls.CheckBox
        $control.Style = $window.FindResource('Switch')
        $control.Margin = [System.Windows.Thickness]::new(0, 0, 0, 4)
        # W1: the question is a text block that wraps (a text as content stays on one line and is cut off); the switch takes the width of the
        # column. Set-WizardGuiTexts puts the question into this block and sets the name for screen readers (a text block is not a safe name).
        $control.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Stretch
        $askBlock = New-Object System.Windows.Controls.TextBlock
        $askBlock.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $control.Content = $askBlock
        $label.Visibility = 'Collapsed'
        $null = $row.Children.Add($control)
        $null = $row.Children.Add($hint)
        # Space below the hint for the focus ring of the explanation toggle below it (the ring is drawn 4 pixels outside the toggle).
        $hint.Margin = [System.Windows.Thickness]::new(50, 0, 0, 6)
    }
    else {
        $null = $row.Children.Add($label)
        $null = $row.Children.Add($hint)
        if ($Question.Kind -eq 'choice' -or $Question.Kind -eq 'culture') {
            $control = New-Object System.Windows.Controls.ComboBox
            $control.Style = $window.FindResource('FieldCombo')
            $items = if ($Question.Kind -eq 'culture') { $script:Gui.ToolCultures } else { @($Question.Choices) }
            foreach ($item in $items) {
                if ($Question.ChoiceTexts) {
                    # The list shows a text of the wizard language; the value is the Tag (Set-WizardGuiFieldTexts changes the text on a language change).
                    $entry = New-Object System.Windows.Controls.ComboBoxItem
                    $entry.Tag = [string]$item
                    $entry.Content = (Get-WText "$($Question.Id).choice.$item")
                    $null = $control.Items.Add($entry)
                }
                else { $null = $control.Items.Add([string]$item) }
            }
            $null = $row.Children.Add($control)
        }
        else {
            $control = New-Object System.Windows.Controls.TextBox
            $control.Style = $window.FindResource('FieldBox')
            $control.MaxLength = $(if ($Question.Max) { [int]$Question.Max + 10 } else { 520 })
            if ($Question.Browse -or $Question.Id -eq 'LogoPath') {
                $dock = New-Object System.Windows.Controls.DockPanel
                $browse = New-Object System.Windows.Controls.Button
                $browse.Style = $window.FindResource('BaseButton')
                $browse.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
                [System.Windows.Controls.DockPanel]::SetDock($browse, 'Right')
                $null = $dock.Children.Add($browse)
                $null = $dock.Children.Add($control)
                $null = $row.Children.Add($dock)
            }
            else { $null = $row.Children.Add($control) }
        }
    }
    # Step 26e: the explanation of the field under its recommendation (only the parts that have a text; the facts come from the metadata).
    $help = $null
    if ($Question.ContainsKey('File')) {
        $partIds = New-Object System.Collections.Generic.List[string]
        $headingIds = New-Object System.Collections.Generic.List[string]
        foreach ($part in $script:WizardHelpParts) {
            if (Test-WizardTextExists "$($Question.Id).help.$part") { $partIds.Add("$($Question.Id).help.$part"); $headingIds.Add("help.part.$part") }
        }
        $holder = New-WizardGuiFoldout -TitleId 'help.title' -OpenTitleId 'help.title.hide' -TextIds $partIds.ToArray() -HeadingIds $headingIds.ToArray() -HelpFor $Question.Id
        $row.Children.Insert($row.Children.IndexOf($hint) + 1, $holder)
        $help = $script:Gui.HelpFoldouts[$script:Gui.HelpFoldouts.Count - 1]
        # F1 in the field opens and closes the explanation; a field that is built later follows the switch in the header.
        $helpToggle = $help.Toggle
        $control.Add_PreviewKeyDown(({ param($sender, $keys) if ($keys.Key -eq [System.Windows.Input.Key]::F1) { $keys.Handled = $true; $helpToggle.IsChecked = -not [bool]$helpToggle.IsChecked } }).GetNewClosure())
        if ($script:Gui.Ui.ContainsKey('ShowAllHelp') -and [bool]$script:Gui.Ui.ShowAllHelp.IsChecked) { $helpToggle.IsChecked = $true }
    }
    $null = $row.Children.Add($errorLine)
    [System.Windows.Automation.AutomationProperties]::SetAutomationId($control, "Field_$($Question.Id)")
    [System.Windows.Automation.AutomationProperties]::SetLabeledBy($control, $label)
    if ($Question.Required) { [System.Windows.Automation.AutomationProperties]::SetIsRequiredForForm($control, $true) }
    return [pscustomobject]@{ Id = $Question.Id; Question = $Question; Scope = $Scope; Row = $row; Label = $label; Hint = $hint; Control = $control; Error = $errorLine; Browse = $browse; Help = $help }
}

# Puts a value into a control without running the change handler (the handler stores typed values only).
function Set-WizardGuiControlValue {
    param($Field, $Value)
    $script:Gui.Loading = $true
    try {
        $control = $Field.Control
        if ($control -is [System.Windows.Controls.CheckBox]) { $control.IsChecked = [bool]$Value }
        elseif ($control -is [System.Windows.Controls.ComboBox]) {
            $text = "$Value"
            $match = $null
            foreach ($item in $control.Items) { $itemValue = $(if ($item -is [System.Windows.Controls.ComboBoxItem]) { "$($item.Tag)" } else { "$item" }); if ($itemValue -ieq $text) { $match = $item } }
            if ($null -eq $match -and $text -and -not $Field.Question.ChoiceTexts) { $null = $control.Items.Add($text); $match = $text }
            $control.SelectedItem = $match
        }
        else { $control.Text = "$Value" }
    }
    finally { $script:Gui.Loading = $false }
}

function Get-WizardGuiControlValue {
    param($Field)
    $control = $Field.Control
    if ($control -is [System.Windows.Controls.CheckBox]) { return [bool]$control.IsChecked }
    if ($control -is [System.Windows.Controls.ComboBox]) {
        $selected = $control.SelectedItem
        if ($selected -is [System.Windows.Controls.ComboBoxItem]) { return "$($selected.Tag)" }
        return "$selected"
    }
    return $control.Text
}

function Set-WizardGuiFieldError {
    param($Field, [string]$Message)
    $hasError = [bool]$Message
    $Field.Error.Text = $Message
    $Field.Error.Visibility = $(if ($hasError) { 'Visible' } else { 'Collapsed' })
    if ($Field.Control -is [System.Windows.Controls.TextBox]) { $Field.Control.Tag = $(if ($hasError) { 'Error' } else { $null }) }
    $help = $(if ($hasError) { "$Message $($Field.Hint.Text)" } else { $Field.Hint.Text })
    [System.Windows.Automation.AutomationProperties]::SetHelpText($Field.Control, $help)
}

# Logo preview: the file is checked by Read-WizardLogo (the same rule as the build) and shown from the checked bytes. Returns an error text.
function Update-WizardGuiLogo {
    $ui = $script:Gui.Ui
    $path = "$($script:Gui.State.Raw['LogoPath'])".Trim()
    # The file is read again only when the path changed.
    if ($null -ne $script:Gui.LogoChecked -and $script:Gui.LogoChecked.Path -eq $path) { return $script:Gui.LogoChecked.Error }
    $script:Gui.LogoChecked = [pscustomobject]@{ Path = $path; Error = $null }
    $ui.LogoPreview.Source = $null
    if (-not $path) { $ui.LogoPreviewText.Text = (Get-WText 'gui.logo.none'); $ui.LogoPreviewText.Visibility = 'Visible'; return $null }
    try {
        $logo = Read-WizardLogo -LogoPath $path
        $stream = New-Object System.IO.MemoryStream(, $logo.Bytes)
        $image = New-Object System.Windows.Media.Imaging.BitmapImage
        $image.BeginInit()
        $image.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $image.StreamSource = $stream
        $image.EndInit()
        $image.Freeze()
        $stream.Dispose()
        $ui.LogoPreview.Source = $image
        $ui.LogoPreviewText.Visibility = 'Collapsed'
        return $null
    }
    catch {
        $ui.LogoPreviewText.Text = (Get-WText 'gui.logo.none')
        $ui.LogoPreviewText.Visibility = 'Visible'
        $script:Gui.LogoChecked.Error = (Get-WText 'gui.logo.invalid')
        return $script:Gui.LogoChecked.Error
    }
}

# Shows the result of the checks: errors at the fields, which questions are shown, the unit list. Only typed fields show an error until
# the user tries to leave the page (then all errors of the page are shown).
function Update-WizardGuiView {
    param([switch]$ShowAll)
    $state = $script:Gui.State
    $ui = $script:Gui.Ui
    $evaluation = Get-WizardGuiEvaluation -State $state
    $script:Gui.Evaluation = $evaluation
    $script:Gui.Extra = @{}
    $logoError = Update-WizardGuiLogo
    if ($logoError) { $script:Gui.Extra['LogoPath'] = $logoError }
    foreach ($field in $script:Gui.Fields.Values) {
        if ($field.Scope -eq 'answer') {
            # A field without a typed value shows its default, which can follow other answers (the ticket recipient follows the support address).
            if (-not $state.Raw.ContainsKey($field.Id)) {
                $default = Get-WizardGuiShownValue -State $state -Id $field.Id -Answers $evaluation.Answers
                if ("$(Get-WizardGuiControlValue -Field $field)" -ne "$default") { Set-WizardGuiControlValue -Field $field -Value $default }
            }
            $shown = [bool]$evaluation.Visible[$field.Id]
            $message = $evaluation.Errors[$field.Id]
            if (-not $message) { $message = $script:Gui.Extra[$field.Id] }
            $touched = $state.Raw.ContainsKey($field.Id) -or $script:Gui.ShowAll.Contains($field.Id)
        }
        elseif ($field.Scope -eq 'build') {
            $shown = [bool]$evaluation.BuildVisible[$field.Id]
            $message = $evaluation.BuildErrors[$field.Id]
            $touched = $true
        }
        elseif ($field.Scope -eq 'signing') {
            $shown = $true
            $message = $evaluation.SigningErrors[$field.Id]
            $touched = ($field.Id -ne 'Timestamp') -or "$($state.Signing.Timestamp)" -ne '' -or $script:Gui.ShowAll.Contains('Timestamp')
            if ($field.Id -eq 'Timestamp') { $field.Control.IsEnabled = -not $state.Signing.NoTimestamp }
        }
        else { continue }
        $field.Row.Visibility = $(if ($shown) { 'Visible' } else { 'Collapsed' })
        Set-WizardGuiFieldError -Field $field -Message $(if ($touched) { $message } else { $null })
    }
    # Units
    $ui.UnitsPanel.Visibility = $(if ($evaluation.UnitsShown) { 'Visible' } else { 'Collapsed' })
    $ui.UnitsError.Text = "$($evaluation.UnitsError)"
    $ui.UnitsError.Visibility = $(if ($evaluation.UnitsError -and $script:Gui.ShowAll.Contains('Units')) { 'Visible' } else { 'Collapsed' })
    $selected = $ui.UnitList.SelectedIndex
    $script:Gui.Loading = $true
    try {
        $ui.UnitList.Items.Clear()
        for ($i = 0; $i -lt $state.Units.Count; $i++) {
            $unit = $state.Units[$i]
            # Row text: kind and value, the category when there is one, the mailbox (the same for the screen reader).
            $value = "$($unit.AssignmentValue)".Trim()
            $name = $(if ($value) { "$((ConvertFrom-WizardGuiUnit -Unit $unit).Kind) $value" } else { Get-WText 'gui.unit.new' })
            if ("$($unit.AssignmentCategory)".Trim()) { $name += " + $("$($unit.AssignmentCategory)".Trim())" }
            $mark = $(if ($i -lt $evaluation.UnitErrors.Count -and $evaluation.UnitErrors[$i].Count -gt 0) { '  !' } else { '' })
            $text = "$name  -  $("$($unit.AssignmentMail)".Trim())$mark"
            $item = New-Object System.Windows.Controls.ListBoxItem
            $item.Content = $text
            [System.Windows.Automation.AutomationProperties]::SetName($item, $text)
            $null = $ui.UnitList.Items.Add($item)
        }
        if ($selected -ge $state.Units.Count) { $selected = $state.Units.Count - 1 }
        $ui.UnitList.SelectedIndex = $selected
    }
    finally { $script:Gui.Loading = $false }
    $ui.RemoveUnitButton.IsEnabled = ($ui.UnitList.SelectedIndex -ge 0)
    $ui.UnitEditor.Visibility = $(if ($ui.UnitList.SelectedIndex -ge 0) { 'Visible' } else { 'Collapsed' })
    $index = $ui.UnitList.SelectedIndex
    foreach ($field in @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'unit' })) {
        $field.Row.Visibility = $(if ($evaluation.UnitQuestions -contains $field.Id) { 'Visible' } else { 'Collapsed' })
        $message = $null
        if ($index -ge 0 -and $index -lt $evaluation.UnitErrors.Count) { $message = $evaluation.UnitErrors[$index][$field.Id] }
        $touched = $script:Gui.ShowAll.Contains("Unit$index") -or ($index -ge 0 -and "$($state.Units[$index][$field.Id])" -ne '')
        Set-WizardGuiFieldError -Field $field -Message $(if ($touched) { $message } else { $null })
    }
    # Network targets
    $ui.TargetsPanel.Visibility = $(if ($evaluation.TargetsShown) { 'Visible' } else { 'Collapsed' })
    $ui.TargetsError.Text = "$($evaluation.TargetsError)"
    $ui.TargetsError.Visibility = $(if ($evaluation.TargetsError -and $script:Gui.ShowAll.Contains('Targets')) { 'Visible' } else { 'Collapsed' })
    $selectedTarget = $ui.TargetList.SelectedIndex
    $script:Gui.Loading = $true
    try {
        $ui.TargetList.Items.Clear()
        for ($i = 0; $i -lt $state.Targets.Count; $i++) {
            $target = $state.Targets[$i]
            $name = $(if ("$($target.TargetLabel)".Trim()) { "$($target.TargetLabel)".Trim() } else { Get-WText 'gui.target.new' })
            $mark = $(if ($i -lt $evaluation.TargetErrors.Count -and $evaluation.TargetErrors[$i].Count -gt 0) { '  !' } else { '' })
            $text = "$name  -  $("$($target.TargetHost)".Trim()):$("$($target.TargetPort)".Trim())  ($(if (Test-WizardTextExists "TargetGroup.choice.$($target.TargetGroup)") { Get-WText "TargetGroup.choice.$($target.TargetGroup)" } else { "$($target.TargetGroup)" }))$mark"
            $item = New-Object System.Windows.Controls.ListBoxItem
            $item.Content = $text
            [System.Windows.Automation.AutomationProperties]::SetName($item, $text)
            $null = $ui.TargetList.Items.Add($item)
        }
        if ($selectedTarget -ge $state.Targets.Count) { $selectedTarget = $state.Targets.Count - 1 }
        $ui.TargetList.SelectedIndex = $selectedTarget
    }
    finally { $script:Gui.Loading = $false }
    $ui.RemoveTargetButton.IsEnabled = ($ui.TargetList.SelectedIndex -ge 0)
    $ui.AddTargetButton.IsEnabled = ($state.Targets.Count -lt $script:NetMaxOwnTargets)
    $ui.TargetEditor.Visibility = $(if ($ui.TargetList.SelectedIndex -ge 0) { 'Visible' } else { 'Collapsed' })
    $targetIndex = $ui.TargetList.SelectedIndex
    foreach ($field in @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'target' })) {
        $shownGroup = $(if ($targetIndex -ge 0 -and $targetIndex -lt $state.Targets.Count) { "$($state.Targets[$targetIndex].TargetGroup)" } else { '' })
        $field.Row.Visibility = $(if ($field.Id -eq 'TargetKind' -and $shownGroup -ine 'Company') { 'Collapsed' } else { 'Visible' })
        $message = $null
        if ($targetIndex -ge 0 -and $targetIndex -lt $evaluation.TargetErrors.Count) { $message = $evaluation.TargetErrors[$targetIndex][$field.Id] }
        $touched = $script:Gui.ShowAll.Contains("Target$targetIndex") -or ($targetIndex -ge 0 -and "$($state.Targets[$targetIndex][$field.Id])" -ne '' -and $field.Id -ne 'TargetPort' -and $field.Id -ne 'TargetGroup' -and $field.Id -ne 'TargetKind') -or ($targetIndex -ge 0 -and $field.Id -in @('TargetPort', 'TargetGroup', 'TargetKind') -and $message)
        Set-WizardGuiFieldError -Field $field -Message $(if ($touched) { $message } else { $null })
    }
    # Company color shown at once when it is valid.
    # The window shows the company color when it is valid, else the color variant; the status icon always shows the variant.
    $company = $(if ($evaluation.Errors.ContainsKey('AccentColor')) { '' } else { "$($evaluation.Answers['AccentColor'])" })
    $variant = $(if ($evaluation.Errors.ContainsKey('UiAccent') -or -not $evaluation.Answers.ContainsKey('UiAccent')) { 'Pink' } else { "$($evaluation.Answers['UiAccent'])" })
    $contrast = Get-WizardGuiHighContrast
    $applied = $script:Gui.AppliedAccent
    if ($applied.Company -cne $company -or $applied.Variant -cne $variant -or $applied.HighContrast -ne $contrast) {
        Set-WizardGuiColors -Window $script:Gui.Window -AccentColor $company -AccentName $variant -Theme $script:Gui.Theme -HighContrast $contrast
        $script:Gui.AppliedAccent = [pscustomobject]@{ Company = $company; Variant = $variant; HighContrast = $contrast }
        Set-WizardGuiAccentPreview
        if ($applied.HighContrast -ne $contrast) { $null = Set-WizardGuiTitleBar -Window $script:Gui.Window -Theme $script:Gui.Theme -HighContrast $contrast }
    }
    Update-WizardGuiSigningView -Evaluation $evaluation
    $ui.SaveButton.IsEnabled = ($script:Gui.Page -lt (Get-WizardGuiPageIndex 'build'))
    # The red message of the page ("correct the marked fields") goes as soon as the page has no error any more.
    if ($ui.PageMessage.Visibility -eq 'Visible' -and $script:Gui.PageMessageKind -eq 'Errors') {
        $pageErrors = Get-WizardGuiPageErrors -State $state -PageId $script:WizardGuiPages[$script:Gui.Page].Id -Evaluation $evaluation -ExtraErrors $script:Gui.Extra
        if ($pageErrors.Count -eq 0) { $ui.PageMessage.Visibility = 'Collapsed'; $script:Gui.PageMessageKind = '' }
    }
}

# Page signing: the panel of the mode, the list of the store, the state of the PFX file and the details of the chosen certificate.
function Update-WizardGuiSigningView {
    param($Evaluation)
    $ui = $script:Gui.Ui
    $state = $script:Gui.State
    $mode = $state.Signing.Mode
    $ui.SignNoneInfo.Visibility = $(if ($mode -eq 'None') { 'Visible' } else { 'Collapsed' })
    $ui.SignStorePanel.Visibility = $(if ($mode -eq 'Store') { 'Visible' } else { 'Collapsed' })
    $ui.SignFilePanel.Visibility = $(if ($mode -eq 'File') { 'Visible' } else { 'Collapsed' })
    $ui.SignDetailsPanel.Visibility = $(if ($mode -ne 'None') { 'Visible' } else { 'Collapsed' })
    $storeError = $Evaluation.SigningErrors['Store']
    $ui.CertListError.Text = "$storeError"
    $ui.CertListError.Visibility = $(if ($storeError -and $script:Gui.ShowAll.Contains('Store')) { 'Visible' } else { 'Collapsed' })
    $fileError = $Evaluation.SigningErrors['File']
    if ($fileError -and $script:Gui.ShowAll.Contains('File') -and -not $script:Gui.PfxMessage) { $ui.PfxError.Text = "$fileError"; $ui.PfxError.Visibility = 'Visible' }
    elseif (-not $script:Gui.PfxMessage) { $ui.PfxError.Visibility = 'Collapsed' }
    $certificate = Get-WizardGuiCertificate -State $state
    $ui.CertDetailsTitle.Visibility = $(if ($null -ne $certificate) { 'Visible' } else { 'Collapsed' })
    $ui.CertCard.Visibility = $(if ($null -ne $certificate) { 'Visible' } else { 'Collapsed' })
    if ($null -eq $certificate) { return }
    if ($null -eq $script:Gui.CertInfo -or $script:Gui.CertInfo.Thumbprint -ne $certificate.Thumbprint) { $script:Gui.CertInfo = Get-WizardCertificateInfo -Certificate $certificate }
    $info = $script:Gui.CertInfo
    $ui.CertSubject.Text = (Get-WText 'gui.sign.subject' @($info.Subject))
    $ui.CertIssuer.Text = (Get-WText 'gui.sign.issuer' @($info.Issuer))
    $ui.CertValid.Text = (Get-WText 'gui.sign.valid' @($info.NotAfter.ToString('d', [Globalization.CultureInfo]::CurrentCulture)))
    $ui.CertThumbprint.Text = (Get-WText 'gui.sign.thumbprint' @($info.Thumbprint))
    $ui.CertCrl.Text = (Get-WText 'gui.sign.crl' @($(if ($info.CrlUrls.Count) { $info.CrlUrls -join ', ' } else { '-' })))
    $ui.CertCrlWarning.Text = ((@($info.Warnings) | ForEach-Object { Get-WText $_ }) -join ' ')
    $ui.CertCrlWarningBox.Visibility = $(if ($info.Warnings.Count) { 'Visible' } else { 'Collapsed' })
}

# Fills the list of suitable certificates of the stores (Get-SelfXSigningCertificate: private key, Code Signing, valid period). The objects of
# the previous list are disposed.
function Update-WizardGuiCertificateList {
    $ui = $script:Gui.Ui
    $state = $script:Gui.State
    $selected = $(if ($null -ne $state.StoreCertificate) { $state.StoreCertificate.Thumbprint } else { '' })
    Clear-WizardGuiCertificates -State $state -StoreOnly
    $list = @(Get-SelfXSigningCertificate)
    $state.StoreList = $list
    $script:Gui.Loading = $true
    try {
        $ui.CertList.Items.Clear()
        foreach ($certificate in $list) {
            $item = New-Object System.Windows.Controls.ListBoxItem
            $text = '{0}{1}{2}  |  {3}  |  {4}' -f $certificate.Subject, [Environment]::NewLine, $certificate.Issuer, $certificate.NotAfter.ToString('d', [Globalization.CultureInfo]::CurrentCulture), $certificate.Thumbprint
            $block = New-Object System.Windows.Controls.TextBlock
            $block.Text = $text
            $block.TextWrapping = 'Wrap'
            $item.Content = $block
            $item.Tag = $certificate.Thumbprint
            [System.Windows.Automation.AutomationProperties]::SetName($item, $text.Replace([Environment]::NewLine, ', '))
            $null = $ui.CertList.Items.Add($item)
            if ($certificate.Thumbprint -eq $selected) { $ui.CertList.SelectedItem = $item; $state.StoreCertificate = $certificate }
        }
    }
    finally { $script:Gui.Loading = $false }
    $ui.CertListEmpty.Visibility = $(if ($list.Count -eq 0) { 'Visible' } else { 'Collapsed' })
}

# Opens the PFX file with the password of the password box. The password is a SecureString copy of the box (never the property Password),
# disposed afterwards; the box is emptied in every case. Messages contain no password (Get-SelfXSigningCertificate guarantees that).
function Open-WizardGuiPfx {
    $ui = $script:Gui.Ui
    $state = $script:Gui.State
    $script:Gui.PfxMessage = $true
    $secure = $ui.PfxPasswordBox.SecurePassword
    try {
        if ($null -ne $state.PfxCertificate) { $state.PfxCertificate.Dispose(); $state.PfxCertificate = $null }
        $path = "$($ui.PfxPathBox.Text)".Trim()
        $state.PfxCertificate = Get-SelfXSigningCertificate -PfxPath $path -PfxPassword $secure
        $ui.PfxStatus.Text = (Get-WText 'gui.sign.file.loaded')
        $ui.PfxStatus.Visibility = 'Visible'
        $ui.PfxError.Visibility = 'Collapsed'
    }
    catch {
        $ui.PfxStatus.Visibility = 'Collapsed'
        $ui.PfxError.Text = (Get-WText 'gui.sign.file.failed' @((ConvertTo-SelfXSafeText $_.Exception.Message)))
        $ui.PfxError.Visibility = 'Visible'
    }
    finally {
        $secure.Dispose()
        $ui.PfxPasswordBox.Clear()
        $script:Gui.CertInfo = $null
    }
    Update-WizardGuiView
}

# Button text with an access key (_ before the letter). The button template of Self_X.ps1 does not read access keys from text, so the text is an
# AccessText element; the name for screen readers is the text without the underscore.
function Set-WizardGuiButtonText {
    param([Parameter(Mandatory = $true)]$Button, [Parameter(Mandatory = $true)][string]$Text)
    $access = New-Object System.Windows.Controls.AccessText
    $access.Text = $Text
    $Button.Content = $access
    [System.Windows.Automation.AutomationProperties]::SetName($Button, $Text.Replace('_', ''))
}

# Writes all texts of the current language into the window (also after a change of the language).
function Set-WizardGuiTexts {
    $ui = $script:Gui.Ui
    $window = $script:Gui.Window
    $window.Title = (Get-WText 'title')
    $ui.AppTitle.Text = (Get-WText 'title')
    Set-WizardGuiButtonText -Button $ui.BackButton -Text (Get-WText 'gui.back')
    Set-WizardGuiButtonText -Button $ui.LoadButton -Text (Get-WText 'gui.load')
    Set-WizardGuiButtonText -Button $ui.SaveButton -Text (Get-WText 'gui.save')
    $ui.WizardLanguageLabel.Text = (Get-WText 'gui.wizardLanguage.ask')
    $ui.WizardLanguageHint.Text = (Get-WText 'gui.wizardLanguage.rec')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.WizardLanguageBox, $ui.WizardLanguageLabel.Text)
    [System.Windows.Automation.AutomationProperties]::SetHelpText($ui.WizardLanguageBox, $ui.WizardLanguageHint.Text)
    $ui.PreviewTitle.Text = (Get-WText 'gui.preview')
    $ui.AccentSample.Content = (Get-WText 'gui.accent.sample')
    # The sample button only shows the accent color; its text is just "Button". The name says that it is a preview (B4).
    [System.Windows.Automation.AutomationProperties]::SetName($ui.AccentSample, (Get-WText 'gui.accent.sample.name'))
    $ui.AccentSampleLink.Text = (Get-WText 'gui.accent.link')
    $ui.AccentIconLabel.Text = (Get-WText 'gui.accent.icon')
    Set-WizardGuiAccentPreview
    foreach ($foldout in $script:Gui.Foldouts) { Set-WizardGuiFoldoutText -Foldout $foldout }
    foreach ($foldout in $script:Gui.HelpFoldouts) { Set-WizardGuiFoldoutText -Foldout $foldout }
    $ui.ShowAllHelp.Content = (Get-WText 'help.showall')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.ShowAllHelp, (Get-WText 'help.showall'))
    $ui.UnitsTitle.Text = (Get-WText 'gui.units.title')
    $ui.UnitsHint.Text = (Get-WText 'gui.units.rec')
    Set-WizardGuiButtonText -Button $ui.AddUnitButton -Text (Get-WText 'gui.units.add')
    Set-WizardGuiButtonText -Button $ui.RemoveUnitButton -Text (Get-WText 'gui.units.remove')
    $ui.UnitEditorTitle.Text = (Get-WText 'gui.unit.title')
    $ui.TargetsTitle.Text = (Get-WText 'gui.targets.title')
    $ui.TargetsHint.Text = (Get-WText 'gui.targets.rec')
    Set-WizardGuiButtonText -Button $ui.AddTargetButton -Text (Get-WText 'gui.targets.add')
    Set-WizardGuiButtonText -Button $ui.RemoveTargetButton -Text (Get-WText 'gui.targets.remove')
    $ui.TargetEditorTitle.Text = (Get-WText 'gui.target.title')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.TargetList, $ui.TargetsTitle.Text)
    [System.Windows.Automation.AutomationProperties]::SetName($ui.UnitList, $ui.UnitsTitle.Text)
    $ui.SummaryTitle.Text = (Get-WText 'gui.summary.title')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.SummaryBox, $ui.SummaryTitle.Text)
    $ui.BuildSettingsTitle.Text = (Get-WText 'gui.summary.build')
    Set-WizardGuiButtonText -Button $ui.BuildButton -Text (Get-WText 'gui.build.start')
    Set-WizardGuiButtonText -Button $ui.CancelBuildButton -Text (Get-WText 'gui.build.cancel')
    $ui.ResultFilesTitle.Text = (Get-WText 'gui.result.files')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.ResultFilesBox, $ui.ResultFilesTitle.Text)
    Set-WizardGuiButtonText -Button $ui.OpenFolderButton -Text (Get-WText 'gui.result.open')
    Set-WizardGuiButtonText -Button $ui.CopyGuideButton -Text (Get-WText 'gui.result.copy')
    $ui.GuideTitle.Text = (Get-WText 'gui.result.guide')
    Set-WizardGuiButtonText -Button $ui.SignNone -Text (Get-WText 'gui.sign.none')
    Set-WizardGuiButtonText -Button $ui.SignStore -Text (Get-WText 'gui.sign.store')
    Set-WizardGuiButtonText -Button $ui.SignFile -Text (Get-WText 'gui.sign.file')
    $ui.SignNoneText.Text = (Get-WText 'gui.sign.none.info')
    $ui.CertListHint.Text = (Get-WText 'gui.sign.store.rec')
    $ui.CertListEmpty.Text = (Get-WText 'gui.sign.store.empty')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.CertList, (Get-WText 'gui.sign.store').Replace('_', ''))
    [System.Windows.Automation.AutomationProperties]::SetHelpText($ui.CertList, $ui.CertListHint.Text)
    Set-WizardGuiButtonText -Button $ui.RefreshCertsButton -Text (Get-WText 'gui.sign.refresh')
    $ui.PfxPathLabel.Text = (Get-WText 'gui.sign.file.ask')
    $ui.PfxPathHint.Text = (Get-WText 'gui.sign.file.rec')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.PfxPathBox, $ui.PfxPathLabel.Text)
    [System.Windows.Automation.AutomationProperties]::SetHelpText($ui.PfxPathBox, $ui.PfxPathHint.Text)
    $ui.PfxBrowseButton.Content = (Get-WText 'gui.browse')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.PfxBrowseButton, "$(Get-WText 'gui.browse') $($ui.PfxPathLabel.Text)")
    $ui.PfxPasswordLabel.Text = (Get-WText 'gui.sign.password.ask')
    $ui.PfxPasswordHint.Text = (Get-WText 'gui.sign.password.rec')
    [System.Windows.Automation.AutomationProperties]::SetName($ui.PfxPasswordBox, $ui.PfxPasswordLabel.Text)
    [System.Windows.Automation.AutomationProperties]::SetHelpText($ui.PfxPasswordBox, $ui.PfxPasswordHint.Text)
    Set-WizardGuiButtonText -Button $ui.PfxOpenButton -Text (Get-WText 'gui.sign.open')
    $ui.CertDetailsTitle.Text = (Get-WText 'gui.sign.details')
    $script:Gui.CertInfo = $null
    foreach ($field in $script:Gui.Fields.Values) {
        $ask = Get-WText "$($field.Id).ask"
        $field.Label.Text = $ask
        $field.Hint.Text = (Get-WText 'rec') + (Get-WText "$($field.Id).rec")
        if ($field.Control -is [System.Windows.Controls.CheckBox]) { $field.Control.Content.Text = $ask }
        if ($field.Question.ChoiceTexts) { foreach ($entry in $field.Control.Items) { $entry.Content = (Get-WText "$($field.Id).choice.$($entry.Tag)") } }
        [System.Windows.Automation.AutomationProperties]::SetName($field.Control, $ask)
        [System.Windows.Automation.AutomationProperties]::SetHelpText($field.Control, $field.Hint.Text)
        if ($null -ne $field.Browse) {
            $field.Browse.Content = (Get-WText 'gui.browse')
            [System.Windows.Automation.AutomationProperties]::SetName($field.Browse, "$(Get-WText 'gui.browse') $ask")
        }
    }
    Set-WizardGuiStepList
    # Building the page again hides the page hint: a hint "correct the marked fields" stays, now in the new language.
    $keepErrors = ($script:Gui.PageMessageKind -eq 'Errors' -and $ui.PageMessage.Visibility -eq 'Visible')
    Set-WizardGuiPage -Index $script:Gui.Page -NoFocus
    if ($keepErrors) {
        $ui.PageMessageText.Text = (Get-WText 'gui.page.errors')
        $script:Gui.PageMessageKind = 'Errors'
        $ui.PageMessage.Visibility = 'Visible'
    }
}

function Set-WizardGuiStepList {
    $ui = $script:Gui.Ui
    $ui.StepList.Children.Clear()
    for ($i = 0; $i -lt $script:WizardGuiPages.Count; $i++) {
        $page = $script:WizardGuiPages[$i]
        $current = ($i -eq $script:Gui.Page)
        $done = ($i -lt $script:Gui.Page)
        $row = New-Object System.Windows.Controls.Border
        $row.CornerRadius = [System.Windows.CornerRadius]::new(12)
        $row.Padding = [System.Windows.Thickness]::new(10, 8, 10, 8)
        $row.Margin = [System.Windows.Thickness]::new(0, 1, 0, 1)
        if ($current) { $row.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'SelectedBg') }
        $panel = New-Object System.Windows.Controls.StackPanel
        $panel.Orientation = 'Horizontal'
        $badge = New-Object System.Windows.Controls.Border
        $badge.Width = 24; $badge.Height = 24
        $badge.CornerRadius = [System.Windows.CornerRadius]::new(12)
        $badge.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $(if ($current -or $done) { 'Accent' } else { 'SurfaceAlt' }))
        $mark = New-Object System.Windows.Controls.TextBlock
        $mark.HorizontalAlignment = 'Center'; $mark.VerticalAlignment = 'Center'; $mark.FontSize = 11; $mark.FontWeight = 'SemiBold'
        if ($done) { $mark.FontFamily = $script:Gui.Window.FindResource('Icons'); $mark.Text = [string][char]0xE73E }
        else { $mark.Text = "$($i + 1)" }
        $mark.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $(if ($current -or $done) { 'AccentFg' } else { 'TextSecondary' }))
        $badge.Child = $mark
        $label = New-Object System.Windows.Controls.TextBlock
        $label.Text = (Get-WText "gui.page.$($page.Id)")
        $label.Margin = [System.Windows.Thickness]::new(10, 0, 0, 0)
        $label.VerticalAlignment = 'Center'
        $label.TextWrapping = 'Wrap'
        $label.MaxWidth = 170
        if ($current) { $label.FontWeight = 'SemiBold' }
        $label.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $(if ($current -or $done) { 'TextPrimary' } else { 'TextSecondary' }))
        $null = $panel.Children.Add($badge)
        $null = $panel.Children.Add($label)
        $row.Child = $panel
        [System.Windows.Automation.AutomationProperties]::SetName($label, ('{0}. {1}' -f ($i + 1), $label.Text))
        $null = $ui.StepList.Children.Add($row)
    }
}

function Set-WizardGuiPage {
    param([int]$Index, [switch]$NoFocus)
    $ui = $script:Gui.Ui
    $script:Gui.Page = $Index
    $page = $script:WizardGuiPages[$Index]
    foreach ($other in $script:WizardGuiPages) { $ui["Page_$($other.Id)"].Visibility = $(if ($other.Id -eq $page.Id) { 'Visible' } else { 'Collapsed' }) }
    $ui.PageTitle.Text = (Get-WText "gui.page.$($page.Id)")
    $ui.PageIntro.Text = (Get-WText "gui.page.$($page.Id).intro")
    $ui.PageMessage.Visibility = 'Collapsed'
    $script:Gui.PageMessageKind = ''
    $ui.ShowAllHelp.Visibility = $(if ($page.Questions.Count -gt 0 -or $page.Id -in @('signing', 'summary')) { 'Visible' } else { 'Collapsed' })
    $building = ($null -ne $script:Gui.Build)
    $ui.BackButton.IsEnabled = ($Index -gt 0 -and -not $building -and $page.Id -ne 'result')
    $ui.LoadButton.IsEnabled = ($Index -lt (Get-WizardGuiPageIndex 'build') -and -not $building)
    $ui.NextButton.Visibility = $(if ($page.Id -eq 'build' -and -not $script:Gui.Result) { 'Collapsed' } else { 'Visible' })
    Set-WizardGuiButtonText -Button $ui.NextButton -Text $(if ($page.Id -eq 'result') { Get-WText 'gui.finish' } else { Get-WText 'gui.next' })
    if ($page.Id -eq 'summary') {
        try {
            $lines = @(Get-WizardSummary -A (Get-WizardGuiAnswers -State $script:Gui.State))
            $certificate = Get-WizardGuiCertificate -State $script:Gui.State
            if ($null -eq $certificate) { $lines += ('  ' + (Get-WText 'gui.summary.sign.none')) }
            else {
                $signing = Get-WizardGuiSigning -State $script:Gui.State
                $lines += ('  ' + (Get-WText 'gui.summary.sign' @($certificate.Subject, $certificate.Thumbprint, $(if ($signing.TimestampServer) { $signing.TimestampServer } else { Get-WText 'gui.summary.sign.notimestamp' }))))
            }
            $ui.SummaryBox.Text = ($lines -join [Environment]::NewLine)
        }
        catch { $ui.SummaryBox.Text = $_.Exception.Message }
    }
    if ($page.Id -eq 'build') { Set-WizardGuiProgress }
    Set-WizardGuiStepList
    $ui.PageScroll.ScrollToTop()
    Update-WizardGuiView
    if (-not $NoFocus) {
        $first = $null
        if ($page.Id -eq 'language') { $first = $ui.WizardLanguageBox }
        elseif ($page.Id -eq 'build') { $first = $ui.BuildButton }
        elseif ($page.Id -eq 'result') { $first = $ui.OpenFolderButton }
        elseif ($page.Id -eq 'signing') { $first = $(if ($script:Gui.State.Signing.Mode -eq 'Store') { $ui.SignStore } elseif ($script:Gui.State.Signing.Mode -eq 'File') { $ui.SignFile } else { $ui.SignNone }) }
        else {
            $scopeIds = @($page.Questions)
            if ($page.Id -eq 'summary') { $scopeIds = @($script:WizardGuiBuildQuestions | ForEach-Object { $_.Id }) }
            foreach ($id in $scopeIds) { $field = $script:Gui.Fields[$id]; if ($null -ne $field -and $field.Row.Visibility -eq 'Visible') { $first = $field.Control; break } }
        }
        if ($null -ne $first) { $null = $first.Focus() }
    }
}

# Rows of the progress list: one per step of the build, with a symbol and the state as text for screen readers.
function Set-WizardGuiProgress {
    $ui = $script:Gui.Ui
    $ui.ProgressList.Children.Clear()
    $script:Gui.ProgressRows = @{}
    $serverPackage = ((Get-WizardGuiEvaluation -State $script:Gui.State).Answers.TargetOS -eq 'WindowsServer')
    $steps = Get-WizardGuiBuildSteps -ConfigureOnly ([bool]$script:Gui.State.Build.ConfigureOnly) -Signed ($null -ne (Get-WizardGuiCertificate -State $script:Gui.State)) -PackageKind "$($script:Gui.State.Build.PackageKind)" -ServerPackage $serverPackage
    foreach ($step in $steps) {
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.Margin = [System.Windows.Thickness]::new(0, 5, 0, 5)
        $glyph = New-Object System.Windows.Controls.TextBlock
        $glyph.FontFamily = $script:Gui.Window.FindResource('Icons')
        $glyph.Width = 22
        $glyph.FontSize = 15
        $text = New-Object System.Windows.Controls.TextBlock
        $text.Margin = [System.Windows.Thickness]::new(10, 0, 0, 0)
        $text.Text = (Get-WText "step.$step")
        $null = $row.Children.Add($glyph)
        $null = $row.Children.Add($text)
        $null = $ui.ProgressList.Children.Add($row)
        $script:Gui.ProgressRows[$step] = [pscustomobject]@{ Row = $row; Glyph = $glyph; Text = $text; State = 'pending' }
        Set-WizardGuiStepState -Step $step -StateName 'pending'
    }
}

function Set-WizardGuiStepState {
    param([string]$Step, [string]$StateName)
    $entry = $script:Gui.ProgressRows[$Step]
    if ($null -eq $entry) { return }
    $map = @{ pending = @(0xEA3A, 'TextSecondary'); running = @(0xE895, 'AccentText'); done = @(0xE73E, 'OkFg'); failed = @(0xE783, 'ErrFg'); cancelled = @(0xE711, 'TextSecondary') }
    $entry.Glyph.Text = [string][char]$map[$StateName][0]
    $entry.Glyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $map[$StateName][1])
    $entry.Text.FontWeight = $(if ($StateName -eq 'running') { 'SemiBold' } else { 'Normal' })
    $entry.State = $StateName
    [System.Windows.Automation.AutomationProperties]::SetName($entry.Text, ('{0}: {1}' -f (Get-WText "step.$Step"), (Get-WText "gui.state.$StateName")))
}

# ---------------------------------------------------------------- build in a background runspace

# The script of the runspace. Every value is a parameter (nothing is put together as code); progress goes into a queue that the window reads.
$script:WizardGuiBuildScript = {
    param([string]$WizardScript, [string]$Culture, [hashtable]$Source, [string]$PayloadFolder, [bool]$FromRepository, [string]$OutputFolder, [string]$ToolPath, [bool]$ConfigureOnly, [string]$PackageKind,
        [System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate, [string]$TimestampServer, [bool]$NoTimestamp, [string[]]$AdditionalSigner, $Sync)
    $ErrorActionPreference = 'Stop'
    try {
        . $WizardScript
        Initialize-WizardTexts -Folder (Split-Path -Parent $WizardScript) -Culture $Culture
        $queue = $Sync.Queue
        $progress = { param($id, $text) $queue.Enqueue([string]$id) }.GetNewClosure()
        $Sync.Result = Invoke-SelfXWizardBuild -Answers $Source -PayloadFolder $PayloadFolder -FromRepository:$FromRepository -OutputFolder $OutputFolder `
            -ToolPath $ToolPath -Language $Culture -ConfigureOnly:$ConfigureOnly -PackageKind $PackageKind -Certificate $Certificate -TimestampServer $TimestampServer `
            -NoTimestamp:$NoTimestamp -AdditionalSigner $AdditionalSigner -OnProgress $progress
    }
    catch { $Sync.Error = $_.Exception.Message }
}

# Starts the build. Returns the handle (PowerShell, runspace, async result, shared table Sync with Queue, Result, Error).
function Start-WizardGuiBuild {
    param([Parameter(Mandatory = $true)]$State)
    $source = Get-WizardGuiSource -State $State
    $payload = "$($State.Build.Payload)".Trim()
    $fromRepository = (Test-Path -LiteralPath (Join-Path $payload 'Version.txt') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $payload 'Sources') -PathType Container) -and
        -not (Test-Path -LiteralPath (Join-Path $payload 'App\SelfX.Code.json') -PathType Leaf)
    $signing = Get-WizardGuiSigning -State $State
    $sync = [hashtable]::Synchronized(@{ Queue = (New-Object System.Collections.Concurrent.ConcurrentQueue[string]); Result = $null; Error = $null })
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $shell = [powershell]::Create()
    $shell.Runspace = $runspace
    $null = $shell.AddScript($script:WizardGuiBuildScript.ToString()).AddParameters(@{
            WizardScript = (Join-Path $script:GuiFolder 'SelfXWizard.ps1'); Culture = $State.Culture; Source = $source; PayloadFolder = $payload
            FromRepository = [bool]$fromRepository; OutputFolder = "$($State.Build.Output)".Trim(); ToolPath = "$($State.Build.Tool)".Trim()
            ConfigureOnly = [bool]$State.Build.ConfigureOnly; PackageKind = $(if (@('Full', 'FullSeparateConfig', 'ConfigOnly') -ccontains "$($State.Build.PackageKind)") { "$($State.Build.PackageKind)" } else { 'Full' }); Certificate = $signing.Certificate; TimestampServer = $signing.TimestampServer
            NoTimestamp = [bool]$signing.NoTimestamp; AdditionalSigner = [string[]]$signing.AdditionalSigner; Sync = $sync
        })
    $handle = $shell.BeginInvoke()
    return [pscustomobject]@{ Shell = $shell; Runspace = $runspace; Handle = $handle; Sync = $sync; Steps = (New-Object System.Collections.Generic.List[string]); Cancelled = $false }
}

# Reads the queue of a running build. Returns the new step ids.
function Receive-WizardGuiBuildProgress {
    param([Parameter(Mandatory = $true)]$Build)
    $new = New-Object System.Collections.Generic.List[string]
    $id = $null
    while ($Build.Sync.Queue.TryDequeue([ref]$id)) { $Build.Steps.Add($id); $new.Add($id) }
    return , $new.ToArray()
}

function Stop-WizardGuiBuild {
    param([Parameter(Mandatory = $true)]$Build)
    $Build.Cancelled = $true
    $null = $Build.Shell.BeginStop($null, $null)
}

function Close-WizardGuiBuild {
    param([Parameter(Mandatory = $true)]$Build)
    try { if ($Build.Handle.IsCompleted) { $null = $Build.Shell.EndInvoke($Build.Handle) } }
    catch { if (-not $Build.Sync.Error -and -not $Build.Cancelled) { $Build.Sync.Error = $_.Exception.Message } }
    $Build.Shell.Dispose()
    $Build.Runspace.Dispose()
}

function Complete-WizardGuiBuild {
    $build = $script:Gui.Build
    $ui = $script:Gui.Ui
    $script:Gui.Timer.Stop()
    Close-WizardGuiBuild -Build $build
    $script:Gui.Build = $null
    $ui.CancelBuildButton.IsEnabled = $false
    $last = $(if ($build.Steps.Count) { $build.Steps[$build.Steps.Count - 1] } else { $null })
    if ($null -ne $build.Sync.Result -and -not $build.Sync.Error) {
        foreach ($step in @($script:Gui.ProgressRows.Keys)) { Set-WizardGuiStepState -Step $step -StateName 'done' }
        $script:Gui.Result = $build.Sync.Result
        $ui.BuildStatus.Text = (Get-WText 'gui.build.done')
        Show-WizardGuiResult
        return
    }
    if ($build.Cancelled) {
        if ($last) { Set-WizardGuiStepState -Step $last -StateName 'cancelled' }
        $ui.BuildStatus.Text = (Get-WText 'gui.build.cancelled')
    }
    else {
        if ($last) { Set-WizardGuiStepState -Step $last -StateName 'failed' }
        $ui.BuildStatus.Text = (Get-WText 'gui.build.failed')
        $ui.BuildError.Text = "$($build.Sync.Error)"
        $ui.BuildError.Visibility = 'Visible'
    }
    $ui.BuildButton.IsEnabled = $true
    Set-WizardGuiPage -Index $script:Gui.Page -NoFocus
    $null = $ui.BuildButton.Focus()
}

function Show-WizardGuiResult {
    $ui = $script:Gui.Ui
    $result = $script:Gui.Result
    $configured = [bool]$script:Gui.State.Build.ConfigureOnly
    $ui.ResultText.Text = (Get-WText $(if ($configured) { 'gui.result.configured' } else { 'gui.result.text' }) @($result.OutputFolder))
    $files = New-Object System.Collections.Generic.List[string]
    foreach ($name in @($result.PackageFile, $result.DetectionFile, $result.GuideFile, $result.AnswersFile) + @($result.RuleFiles) + @($result.ScriptFiles) + @($result.MonitoringFiles)) { if ($name) { $files.Add($name) } }
    $files.Add('package\')
    $ui.ResultFilesBox.Text = ($files -join [Environment]::NewLine)
    # A package for Windows Server is installed without Intune (SelfX-Server-Guide): the title of the instructions says so.
    $ui.GuideTitle.Text = (Get-WText $(if ($result.TargetOS -eq 'WindowsServer') { 'gui.result.guide.server' } else { 'gui.result.guide' }))
    Set-WizardGuiGuideSteps -Guide $result.GuideSteps
    Set-WizardGuiPage -Index (Get-WizardGuiPageIndex 'result')
}

# The instructions as cards: the lines of each step and one copy button per value (install command, detection script, thumbprints ...).
# The value to copy is the Tag of the button; the click handler copies it and names it in the status line.
function Set-WizardGuiGuideSteps {
    param($Guide)
    $ui = $script:Gui.Ui
    $window = $script:Gui.Window
    $ui.GuideSteps.Children.Clear()
    if ($null -eq $Guide) { return }
    foreach ($step in @($Guide.Steps)) {
        $card = New-Object System.Windows.Controls.Border
        $card.Style = $window.FindResource('Card')
        $card.Padding = [System.Windows.Thickness]::new(16, 12, 16, 12)
        $card.Margin = [System.Windows.Thickness]::new(0, 0, 0, 10)
        $panel = New-Object System.Windows.Controls.StackPanel
        $first = $true
        foreach ($line in @($step.Lines)) {
            $block = New-Object System.Windows.Controls.TextBlock
            $block.Text = "$line".TrimStart()
            $block.TextWrapping = 'Wrap'
            if ($first) { $block.FontWeight = 'SemiBold'; $first = $false }
            else { $block.Margin = [System.Windows.Thickness]::new(0, 4, 0, 0); $block.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextSecondary') }
            $null = $panel.Children.Add($block)
        }
        if (@($step.Copies).Count) {
            $buttons = New-Object System.Windows.Controls.WrapPanel
            $buttons.Margin = [System.Windows.Thickness]::new(0, 10, 0, 0)
            foreach ($copy in @($step.Copies)) {
                $button = New-Object System.Windows.Controls.Button
                $button.Style = $window.FindResource('BaseButton')
                $button.Margin = [System.Windows.Thickness]::new(0, 0, 8, 6)
                # The label may carry arguments (the group rule names its script).
                $copyText = $(if ($null -ne $copy.PSObject.Properties['Arguments'] -and @($copy.Arguments).Count) { Get-WText $copy.Label @($copy.Arguments) } else { Get-WText $copy.Label })
                $button.Content = $copyText
                $button.Tag = [string]$copy.Value
                $button.ToolTip = [string]$copy.Value
                [System.Windows.Automation.AutomationProperties]::SetName($button, $copyText)
                [System.Windows.Automation.AutomationProperties]::SetHelpText($button, [string]$copy.Value)
                $button.Add_Click({
                        param($sender)
                        [System.Windows.Clipboard]::SetText([string]$sender.Tag)
                        $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.result.copied.value' @("$([System.Windows.Automation.AutomationProperties]::GetName($sender))"))
                    })
                $null = $buttons.Children.Add($button)
            }
            $null = $panel.Children.Add($buttons)
        }
        $card.Child = $panel
        $null = $ui.GuideSteps.Children.Add($card)
    }
}

function Start-WizardGuiBuildFromWindow {
    $ui = $script:Gui.Ui
    $ui.BuildButton.IsEnabled = $false
    $ui.BuildError.Visibility = 'Collapsed'
    $ui.BuildStatus.Text = (Get-WText 'gui.build.running')
    Set-WizardGuiProgress
    $script:Gui.Result = $null
    try { $script:Gui.Build = Start-WizardGuiBuild -State $script:Gui.State }
    catch {
        $ui.BuildStatus.Text = (Get-WText 'gui.build.failed'); $ui.BuildError.Text = $_.Exception.Message; $ui.BuildError.Visibility = 'Visible'; $ui.BuildButton.IsEnabled = $true
        return
    }
    $ui.CancelBuildButton.IsEnabled = $true
    $ui.BackButton.IsEnabled = $false
    $ui.LoadButton.IsEnabled = $false
    $script:Gui.Timer.Start()
}

# Timer tick: shows new steps and the end of the build. Cancel is possible until the step 'finish' (the result replaces the output folder then).
function Update-WizardGuiBuild {
    $build = $script:Gui.Build
    if ($null -eq $build) { $script:Gui.Timer.Stop(); return }
    foreach ($id in (Receive-WizardGuiBuildProgress -Build $build)) {
        foreach ($step in @($script:Gui.ProgressRows.Keys)) { if ($script:Gui.ProgressRows[$step].State -eq 'running') { Set-WizardGuiStepState -Step $step -StateName 'done' } }
        Set-WizardGuiStepState -Step $id -StateName 'running'
        if ($id -eq 'finish') { $script:Gui.Ui.CancelBuildButton.IsEnabled = $false }
    }
    if ($build.Handle.IsCompleted) { Complete-WizardGuiBuild }
}

# ---------------------------------------------------------------- dialogs

function Select-WizardGuiFile {
    param([string]$FilterTextId, [string]$Current, [switch]$Save, [string]$FileName)
    $dialog = $(if ($Save) { New-Object Microsoft.Win32.SaveFileDialog } else { New-Object Microsoft.Win32.OpenFileDialog })
    $dialog.Filter = (Get-WText $FilterTextId)
    if ($FileName) { $dialog.FileName = $FileName }
    if ($Current -and (Test-Path -LiteralPath (Split-Path -Parent $Current) -PathType Container -ErrorAction SilentlyContinue)) { $dialog.InitialDirectory = (Split-Path -Parent $Current) }
    if ($dialog.ShowDialog($script:Gui.Window)) { return $dialog.FileName }
    return $null
}

function Select-WizardGuiFolder {
    param([string]$Current)
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.ShowNewFolderButton = $true
    if ($Current -and (Test-Path -LiteralPath $Current -PathType Container)) { $dialog.SelectedPath = $Current }
    try { if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dialog.SelectedPath } }
    finally { $dialog.Dispose() }
    return $null
}

# ---------------------------------------------------------------- creation of the window

# Creates the window with all pages and fields, without showing it. Returns the context ($script:Gui). Tested by Test-SelfXWizardGui.ps1.
function New-WizardGuiWindow {
    param([string]$Culture = 'en', [string]$Theme)
    if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) { throw 'The window needs a single-threaded apartment: start it with -STA (tools\Start-SelfXPackageWizard.cmd).' }
    Initialize-WizardTexts -Folder $script:GuiFolder -Culture $Culture
    $reader = New-Object System.Xml.XmlTextReader((New-Object System.IO.StringReader((Get-WizardGuiXaml))))
    $reader.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $reader.XmlResolver = $null
    $window = [System.Windows.Markup.XamlReader]::Load($reader)
    $reader.Close()
    if (-not $Theme) { $Theme = Get-WizardGuiTheme }
    $script:Gui = [pscustomobject]@{
        Window = $window; Ui = @{}; Fields = [ordered]@{}; State = (New-WizardGuiState -ToolsFolder $script:GuiToolsFolder -Culture $Culture); Page = 0; Loading = $false
        Evaluation = $null; Extra = @{}; ShowAll = (New-Object System.Collections.Generic.HashSet[string]); Build = $null; Result = $null; ProgressRows = @{}
        Timer = $null; Theme = $Theme; AppliedAccent = $null; LogoChecked = $null; ToolCultures = (Get-WizardGuiToolCultures -CodeFolder $script:GuiCodeFolder)
        CertInfo = $null; PfxMessage = $false; Foldouts = (New-Object System.Collections.Generic.List[object]); HelpFoldouts = (New-Object System.Collections.Generic.List[object])
        FocusTarget = $null; PageMessageKind = ''; ThemeTimer = $null
    }
    $contrast = Get-WizardGuiHighContrast
    Set-WizardGuiColors -Window $window -AccentColor '' -AccentName 'Pink' -Theme $Theme -HighContrast $contrast
    $script:Gui.AppliedAccent = [pscustomobject]@{ Company = ''; Variant = 'Pink'; HighContrast = $contrast }
    $names = @('AppTitle', 'StepList', 'PageTitle', 'PageIntro', 'PageMessage', 'PageMessageText', 'PageScroll', 'WizardLanguageLabel', 'WizardLanguageHint', 'WizardLanguageBox',
        'PreviewTitle', 'LogoPreview', 'LogoPreviewText', 'AccentSwatch', 'AccentSample', 'AccentSampleLink', 'IconSwatch', 'AccentIconLabel', 'AccentNote', 'UnitsPanel', 'UnitsTitle', 'UnitsHint', 'UnitList', 'UnitsError',
        'AddUnitButton', 'RemoveUnitButton', 'UnitEditor', 'UnitEditorTitle', 'TargetsPanel', 'TargetsTitle', 'TargetsHint', 'TargetList', 'TargetsError', 'AddTargetButton', 'RemoveTargetButton',
        'TargetEditor', 'TargetEditorTitle', 'SummaryTitle', 'SummaryBox', 'BuildSettingsTitle', 'BuildButton', 'CancelBuildButton', 'ProgressList',
        'BuildStatus', 'BuildError', 'ResultText', 'ResultFilesTitle', 'ResultFilesBox', 'OpenFolderButton', 'CopyGuideButton', 'GuideTitle', 'GuideSteps', 'LoadButton', 'SaveButton',
        'NextButton', 'BackButton', 'StatusText', 'ShowAllHelp', 'SignNone', 'SignStore', 'SignFile', 'SignNoneInfo', 'SignNoneText', 'SignStorePanel', 'CertListHint', 'CertList', 'CertListEmpty',
        'CertListError', 'RefreshCertsButton', 'SignFilePanel', 'PfxPathLabel', 'PfxPathHint', 'PfxBrowseButton', 'PfxPathBox', 'PfxPasswordLabel', 'PfxPasswordHint', 'PfxOpenButton',
        'PfxPasswordBox', 'PfxStatus', 'PfxError', 'SignDetailsPanel', 'CertDetailsTitle', 'CertCard', 'CertSubject', 'CertIssuer', 'CertValid', 'CertThumbprint', 'CertCrl',
        'CertCrlWarningBox', 'CertCrlWarning')
    foreach ($page in $script:WizardGuiPages) { $names += "Page_$($page.Id)" }
    foreach ($page in @('language', 'basics', 'support', 'branding', 'ticket', 'network', 'more', 'signing', 'summary', 'unit', 'target')) { $names += "Fields_$page" }
    foreach ($name in $names) {
        $element = $window.FindName($name)
        if ($null -eq $element) { throw "The window has no element $name." }
        $script:Gui.Ui[$name] = $element
    }
    $ui = $script:Gui.Ui
    foreach ($language in @(Get-WizardLanguages -Folder $script:GuiFolder | Sort-Object @{ Expression = { $_.Culture -ne 'en' } }, Culture)) {
        $item = New-Object System.Windows.Controls.ComboBoxItem
        $item.Content = "$($language.Name) ($($language.Culture))"
        $item.Tag = $language.Culture
        $null = $ui.WizardLanguageBox.Items.Add($item)
        if ($language.Culture -eq $Culture) { $ui.WizardLanguageBox.SelectedItem = $item }
    }
    # Fields of the pages
    $questions = $script:Gui.State.Questions
    foreach ($page in $script:WizardGuiPages) {
        foreach ($id in $page.Questions) {
            $field = New-WizardGuiFieldRow -Question $questions[$id] -Scope 'answer'
            $null = $ui["Fields_$($page.Id)"].Children.Add($field.Row)
            $script:Gui.Fields[$id] = $field
        }
    }
    foreach ($id in @((Get-WizardAssignmentQuestions) | ForEach-Object { $_.Id })) {
        $field = New-WizardGuiFieldRow -Question $questions[$id] -Scope 'unit'
        $null = $ui.Fields_unit.Children.Add($field.Row)
        $script:Gui.Fields[$id] = $field
    }
    foreach ($id in 'TargetLabel', 'TargetHost', 'TargetPort', 'TargetGroup', 'TargetKind') {
        $field = New-WizardGuiFieldRow -Question $questions[$id] -Scope 'target'
        $null = $ui.Fields_target.Children.Add($field.Row)
        $script:Gui.Fields[$id] = $field
    }
    foreach ($question in $script:WizardGuiBuildQuestions) {
        $field = New-WizardGuiFieldRow -Question $question -Scope 'build'
        $null = $ui.Fields_summary.Children.Add($field.Row)
        $script:Gui.Fields[$question.Id] = $field
    }
    foreach ($question in $script:WizardGuiSigningQuestions) {
        $field = New-WizardGuiFieldRow -Question $question -Scope 'signing'
        $null = $ui.Fields_signing.Children.Add($field.Row)
        $script:Gui.Fields[$question.Id] = $field
    }
    Add-WizardGuiTerms
    $ui.SignNone.IsChecked = $true
    Register-WizardGuiEvents
    Set-WizardGuiAllValues
    Set-WizardGuiTexts
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({ Update-WizardGuiBuild })
    $script:Gui.Timer = $timer
    # B14: the title bar as soon as the window has a handle (before it is shown), and a change of Windows while the window is open.
    $window.Add_SourceInitialized({ $null = Set-WizardGuiTitleBar -Window $script:Gui.Window -Theme $script:Gui.Theme -HighContrast ([bool]$script:Gui.AppliedAccent.HighContrast) })
    $themeTimer = New-Object System.Windows.Threading.DispatcherTimer
    $themeTimer.Interval = [TimeSpan]::FromSeconds(2)
    $themeTimer.Add_Tick({
            try { $null = Update-WizardGuiTheme }
            catch { Write-WizardGuiLog "The change of the theme of Windows was not taken over ($($_.Exception.GetType().Name))." }
        })
    $script:Gui.ThemeTimer = $themeTimer
    $window.Add_Loaded({ if ($null -ne $script:Gui.ThemeTimer) { $script:Gui.ThemeTimer.Start() } })
    return $script:Gui
}

# Puts the values of the state into all fields (start, after loading answers, after changing the selected unit).
function Set-WizardGuiAllValues {
    $state = $script:Gui.State
    $evaluation = Get-WizardGuiEvaluation -State $state
    foreach ($field in $script:Gui.Fields.Values) {
        if ($field.Scope -eq 'answer') { Set-WizardGuiControlValue -Field $field -Value (Get-WizardGuiShownValue -State $state -Id $field.Id -Answers $evaluation.Answers) }
        elseif ($field.Scope -eq 'build') { Set-WizardGuiControlValue -Field $field -Value $state.Build[$field.Id] }
        elseif ($field.Scope -eq 'signing') { Set-WizardGuiControlValue -Field $field -Value $state.Signing[$field.Id] }
    }
    Set-WizardGuiUnitValues
    Set-WizardGuiTargetValues
}

function Set-WizardGuiTargetValues {
    $index = $script:Gui.Ui.TargetList.SelectedIndex
    foreach ($field in @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'target' })) {
        $value = $(if ($index -ge 0 -and $index -lt $script:Gui.State.Targets.Count) { $script:Gui.State.Targets[$index][$field.Id] } else { '' })
        Set-WizardGuiControlValue -Field $field -Value $value
    }
}

function Set-WizardGuiUnitValues {
    $index = $script:Gui.Ui.UnitList.SelectedIndex
    foreach ($field in @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'unit' })) {
        $value = $(if ($index -ge 0 -and $index -lt $script:Gui.State.Units.Count) { $script:Gui.State.Units[$index][$field.Id] } else { '' })
        Set-WizardGuiControlValue -Field $field -Value $value
    }
}

# A changed field: store the typed value in the state, check again, show. Nothing else happens here.
function Invoke-WizardGuiFieldChanged {
    param($Field)
    if ($script:Gui.Loading) { return }
    $value = Get-WizardGuiControlValue -Field $Field
    $state = $script:Gui.State
    switch ($Field.Scope) {
        'answer' { $state.Raw[$Field.Id] = $value }
        'build' { $state.Build[$Field.Id] = $value }
        'signing' { $state.Signing[$Field.Id] = $value }
        'unit' {
            $index = $script:Gui.Ui.UnitList.SelectedIndex
            if ($index -lt 0) { return }
            $state.Units[$index][$Field.Id] = $value
        }
        'target' {
            $index = $script:Gui.Ui.TargetList.SelectedIndex
            if ($index -lt 0) { return }
            $state.Targets[$index][$Field.Id] = $value
        }
    }
    if ($Field.Id -eq 'ConfigureOnly' -and $script:WizardGuiPages[$script:Gui.Page].Id -eq 'summary') { Set-WizardGuiProgress }
    Update-WizardGuiView
}

function Invoke-WizardGuiBrowse {
    param($Field)
    $target = $null
    if ($Field.Id -eq 'LogoPath') { $target = Select-WizardGuiFile -FilterTextId 'gui.logo.filter' -Current $Field.Control.Text }
    elseif ($Field.Question.Browse -eq 'tool') { $target = Select-WizardGuiFile -FilterTextId 'gui.tool.filter' -Current $Field.Control.Text }
    else { $target = Select-WizardGuiFolder -Current $Field.Control.Text }
    if ($target) { $Field.Control.Text = $target; $null = $Field.Control.Focus() }
}

# Moves the keyboard focus to an element after the list of assignments changed. The layout is brought up to date first, so an element that has
# just become visible can take the focus. FocusTarget keeps the element that was asked for (the test checks it; a window that is not shown
# cannot take the keyboard focus).
function Set-WizardGuiFocus {
    param([Parameter(Mandatory = $true)]$Element)
    $script:Gui.FocusTarget = $Element
    if ($null -ne $script:Gui.Window) { $script:Gui.Window.UpdateLayout() }
    $null = $Element.Focus()
}

function Register-WizardGuiEvents {
    $ui = $script:Gui.Ui
    # The handlers find their field by the control that raised the event (no closures: they would lose the functions of this script).
    $changed = { param($sender) foreach ($field in @($script:Gui.Fields.Values)) { if ([object]::ReferenceEquals($field.Control, $sender)) { Invoke-WizardGuiFieldChanged -Field $field } } }
    $browse = { param($sender) foreach ($field in @($script:Gui.Fields.Values)) { if ([object]::ReferenceEquals($field.Browse, $sender)) { Invoke-WizardGuiBrowse -Field $field } } }
    foreach ($field in $script:Gui.Fields.Values) {
        if ($field.Control -is [System.Windows.Controls.CheckBox]) { $field.Control.Add_Checked($changed); $field.Control.Add_Unchecked($changed) }
        elseif ($field.Control -is [System.Windows.Controls.ComboBox]) { $field.Control.Add_SelectionChanged($changed) }
        else { $field.Control.Add_TextChanged($changed) }
        if ($null -ne $field.Browse) { $field.Browse.Add_Click($browse) }
    }
    # Step 26e: the switch in the header opens or closes all explanations (F1 in a field is set up with the field). Nothing is stored: the state of
    # the switch lives in the window only (never in selfx-answers.json, the registry or a file).
    $ui.ShowAllHelp.Add_Checked({ foreach ($entry in $script:Gui.HelpFoldouts.ToArray()) { $entry.Toggle.IsChecked = $true } })
    $ui.ShowAllHelp.Add_Unchecked({ foreach ($entry in $script:Gui.HelpFoldouts.ToArray()) { $entry.Toggle.IsChecked = $false } })
    $ui.WizardLanguageBox.Add_SelectionChanged({
            if ($script:Gui.Loading) { return }
            $item = $script:Gui.Ui.WizardLanguageBox.SelectedItem
            if ($null -eq $item) { return }
            $script:Gui.State.Culture = [string]$item.Tag
            Initialize-WizardTexts -Folder $script:GuiFolder -Culture $script:Gui.State.Culture
            $script:Gui.LogoChecked = $null
            Set-WizardGuiTexts
        })
    $ui.UnitList.Add_SelectionChanged({
            if ($script:Gui.Loading) { return }
            Set-WizardGuiUnitValues
            Update-WizardGuiView
        })
    $ui.AddUnitButton.Add_Click({
            if ($script:Gui.State.Units.Count -ge $script:WizardAssignmentMax) { return }
            $script:Gui.State.Units.Add((New-WizardGuiUnit))
            Update-WizardGuiView
            $script:Gui.Ui.UnitList.SelectedIndex = $script:Gui.State.Units.Count - 1
            Set-WizardGuiFocus -Element $script:Gui.Fields['AssignmentKind'].Control
        })
    $ui.RemoveUnitButton.Add_Click({
            $index = $script:Gui.Ui.UnitList.SelectedIndex
            if ($index -lt 0) { return }
            $script:Gui.State.Units.RemoveAt($index)
            Update-WizardGuiView
            Set-WizardGuiUnitValues
            Update-WizardGuiView
            # Keyboard: the focus goes to the list (the next row is selected) or, when the list is empty, to the button that adds one.
            if ($script:Gui.State.Units.Count -gt 0) {
                $script:Gui.Ui.UnitList.SelectedIndex = [Math]::Min($index, $script:Gui.State.Units.Count - 1)
                Set-WizardGuiFocus -Element $script:Gui.Ui.UnitList
            } else { Set-WizardGuiFocus -Element $script:Gui.Ui.AddUnitButton }
        })
    $ui.TargetList.Add_SelectionChanged({
            if ($script:Gui.Loading) { return }
            Set-WizardGuiTargetValues
            Update-WizardGuiView
        })
    $ui.AddTargetButton.Add_Click({
            if ($script:Gui.State.Targets.Count -ge $script:NetMaxOwnTargets) { return }
            $script:Gui.State.Targets.Add((New-WizardGuiTarget))
            Update-WizardGuiView
            $script:Gui.Ui.TargetList.SelectedIndex = $script:Gui.State.Targets.Count - 1
            $null = $script:Gui.Fields['TargetLabel'].Control.Focus()
        })
    $ui.RemoveTargetButton.Add_Click({
            $index = $script:Gui.Ui.TargetList.SelectedIndex
            if ($index -lt 0) { return }
            $script:Gui.State.Targets.RemoveAt($index)
            Update-WizardGuiView
            Set-WizardGuiTargetValues
            Update-WizardGuiView
        })
    $ui.NextButton.Add_Click({ Invoke-WizardGuiNext })
    $ui.BackButton.Add_Click({ if ($script:Gui.Page -gt 0) { Set-WizardGuiPage -Index ($script:Gui.Page - 1) } })
    $ui.BuildButton.Add_Click({ Start-WizardGuiBuildFromWindow })
    $ui.CancelBuildButton.Add_Click({
            if ($null -eq $script:Gui.Build) { return }
            $script:Gui.Ui.CancelBuildButton.IsEnabled = $false
            $script:Gui.Ui.BuildStatus.Text = (Get-WText 'gui.build.cancelling')
            Stop-WizardGuiBuild -Build $script:Gui.Build
        })
    $ui.OpenFolderButton.Add_Click({
            $folder = "$($script:Gui.Result.OutputFolder)"
            if ($folder -and (Test-Path -LiteralPath $folder -PathType Container)) {
                Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList @(('"{0}"' -f $folder))
            }
        })
    $ui.CopyGuideButton.Add_Click({
            [System.Windows.Clipboard]::SetText("$($script:Gui.Result.GuideText)")
            $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.result.copied')
        })
    # Page signing: mode, list of the stores, PFX file. Enter in the password box opens the file (not the next page).
    $mode = {
        param($sender)
        $script:Gui.State.Signing.Mode = $(if ([object]::ReferenceEquals($sender, $script:Gui.Ui.SignStore)) { 'Store' } elseif ([object]::ReferenceEquals($sender, $script:Gui.Ui.SignFile)) { 'File' } else { 'None' })
        if ($script:Gui.State.Signing.Mode -eq 'Store' -and $script:Gui.Ui.CertList.Items.Count -eq 0) { Update-WizardGuiCertificateList }
        $script:Gui.CertInfo = $null
        Update-WizardGuiView
    }
    $ui.SignNone.Add_Checked($mode); $ui.SignStore.Add_Checked($mode); $ui.SignFile.Add_Checked($mode)
    $ui.RefreshCertsButton.Add_Click({ Update-WizardGuiCertificateList; $script:Gui.CertInfo = $null; Update-WizardGuiView })
    $ui.CertList.Add_SelectionChanged({
            if ($script:Gui.Loading) { return }
            $item = $script:Gui.Ui.CertList.SelectedItem
            $script:Gui.State.StoreCertificate = $null
            if ($null -ne $item) { foreach ($certificate in @($script:Gui.State.StoreList)) { if ($certificate.Thumbprint -eq $item.Tag) { $script:Gui.State.StoreCertificate = $certificate } } }
            $script:Gui.CertInfo = $null
            Update-WizardGuiView
        })
    $ui.PfxBrowseButton.Add_Click({
            $target = Select-WizardGuiFile -FilterTextId 'gui.sign.pfx.filter' -Current $script:Gui.Ui.PfxPathBox.Text
            if ($target) { $script:Gui.Ui.PfxPathBox.Text = $target; $null = $script:Gui.Ui.PfxPasswordBox.Focus() }
        })
    $ui.PfxOpenButton.Add_Click({ Open-WizardGuiPfx })
    $ui.PfxPasswordBox.Add_KeyDown({
            param($sender, $keys)
            if ($keys.Key -eq [System.Windows.Input.Key]::Return) { $keys.Handled = $true; Open-WizardGuiPfx }
        })
    $ui.PfxPathBox.Add_TextChanged({ $script:Gui.PfxMessage = $false })
    $ui.LoadButton.Add_Click({ Invoke-WizardGuiLoad })
    $ui.SaveButton.Add_Click({ Invoke-WizardGuiSave })
    $script:Gui.Window.Add_Closing({
            param($sender, $closing)
            if ($null -ne $script:Gui.Build) {
                $answer = [System.Windows.MessageBox]::Show($script:Gui.Window, (Get-WText 'gui.close.build'), (Get-WText 'title'), 'YesNo', 'Warning')
                if ($answer -ne 'Yes') { $closing.Cancel = $true; return }
                Stop-WizardGuiBuild -Build $script:Gui.Build
            }
            if ($null -ne $script:Gui.ThemeTimer) { $script:Gui.ThemeTimer.Stop() }
            $script:Gui.Ui.PfxPasswordBox.Clear()
        })
}

function Invoke-WizardGuiNext {
    $ui = $script:Gui.Ui
    $page = $script:WizardGuiPages[$script:Gui.Page]
    if ($page.Id -eq 'result') { $script:Gui.Window.Close(); return }
    if ($page.Id -eq 'build') { if ($script:Gui.Result) { Set-WizardGuiPage -Index (Get-WizardGuiPageIndex 'result') }; return }
    $evaluation = Get-WizardGuiEvaluation -State $script:Gui.State
    $null = Update-WizardGuiLogo
    $extra = @{}; if ($script:Gui.Extra.ContainsKey('LogoPath')) { $extra['LogoPath'] = $script:Gui.Extra['LogoPath'] }
    $errors = Get-WizardGuiPageErrors -State $script:Gui.State -PageId $page.Id -Evaluation $evaluation -ExtraErrors $extra
    if ($errors.Count -gt 0) {
        foreach ($id in $errors) { $null = $script:Gui.ShowAll.Add($id) }
        foreach ($id in $page.Questions) { $null = $script:Gui.ShowAll.Add($id) }
        if ($errors -match '^Unit\d+$') { $first = [int](($errors -match '^Unit\d+$')[0].Substring(4)); $ui.UnitList.SelectedIndex = $first }
        if ($errors -match '^Target\d+$') { $first = [int](($errors -match '^Target\d+$')[0].Substring(6)); $ui.TargetList.SelectedIndex = $first }
        Update-WizardGuiView
        $ui.PageMessageText.Text = (Get-WText 'gui.page.errors')
        $script:Gui.PageMessageKind = 'Errors'
        $ui.PageMessage.Visibility = 'Visible'
        foreach ($id in $errors) {
            $field = $script:Gui.Fields[$id]
            if ($null -eq $field -and $id -match '^Target\d+$') { $field = @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'target' -and $_.Error.Visibility -eq 'Visible' })[0] }
            if ($null -eq $field -and $id -match '^Unit\d+$') { $field = @($script:Gui.Fields.Values | Where-Object { $_.Scope -eq 'unit' -and $_.Error.Visibility -eq 'Visible' })[0] }
            if ($null -ne $field) { $null = $field.Control.Focus(); break }
            if ($id -eq 'Units') { $null = $ui.AddUnitButton.Focus(); break }
            if ($id -eq 'Targets') { $null = $ui.AddTargetButton.Focus(); break }
            if ($id -eq 'Store') { $null = $ui.CertList.Focus(); break }
            if ($id -eq 'File') { $null = $ui.PfxPathBox.Focus(); break }
        }
        return
    }
    if ($page.Id -eq 'summary') {
        try { $null = Get-WizardGuiAnswers -State $script:Gui.State }
        catch { $ui.PageMessageText.Text = $_.Exception.Message; $script:Gui.PageMessageKind = 'Text'; $ui.PageMessage.Visibility = 'Visible'; return }
    }
    Set-WizardGuiPage -Index ($script:Gui.Page + 1)
}

# W1: the suggested name of the answer file, selfx-answers-<version>.json: the version of the payload folder that the next build uses
# (Get-WizardPayloadVersion), else the version of the last build of this window; selfx-answers.json when neither is known. Loading takes any
# *.json file (the dialog only starts in the output folder).
function Get-WizardGuiAnswersFileName {
    $version = Get-WizardPayloadVersion -PayloadFolder "$($script:Gui.State.Build.Payload)".Trim()
    if (-not $version -and $null -ne $script:Gui.Result) { $version = "$($script:Gui.Result.Version)" }
    return (Get-WizardAnswersFileName -Version $version)
}

function Invoke-WizardGuiLoad {
    $path = Select-WizardGuiFile -FilterTextId 'gui.answers.filter' -Current "$($script:Gui.State.Build.Output)\selfx-answers.json"
    if (-not $path) { return }
    try { $language = Import-WizardGuiAnswers -State $script:Gui.State -Path $path }
    catch { $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.answers.unreadable' @($_.Exception.Message)); return }
    $script:Gui.ShowAll.Clear()
    foreach ($key in $script:Gui.State.Raw.Keys) { $null = $script:Gui.ShowAll.Add($key) }
    $script:Gui.Ui.UnitList.SelectedIndex = -1
    $script:Gui.Ui.TargetList.SelectedIndex = -1
    Set-WizardGuiAllValues
    Update-WizardGuiView
    $available = @(Get-WizardLanguages -Folder $script:GuiFolder | ForEach-Object { $_.Culture })
    if ($language -and $available -contains $language -and $language -ne $script:Gui.State.Culture) {
        foreach ($item in $script:Gui.Ui.WizardLanguageBox.Items) { if ($item.Tag -eq $language) { $script:Gui.Ui.WizardLanguageBox.SelectedItem = $item } }
    }
    $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.answers.loaded' @((Split-Path -Leaf $path)))
}

function Invoke-WizardGuiSave {
    try { $answers = Get-WizardGuiAnswers -State $script:Gui.State }
    catch { $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.answers.invalid'); return }
    $name = Get-WizardGuiAnswersFileName
    $path = Select-WizardGuiFile -FilterTextId 'gui.answers.filter' -Current "$($script:Gui.State.Build.Output)\$name" -Save -FileName $name
    if (-not $path) { return }
    Save-WizardAnswers -Path $path -Answers $answers -Language $script:Gui.State.Culture -TimestampServer (Get-WizardGuiSavedTimestamp -State $script:Gui.State)
    $script:Gui.Ui.StatusText.Text = (Get-WText 'gui.answers.saved' @((Split-Path -Leaf $path)))
}

function Show-SelfXWizardGui {
    param([string]$Culture)
    if (-not $Culture) {
        $Culture = 'en'
        $ui = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName
        if (@(Get-WizardLanguages -Folder $script:GuiFolder | ForEach-Object { $_.Culture }) -contains $ui) { $Culture = $ui }
    }
    # B7: stop with a plain message when Windows PowerShell 5.1 took its core modules from a PowerShell 7 module path.
    Initialize-WizardTexts -Folder $script:GuiFolder -Culture $Culture
    Assert-WizardCoreModules
    $null = Initialize-WizardGuiNative -ToolsFolder $script:GuiToolsFolder
    $context = New-WizardGuiWindow -Culture $Culture
    Set-WizardGuiPage -Index 0
    try { $null = $context.Window.ShowDialog() }
    finally {
        if ($null -ne $context.Build) { Close-WizardGuiBuild -Build $context.Build }
        # The certificates (and the key of an opened PFX file, which lives only in memory) are released.
        Clear-WizardGuiCertificates -State $context.State
    }
}

if (-not $script:GuiIsDotSourced) {
    try { Show-SelfXWizardGui; exit 0 }
    catch {
        $message = "SelfX package wizard: $($_.Exception.Message)"
        # No message box (no desktop, WPF missing): one console line that must not fail itself (Write-WizardError falls back to 'Error:' and Yellow).
        try { $null = [System.Windows.MessageBox]::Show($message, 'SelfX', 'OK', 'Error') }
        catch { if (Get-Command -Name Write-WizardError -CommandType Function -ErrorAction SilentlyContinue) { Write-WizardError $message } else { Write-Host ('Error: ' + $message) } }
        exit 1
    }
}
