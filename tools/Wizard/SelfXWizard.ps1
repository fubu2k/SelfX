<#
.SYNOPSIS
    Functions of the SelfX package wizard (tools\New-SelfXPackage.ps1): texts, validation, patching of the settings
    files, generation of the ticket configuration, the Intune scripts and the instructions.

.NOTES
    Name    : SelfXWizard.ps1
    Package : tools
    Context : Build machine (administrator of the package; not installed, not shipped)
    Version : 3.2.9
    Works in Windows PowerShell 5.1 and PowerShell 7. The file only defines functions; it changes nothing when it is
    dot-sourced. Test-SelfXPackageWizard.ps1 tests it.

    Invoke-SelfXPackageBuild does everything of a package build in one run, without a question: it checks the payload, copies it,
    writes the settings and the logo, signs (optional), writes the file lists and catalogs, packs, writes the detection script, the
    AppLocker / App Control files, the scripts for Intune and the instructions. Progress goes to a callback (step id, text), an error
    is an exception with a plain text. The result appears in the output folder in one piece: an abort leaves no half-finished folder.
    The answers (the content of selfx-answers.json) never contain a password or a key; the certificate is a parameter of the function.

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Package layout App\Config, ASR step in the instructions
    3.1.1    2026-11-27  fubu2k               Invoke-SelfXPackageBuild (one-step build on the unpacked payload archive), logo check by file header,
                                              answers AppLockerRules and WdacBasePolicyId, -TrustedSigner in the instructions
    3.1.2    2026-11-27  fubu2k               Get-WizardBuildDefaults and Invoke-SelfXWizardBuild: default paths and the build of the repository
                                              package, shared by New-SelfXPackage.ps1 and the window SelfXWizardGui.ps1; Read-WizardLogo (the
                                              check of Copy-WizardLogo, also used by the logo preview of the window); several platform scripts
                                              are listed one per line in the instructions and in the result (they were joined into one line)
    3.1.3    2026-11-27  fubu2k               Instructions as steps with values to copy (Get-SelfXIntuneGuideSteps); trust mode Signature: events
                                              4006/4007, refused signature without Install.log, change of the certificate; -AdditionalSigner;
                                              Get-WizardCertificateInfo (certificate and revocation list addresses for the window)
    3.1.4    2026-11-27  fubu2k               -PackageKind (Full, FullSeparateConfig, ConfigOnly): the configuration package (Install.ps1, Detection.ps1, Config; MinCodeVersion;
                                              SelfX-Config-<version> names), the detection kind of the full package of a setup with a configuration
                                              package, and the instructions for both (Supersedence explained)
    3.1.5    2026-11-27  fubu2k               Network targets: answers NetworkEnabled, NetworkMicrosoft, NetworkHostNames and NetworkTargets (kind netTarget), Set-SelfXNetworkTestConfig
                                              writes Network_Test_Config.xml (settings and own targets next to the delivered Microsoft targets)
    3.1.6    2026-11-27  fubu2k               Question EnvironmentMode (Where does SelfX run? Client or TerminalServer) writes Environment_Mode
    3.1.7    2026-11-28  fubu2k               Question TerminalServerHealth (Off or AdminOnly, only with TerminalServer) writes TerminalServer_Health
    3.1.8    2026-11-28  fubu2k               Question TargetOS (Windows11 or WindowsServer) instead of EnvironmentMode: SelfX takes the mode from Windows, so
                                              Environment_Mode is no longer written; TerminalServerHealth only for WindowsServer; for WindowsServer the
                                              instructions describe the installation without Intune (by hand or Configuration Manager), file
                                              SelfX-Server-Guide.<language>.txt
    3.1.9    2026-11-28  fubu2k               Question TerminalServerSupportMail (required for WindowsServer) writes TerminalServer_Support_Mail
    3.1.10   2026-11-28  fubu2k               Package for WindowsServer: no step 'pack', no .intunewin file and no IntuneWinAppUtil.exe needed (Intune cannot install apps
                                              on Windows Server); the instructions of the server package do not name the .intunewin file
    3.1.11   2026-11-28  fubu2k               Defender ASR exclusion: five files (SelfXDisturb.dll added, guide texts de and en)
    3.1.12   2026-11-28  fubu2k               Question DisturbWarning (hint before disruptive actions, default yes) writes Disturb_Warning
    3.1.13   2026-11-28  fubu2k               Time stamp: kind 'timestamp' (at most 300 characters), build setting TimestampServer in selfx-answers.json
                                              (Get-WizardAnswerFileTimestamp, Save-WizardAnswers -TimestampServer; never in a settings file),
                                              -NoTimestamp (a signature without time stamp needs the explicit confirmation), test signature with the
                                              service before the package is signed (Assert-SelfXTimestampService)
    3.1.14   2026-11-28  fubu2k               Monitoring: question HealthRemediation (not for WindowsServer) copies tools\Intune\Detect-SelfXHealth.ps1
                                              into the output folder (signed in the mode Signature); question HealthInventory writes Inventory
                                              Enabled into Health_Config.xml (Set-SelfXHealthInventory) and copies SelfX-Inventory-DCR.json; guide
                                              step 'monitoring'; result MonitoringFiles
    3.1.15   2026-11-28  fubu2k               Question GreetingName (FirstName or Off, default FirstName) on the page Basics writes Greeting_Name
    3.1.16   2026-11-28  fubu2k               Defender ASR exclusion: six files (SelfXNative.dll added, guide texts de and en)
    3.1.17   2026-11-29  fubu2k               Defender ASR exclusion: seven files (SelfX.Assist.exe added, guide texts de and en)
    3.1.17   2026-11-28  fubu2k               Questions ProviderName and ProviderUrl (page Basics) write Provider_Name and Provider_Url; units get the
                                              optional fields UnitPhone and UnitHours (Phone and Hours in Ticket_Config.xml); CopilotEnabled is not
                                              asked for TargetOS = WindowsServer (Copilot Chat is not offered on a terminal server)
    3.1.18   2026-11-28  fubu2k               Page "AI help (on-premises)" (TargetOS = Windows11): questions Assist* and AiEntryMode write Assist_Config.xml and
                                              Ai_EntryMode; the answers are checked with the same rules as SelfX (Sources\AssistPolicy.ps1, Get-SelfXAssistPolicy);
                                              real data (Identified) needs the notice and the confirmation AssistIdentifiedConfirm, which is never saved in
                                              selfx-answers.json; MustBeTrue questions
    3.1.19   2026-11-29  fubu2k               Page "AI help (on-premises)" removed with the on-premises AI interface (no Assist* questions, no AiEntryMode,
                                              no Assist_Config.xml, no Ai_EntryMode); Defender ASR exclusion: six files (SelfX.Assist.exe removed)
    3.1.20   2026-11-29  fubu2k               Windows SDK projection removed: question GreetingName removed (the greeting is neutral); an answer file with
                                              GreetingName is still read (value checked, then skipped with a hint: Remove-WizardRetiredAnswers); Defender
                                              ASR exclusion: five files (SelfXWinRT.dll removed); signature mode refuses a file that already has a valid
                                              signature of another signer (Test-SelfXForeignSignature)
    3.1.21   2026-11-29  fubu2k               Product name SelfX Service: default of the question ToolName is SelfX Service (written to Tool_Name and Shortcut_Name)
    3.1.22   2026-11-30  fubu2k               Question TerminalServerRemoteHelp (Off or On, only for WindowsServer) writes TerminalServer_RemoteHelp
    3.1.23   2026-11-30  fubu2k               Question UiAccent (Pink or Blue, default Pink; branding page) writes Ui_Accent; the company color stays the separate
                                              optional answer AccentColor (Brand_*)
    3.1.24   2026-11-30  fubu2k               Step 26e: every question has File, Settings and Doc (what an answer writes and where it is documented);
                                              explanations <Id>.help.for/where/example/empty (Get-WizardHelpFacts, Write-WizardHelp); a question mark
                                              shows them in the interactive console and is refused in an answer file for choice, number and yes/no fields
    3.1.25   2026-12-01  fubu2k               Step 26e correction: no default line for a question without a Default key; control characters removed from every
                                              help text in the console; help texts of the ticket routing, subject, accent color and organisation name corrected
    3.1.26   2026-12-01  fubu2k               Step 26e-2: Get-WizardHelpIdList covers every question (main, unit and target questions), not only four sections; one constant WizardOuMaxLength (150) for the OU entry limit in ConvertTo-WizardValue and Test-WizardUnitValues (was 150 and 250)
    3.1.27   2026-12-01  fubu2k               Retired answers removed (Remove-WizardRetiredAnswers, GreetingName): an answer file with GreetingName is an unknown answer
    3.1.28   2026-12-01  fubu2k               Ticket routing by assignments: one group tag or one OU, optional category, required support mail, optional
                                              Cc, phone and hours (questions Assignment*, answer file key Assignments, at most 200, no duplicate); the
                                              questions HybridJoin, UseGroupTags and UseDeviceClass and the units (Units, Unit*) are gone, an answer file
                                              with them is refused with a plain message; Ticket_Config.xml: one unit per contact (automatic Id), rules with
                                              category first, Match on OU as whole components, checked with Read-SelfXTicketConfig after writing; platform
                                              scripts Set-SelfXGroupTag-<tag>.ps1 and Set-SelfXCategory-<category>.ps1 (each sets only its own value, none
                                              sets TicketMail or TicketCc; file name collisions stop the build); guide with the dynamic group rule per
                                              script and a table of the assignments; summary in the order the assignments are checked
    3.1.28   2026-12-01  fubu2k               Test-WizardTicketConfigFile compares the rules read back with the written ones (number, number with
                                              category, components of every OU) and stops with a plain message when the reader of the package is
                                              older; Test-WizardAssignmentList finds script name collisions before the build (rows, no values);
                                              support hours of an assignment refuse the characters SelfX does not show (WizardDisplayTextForbidden);
                                              console: a duplicate or a collision asks the assignment again from the kind; Assignments in an
                                              answer file without TicketEnabled and MultiOrg are refused
    3.1.29   2026-12-02  fubu2k               B7: Assert-WizardCoreModules stops with a plain message when Windows PowerShell 5.1 takes a core module from
                                              outside its own folder (module path of a PowerShell 7 session); the rule scripts start through
                                              Invoke-SelfXWindowsPowerShell (no PSModulePath)
    3.1.30   2026-12-02  fubu2k               B11: console colors of the explanation and question lines in one table (WizardConsoleColors);
                                              DarkGray and DarkCyan replaced (4.5:1 on the blue of Windows PowerShell 5.1, classic and Terminal)
    3.1.31   2026-12-02  fubu2k               B11: explanation lines in Green instead of Gray (Gray is too close to the body text); the warning lines of
                                              Get-WizardAnswer take their color from the table too (key Warning), no fixed color left in Write-WizardHelp
                                              and Get-WizardAnswer
    3.1.32   2026-12-02  fubu2k               B-7: choice texts for the network target groups and kinds (ChoiceTexts); the summary shows Ja/Nein, the texts of the
                                              choices and a translated network target line; the errors of an answer file come from the language files (err.*);
                                              Get-WText loads English when no texts are initialized; one copy button text per folder (gui.copy.folder.*)
    3.1.33   2026-12-02  fubu2k               B-7 review: texts of the answer file errors in the language file (assignments, targets, old answers, unknown answer, missing
                                              or invalid file); the summary shows the label and the answer name in brackets (Get-WizardSummary)
    3.1.34   2026-12-02  fubu2k               The summary is sorted by the label of the language, not by the name of the answer (Get-WizardSummary)
    3.1.35   2026-12-03  fubu2k               B-9b: error lines of the console use the color table (Error, Yellow; Red reaches only 3.8 to 3.9:1 on the 5.1 blue) and start with error.prefix
    3.1.36   2026-12-03  fubu2k               B-9b review: Get-WizardErrorPrefix and Write-WizardError (an error line never fails itself: prefix Error: and Yellow as the
                                              fallback); the hint after a duplicate assignment is part of its error line
    3.1.37   2026-12-03  fubu2k               B-9b review: Get-WizardJsonErrorLine (line of a broken answer file, no technical text of the parser); an error of the
                                              list of assignments is shown as it is, not as "This value is not valid"
    3.1.38   2026-12-03  fubu2k               B54: questions HealthIme, HealthDefender and HealthBitLocker (default yes) write Enabled of the
                                              elements IME, Defender and BitLocker into Health_Config.xml (Set-SelfXHealthEnabled; a missing element
                                              stays when the check stays on); Set-SelfXHealthInventory uses the same function
    3.1.39   2026-12-03  fubu2k               B54 review: a missing element IME, Defender or BitLocker and the answer no: Set-SelfXHealthEnabled adds it
                                              (after Inventory, else first child of HealthConfig, own line, indentation of the neighbour line); Inventory
                                              is never added; HealthIme defaults to no for WindowsServer
    3.2.0    2026-12-03  fubu2k               W1: the answer file of a run is selfx-answers-<version>.json (Get-WizardAnswersFileName, result AnswersFile);
                                              an output folder with selfx-answers.json or selfx-answers-<version>.json is an earlier result
                                              (Test-WizardAnswersFileName, strict name); Get-WizardPayloadVersion for the save dialog of the window
    3.2.1    2026-12-04  fubu2k               R5b-R: question TerminalServerTray (Off or On, only for WindowsServer, default Off) writes
                                              TerminalServer_Tray; Windows11 writes nothing
    3.2.2    2026-12-04  fubu2k               R6b, R6b-R5: the step Program of the guide of the full package and of the configuration package names the
                                              return codes (guide.s2d: 1618 retry, a required app again within about 24 hours, where the reason is)
    3.2.3    2026-12-04  fubu2k               R4: question ShowSupportPhone (phone numbers in the help window, default yes) writes Show_Support_Phone; an answer
                                              file without it keeps yes. The summary says that policies (group policy or Intune) come before the answers
    3.2.4    2026-12-06  fubu2k               F4/F55: the work folder is created private (New-SelfXPrivateFolder); the work folder, the earlier output folder and the
                                              temporary payload are deleted only when no other account can change them (Test-SelfXPrivateTree), without
                                              following a link (Remove-SelfXTreeNoLink); otherwise they stay and a warning names them. No recursive delete by path
    3.2.5    2026-12-07  fubu2k               F3: question SupportAgent (kind agent, only for Windows11) writes Support_Agent; SupportTeams and the kind teams are
                                              gone: an empty SupportTeams in an answer file is skipped, a value is refused with its reason (err.retired.teams)
    3.2.6    2026-12-07  fubu2k               F5: questions NetworkDrives (Drives in Network_Test_Config.xml) and NetworkDrivePaths (SystemInfo_Drive_Paths), both off by
                                              default; an answer file without them keeps them off
    3.2.7    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.2.8    2026-12-25  fubu2k               The result replaces the output folder with a move that fails when the name exists, and the folder
                                              must then be the private one that was built
    3.2.9    2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
#>

$script:WizardFolder = $(if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path })
$script:WizardToolsFolder = Split-Path -Parent $script:WizardFolder
# File classes, file lists, payload and packaging functions; the signing library. Both only define functions.
. (Join-Path $script:WizardToolsFolder 'SelfXPackage.Common.ps1')
. (Join-Path $script:WizardToolsFolder 'SelfXSigning.ps1')

$script:WizardTexts = @{}
$script:WizardAnswerFile = $null
$script:WizardInteractive = $true

# The files of SelfX that the guide names for a per-rule exclusion of the Defender ASR rule for executable files (installed below
# %ProgramFiles%\SelfXService\App). Exactly these five, no folder and no wildcard; docs\Installation.md lists the same files.
$script:SelfXAsrExclusionFiles = @(
    'C:\Program Files\SelfXService\App\SelfXService.exe',
    'C:\Program Files\SelfXService\App\SelfX.exe',
    'C:\Program Files\SelfXService\App\Audio\SelfXAudio.dll',
    'C:\Program Files\SelfXService\App\Disturb\SelfXDisturb.dll',
    'C:\Program Files\SelfXService\App\Native\SelfXNative.dll'
)

# ---------------------------------------------------------------- texts

function Get-WizardLanguages {
    param([string]$Folder)
    foreach ($file in @(Get-ChildItem -LiteralPath $Folder -Filter 'Wizard.*.xml' -File)) {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load($file.FullName)
        [pscustomobject]@{ Culture = $doc.DocumentElement.GetAttribute('Culture'); Name = $doc.DocumentElement.GetAttribute('Name'); Path = $file.FullName }
    }
}

function Read-WizardTextFile {
    param([string]$Path)
    $table = @{}
    $doc = New-Object System.Xml.XmlDocument
    $doc.XmlResolver = $null
    $doc.Load($Path)
    foreach ($node in @($doc.SelectNodes('/Wizard_Language/T'))) {
        $id = $node.GetAttribute('Id')
        if ($id) { $table[$id] = $node.InnerText }
    }
    return $table
}

# English is the base; the language file overrides it. Unknown cultures fall back to the neutral culture, then to English.
function Initialize-WizardTexts {
    param([string]$Folder, [string]$Culture = 'en')
    $texts = Read-WizardTextFile -Path (Join-Path $Folder 'Wizard.en.xml')
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($Culture -match '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$') {
        $candidates.Add($Culture)
        if ($Culture.Contains('-')) { $candidates.Add($Culture.Split('-')[0]) }
    }
    foreach ($name in $candidates) {
        $path = Join-Path $Folder "Wizard.$name.xml"
        if ($name -ne 'en' -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            foreach ($pair in (Read-WizardTextFile -Path $path).GetEnumerator()) { if ($pair.Value) { $texts[$pair.Key] = $pair.Value } }
            break
        }
    }
    $script:WizardTexts = $texts
}

function Get-WText {
    param([Parameter(Mandatory = $true)][string]$Id, [object[]]$Arguments = @())
    # Nothing initialized (a test or a script that loads only the functions): the English texts, so that no message is shown as [Id].
    if ($script:WizardTexts.Count -eq 0) { Initialize-WizardTexts -Folder $PSScriptRoot -Culture 'en' }
    $text = $script:WizardTexts[$Id]
    if ($null -eq $text) { return "[$Id]" }
    if ($Arguments.Count -gt 0) { return ($text -f $Arguments) }
    return $text
}

# The core modules of Windows PowerShell and one cmdlet of each. A PowerShell 7 session hands its module folders on to a Windows PowerShell 5.1
# that is started below it (for example through cmd.exe); 5.1 then takes these modules from the PowerShell 7 folders, cannot load them and does
# not find the cmdlets (Get-FileHash is the first one the wizard needs).
$script:WizardCoreModules = [ordered]@{
    'Microsoft.PowerShell.Utility'    = 'Get-FileHash'
    'Microsoft.PowerShell.Management' = 'Get-ChildItem'
    'Microsoft.PowerShell.Security'   = 'Get-AuthenticodeSignature'
}

# Returns the names of the core modules that Windows PowerShell 5.1 does not take from its own folder (the first module found is not below
# $PSHOME, the module is not found, or its cmdlet cannot be found). Only the edition Desktop (5.1) is checked; PowerShell 7 returns nothing.
# FindModule and FindCommand are replaced by the tests.
function Get-WizardForeignCoreModule {
    [CmdletBinding()]
    param(
        [string]$Edition = $PSVersionTable.PSEdition,
        [string]$ShellHome = $PSHOME,
        [scriptblock]$FindModule = { param($Name) Get-Module -Name $Name -ListAvailable -ErrorAction SilentlyContinue | Select-Object -First 1 },
        [scriptblock]$FindCommand = { param($Name) Get-Command -Name $Name -ErrorAction SilentlyContinue | Select-Object -First 1 }
    )
    $foreign = New-Object System.Collections.Generic.List[string]
    if ($Edition -ne 'Desktop') { return }
    $ownFolder = [IO.Path]::GetFullPath($ShellHome).TrimEnd('\') + '\'
    foreach ($name in $script:WizardCoreModules.Keys) {
        $inOwnFolder = $false
        try {
            $module = & $FindModule $name
            if ($null -ne $module -and "$($module.ModuleBase)" -ne '') {
                $base = [IO.Path]::GetFullPath("$($module.ModuleBase)").TrimEnd('\') + '\'
                $inOwnFolder = $base.StartsWith($ownFolder, [StringComparison]::OrdinalIgnoreCase)
            }
            if ($inOwnFolder -and $null -eq (& $FindCommand $script:WizardCoreModules[$name])) { $inOwnFolder = $false }
        }
        catch { $inOwnFolder = $false }
        if (-not $inOwnFolder) { $foreign.Add($name) }
    }
    return $foreign.ToArray()
}

# Stops with a plain message (module names only, no path) when Get-WizardForeignCoreModule finds a core module of another PowerShell. The texts
# must be loaded (Initialize-WizardTexts). Called first by the console wizard and by the window.
function Assert-WizardCoreModules {
    [CmdletBinding()]
    param(
        [string]$Edition = $PSVersionTable.PSEdition,
        [string]$ShellHome = $PSHOME,
        [scriptblock]$FindModule,
        [scriptblock]$FindCommand
    )
    $arguments = @{ Edition = $Edition; ShellHome = $ShellHome }
    if ($FindModule) { $arguments.FindModule = $FindModule }
    if ($FindCommand) { $arguments.FindCommand = $FindCommand }
    $foreign = @(Get-WizardForeignCoreModule @arguments)
    if ($foreign.Count -gt 0) { throw (Get-WText 'modules.foreign' @(($foreign -join ', '))) }
}

# ---------------------------------------------------------------- validation

$script:WizardMaxLogoBytes = 2MB
$script:MailPattern = '^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,}\z'
# ID of the support agent: the same rule as Test-SelfXAgentId in Sources\SupportLinks.ps1 (Test-SelfXPackageWizard.ps1 compares both).
$script:AgentIdPattern = '^[A-Za-z]_[A-Za-z0-9][A-Za-z0-9-]{0,63}\.[A-Za-z0-9][A-Za-z0-9-]{0,63}\z'
$script:TagPattern = '^[A-Za-z0-9._ -]{1,64}\z'
# Assignments of the ticket routing: the kind (one group tag or one OU), the limit of an OU (the same 400 characters as the OU that
# Sources\TicketMail.ps1 reads from the device) and the number of assignments.
$script:WizardAssignmentKinds = @('GroupTag', 'OU')
$script:WizardOuMaxLength = 400
$script:WizardAssignmentMax = 200
# Characters that SelfX does not show in a text of the help window (ConvertTo-SelfXSupportHours in Sources\TicketMail.ps1): control characters, the
# marks that change the reading direction and line separators. Must stay the same as $script:SelfXDisplayTextForbidden there (the test compares both).
$script:WizardDisplayTextForbidden = '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069\uFEFF]'
# Network targets (Network_Test_Config.xml): the same rules as Read-SelfXNetworkTestConfig in Sources\SystemInfo.ps1.
$script:NetLabelPattern = '^[A-Za-z0-9._ -]{1,40}\z'
$script:NetHostPattern = '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\z'
$script:NetGroups = @('Local', 'Internet', 'Microsoft', 'Company')
$script:NetKinds = @('Vpn', 'Intranet')
$script:NetMaxTargets = 12
# The Microsoft targets that Network_Test_Config.xml is delivered with (Test-SelfXPackageWizard.ps1 compares this with the file). Own targets: at most the rest.
$script:NetDeliveredTargets = 4
$script:NetMaxOwnTargets = $script:NetMaxTargets - $script:NetDeliveredTargets

function Test-WizardText {
    param([string]$Value, [int]$MaxLength)
    return ($Value.Length -le $MaxLength -and $Value -notmatch '[\x00-\x1F\x7F]')
}

# Returns the normalized value or throws a message that names the problem (without the value).
function ConvertTo-WizardValue {
    param([Parameter(Mandatory = $true)][string]$Kind, [AllowNull()][object]$Value, [string[]]$Choices = @(), [int]$Min = 0, [int]$Max = 0)
    $text = if ($null -eq $Value) { '' } else { ("$Value").Trim() }
    switch ($Kind) {
        'bool' {
            if ($Value -is [bool]) { return $Value }
            if ($text -match '^(j|ja|y|yes|true|1)$') { return $true }
            if ($text -match '^(n|nein|no|false|0)$') { return $false }
            throw (Get-WText 'err.yesno')
        }
        'text' { if (-not (Test-WizardText $text $Max)) { throw (Get-WText 'err.text' @($Max)) }; return $text }
        'mail' {
            if ($text -eq '') { return '' }
            if ($text -notmatch $script:MailPattern) { throw (Get-WText 'err.mail') }
            return $text
        }
        'url' {
            if ($text -eq '') { return '' }
            $uri = $null
            if ($text.Length -gt 490 -or $text -notmatch '^https://[^\s<>"'']+\z' -or -not [Uri]::TryCreate($text, [UriKind]::Absolute, [ref]$uri) -or $uri.UserInfo) { throw (Get-WText 'err.url') }
            return $text
        }
        'agent' {
            if ($text -ne '' -and $text -cnotmatch $script:AgentIdPattern) { throw (Get-WText 'err.agent') }
            return $text
        }
        'timestamp' {
            # Address of a time stamp service (build setting only): empty, or what Test-SelfXTimestampUrl accepts.
            if ($text -eq '') { return '' }
            if (-not (Test-SelfXTimestampUrl $text)) { throw (Get-WText 'err.timestamp' @($script:SelfXTimestampUrlMaxLength)) }
            return $text
        }
        'guid' {
            if ($text -eq '') { return '' }
            $guid = [guid]::Empty
            if (-not [guid]::TryParse($text, [ref]$guid) -or $guid -eq [guid]::Empty) { throw (Get-WText 'err.guid') }
            return $guid.ToString('D')
        }
        'phone' { if ($text -ne '' -and $text -notmatch '^[0-9+()./ -]{3,30}\z') { throw (Get-WText 'err.phone')}; return $text }
        'color' { if ($text -ne '' -and $text -notmatch '^#[0-9A-Fa-f]{6}\z') { throw '#RRGGBB' }; return $text.ToUpperInvariant() }
        'culture' { if ($text -notmatch '^(Auto|[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2})\z') { throw (Get-WText 'err.culture') }; return $text }
        'tag' { if ($text -notmatch '^[A-Za-z0-9._-]{1,20}\z') { throw (Get-WText 'err.tag') }; return $text }
        'category' { if ($text -ne '' -and $text -notmatch $script:TagPattern) { throw (Get-WText 'err.category') }; return $text }
        'int' {
            $number = 0
            if (-not [int]::TryParse($text, [ref]$number) -or $number -lt $Min -or $number -gt $Max) { throw (Get-WText 'err.int' @($Min, $Max)) }
            return $number
        }
        'choice' {
            foreach ($choice in $Choices) { if ($choice -ieq $text) { return $choice } }
            throw (Get-WText 'err.choice' @(($Choices -join ', ')))
        }
        'netTarget' {
            # One network target (object or hashtable with Label, Host, Port, Group, Kind). Port 0 or empty = name lookup only.
            if ($null -eq $Value -or $Value -is [string]) { throw (Get-WText 'err.target') }
            $field = { param([string]$n) if ($Value -is [System.Collections.IDictionary]) { if ($Value.Contains($n)) { return "$($Value[$n])".Trim() } } elseif ($null -ne $Value.PSObject.Properties[$n]) { return "$($Value.$n)".Trim() }; return '' }
            $label = & $field 'Label'; $hostName = & $field 'Host'; $portText = & $field 'Port'; $groupText = & $field 'Group'; $kindText = & $field 'Kind'
            if ($label -notmatch $script:NetLabelPattern) { throw (Get-WText 'err.target.label') }
            if ($hostName.Length -gt 253 -or $hostName -notmatch $script:NetHostPattern) { throw (Get-WText 'err.target.host') }
            $port = 0
            if ($portText -ne '' -and -not ([int]::TryParse($portText, [ref]$port) -and $port -ge 0 -and $port -le 65535)) { throw (Get-WText 'err.target.port') }
            if ($hostName -match '^\d{1,3}(\.\d{1,3}){3}\z') {
                $address = $null
                if (-not [Net.IPAddress]::TryParse($hostName, [ref]$address)) { throw (Get-WText 'err.target.ipv4') }
                if ($port -eq 0) { throw (Get-WText 'err.target.ipv4port') }
            }
            $group = $null
            foreach ($candidate in $script:NetGroups) { if ($candidate -ieq $groupText) { $group = $candidate } }
            if (-not $group) { throw (Get-WText 'err.target.group' @(($script:NetGroups -join ', '))) }
            $kind = ''
            if ($kindText -ne '' -and $kindText -ine 'None') {
                foreach ($candidate in $script:NetKinds) { if ($candidate -ieq $kindText) { $kind = $candidate } }
                if (-not $kind) { throw (Get-WText 'err.target.kind' @(($script:NetKinds -join ', '))) }
                if ($group -ne 'Company') { throw (Get-WText 'err.target.kindgroup') }
            }
            return [pscustomobject]@{ Label = $label; Host = $hostName; Port = $port; Group = $group; Kind = $kind }
        }
    }
    throw "unknown kind $Kind"
}

# One OU of an assignment: one or more components OU=... or CN=... separated by commas (an escaped comma \, belongs to the name), no
# control characters, at most WizardOuMaxLength characters, no DC= part. Returns the components joined with commas, without the spaces
# around = and , (the type in capitals), or throws a message that names the problem (without the value).
function ConvertTo-WizardOuValue {
    param([AllowNull()][AllowEmptyString()][string]$Value)
    $text = "$Value".Trim()
    if (-not $text) { throw (Get-WText 'err.ou.empty') }
    if ($text.Length -gt $script:WizardOuMaxLength -or $text -match '[\x00-\x1F\x7F]') { throw (Get-WText 'err.ou.length' @($script:WizardOuMaxLength)) }
    $parts = New-Object System.Collections.Generic.List[string]
    $current = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $text.Length; $i++) {
        $char = $text[$i]
        if ($char -eq '\' -and ($i + 1) -lt $text.Length) {
            [void]$current.Append($char)
            [void]$current.Append($text[$i + 1])
            $i++
            continue
        }
        if ($char -eq ',') { $parts.Add($current.ToString()); [void]$current.Clear(); continue }
        [void]$current.Append($char)
    }
    $parts.Add($current.ToString())
    $components = New-Object System.Collections.Generic.List[string]
    foreach ($part in $parts) {
        if ($part -notmatch '^\s*(?<type>[A-Za-z]+)\s*=\s*(?<name>.*?)\s*\z') { throw (Get-WText 'err.ou.part') }
        $type = $Matches['type'].ToUpperInvariant()
        $name = $Matches['name']
        if ($type -ne 'OU' -and $type -ne 'CN') { throw (Get-WText 'err.ou.type') }
        if (-not $name) { throw (Get-WText 'err.ou.name') }
        # A backslash at the end would escape the comma or the end of the text.
        if ((($name.Length - $name.TrimEnd('\').Length) % 2) -eq 1) { throw (Get-WText 'err.ou.backslash') }
        $components.Add("$type=$name")
    }
    return ($components -join ',')
}

# The problems of one assignment by question id (an empty table is fine). Messages name the problem, never the value.
function Get-WizardAssignmentProblems {
    param([Parameter(Mandatory = $true)]$Assignment)
    $problems = [ordered]@{}
    $kind = "$($Assignment.Kind)"
    $value = "$($Assignment.Value)".Trim()
    if ($script:WizardAssignmentKinds -cnotcontains $kind) { $problems['AssignmentKind'] = (Get-WText 'err.assign.kind') }
    elseif ($kind -eq 'GroupTag') {
        if ($value -notmatch $script:TagPattern) { $problems['AssignmentValue'] = (Get-WText 'err.assign.tag') }
    } else {
        try { $null = ConvertTo-WizardOuValue $value } catch { $problems['AssignmentValue'] = (Get-WText 'err.assign.ou' @($_.Exception.Message)) }
    }
    $category = "$($Assignment.Category)".Trim()
    if ($category -and $category -notmatch $script:TagPattern) { $problems['AssignmentCategory'] = (Get-WText 'err.assign.category') }
    if ("$($Assignment.Mail)".Trim() -notmatch $script:MailPattern) { $problems['AssignmentMail'] = (Get-WText 'err.assign.mail') }
    $cc = "$($Assignment.Cc)".Trim()
    if ($cc -and $cc -notmatch $script:MailPattern) { $problems['AssignmentCc'] = (Get-WText 'err.assign.cc') }
    $phone = "$($Assignment.Phone)".Trim()
    if ($phone -and $phone -notmatch '^[0-9+()./ -]{3,30}\z') { $problems['AssignmentPhone'] = (Get-WText 'err.assign.phone') }
    $hours = "$($Assignment.Hours)".Trim()
    if ($hours.Length -gt 60 -or $hours -match $script:WizardDisplayTextForbidden) { $problems['AssignmentHours'] = (Get-WText 'err.assign.hours') }
    return $problems
}

function Test-WizardAssignmentValues {
    param([Parameter(Mandatory = $true)]$Assignment)
    $problems = Get-WizardAssignmentProblems -Assignment $Assignment
    if ($problems.Count) { throw "$(@($problems.Values)[0])" }
}

# What makes two assignments the same: kind, value (an OU by its components) and category; upper and lower case count as equal.
function Get-WizardAssignmentKey {
    param([Parameter(Mandatory = $true)]$Assignment)
    $value = "$($Assignment.Value)".Trim()
    if ("$($Assignment.Kind)" -eq 'OU') { try { $value = ConvertTo-WizardOuValue $value } catch { $value = "$($Assignment.Value)".Trim() } }
    return ('{0}|{1}|{2}' -f $Assignment.Kind, $value, "$($Assignment.Category)".Trim()).ToUpperInvariant()
}

# The file name of the platform script of one value (Set-SelfXGroupTag-<value>.ps1 or Set-SelfXCategory-<value>.ps1): characters other than
# letters, digits . _ - become _. Used by Get-SelfXRoutingScriptList and by the check for collisions before the build.
function Get-SelfXRoutingScriptName {
    param([Parameter(Mandatory = $true)][ValidateSet('GroupTag', 'Category')][string]$Name, [AllowEmptyString()][string]$Value)
    return ('Set-SelfX' + $Name + '-' + ("$Value" -replace '[^A-Za-z0-9._-]', '_') + '.ps1')
}

# Two different values that give the same script name (Windows ignores case; the cleaning turns other characters into _, so Kiosk 1 and Kiosk_1
# collide). Returns one entry per later assignment: Index (0-based), Field (AssignmentValue or AssignmentCategory) and Other (0-based index of the
# earlier assignment). Values only differing in case are one value, not a collision.
function Get-WizardAssignmentScriptCollisions {
    param([object[]]$Assignments = @())
    $list = @($Assignments | Where-Object { $null -ne $_ })
    $found = New-Object System.Collections.Generic.List[object]
    $files = @{}
    for ($i = 0; $i -lt $list.Count; $i++) {
        $entries = @()
        if ("$($list[$i].Kind)" -eq 'GroupTag' -and "$($list[$i].Value)".Trim()) { $entries += , @('GroupTag', "$($list[$i].Value)".Trim(), 'AssignmentValue') }
        if ("$($list[$i].Category)".Trim()) { $entries += , @('Category', "$($list[$i].Category)".Trim(), 'AssignmentCategory') }
        foreach ($entry in $entries) {
            $fileKey = (Get-SelfXRoutingScriptName -Name $entry[0] -Value $entry[1]).ToUpperInvariant()
            $valueKey = $entry[1].ToUpperInvariant()
            if ($files.ContainsKey($fileKey)) {
                if ($files[$fileKey].Value -ne $valueKey) { $found.Add([pscustomobject]@{ Index = $i; Field = $entry[2]; Other = $files[$fileKey].Index }) }
            } else {
                $files[$fileKey] = [pscustomobject]@{ Value = $valueKey; Index = $i }
            }
        }
    }
    return $found.ToArray()
}

# The whole list: every assignment valid, at most WizardAssignmentMax, no assignment twice, no two values with the same script name. The messages
# name the rows (1-based), never the values.
function Test-WizardAssignmentList {
    param([object[]]$Assignments = @())
    $list = @($Assignments | Where-Object { $null -ne $_ })
    if ($list.Count -gt $script:WizardAssignmentMax) { throw (Get-WText 'err.assignlist.max' @($script:WizardAssignmentMax)) }
    $seen = @{}
    for ($i = 0; $i -lt $list.Count; $i++) {
        try { Test-WizardAssignmentValues -Assignment $list[$i] } catch { throw (Get-WText 'err.assignlist.entry' @(($i + 1), $_.Exception.Message)) }
        $key = Get-WizardAssignmentKey -Assignment $list[$i]
        if ($seen.ContainsKey($key)) { throw (Get-WText 'err.assignlist.same' @(($i + 1), $seen[$key])) }
        $seen[$key] = $i + 1
    }
    foreach ($collision in (Get-WizardAssignmentScriptCollisions -Assignments $list)) {
        $what = Get-WText $(if ($collision.Field -eq 'AssignmentValue') { 'err.assignlist.what.GroupTag' } else { 'err.assignlist.what.Category' })
        throw (Get-WText 'err.assignlist.script' @(($collision.Index + 1), $what, ($collision.Other + 1)))
    }
}

# ---------------------------------------------------------------- settings files

# Replaces the text of the element <Name> in an XML text without touching comments and layout. The element must exist once.
function Set-XmlElementText {
    param([Parameter(Mandatory = $true)][string]$Xml, [Parameter(Mandatory = $true)][string]$Name, [AllowEmptyString()][string]$Value)
    $escaped = [System.Security.SecurityElement]::Escape($Value)
    $quoted = [regex]::Escape($Name)
    $found = [regex]::Matches($Xml, "<$quoted>[^<]*</$quoted>|<$quoted\s*/>")
    if ($found.Count -ne 1) { throw "The element $Name must exist exactly once (found $($found.Count))." }
    return $Xml.Substring(0, $found[0].Index) + "<$Name>$escaped</$Name>" + $Xml.Substring($found[0].Index + $found[0].Length)
}

function Read-WizardFileText {
    param([string]$Path)
    $bytes = [IO.File]::ReadAllBytes($Path)
    $bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    return [pscustomobject]@{ Text = [IO.File]::ReadAllText($Path); Bom = $bom }
}

function Write-WizardFileText {
    param([string]$Path, [string]$Text, [bool]$Bom)
    [IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($Bom)))
}

function Set-SelfXToolConfigValues {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][System.Collections.IDictionary]$Values)
    $file = Read-WizardFileText -Path $Path
    $text = $file.Text
    foreach ($name in $Values.Keys) {
        $value = $Values[$name]
        if ($value -is [bool]) { $value = if ($value) { 'True' } else { 'False' } }
        $text = Set-XmlElementText -Xml $text -Name $name -Value "$value"
    }
    $check = New-Object System.Xml.XmlDocument
    $check.XmlResolver = $null
    $check.LoadXml($text)
    Write-WizardFileText -Path $Path -Text $text -Bom $file.Bom
}

# Ticket_Config.xml from the assignments: assignments with the same contact (Mail, Cc, Phone, Hours) share one unit with an automatic Id
# (U1, U2 ...); the rules with a category come first, then the rules without (SelfX checks them in this order anyway, the file stays
# readable). An OU is written as Match with its components (SelfX compares whole components).
function Get-SelfXTicketRouting {
    param([object[]]$Assignments = @())
    $units = New-Object System.Collections.Generic.List[object]
    $unitByContact = @{}
    $withCategory = New-Object System.Collections.Generic.List[object]
    $withoutCategory = New-Object System.Collections.Generic.List[object]
    foreach ($assignment in @($Assignments | Where-Object { $null -ne $_ })) {
        $mail = "$($assignment.Mail)".Trim()
        $cc = "$($assignment.Cc)".Trim()
        $phone = "$($assignment.Phone)".Trim()
        $hours = "$($assignment.Hours)".Trim()
        $contact = ('{0}|{1}|{2}|{3}' -f $mail.ToLowerInvariant(), $cc.ToLowerInvariant(), $phone, $hours)
        if (-not $unitByContact.ContainsKey($contact)) {
            $id = 'U' + ($units.Count + 1)
            $unitByContact[$contact] = $id
            $units.Add([pscustomobject]@{ Id = $id; Mail = $mail; Cc = $cc; Phone = $phone; Hours = $hours })
        }
        $value = "$($assignment.Value)".Trim()
        if ("$($assignment.Kind)" -eq 'OU') { $value = ConvertTo-WizardOuValue $value }
        $category = "$($assignment.Category)".Trim()
        $rule = [pscustomobject]@{ Source = "$($assignment.Kind)"; Value = $value; Category = $category; Unit = $unitByContact[$contact]; Mail = $mail }
        if ($category) { $withCategory.Add($rule) } else { $withoutCategory.Add($rule) }
    }
    return [pscustomobject]@{ Units = $units.ToArray(); Rules = (@($withCategory.ToArray()) + @($withoutCategory.ToArray())) }
}

function Set-SelfXTicketConfig {
    param([Parameter(Mandatory = $true)][string]$Path, [object[]]$Assignments = @())
    Test-WizardAssignmentList -Assignments $Assignments
    $routing = Get-SelfXTicketRouting -Assignments $Assignments
    $file = Read-WizardFileText -Path $Path
    $esc = { param($s) [System.Security.SecurityElement]::Escape("$s") }
    # Cc, Phone, Hours and Category only when they are set.
    $optional = { param($name, $value) if ("$value" -ne '') { " $name=`"$(& $esc "$value")`"" } else { '' } }
    $unitLines = foreach ($unit in $routing.Units) { "`t`t<Unit Id=`"$(& $esc $unit.Id)`" Mail=`"$(& $esc $unit.Mail)`"$(& $optional 'Cc' $unit.Cc)$(& $optional 'Phone' $unit.Phone)$(& $optional 'Hours' $unit.Hours) />" }
    $ruleLines = foreach ($rule in $routing.Rules) { "`t`t<Rule Source=`"$($rule.Source)`" Match=`"$(& $esc $rule.Value)`"$(& $optional 'Category' $rule.Category) Unit=`"$(& $esc $rule.Unit)`" />" }
    $newline = if ($file.Text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $text = $file.Text
    foreach ($part in @(@('Units', $unitLines), @('Rules', $ruleLines))) {
        $pattern = "(?s)<$($part[0])>.*?</$($part[0])>"
        $found = [regex]::Matches($text, $pattern)
        # The first block in the comment header is an example; the real element is the last one.
        if ($found.Count -lt 1) { throw "The element $($part[0]) is missing in Ticket_Config.xml." }
        $last = $found[$found.Count - 1]
        $body = if (@($part[1]).Count) { $newline + (@($part[1]) -join $newline) + $newline + "`t" } else { $newline + "`t" }
        $replacement = "<$($part[0])>$body</$($part[0])>"
        $text = $text.Substring(0, $last.Index) + $replacement + $text.Substring($last.Index + $last.Length)
    }
    $check = New-Object System.Xml.XmlDocument
    $check.XmlResolver = $null
    $check.LoadXml($text)
    Write-WizardFileText -Path $Path -Text $text -Bom $file.Bom
}

# Reads the written Ticket_Config.xml with the reader of SelfX (Read-SelfXTicketConfig of the TicketMail.ps1 in the same package: App in the
# payload layout, Sources in the repository layout) and stops the build when it names any error. The package is the payload of this build
# (administrator files on the build machine), the file only defines functions.
# Assignments are the ones the file was written from: the rules read back must be the written ones. A reader of an older package reads the file
# without an error but ignores Category and compares an OU as one text (wrong recipient, no message); it is recognized by the rule objects (no
# property Category or MatchParts) and by the numbers. The messages name no address and no value.
function Test-WizardTicketConfigFile {
    param([Parameter(Mandatory = $true)][string]$PackageFolder, [Parameter(Mandatory = $true)][string]$Path, [object[]]$Assignments = @())
    $module = @((Join-Path $PackageFolder 'App\TicketMail.ps1'), (Join-Path $PackageFolder 'Sources\TicketMail.ps1')) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (-not $module) { throw 'TicketMail.ps1 is missing in the package: Ticket_Config.xml cannot be checked.' }
    . $module
    $result = Read-SelfXTicketConfig -Path $Path
    if (@($result.Errors).Count -gt 0) { throw "The written Ticket_Config.xml is not valid: $((@($result.Errors) | Select-Object -First 3) -join ' / ')" }
    $written = @((Get-SelfXTicketRouting -Assignments $Assignments).Rules)
    $read = @($result.Rules)
    $tooOld = $false
    foreach ($rule in $read) {
        if ($null -eq $rule.PSObject.Properties['Category'] -or $null -eq $rule.PSObject.Properties['MatchParts']) { $tooOld = $true }
    }
    if (-not $tooOld) {
        $readWithCategory = @($read | Where-Object { "$($_.Category)" -ne '' }).Count
        $writtenWithCategory = @($written | Where-Object { "$($_.Category)" -ne '' }).Count
        $ouWithoutParts = @($read | Where-Object { $_.Source -eq 'OU' -and "$($_.Match)" -ne '' -and @($_.MatchParts).Count -lt 1 }).Count
        if ($read.Count -ne $written.Count -or $readWithCategory -ne $writtenWithCategory -or $ouWithoutParts -gt 0) { $tooOld = $true }
    }
    if ($tooOld) {
        throw 'The package is older than this wizard and does not know the assignments of the ticket routing (category, OU by components). Use the wizard and the package of the same release.'
    }
}

# Sets the attribute Enabled of one element of Health_Config.xml, without touching the comments or the other attributes (MaxSizeKB of
# Inventory stays): Inventory (inventory file of the service, default off) and the switches of the checks IME, Defender and BitLocker
# (default on). More than one element is an error. A file without the element stays as it is when the value is the default; a missing
# switch that is turned off is added on its own line (after Inventory, else as the first child of HealthConfig, with the indentation of
# the neighbour line). A missing Inventory is never added.
function Set-SelfXHealthEnabled {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][ValidateSet('Inventory', 'IME', 'Defender', 'BitLocker')][string]$Element,
        [Parameter(Mandatory = $true)][bool]$Enabled
    )
    $file = Read-WizardFileText -Path $Path
    $text = $file.Text
    $found = [regex]::Matches($text, "<$Element\s[^>]*/>|<$Element\s*/>")
    $default = ($Element -ne 'Inventory')
    if ($found.Count -eq 0 -and $Enabled -eq $default) { return }
    $value = $(if ($Enabled) { 'true' } else { 'false' })
    if ($found.Count -eq 0 -and $Element -ne 'Inventory') {
        $newLine = $(if ($text.Contains("`r`n")) { "`r`n" } else { "`n" })
        $after = [regex]::Match($text, '(?m)^([ \t]*)<Inventory\s[^>]*/>|(?m)^([ \t]*)<Inventory\s*/>')
        if ($after.Success) {
            $indent = $(if ($after.Groups[1].Success) { $after.Groups[1].Value } else { $after.Groups[2].Value })
            $at = $after.Index + $after.Length
        } else {
            $root = [regex]::Match($text, '<HealthConfig(\s[^>]*)?>')
            if (-not $root.Success) { throw "The element HealthConfig is missing in Health_Config.xml." }
            $at = $root.Index + $root.Length
            $next = [regex]::Match($text.Substring($at), '\A\r?\n([ \t]*)')
            $indent = $(if ($next.Success) { $next.Groups[1].Value } else { '' })
        }
        $text = $text.Substring(0, $at) + $newLine + $indent + "<$Element Enabled=`"$value`" />" + $text.Substring($at)
    } else {
        if ($found.Count -ne 1) { throw "The element $Element must exist exactly once in Health_Config.xml (found $($found.Count))." }
        $node = $found[0].Value
        if ([regex]::IsMatch($node, '\bEnabled="[^"]*"')) { $node = [regex]::Replace($node, '\bEnabled="[^"]*"', "Enabled=`"$value`"") }
        else { $node = $node -replace '\s*/>\z', " Enabled=`"$value`" />" }
        $text = $text.Substring(0, $found[0].Index) + $node + $text.Substring($found[0].Index + $found[0].Length)
    }
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create((New-Object IO.StringReader($text)), $settings)
    try { $check = New-Object System.Xml.XmlDocument; $check.XmlResolver = $null; $check.Load($reader) } finally { $reader.Dispose() }
    $written = @($check.SelectNodes("/HealthConfig/$Element"))
    if ($written.Count -ne 1 -or "$($written[0].GetAttribute('Enabled'))" -cne $value) { throw "The element $Element of Health_Config.xml could not be set." }
    Write-WizardFileText -Path $Path -Text $text -Bom $file.Bom
}

# Switches the inventory file of the service on or off (element Inventory of Health_Config.xml, default off).
function Set-SelfXHealthInventory {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][bool]$Enabled)
    Set-SelfXHealthEnabled -Path $Path -Element Inventory -Enabled $Enabled
}

# The files of the monitoring for the output folder (tools\Intune): the detection script of Intune Remediations (HealthRemediation, Windows 11
# only) and the sample data collection rule of the inventory file (HealthInventory). Fixed names, copied from the folder of the tools.
function Copy-SelfXMonitoringFiles {
    param([Parameter(Mandatory = $true)][hashtable]$Answers, [Parameter(Mandatory = $true)][string]$Folder)
    $names = New-Object System.Collections.Generic.List[string]
    $source = Join-Path $script:WizardToolsFolder 'Intune'
    if ($Answers.HealthRemediation -and $Answers.TargetOS -ne 'WindowsServer') { $names.Add('Detect-SelfXHealth.ps1') }
    if ($Answers.HealthInventory) { $names.Add('SelfX-Inventory-DCR.json') }
    foreach ($name in $names) {
        $from = Join-Path $source $name
        if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { throw "The file tools\Intune\$name is missing." }
        Copy-Item -LiteralPath $from -Destination (Join-Path $Folder $name)
    }
    return , $names.ToArray()
}

# At most NetMaxTargets targets in the file in total (Existing = targets already in the file) and no label twice (upper and lower case count as equal,
# like in Read-SelfXNetworkTestConfig).
function Test-WizardNetworkTargets {
    param([object[]]$Targets = @(), [int]$Existing = 0, [string[]]$ExistingLabels = @())
    if (@($Targets).Count + $Existing -gt $script:NetMaxTargets) { throw (Get-WText 'err.targets.max' @($script:NetMaxTargets, $script:NetMaxOwnTargets)) }
    $labels = @{}
    foreach ($label in $ExistingLabels) { $labels["$label".ToLowerInvariant()] = $true }
    foreach ($target in @($Targets)) {
        $key = "$($target.Label)".ToLowerInvariant()
        if ($labels.ContainsKey($key)) { throw (Get-WText 'err.targets.duplicate' @($target.Label)) }
        $labels[$key] = $true
    }
}

# Writes the settings Enabled, Microsoft, HostNames and Drives into Network_Test_Config.xml and adds the own targets after the delivered ones, without
# touching the comments. The file keeps its delivered Microsoft targets (switch them off with -Microsoft $false).
function Set-SelfXNetworkTestConfig {
    param([Parameter(Mandatory = $true)][string]$Path, [bool]$Enabled = $true, [bool]$Microsoft = $true, [bool]$HostNames = $true, [object[]]$Targets = @(), [bool]$Drives = $false)
    $file = Read-WizardFileText -Path $Path
    $text = $file.Text
    $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $current = New-Object System.Xml.XmlDocument
    $current.XmlResolver = $null
    $current.LoadXml($text)
    $existing = @($current.SelectNodes('/Network_Test_Config/Targets/Target'))
    $checked = @($Targets | ForEach-Object { ConvertTo-WizardValue -Kind 'netTarget' -Value $_ })
    Test-WizardNetworkTargets -Targets $checked -Existing $existing.Count -ExistingLabels @($existing | ForEach-Object { $_.GetAttribute('Label') })
    $found = [regex]::Matches($text, '<Settings\s[^>]*/>')
    if ($found.Count -lt 1) { throw 'The element Settings is missing in Network_Test_Config.xml.' }
    $last = $found[$found.Count - 1]
    $settings = $last.Value
    foreach ($pair in @(@('Enabled', $Enabled), @('Microsoft', $Microsoft), @('HostNames', $HostNames), @('Drives', $Drives))) {
        $value = if ($pair[1]) { 'True' } else { 'False' }
        $attribute = "\b$($pair[0])=`"[^`"]*`""
        if ([regex]::IsMatch($settings, $attribute)) { $settings = [regex]::Replace($settings, $attribute, "$($pair[0])=`"$value`"") }
        else { $settings = $settings -replace '\s*/>\z', " $($pair[0])=`"$value`" />" }
    }
    $text = $text.Substring(0, $last.Index) + $settings + $text.Substring($last.Index + $last.Length)
    if ($checked.Count) {
        $esc = { param($s) [System.Security.SecurityElement]::Escape($s) }
        $lines = foreach ($target in $checked) {
            $port = if ($target.Port -gt 0) { " Port=`"$($target.Port)`"" } else { '' }
            $kind = if ($target.Kind) { " Kind=`"$($target.Kind)`"" } else { '' }
            "    <Target Label=`"$(& $esc $target.Label)`" Host=`"$(& $esc $target.Host)`"$port Group=`"$($target.Group)`"$kind />"
        }
        $end = $text.LastIndexOf('</Targets>')
        if ($end -lt 0) { throw 'The element Targets is missing in Network_Test_Config.xml.' }
        $lineStart = $text.LastIndexOf("`n", $end) + 1
        $text = $text.Substring(0, $lineStart) + ($lines -join $newline) + $newline + $text.Substring($lineStart)
    }
    $check = New-Object System.Xml.XmlDocument
    $check.XmlResolver = $null
    $check.LoadXml($text)
    Write-WizardFileText -Path $Path -Text $text -Bom $file.Bom
}

# ---------------------------------------------------------------- Intune scripts and instructions

# The platform scripts of the ticket routing: one per different group tag (Set-SelfXGroupTag-<tag>.ps1, sets only GroupTag) and one per different
# category (Set-SelfXCategory-<category>.ps1, sets only Category), so no script overwrites the value of another one and there are no scripts for
# combinations. An OU needs no script (Group Policy). Values of the same kind that differ only in case are one value (SelfX ignores case).
# Every entry: Name (GroupTag or Category), Value, File and Rule (the dynamic membership rule of the Entra device group, Microsoft Learn:
# devicePhysicalIds [OrderID] for the Autopilot group tag, deviceCategory for the Intune device category).
function Get-SelfXRoutingScriptList {
    param([object[]]$Assignments = @())
    $list = New-Object System.Collections.Generic.List[object]
    $values = @{}
    $files = @{}
    $entries = New-Object System.Collections.Generic.List[object]
    foreach ($assignment in @($Assignments | Where-Object { $null -ne $_ })) {
        if ("$($assignment.Kind)" -eq 'GroupTag') { $entries.Add(@('GroupTag', "$($assignment.Value)".Trim())) }
    }
    foreach ($assignment in @($Assignments | Where-Object { $null -ne $_ })) {
        $category = "$($assignment.Category)".Trim()
        if ($category) { $entries.Add(@('Category', $category)) }
    }
    foreach ($entry in $entries) {
        $name = $entry[0]; $value = $entry[1]
        $key = "$name|$value".ToUpperInvariant()
        if ($values.ContainsKey($key)) { continue }
        $values[$key] = $true
        $file = Get-SelfXRoutingScriptName -Name $name -Value $value
        # Second safeguard (Test-WizardAssignmentList finds this before the build). File names: Windows ignores case, and the cleaning turns other characters into _ (Kiosk 1 and Kiosk_1 give the same name).
        $fileKey = $file.ToUpperInvariant()
        if ($files.ContainsKey($fileKey)) { throw "The values '$($files[$fileKey])' and '$value' give the same script name $file. Change one of them." }
        $files[$fileKey] = $value
        $rule = if ($name -eq 'GroupTag') { "(device.devicePhysicalIds -any (_ -eq `"[OrderID]:$value`"))" } else { "(device.deviceCategory -eq `"$value`")" }
        $list.Add([pscustomobject]@{ Name = $name; Value = $value; File = $file; Rule = $rule })
    }
    return , $list.ToArray()
}

# The text of one platform script: it sets exactly one registry value (GroupTag or Category) below HKLM\SOFTWARE\SelfX\Support and touches no other.
# The value is in single quotes with a doubled ' (no code from a value), and the script checks it with the same rule as SelfX before it writes.
# Intune: run as SYSTEM, 64-bit. Exit code 0 = set, 1 = invalid value (nothing written).
function New-SelfXRoutingValueScript {
    param([Parameter(Mandatory = $true)][ValidateSet('GroupTag', 'Category')][string]$Name, [Parameter(Mandatory = $true)][string]$Value)
    if ($Value -notmatch $script:TagPattern) { throw "The $Name is not valid: letters, digits, space . _ - up to 64 characters." }
    $q = { param($s) "$s".Replace("'", "''") }
    $header = Get-WText $(if ($Name -eq 'GroupTag') { 'guide.script.grouptag' } else { 'guide.script.category' }) @($Value)
    $lines = @(
        "# $header",
        "# Intune platform script: run as SYSTEM (not as the signed-in user), 64-bit. Sets only the value $Name and no other value.",
        "`$Value = '$(& $q $Value)'",
        '',
        "`$ErrorActionPreference = 'Stop'",
        "`$key = 'HKLM:\SOFTWARE\SelfX\Support'",
        "`$name = '$Name'",
        '$text = $Value.Trim()',
        "if (`$text -notmatch '^[A-Za-z0-9._ -]{1,64}\z') { Write-Output `"`$name has an invalid value.`"; exit 1 }",
        'if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }',
        'New-ItemProperty -LiteralPath $key -Name $name -Value $text -PropertyType String -Force | Out-Null',
        'Write-Output "SelfX value $name set."',
        'exit 0'
    )
    return ($lines -join "`r`n") + "`r`n"
}

# The assignments in the order SelfX checks them (first the ones with a category, then the others; in each group the order of the list). Every
# row: Order, Kind, Value, Category, Mail and WinsOver (the order number of the same assignment without category, 0 = none).
function Get-WizardAssignmentOrder {
    param([object[]]$Assignments = @())
    $list = @($Assignments | Where-Object { $null -ne $_ })
    $ordered = @($list | Where-Object { "$($_.Category)".Trim() }) + @($list | Where-Object { -not "$($_.Category)".Trim() })
    $rows = New-Object System.Collections.Generic.List[object]
    $plain = @{}
    for ($i = 0; $i -lt $ordered.Count; $i++) {
        $item = $ordered[$i]
        if (-not "$($item.Category)".Trim()) {
            $key = (Get-WizardAssignmentKey -Assignment ([pscustomobject]@{ Kind = $item.Kind; Value = $item.Value; Category = '' }))
            if (-not $plain.ContainsKey($key)) { $plain[$key] = $i + 1 }
        }
    }
    for ($i = 0; $i -lt $ordered.Count; $i++) {
        $item = $ordered[$i]
        $category = "$($item.Category)".Trim()
        $winsOver = 0
        if ($category) {
            $key = (Get-WizardAssignmentKey -Assignment ([pscustomobject]@{ Kind = $item.Kind; Value = $item.Value; Category = '' }))
            if ($plain.ContainsKey($key)) { $winsOver = $plain[$key] }
        }
        $value = "$($item.Value)".Trim()
        if ("$($item.Kind)" -eq 'OU') { try { $value = ConvertTo-WizardOuValue $value } catch { $value = "$($item.Value)".Trim() } }
        $rows.Add([pscustomobject]@{ Order = $i + 1; Kind = "$($item.Kind)"; Value = $value; Category = $category; Mail = "$($item.Mail)".Trim(); WinsOver = $winsOver })
    }
    return , $rows.ToArray()
}

# The assignments as a table of plain text (columns: number, kind, value, category, address, and which assignment a row wins over). The column
# titles come from the language file.
function Format-WizardAssignmentTable {
    param([object[]]$Assignments = @(), [string]$Indent = '  ')
    $rows = Get-WizardAssignmentOrder -Assignments $Assignments
    $head = @('#', (Get-WText 'guide.col.kind'), (Get-WText 'guide.col.value'), (Get-WText 'guide.col.category'), (Get-WText 'guide.col.mail'), (Get-WText 'guide.col.wins'))
    $cells = New-Object System.Collections.Generic.List[object]
    $cells.Add($head)
    foreach ($row in $rows) {
        $cells.Add(@("$($row.Order)", $(if (Test-WizardTextExists "guide.kind.$($row.Kind)") { Get-WText "guide.kind.$($row.Kind)" } else { $row.Kind }), $row.Value, $(if ($row.Category) { $row.Category } else { '-' }), $row.Mail, $(if ($row.WinsOver) { "#$($row.WinsOver)" } else { '' })))
    }
    $widths = @(0, 0, 0, 0, 0, 0)
    foreach ($cell in $cells) { for ($c = 0; $c -lt 6; $c++) { if ("$($cell[$c])".Length -gt $widths[$c]) { $widths[$c] = "$($cell[$c])".Length } } }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($cell in $cells) {
        $parts = for ($c = 0; $c -lt 6; $c++) { "$($cell[$c])".PadRight($widths[$c]) }
        $lines.Add(($Indent + ($parts -join '  ')).TrimEnd())
    }
    return , $lines.ToArray()
}

# The requirement script of the guide (step 3) as its own value, so that the window can copy it.
$script:SelfXRequirementScript = "[int](Get-ItemPropertyValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber)"

# The instructions for Intune as steps: every step has its lines and the values that the window offers to copy (install command, detection
# script, thumbprints ...). New-SelfXIntuneGuide joins the lines into the text file; both show the same text. OutputFolder (optional) makes
# the copy values of files full paths. TrustedSigner: the thumbprints of -TrustedSigner (trust mode Signature), at most 10 as Install.ps1 allows.
function Get-SelfXIntuneGuideSteps {
    param(
        [Parameter(Mandatory = $true)][hashtable]$Answers,
        [Parameter(Mandatory = $true)][string]$Version,
        [AllowEmptyString()][string]$PackageFile = '',
        [AllowEmptyString()][string]$DetectionFile = '',
        [string[]]$ScriptFiles = @(),
        [string]$AnswersFile = '',
        [string[]]$TrustedSigner = @(),
        [string[]]$RuleFiles = @(),
        [string]$OutputFolder = '',
        [ValidateSet('Full', 'FullSeparateConfig', 'ConfigOnly')][string]$PackageKind = 'Full',
        [string[]]$MonitoringFiles = @()
    )
    $ps = '%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File'
    # Trust mode Signature: the install command names the signers (SHA1 thumbprints, 40 hex characters, separated by commas without a space).
    $signers = @($TrustedSigner | Where-Object { $_ } | ForEach-Object { "$_".ToUpperInvariant() } | Select-Object -Unique)
    foreach ($signer in $signers) { if ($signer -notmatch '^[0-9A-F]{40}\z') { throw 'A thumbprint for -TrustedSigner is not valid.' } }
    if ($signers.Count -gt 10) { throw 'At most 10 thumbprints are allowed for -TrustedSigner.' }
    $installArguments = $(if ($signers.Count) { ' -TrustedSigner ' + ($signers -join ',') } else { '' })
    $installCommand = "$ps .\Install.ps1$installArguments"
    $uninstallCommand = "$ps .\Uninstall.ps1"
    $inOutput = { param([string]$name) if ($OutputFolder -and $name) { Join-Path $OutputFolder $name } else { $name } }
    $org = $Answers.OrgName
    $steps = New-Object System.Collections.Generic.List[object]
    $add = {
        param([string]$Id, [string[]]$Lines, [object[]]$Copies = @())
        $steps.Add([pscustomobject]@{ Id = $Id; Lines = @($Lines); Copies = @($Copies | Where-Object { $null -ne $_ -and $_.Value }) })
    }
    # A copy button: Label is a text id, Arguments its placeholders (e.g. the script of a group rule).
    $copy = { param([string]$Label, [string]$Value, [object[]]$Arguments = @()) [pscustomobject]@{ Label = $Label; Value = $Value; Arguments = @($Arguments) } }
    # Signature, AppLocker / App Control and Defender ASR: the same steps in both instructions. Takes the number of the first of these
    # steps and returns the number of the last one (the ASR step).
    $addSecurity = {
        param([int]$Step)
        if ($signers.Count) {
            & $add 'trust' @((Get-WText 'guide.trust' @($Step)), (Get-WText 'guide.trust2'), (Get-WText 'guide.trust3'), (Get-WText 'guide.trust4')) @((& $copy 'gui.copy.thumbprints' ($signers -join ',')))
            $Step++
            & $add 'certchange' @((Get-WText 'guide.certchange' @($Step)), (Get-WText 'guide.certchange1'), (Get-WText 'guide.certchange2'), (Get-WText 'guide.certchange3'))
            $Step++
        }
        if ($RuleFiles.Count -gt 0) {
            $ruleLines = @((Get-WText $(if ($signers.Count) { 'guide.rules.signed' } else { 'guide.rules' }) @($Step))) + @($RuleFiles | ForEach-Object { "   - $_" })
            & $add 'rules' $ruleLines @((& $copy 'gui.copy.folder.rules' $OutputFolder))
            $Step++
        }
        $asrLines = @((Get-WText 'guide.asr' @($Step)), (Get-WText 'guide.asr1'), (Get-WText 'guide.asr2')) + @($script:SelfXAsrExclusionFiles | ForEach-Object { "   - $_" }) + @((Get-WText 'guide.asr3'))
        & $add 'asr' $asrLines @((& $copy 'gui.copy.asr' ($script:SelfXAsrExclusionFiles -join "`r`n")))
        return $Step
    }
    # Monitoring (files of tools\Intune in the output folder): Intune Remediations (Windows 11) and the inventory file. Takes the number of
    # the step and returns the number of the next one.
    $addMonitoring = {
        param([int]$Step)
        $monitoring = @($MonitoringFiles | Where-Object { $_ })
        if (-not $monitoring.Count) { return $Step }
        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add((Get-WText 'guide.mon' @($Step)))
        if ($monitoring -contains 'Detect-SelfXHealth.ps1') { foreach ($id in 'guide.mon.rem', 'guide.mon.rem1', 'guide.mon.rem2') { $lines.Add((Get-WText $id @('Detect-SelfXHealth.ps1'))) } }
        if ($monitoring -contains 'SelfX-Inventory-DCR.json') { foreach ($id in 'guide.mon.inv', 'guide.mon.inv1') { $lines.Add((Get-WText $id @('SelfX-Inventory-DCR.json'))) } }
        foreach ($file in $monitoring) { $lines.Add("   - $file") }
        & $add 'monitoring' $lines.ToArray() @((& $copy 'gui.copy.folder.monitoring' $OutputFolder))
        return ($Step + 1)
    }

    if ($Answers.TargetOS -eq 'WindowsServer') {
        # Windows Server: Intune cannot install apps there (only Windows Server Insider Preview builds can be enrolled in Intune), so the
        # instructions describe the installation of the folder package by hand or with Configuration Manager. The commands run in a
        # 64-bit process there (no 32-bit agent): System32 instead of sysnative. A server package has no .intunewin file.
        $serverPs = '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File'
        $serverInstall = $(if ($PackageKind -eq 'ConfigOnly') { "$serverPs .\Install.ps1 -ConfigOnly" } else { "$serverPs .\Install.ps1$installArguments" })
        $serverUninstall = "$serverPs .\Uninstall.ps1"
        & $add 'requirements' @((Get-WText 'guide.srv1'), (Get-WText 'guide.srv1b'))
        & $add 'files' @((Get-WText 'guide.srv2' @('package'))) @((& $copy 'gui.copy.packagefolder' (& $inOutput 'package')))
        if ($PackageKind -eq 'ConfigOnly') {
            & $add 'program' @((Get-WText 'guide.srv3c' @($serverInstall, $Version))) @((& $copy 'gui.copy.install' $serverInstall))
        } else {
            & $add 'program' @((Get-WText 'guide.srv3' @($serverInstall)), (Get-WText 'guide.srv3b' @($serverUninstall))) @((& $copy 'gui.copy.install' $serverInstall), (& $copy 'gui.copy.uninstall' $serverUninstall))
        }
        & $add 'configmgr' @((Get-WText 'guide.srv4'), (Get-WText 'guide.srv4b' @($DetectionFile))) @((& $copy 'gui.copy.detection' (& $inOutput $DetectionFile)))
        $step = & $addMonitoring 5
        if ($PackageKind -ne 'ConfigOnly') { $step = (& $addSecurity $step) + 1 }
        & $add 'test' @((Get-WText 'guide.srv5' @($step)))
        if ($PackageKind -eq 'FullSeparateConfig') { & $add 'separate' @((Get-WText 'guide.sep' @($step + 1)), (Get-WText 'guide.sep1')) }
        $serverFooter = @()
        if ($AnswersFile) { $serverFooter = @((Get-WText 'guide.srv.update' @($AnswersFile)), (Get-WText 'guide.answers' @($AnswersFile))) }
        return [pscustomobject]@{
            Header = @((Get-WText 'guide.srv.title' @($org, $Version)), ('=' * 72), (Get-WText $(if ($PackageKind -eq 'ConfigOnly') { 'guide.srv.c.intro' } else { 'guide.srv.intro' })))
            Steps  = $steps.ToArray()
            Footer = $serverFooter
        }
    }

    if ($PackageKind -eq 'ConfigOnly') {
        # The configuration package: Install.ps1 -ConfigOnly needs no trust parameters (the mode is the one of the device); the uninstall
        # command is a command that does nothing (Intune needs one); the full package removes SelfX.
        $configInstall = "$ps .\Install.ps1 -ConfigOnly"
        $noUninstall = '%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -Command exit 0'
        & $add 'app' @((Get-WText 'guide.c1' @($PackageFile, "SelfX Configuration - $org", $org))) @((& $copy 'gui.copy.name' "SelfX Configuration - $org"), (& $copy 'gui.copy.package' (& $inOutput $PackageFile)))
        & $add 'program' @((Get-WText 'guide.c2' @($configInstall)), (Get-WText 'guide.c2b' @($noUninstall)), (Get-WText 'guide.s2c'), (Get-WText 'guide.s2d')) @((& $copy 'gui.copy.install' $configInstall), (& $copy 'gui.copy.uninstall' $noUninstall))
        & $add 'requirements' @((Get-WText 'guide.c3')) @((& $copy 'gui.copy.requirement' $script:SelfXRequirementScript))
        & $add 'detection' @((Get-WText 'guide.c4' @($DetectionFile))) @((& $copy 'gui.copy.detection' (& $inOutput $DetectionFile)))
        & $add 'dependency' @((Get-WText 'guide.c5' @($Version)))
        & $add 'assignment' @((Get-WText 'guide.c6'))
        & $add 'supersedence' @((Get-WText 'guide.c7'), (Get-WText 'guide.c7a'), (Get-WText 'guide.c7b'))
        & $add 'test' @((Get-WText 'guide.c8'))
        $null = & $addMonitoring 9
        $configFooter = @()
        if ($AnswersFile) { $configFooter = @((Get-WText 'guide.answers' @($AnswersFile))) }
        return [pscustomobject]@{
            Header = @((Get-WText 'guide.title' @($org, $Version)), ('=' * 72), (Get-WText 'guide.c.intro'))
            Steps  = $steps.ToArray()
            Footer = $configFooter
        }
    }

    & $add 'app' @((Get-WText 'guide.s1' @($PackageFile, "SelfX Service - $org", $org))) @((& $copy 'gui.copy.name' "SelfX Service - $org"), (& $copy 'gui.copy.package' (& $inOutput $PackageFile)))
    & $add 'program' @((Get-WText 'guide.s2' @($installCommand)), (Get-WText 'guide.s2b' @($uninstallCommand)), (Get-WText 'guide.s2c'), (Get-WText 'guide.s2d')) @((& $copy 'gui.copy.install' $installCommand), (& $copy 'gui.copy.uninstall' $uninstallCommand))
    & $add 'requirements' @((Get-WText 'guide.s3')) @((& $copy 'gui.copy.requirement' $script:SelfXRequirementScript))
    & $add 'detection' @((Get-WText 'guide.s4' @($DetectionFile))) @((& $copy 'gui.copy.detection' (& $inOutput $DetectionFile)))
    & $add 'dependency' @((Get-WText 'guide.s5'))
    & $add 'assignment' @((Get-WText 'guide.s6'))
    # Ticket routing: the platform scripts with the dynamic group rule of each, the hint that the groups of one kind must not overlap, and the
    # table of the assignments in the order SelfX checks them.
    $assignments = @($Answers.Assignments | Where-Object { $null -ne $_ })
    if ($assignments.Count -gt 0) {
        $lines = New-Object System.Collections.Generic.List[string]
        $copies = New-Object System.Collections.Generic.List[object]
        $copies.Add((& $copy 'gui.copy.folder.routing' $OutputFolder))
        $lines.Add((Get-WText 'guide.s7'))
        $routingScripts = Get-SelfXRoutingScriptList -Assignments $assignments
        if ($routingScripts.Count -gt 0) {
            $lines.Add((Get-WText 'guide.s7scripts'))
            foreach ($entry in $routingScripts) {
                $lines.Add("   - $($entry.File)")
                $lines.Add((Get-WText 'guide.s7rule' @($entry.Rule)))
                $copies.Add((& $copy 'gui.copy.rule' $entry.Rule @($entry.File)))
            }
            $lines.Add((Get-WText 'guide.s7overlap'))
        }
        if (@($assignments | Where-Object { "$($_.Kind)" -eq 'OU' }).Count -gt 0) { $lines.Add((Get-WText 'guide.s7ou')) }
        $lines.Add((Get-WText 'guide.s7table'))
        foreach ($line in (Format-WizardAssignmentTable -Assignments $assignments -Indent '   ')) { $lines.Add($line) }
        & $add 'routing' $lines.ToArray() $copies.ToArray()
    }
    $step = if ($assignments.Count -gt 0) { 8 } else { 7 }
    $step = & $addMonitoring $step
    $step = & $addSecurity $step
    & $add 'test' @((Get-WText 'guide.s8' @($step + 1)))
    if ($PackageKind -eq 'FullSeparateConfig') { & $add 'separate' @((Get-WText 'guide.sep' @($step + 2)), (Get-WText 'guide.sep1')) }
    $footer = @()
    if ($AnswersFile) { $footer = @((Get-WText 'guide.update' @($AnswersFile)), (Get-WText 'guide.answers' @($AnswersFile))) }
    return [pscustomobject]@{
        Header = @((Get-WText 'guide.title' @($org, $Version)), ('=' * 72), (Get-WText 'guide.intro'))
        Steps  = $steps.ToArray()
        Footer = $footer
    }
}

# The instructions for Intune as text (the file SelfX-Intune-Guide.<language>.txt): the lines of Get-SelfXIntuneGuideSteps, one empty line
# after the header and after every step.
function New-SelfXIntuneGuide {
    param(
        [Parameter(Mandatory = $true)][hashtable]$Answers,
        [Parameter(Mandatory = $true)][string]$Version,
        [AllowEmptyString()][string]$PackageFile = '',
        [AllowEmptyString()][string]$DetectionFile = '',
        [string[]]$ScriptFiles = @(),
        [string]$AnswersFile = '',
        [string[]]$TrustedSigner = @(),
        [string[]]$RuleFiles = @(),
        [ValidateSet('Full', 'FullSeparateConfig', 'ConfigOnly')][string]$PackageKind = 'Full',
        [string[]]$MonitoringFiles = @()
    )
    $guide = Get-SelfXIntuneGuideSteps @PSBoundParameters
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in $guide.Header) { $lines.Add($line) }
    $lines.Add('')
    foreach ($step in $guide.Steps) { foreach ($line in $step.Lines) { $lines.Add($line) }; $lines.Add('') }
    foreach ($line in $guide.Footer) { $lines.Add($line) }
    return ($lines -join "`r`n") + "`r`n"
}

# ---------------------------------------------------------------- questions

# Every question: Id (also the key in the answer file), Kind, Default (value or scriptblock of the answers so far),
# When (scriptblock: ask only if true), Required, Choices, Min, Max. Texts: <Id>.ask and <Id>.rec in the language file.
function Get-WizardQuestions {
    $q = New-Object System.Collections.Generic.List[hashtable]
    $add = { param([hashtable]$d) $q.Add($d) }
    # File, Settings and Doc (step 26e) say what an answer writes: the settings file and the settings (or 'BuildOnly' for what only counts while
    # the package is built), and the key of the section in docs\Configuration.md. See Test-WizardQuestionMetadata. DefaultFrom = the question
    # whose answer is the default (a scriptblock Default).
    & $add @{ Section = 'basics'; Id = 'ToolLanguage'; Kind = 'culture'; Default = 'Auto'; File = 'Tool_Config.xml'; Settings = @('Tool_Language'); Doc = 'important-settings' }
    & $add @{ Id = 'ShowLanguageSetting'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Show_Language_Setting'); Doc = 'important-settings' }
    & $add @{ Id = 'OrgName'; Kind = 'text'; Max = 60; Required = $true; Default = ''; File = 'BuildOnly'; Settings = @() }
    & $add @{ Id = 'ToolName'; Kind = 'text'; Max = 40; Required = $true; Default = 'SelfX Service'; File = 'Tool_Config.xml'; Settings = @('Tool_Name', 'Shortcut_Name'); Doc = 'important-settings' }
    & $add @{ Id = 'TargetOS'; Kind = 'choice'; Choices = @('Windows11', 'WindowsServer'); Default = 'Windows11'; File = 'BuildOnly'; Settings = @(); Doc = 'terminal-server' }
    & $add @{ Id = 'TerminalServerHealth'; Kind = 'choice'; Choices = @('Off', 'AdminOnly'); When = { param($a) $a.TargetOS -eq 'WindowsServer' }; Default = 'Off'; File = 'Tool_Config.xml'; Settings = @('TerminalServer_Health'); Doc = 'terminal-server' }
    & $add @{ Id = 'TerminalServerRemoteHelp'; Kind = 'choice'; Choices = @('Off', 'On'); When = { param($a) $a.TargetOS -eq 'WindowsServer' }; Default = 'Off'; File = 'Tool_Config.xml'; Settings = @('TerminalServer_RemoteHelp'); Doc = 'terminal-server' }
    & $add @{ Id = 'TerminalServerTray'; Kind = 'choice'; Choices = @('Off', 'On'); When = { param($a) $a.TargetOS -eq 'WindowsServer' }; Default = 'Off'; File = 'Tool_Config.xml'; Settings = @('TerminalServer_Tray'); Doc = 'terminal-server' }
    & $add @{ Id = 'ProviderName'; Kind = 'text'; Max = 60; Default = ''; File = 'Tool_Config.xml'; Settings = @('Provider_Name', 'Provider_Url'); Doc = 'important-settings' }
    & $add @{ Id = 'ProviderUrl'; Kind = 'url'; When = { param($a) "$($a.ProviderName)" -ne '' }; Default = ''; File = 'Tool_Config.xml'; Settings = @('Provider_Url'); Doc = 'important-settings' }
    & $add @{ Section = 'support'; Id = 'SupportMail'; Kind = 'mail'; Default = ''; File = 'Tool_Config.xml'; Settings = @('Support_Mail'); Doc = 'help-window' }
    & $add @{ Id = 'TerminalServerSupportMail'; Kind = 'mail'; Required = $true; When = { param($a) $a.TargetOS -eq 'WindowsServer' }; Default = { param($a) $a.SupportMail }; DefaultFrom = 'SupportMail'; File = 'Tool_Config.xml'; Settings = @('TerminalServer_Support_Mail'); Doc = 'terminal-server' }
    & $add @{ Id = 'SupportPhone'; Kind = 'phone'; Default = ''; File = 'Tool_Config.xml'; Settings = @('Support_Phone_number'); Doc = 'help-window' }
    & $add @{ Id = 'ShowSupportPhone'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Show_Support_Phone'); Doc = 'help-window' }
    & $add @{ Id = 'SupportHours'; Kind = 'text'; Max = 60; Default = ''; File = 'Tool_Config.xml'; Settings = @('Support_Hours'); Doc = 'help-window' }
    & $add @{ Id = 'SupportWebsite'; Kind = 'url'; Default = ''; File = 'Tool_Config.xml'; Settings = @('Support_Website'); Doc = 'help-window' }
    & $add @{ Id = 'SupportAgent'; Kind = 'agent'; When = { param($a) $a.TargetOS -ne 'WindowsServer' }; Default = ''; File = 'Tool_Config.xml'; Settings = @('Support_Agent'); Doc = 'help-window' }
    & $add @{ Section = 'branding'; Id = 'LogoPath'; Kind = 'text'; Max = 260; Default = ''; File = 'Tool_Config.xml'; Settings = @('Brand_Logo'); Doc = 'branding' }
    & $add @{ Id = 'UiAccent'; Kind = 'choice'; Choices = @('Pink', 'Blue'); ChoiceTexts = $true; Default = 'Pink'; File = 'Tool_Config.xml'; Settings = @('Ui_Accent'); Doc = 'branding' }
    & $add @{ Id = 'AccentColor'; Kind = 'color'; Default = ''; File = 'Tool_Config.xml'; Settings = @('Brand_Accent_Color', 'Brand_TitleBar_Color', 'Brand_Run_Button_Color', 'Brand_Info_Button_Color'); Doc = 'branding' }
    & $add @{ Section = 'ticket'; Id = 'TicketEnabled'; Kind = 'bool'; Default = $false; File = 'Tool_Config.xml'; Settings = @('Ticket_Enabled'); Doc = 'ticket' }
    & $add @{ Id = 'TicketMail'; Kind = 'mail'; Required = $true; When = { param($a) $a.TicketEnabled }; Default = { param($a) $a.SupportMail }; DefaultFrom = 'SupportMail'; File = 'Tool_Config.xml'; Settings = @('Ticket_Mail'); Doc = 'ticket' }
    & $add @{ Id = 'TicketSubjectTag'; Kind = 'tag'; When = { param($a) $a.TicketEnabled }; Default = 'SelfX'; File = 'Tool_Config.xml'; Settings = @('Ticket_Subject_Tag'); Doc = 'ticket' }
    & $add @{ Id = 'MultiOrg'; Kind = 'bool'; When = { param($a) $a.TicketEnabled }; Default = $false; File = 'Ticket_Config.xml'; Settings = @('Units', 'Rules'); Doc = 'ticket' }
    # The assignments follow in a loop (see Read-WizardAssignments); the kind (group tag or OU) is a field of each assignment.
    & $add @{ Section = 'network'; Id = 'NetworkEnabled'; Kind = 'bool'; Default = $false; File = 'Network_Test_Config.xml'; Settings = @('Settings (Enabled)'); Doc = 'network-measurements' }
    & $add @{ Id = 'NetworkMicrosoft'; Kind = 'bool'; When = { param($a) $a.NetworkEnabled }; Default = $true; File = 'Network_Test_Config.xml'; Settings = @('Settings (Microsoft)'); Doc = 'network-measurements' }
    & $add @{ Id = 'NetworkDrives'; Kind = 'bool'; When = { param($a) $a.NetworkEnabled }; Default = $false; File = 'Network_Test_Config.xml'; Settings = @('Settings (Drives)'); Doc = 'network-drives' }
    & $add @{ Id = 'NetworkHostNames'; Kind = 'bool'; When = { param($a) $a.NetworkEnabled }; Default = $true; File = 'Network_Test_Config.xml'; Settings = @('Settings (HostNames)'); Doc = 'network-measurements' }
    # The own targets are asked in a loop (see Read-WizardNetworkTargets).
    # The network path in the system information does not depend on the connection check.
    & $add @{ Id = 'NetworkDrivePaths'; Kind = 'bool'; Default = $false; File = 'Tool_Config.xml'; Settings = @('SystemInfo_Drive_Paths'); Doc = 'network-drives' }
    # Copilot Chat is never offered on a terminal server (Self_X.ps1): not asked for a package for Windows Server.
    & $add @{ Section = 'copilot'; Id = 'CopilotEnabled'; Kind = 'bool'; When = { param($a) $a.TargetOS -ne 'WindowsServer' }; Default = $false; File = 'Tool_Config.xml'; Settings = @('Copilot_Enabled'); Doc = 'copilot' }
    & $add @{ Id = 'CopilotAudience'; Kind = 'choice'; Choices = @('User', 'Admin'); When = { param($a) $a.CopilotEnabled }; Default = 'User'; File = 'Tool_Config.xml'; Settings = @('Copilot_Audience'); Doc = 'copilot' }
    & $add @{ Id = 'CopilotClearClipboard'; Kind = 'bool'; When = { param($a) $a.CopilotEnabled }; Default = $true; File = 'Tool_Config.xml'; Settings = @('Copilot_Clear_Clipboard'); Doc = 'copilot' }
    & $add @{ Id = 'WikiEnabled'; Kind = 'bool'; Default = $false; File = 'Tool_Config.xml'; Settings = @('Wiki_Enabled'); Doc = 'wiki' }
    & $add @{ Id = 'WikiUrl'; Kind = 'url'; Required = $true; When = { param($a) $a.WikiEnabled }; Default = ''; File = 'Tool_Config.xml'; Settings = @('Wiki_Url'); Doc = 'wiki' }
    & $add @{ Id = 'WikiName'; Kind = 'text'; Max = 40; When = { param($a) $a.WikiEnabled }; Default = ''; File = 'Tool_Config.xml'; Settings = @('Wiki_Name'); Doc = 'wiki' }
    & $add @{ Section = 'behavior'; Id = 'TrayIcon'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Show_Tray_Icon'); Doc = 'status-icon' }
    & $add @{ Id = 'DisturbWarning'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Disturb_Warning'); Doc = 'disturb-hint' }
    # Monitoring: Intune Remediations only for Windows 11 (Intune does not manage Windows Server), the inventory file on both.
    & $add @{ Id = 'HealthRemediation'; Kind = 'bool'; When = { param($a) $a.TargetOS -ne 'WindowsServer' }; Default = $false; File = 'BuildOnly'; Settings = @() }
    & $add @{ Id = 'HealthInventory'; Kind = 'bool'; Default = $false; File = 'Health_Config.xml'; Settings = @('Inventory (Enabled)') }
    # Built-in checks of the device status that do not apply to every organization (B54): off = no row, no repair, not counted.
    # Windows Server never has the Intune Management Extension (Intune does not manage it): the check is off by default there.
    & $add @{ Id = 'HealthIme'; Kind = 'bool'; Default = { param($a) $a.TargetOS -ne 'WindowsServer' }; File = 'Health_Config.xml'; Settings = @('IME (Enabled)') }
    & $add @{ Id = 'HealthDefender'; Kind = 'bool'; Default = $true; File = 'Health_Config.xml'; Settings = @('Defender (Enabled)') }
    & $add @{ Id = 'HealthBitLocker'; Kind = 'bool'; Default = $true; File = 'Health_Config.xml'; Settings = @('BitLocker (Enabled)') }
    & $add @{ Id = 'ShortcutDesktop'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Shortcut_Desktop'); Doc = 'important-settings' }
    & $add @{ Id = 'ShortcutStartMenu'; Kind = 'bool'; Default = $true; File = 'Tool_Config.xml'; Settings = @('Shortcut_StartMenu'); Doc = 'important-settings' }
    & $add @{ Id = 'Expert'; Kind = 'bool'; Default = $false; File = 'BuildOnly'; Settings = @() }
    & $add @{ Id = 'LogRetention'; Kind = 'int'; Min = 1; Max = 3650; When = { param($a) $a.Expert }; Default = 90; File = 'Tool_Config.xml'; Settings = @('Log_Retention_Days'); Doc = 'logs' }
    & $add @{ Id = 'FileCheck'; Kind = 'choice'; Choices = @('Enforce', 'Audit'); When = { param($a) $a.Expert }; Default = 'Enforce'; File = 'Tool_Config.xml'; Settings = @('Service_FileCheck'); Doc = 'important-settings' }
    & $add @{ Id = 'Privileges'; Kind = 'choice'; Choices = @('Restricted', 'Default'); When = { param($a) $a.Expert }; Default = 'Restricted'; File = 'Tool_Config.xml'; Settings = @('Service_Privileges'); Doc = 'important-settings' }
    & $add @{ Section = 'rules'; Id = 'AppLockerRules'; Kind = 'bool'; Default = $true; File = 'BuildOnly'; Settings = @() }
    & $add @{ Id = 'WdacBasePolicyId'; Kind = 'guid'; Default = ''; File = 'BuildOnly'; Settings = @() }
    return , $q.ToArray()
}

# The questions of one assignment of the ticket routing (asked in a loop, see Read-WizardAssignments; the window shows the same fields). In an
# answer file an assignment is an object of the array Assignments with the keys Kind, Value, Category, Mail, Cc, Phone and Hours.
function Get-WizardAssignmentQuestions {
    $q = New-Object System.Collections.Generic.List[hashtable]
    $q.Add(@{ Id = 'AssignmentKind'; Key = 'Kind'; Kind = 'choice'; Choices = @('GroupTag', 'OU'); ChoiceTexts = $true; Required = $true; Default = 'GroupTag'; File = 'Ticket_Config.xml'; Settings = @('Rules (Source)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentValue'; Key = 'Value'; Kind = 'text'; Max = 400; Required = $true; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Rules (Match)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentCategory'; Key = 'Category'; Kind = 'category'; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Rules (Category)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentMail'; Key = 'Mail'; Kind = 'mail'; Required = $true; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Units (Mail)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentCc'; Key = 'Cc'; Kind = 'mail'; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Units (Cc)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentPhone'; Key = 'Phone'; Kind = 'phone'; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Units (Phone)'); Doc = 'ticket' })
    $q.Add(@{ Id = 'AssignmentHours'; Key = 'Hours'; Kind = 'text'; Max = 60; Default = ''; File = 'Ticket_Config.xml'; Settings = @('Units (Hours)'); Doc = 'ticket' })
    return , $q.ToArray()
}

# The questions of one own network target (asked in a loop, see Read-WizardNetworkTargets; the window shows the same fields).
function Get-WizardTargetQuestions {
    $q = New-Object System.Collections.Generic.List[hashtable]
    $q.Add(@{ Id = 'TargetLabel'; Kind = 'text'; Max = 40; Required = $true; Default = ''; File = 'Network_Test_Config.xml'; Settings = @('Targets (Label)'); Doc = 'network-measurements' })
    $q.Add(@{ Id = 'TargetHost'; Kind = 'text'; Max = 253; Required = $true; Default = ''; File = 'Network_Test_Config.xml'; Settings = @('Targets (Host)'); Doc = 'network-measurements' })
    $q.Add(@{ Id = 'TargetPort'; Kind = 'int'; Min = 0; Max = 65535; Default = 443; File = 'Network_Test_Config.xml'; Settings = @('Targets (Port)'); Doc = 'network-measurements' })
    $q.Add(@{ Id = 'TargetGroup'; Kind = 'choice'; Choices = @('Local', 'Internet', 'Microsoft', 'Company'); ChoiceTexts = $true; Default = 'Company'; File = 'Network_Test_Config.xml'; Settings = @('Targets (Group)'); Doc = 'network-measurements' })
    $q.Add(@{ Id = 'TargetKind'; Kind = 'choice'; Choices = @('None', 'Vpn', 'Intranet'); ChoiceTexts = $true; When = { param($a) $a.TargetGroup -eq 'Company' }; Default = 'Vpn'; File = 'Network_Test_Config.xml'; Settings = @('Targets (Kind)'); Doc = 'network-measurements' })
    return , $q.ToArray()
}

# The text of an answer. -Long: yes/no as words (the summary); the short letter is the one of the prompt (j/n, y/n).
function Format-WizardValue {
    param($Value, [switch]$Long)
    if ($Value -is [bool]) { return $(if ($Value) { (Get-WText $(if ($Long) { 'value.yes' } else { 'yes' })) } else { (Get-WText $(if ($Long) { 'value.no' } else { 'no' })) }) }
    if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return (@($Value) -join ', ') }
    return "$Value"
}

# ---------------------------------------------------------------- explanations of the fields (step 26e)

# The four parts of an explanation in the order they are shown. The texts are <Id>.help.<part> (at most 600 characters each); the headings are
# help.part.<part>. Texts are plain data: they are shown, never run, never opened and never read from a file at run time.
$script:WizardHelpParts = @('for', 'where', 'example', 'empty')
# The console colors of the explanation and the question lines, all in one place (Write-WizardHelp and Get-WizardAnswer use no other color).
# Each must reach 4.5:1 on the blue of Windows PowerShell 5.1 (Campbell and legacy palette), on the classic blue and on the black of Windows
# Terminal (Test-SelfXPackageWizard.ps1, console colors). DarkGray and DarkCyan do not; Gray is too close to the body text.
# Errors are Yellow: Red reaches only 3.8 to 3.9:1 on the blue of Windows PowerShell 5.1, so no error line is red. Error lines start with error.prefix.
$script:WizardConsoleColors = @{ Heading = 'Cyan'; Recommendation = 'Cyan'; Explanation = 'Green'; Ask = 'White'; Warning = 'Yellow'; Error = 'Yellow' }

# The prefix of an error line (de "Fehler:", en "Error:"). An error line must never fail itself: when the texts cannot be loaded, have no
# error.prefix or Get-WText fails, the English prefix is used. That is enough: the prefix only marks the line as an error, the message follows it.
function Get-WizardErrorPrefix {
    try {
        $text = Get-WText 'error.prefix'
        if ([string]::IsNullOrWhiteSpace($text) -or $text -eq '[error.prefix]') { return 'Error:' }
        return $text
    } catch {
        # Language file missing or broken: the fixed English prefix; the caller still shows the error itself.
        return 'Error:'
    }
}

# The line of a JSON error, for the message about a broken answer file. PowerShell 7 names it ("line 3, position 0"); Windows PowerShell 5.1
# names the character position in brackets ("(26): ..."), which is turned into a line of the text. $null when neither is found. Only the number
# is used: the technical text of the parser (English in PowerShell 7, with a piece of the file in 5.1) is not shown.
function Get-WizardJsonErrorLine {
    param([string]$Message, [AllowNull()][string]$Text)
    $lines = $(if ($Text) { 1 + ([regex]::Matches($Text, "`n")).Count } else { 0 })
    $match = [regex]::Match("$Message", '\bline (\d{1,7}), position \d{1,7}')
    if ($match.Success) {
        $line = [int]$match.Groups[1].Value
        # The parser can count one line past the end of the text (end of input after the last line break): the last line is meant.
        if ($lines -gt 0 -and $line -gt $lines) { $line = $lines }
        if ($line -ge 1) { return $line }
        return $null
    }
    $match = [regex]::Match("$Message", '\((\d{1,9})\):')
    if ($match.Success -and $Text) {
        $offset = [int]$match.Groups[1].Value
        if ($offset -le $Text.Length) { return 1 + ([regex]::Matches($Text.Substring(0, $offset), "`n")).Count }
    }
    return $null
}

# Writes one error line: the prefix, then the message, in the error color of the table. Without the table (a caller that did not load it
# completely) the line is Yellow, the same color as in the table.
function Write-WizardError {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Message)
    $color = 'Yellow'
    if ($script:WizardConsoleColors -is [hashtable] -and $script:WizardConsoleColors.ContainsKey('Error')) { $color = $script:WizardConsoleColors.Error }
    Write-Host ((Get-WizardErrorPrefix) + ' ' + $Message) -ForegroundColor $color
}
$script:WizardHelpMaxLength = 600
# The files an answer can be written to. 'BuildOnly' = the answer only counts while the package is built (nothing is written to a device).
$script:WizardHelpFiles = @('Tool_Config.xml', 'Ticket_Config.xml', 'Network_Test_Config.xml', 'Health_Config.xml', 'BuildOnly')
# Key of a section in docs\Configuration.md (and docs\de\Configuration.md); the section has the anchor <a id="<key>"></a> above its heading and the
# title doc.<key> in the language files.
$script:WizardHelpDocPattern = '^[a-z0-9-]{1,60}\z'

# The section of every question of Get-WizardQuestions (the first question of a section carries its name).
function Get-WizardQuestionSections {
    $map = @{}
    $section = ''
    foreach ($question in (Get-WizardQuestions)) {
        if ($question.Section) { $section = $question.Section }
        $map[$question.Id] = $section
    }
    return $map
}

# The four text ids of the explanation of a question, in the order of the parts.
function Get-WizardHelpTextIds {
    param([Parameter(Mandatory = $true)][string]$Id)
    return @($script:WizardHelpParts | ForEach-Object { "$Id.help.$_" })
}

# Every explanation text id that this version delivers: the four texts of every question of Get-WizardAllQuestions (the tests check this list, not a fixed number).
function Get-WizardHelpIdList {
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($question in (Get-WizardAllQuestions)) {
        foreach ($id in (Get-WizardHelpTextIds -Id $question.Id)) { $ids.Add($id) }
    }
    return $ids.ToArray()
}

# The text ids of the mechanism itself (titles, headings, the lines of the facts) and of the section titles doc.<key> that the questions use.
# Every question of the wizard in one flat list: the main questions, the questions of an assignment and of a network target.
# (The functions return their list wrapped in one more array; this one unwraps it.)
function Get-WizardAllQuestions {
    $all = New-Object System.Collections.Generic.List[hashtable]
    foreach ($list in @((Get-WizardQuestions), (Get-WizardAssignmentQuestions), (Get-WizardTargetQuestions))) {
        foreach ($question in @($list)) { $all.Add($question) }
    }
    return $all.ToArray()
}

function Get-WizardHelpCommonIds {
    param([hashtable[]]$Questions = @())
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($id in 'help.title', 'help.title.hide', 'help.toggle.name', 'help.showall', 'help.writes', 'help.default', 'help.default.follows', 'help.buildonly', 'help.doc',
        'help.value.yes', 'help.value.no', 'help.value.empty', 'help.console.hint', 'help.none') { $ids.Add($id) }
    foreach ($part in $script:WizardHelpParts) { $ids.Add("help.part.$part") }
    $keys = @{}
    $base = @(Get-WizardAllQuestions)
    foreach ($question in ($base + $Questions)) {
        if ($question.ContainsKey('Doc') -and $question.Doc) { $keys["$($question.Doc)"] = $true }
    }
    foreach ($key in ($keys.Keys | Sort-Object)) { $ids.Add("doc.$key") }
    return $ids.ToArray()
}

function Test-WizardTextExists {
    param([Parameter(Mandatory = $true)][string]$Id)
    return ($script:WizardTexts.ContainsKey($Id) -and "$($script:WizardTexts[$Id])" -ne '')
}

# A text for the screen: control characters (escape sequences, bell, ...) are removed; line breaks and tabs stay. The text never controls colors.
function Format-WizardHelpText {
    param([AllowNull()][string]$Text)
    return [regex]::Replace("$Text", '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '')
}

# Problems of the help metadata of one question (an empty list is fine): the file is one of the known files, a file has settings and BuildOnly has
# none, the names of the settings have the known shape, the document key has the right shape and its title exists as doc.<key>.
function Test-WizardQuestionMetadata {
    param([Parameter(Mandatory = $true)][hashtable]$Question)
    $problems = New-Object System.Collections.Generic.List[string]
    $file = "$($Question.File)"
    if ($script:WizardHelpFiles -cnotcontains $file) { $problems.Add('file is not in the list') }
    else {
        $count = @($Question.Settings).Count
        if ($file -eq 'BuildOnly' -and $count -gt 0) { $problems.Add('BuildOnly has settings') }
        if ($file -ne 'BuildOnly' -and $count -eq 0) { $problems.Add('no settings') }
    }
    foreach ($setting in @($Question.Settings)) { if ("$setting" -cnotmatch '^[A-Za-z0-9_]{1,60}( \([A-Za-z]{1,20}\))?\z') { $problems.Add('setting name') } }
    if ($Question.ContainsKey('Doc') -and $Question.Doc) {
        if ("$($Question.Doc)" -cnotmatch $script:WizardHelpDocPattern) { $problems.Add('document key') }
        elseif (-not (Test-WizardTextExists "doc.$($Question.Doc)")) { $problems.Add('document title is missing') }
    }
    return $problems.ToArray()
}

# "Default: ..." of a question: the value, or the question whose answer it follows (a default that is a scriptblock).
# Returns $null for a question without a Default key, so that Get-WizardHelpFacts leaves the line out.
function Format-WizardHelpDefault {
    param([Parameter(Mandatory = $true)][hashtable]$Question)
    # A question without a Default key (the build and signature fields) has no default to show: the window takes its start values from
    # New-WizardGuiState, and a line "Default: (empty)" would be wrong for them.
    if (-not $Question.ContainsKey('Default')) { return $null }
    if ($Question.ContainsKey('DefaultFrom') -and $Question.DefaultFrom) {
        $label = (Get-WText "$($Question.DefaultFrom).ask") -replace '\s*\(.*$', ''
        return (Get-WText 'help.default.follows' @($label))
    }
    $default = $Question.Default
    if ($default -is [scriptblock]) { return $null }
    if ($default -is [bool]) { $shown = Get-WText $(if ($default) { 'help.value.yes' } else { 'help.value.no' }) }
    elseif ("$default" -eq '') { $shown = Get-WText 'help.value.empty' }
    else { $shown = "$default" }
    return (Get-WText 'help.default' @($shown))
}

# The facts of a question from its metadata (no free text): where the answer is written, the default, the section of the documentation.
# Returns an empty list for a question without metadata and throws when the metadata is wrong (a defect of the code, found by the tests).
function Get-WizardHelpFacts {
    param([Parameter(Mandatory = $true)][hashtable]$Question)
    $lines = New-Object System.Collections.Generic.List[string]
    if (-not $Question.ContainsKey('File')) { return $lines.ToArray() }
    $problems = @(Test-WizardQuestionMetadata -Question $Question)
    if ($problems.Count -gt 0) { throw "The help data of the question $($Question.Id) is not valid: $($problems -join ', ')." }
    if ($Question.File -eq 'BuildOnly') { $lines.Add((Get-WText 'help.buildonly')) }
    else { $lines.Add((Get-WText 'help.writes' @($Question.File, (@($Question.Settings) -join ', ')))) }
    $default = Format-WizardHelpDefault -Question $Question
    if ($default) { $lines.Add($default) }
    if ($Question.ContainsKey('Doc') -and $Question.Doc) { $lines.Add((Get-WText 'help.doc' @((Get-WText "doc.$($Question.Doc)")))) }
    return $lines.ToArray()
}

# The explanation in the console: the parts that have a text, then the facts. Only Write-Host with fixed colors.
function Write-WizardHelp {
    param([Parameter(Mandatory = $true)][hashtable]$Question)
    $shown = $false
    foreach ($part in $script:WizardHelpParts) {
        $id = "$($Question.Id).help.$part"
        if (-not (Test-WizardTextExists $id)) { continue }
        Write-Host (Format-WizardHelpText (Get-WText "help.part.$part")) -ForegroundColor $script:WizardConsoleColors.Heading
        Write-Host (Format-WizardHelpText (Get-WText $id))
        $shown = $true
    }
    foreach ($line in @(Get-WizardHelpFacts -Question $Question)) { Write-Host (Format-WizardHelpText $line) -ForegroundColor $script:WizardConsoleColors.Explanation; $shown = $true }
    if (-not $shown) { Write-Host (Format-WizardHelpText (Get-WText 'help.none')) -ForegroundColor $script:WizardConsoleColors.Explanation }
}

# Asks one question (interactive) or takes the value from the answer file. Returns the normalized value.
function Get-WizardAnswer {
    param([Parameter(Mandatory = $true)][hashtable]$Question, [hashtable]$Answers, [hashtable]$Source)
    $default = $Question.Default
    if ($default -is [scriptblock]) { $default = & $default $Answers }
    $choices = if ($Question.Choices) { [string[]]$Question.Choices } else { @() }
    $min = if ($Question.Min) { [int]$Question.Min } else { 0 }
    $max = if ($Question.Max) { [int]$Question.Max } else { 0 }
    if (-not $script:WizardInteractive) {
        if ($Source -and $Source.ContainsKey($Question.Id)) { $raw = $Source[$Question.Id] }
        else { $raw = $default }
        # A question mark asks for help in the interactive console only. In an answer file it is no value of a choice, number or yes/no question
        # (the message does not repeat the value); text fields keep it as typed.
        if ($Question.Kind -in @('bool', 'int', 'choice', 'culture') -and "$raw".Trim() -eq '?') { throw (Get-WText 'err.answer.questionmark' @($Question.Id)) }
        try { $value = ConvertTo-WizardValue -Kind $Question.Kind -Value $raw -Choices $choices -Min $min -Max $max }
        catch { throw (Get-WText 'err.answer.invalid' @($Question.Id, $_.Exception.Message)) }
        if ($Question.Required -and ($null -eq $value -or "$value" -eq '')) { throw (Get-WText 'err.answer.required' @($Question.Id)) }
        if ($Question.MustBeTrue -and $value -ne $true) { throw (Get-WText 'err.answer.mustbeyes' @($Question.Id)) }
        return , $value
    }
    Write-Host ''
    Write-Host (Get-WText "$($Question.Id).ask") -ForegroundColor $script:WizardConsoleColors.Ask
    Write-Host ((Get-WText 'rec') + (Get-WText "$($Question.Id).rec")) -ForegroundColor $script:WizardConsoleColors.Recommendation
    if ($Question.Kind -eq 'bool') { Write-Host (Get-WText 'yesno') -ForegroundColor $script:WizardConsoleColors.Explanation }
    if ($choices.Count) { Write-Host ($choices -join ' / ') -ForegroundColor $script:WizardConsoleColors.Explanation }
    if ($Question.ChoiceTexts) { foreach ($choice in $choices) { Write-Host ('  {0}: {1}' -f $choice, (Get-WText "$($Question.Id).choice.$choice")) -ForegroundColor $script:WizardConsoleColors.Explanation } }
    if ($Question.ContainsKey('File')) { Write-Host (Format-WizardHelpText (Get-WText 'help.console.hint')) -ForegroundColor $script:WizardConsoleColors.Explanation }
    while ($true) {
        $shown = Format-WizardValue $default
        $answer = Read-Host $(if ($shown -ne '') { "[$shown]" } else { '[ ]' })
        if ("$answer".Trim() -eq '?') { Write-WizardHelp -Question $Question; continue }
        $raw = if ($answer.Trim() -eq '') { $default } else { $answer }
        try {
            $value = ConvertTo-WizardValue -Kind $Question.Kind -Value $raw -Choices $choices -Min $min -Max $max
            if ($Question.Required -and ($null -eq $value -or "$value" -eq '')) { Write-Host (Get-WText 'required') -ForegroundColor $script:WizardConsoleColors.Warning; continue }
            if ($Question.MustBeTrue -and $value -ne $true) { Write-Host (Get-WText "$($Question.Id).required") -ForegroundColor $script:WizardConsoleColors.Warning; continue }
            return , $value
        } catch { Write-WizardError (Get-WText 'invalid' @($_.Exception.Message)) }
    }
}

# Assignments: a loop of "assignment" questions. In an answer file they are the array "Assignments" (keys Kind, Value, Category, Mail, Cc, Phone,
# Hours; any other key is refused). Every assignment is checked as a whole (the value depends on the kind), and the list too: at most
# WizardAssignmentMax, no assignment twice.
function Read-WizardAssignments {
    param([hashtable]$Answers, [hashtable]$Source)
    $assignments = New-Object System.Collections.Generic.List[object]
    $questions = Get-WizardAssignmentQuestions
    if (-not $script:WizardInteractive) {
        $entries = @(@($Source.Assignments) | Where-Object { $null -ne $_ })
        if ($entries.Count -gt $script:WizardAssignmentMax) { throw (Get-WText 'err.assignments.max' @($script:WizardAssignmentMax)) }
        $keys = @($questions | ForEach-Object { $_.Key })
        $index = 0
        foreach ($entry in $entries) {
            $index++
            $table = @{}
            if ($entry -is [System.Collections.IDictionary]) { foreach ($name in $entry.Keys) { $table["$name"] = $entry[$name] } }
            elseif ($entry -is [string]) { throw (Get-WText 'err.assignments.object' @($index)) }
            else { foreach ($property in $entry.PSObject.Properties) { $table[$property.Name] = $property.Value } }
            foreach ($name in @($table.Keys)) { if ($keys -notcontains $name) { throw (Get-WText 'err.assignments.key' @($index, $name)) } }
            # The kind, the value and the mailbox are never taken from a default: each entry names them.
            foreach ($name in 'Kind', 'Value', 'Mail') { if (-not $table.ContainsKey($name)) { throw (Get-WText 'err.assignments.required' @($index, $name)) } }
            $values = @{}
            foreach ($question in $questions) {
                $item = @{}
                if ($table.ContainsKey($question.Key)) { $item[$question.Id] = $table[$question.Key] }
                try { $values[$question.Id] = (Get-WizardAnswer -Question $question -Answers $values -Source $item) }
                catch { throw (Get-WText 'err.assignments.entry' @($index, $_.Exception.Message)) }
            }
            $assignment = New-WizardAssignment $values
            try { Test-WizardAssignmentValues -Assignment $assignment } catch { throw (Get-WText 'err.assignments.entry' @($index, $_.Exception.Message)) }
            $assignments.Add($assignment)
        }
    } else {
        $index = 1
        do {
            Write-Host ''
            Write-Host (Get-WText 'Assignment.header' @($index)) -ForegroundColor Cyan
            # The whole assignment is asked again from the kind when it is the same as an earlier one or its script name collides.
            do {
                $values = @{}
                foreach ($question in $questions) {
                    while ($true) {
                        $values[$question.Id] = (Get-WizardAnswer -Question $question -Answers $values -Source @{})
                        $problems = Get-WizardAssignmentProblems -Assignment (New-WizardAssignment $values)
                        if ($problems.Contains($question.Id)) { Write-WizardError (Get-WText 'invalid' @($problems[$question.Id])); continue }
                        break
                    }
                }
                $again = $false
                try { Test-WizardAssignmentList -Assignments (@($assignments.ToArray()) + @(New-WizardAssignment $values)) }
                # An error of the list (the same assignment twice, the same script name, too many) concerns the whole assignment, not one value:
                # its text is shown as it is, with the hint that the assignment is asked again, in one error line.
                catch { Write-WizardError ($_.Exception.Message + ' ' + (Get-WText 'Assignment.duplicate')); $again = $true }
            } while ($again)
            $assignments.Add((New-WizardAssignment $values))
            $index++
            if ($assignments.Count -ge $script:WizardAssignmentMax) { break }
            $more = Get-WizardAnswer -Question @{ Id = 'AssignmentMore'; Kind = 'bool'; Default = ($index -le 1) } -Answers $Answers -Source @{}
        } while ($more)
    }
    Test-WizardAssignmentList -Assignments $assignments.ToArray()
    return , $assignments.ToArray()
}

# One assignment from the answers of its questions (values trimmed; the kind as one of GroupTag, OU).
function New-WizardAssignment {
    param([hashtable]$Values)
    return [pscustomobject]@{
        Kind     = "$($Values.AssignmentKind)".Trim()
        Value    = "$($Values.AssignmentValue)".Trim()
        Category = "$($Values.AssignmentCategory)".Trim()
        Mail     = "$($Values.AssignmentMail)".Trim()
        Cc       = "$($Values.AssignmentCc)".Trim()
        Phone    = "$($Values.AssignmentPhone)".Trim()
        Hours    = "$($Values.AssignmentHours)".Trim()
    }
}

# Own network targets: a loop of "target" questions. In an answer file they are the array "NetworkTargets" (absent = none).
function Read-WizardNetworkTargets {
    param([hashtable]$Answers, [hashtable]$Source)
    $targets = New-Object System.Collections.Generic.List[object]
    if (-not $script:WizardInteractive) {
        $index = 0
        foreach ($entry in @($Source.NetworkTargets)) {
            if ($null -eq $entry) { continue }
            $index++
            try { $targets.Add((ConvertTo-WizardValue -Kind 'netTarget' -Value $entry)) }
            catch { throw (Get-WText 'err.targets.entry' @($index, $_.Exception.Message)) }
        }
    } else {
        $more = Get-WizardAnswer -Question @{ Id = 'TargetAdd'; Kind = 'bool'; Default = $false } -Answers $Answers -Source @{}
        $index = 1
        while ($more) {
            Write-Host ''
            Write-Host (Get-WText 'Target.header' @($index)) -ForegroundColor Cyan
            while ($true) {
                $target = @{}
                foreach ($question in (Get-WizardTargetQuestions)) {
                    if ($question.When -and -not (& $question.When $target)) { continue }
                    $target[$question.Id] = (Get-WizardAnswer -Question $question -Answers $target -Source @{})
                }
                try {
                    $candidate = ConvertTo-WizardValue -Kind 'netTarget' -Value ([pscustomobject]@{ Label = $target.TargetLabel; Host = $target.TargetHost; Port = $target.TargetPort; Group = $target.TargetGroup; Kind = $target.TargetKind })
                    Test-WizardNetworkTargets -Targets (@($targets.ToArray()) + @($candidate)) -Existing $script:NetDeliveredTargets
                    break
                } catch { Write-WizardError (Get-WText 'invalid' @($_.Exception.Message)) }
            }
            $targets.Add($candidate)
            $index++
            if ($targets.Count -ge $script:NetMaxOwnTargets) { break }
            $more = Get-WizardAnswer -Question @{ Id = 'TargetMore'; Kind = 'bool'; Default = $false } -Answers $Answers -Source @{}
        }
    }
    Test-WizardNetworkTargets -Targets $targets.ToArray() -Existing $script:NetDeliveredTargets
    return , $targets.ToArray()
}

# Collects all answers. Source = hashtable from an answer file (non-interactive) or $null (interactive).
function Read-WizardAnswers {
    param([hashtable]$Source, [scriptblock]$SectionStart)
    $answers = @{}
    $section = $null
    foreach ($question in (Get-WizardQuestions)) {
        if ($question.Section -and $script:WizardInteractive) { Write-Host ''; Write-Host (Get-WText "section.$($question.Section)") -ForegroundColor Green }
        if ($question.When -and -not (& $question.When $answers)) { continue }
        $answers[$question.Id] = Get-WizardAnswer -Question $question -Answers $answers -Source $Source
        # The assignments follow the question about other mailboxes.
        if ($question.Id -eq 'MultiOrg' -and $answers.MultiOrg) { $answers.Assignments = Read-WizardAssignments -Answers $answers -Source $Source }
        # The own network targets follow the last question of the connection check.
        if ($question.Id -eq 'NetworkHostNames') { $answers.NetworkTargets = Read-WizardNetworkTargets -Answers $answers -Source $Source }
    }
    if (-not $answers.ContainsKey('NetworkTargets')) {
        # Targets without the measurement switched on would be ignored silently: refuse them.
        if ($Source -and @(@($Source.NetworkTargets) | Where-Object { $null -ne $_ }).Count) { throw (Get-WText 'err.targets.needs') }
        $answers.NetworkTargets = @()
    }
    if (-not ($answers.TicketEnabled -and $answers.MultiOrg)) {
        # Assignments without the list switched on would be ignored silently: refuse them (as NetworkTargets without NetworkEnabled).
        if ($Source -and @(@($Source.Assignments) | Where-Object { $null -ne $_ }).Count) { throw (Get-WText 'err.assignments.needs') }
        $answers.Assignments = @()
    }
    # Other mailboxes switched on without one assignment: nothing would be routed (the window asks for at least one as well).
    if ($answers.TicketEnabled -and $answers.MultiOrg -and @($answers.Assignments).Count -eq 0) { throw (Get-WText 'err.assignments.atleast') }
    return $answers
}

# Settings of Tool_Config.xml that follow from the answers.
function Get-WizardToolConfigValues {
    param([hashtable]$A)
    $values = [ordered]@{
        Tool_Language               = $A.ToolLanguage
        Show_Language_Setting       = $A.ShowLanguageSetting
        Tool_Name                   = $A.ToolName
        Shortcut_Name               = $A.ToolName
        Shortcut_Desktop            = $A.ShortcutDesktop
        Shortcut_StartMenu          = $A.ShortcutStartMenu
        Show_Tray_Icon              = $A.TrayIcon
        # Hint before disruptive actions (Self_X.ps1, SelfXDisturb.ps1); an answer file without it keeps the default True.
        Disturb_Warning             = $(if ($null -eq $A.DisturbWarning) { $true } else { [bool]$A.DisturbWarning })
        # Publisher ("Provided by" in the help and about windows); empty = not shown.
        Provider_Name               = "$($A.ProviderName)"
        Provider_Url                = $(if ("$($A.ProviderName)" -ne '') { "$($A.ProviderUrl)" } else { '' })
        Support_Mail                = $A.SupportMail
        Support_Phone_number        = $A.SupportPhone
        # R4: phone numbers in the help window; an answer file without it keeps the default True.
        Show_Support_Phone          = $(if ($null -eq $A.ShowSupportPhone) { $true } else { [bool]$A.ShowSupportPhone })
        Support_Hours               = $A.SupportHours
        Support_Website             = $A.SupportWebsite
        # Not asked for Windows Server (the agent is never offered there): then empty.
        Support_Agent               = "$($A.SupportAgent)"
        SystemInfo_Drive_Paths      = [bool]$A.NetworkDrivePaths
        Ticket_Enabled              = [bool]$A.TicketEnabled
        Copilot_Enabled             = [bool]$A.CopilotEnabled
    }
    # The mode comes from Windows (no setting); the package for Windows Server decides who gets the device status there.
    if ($A.TargetOS -eq 'WindowsServer') {
        $values['TerminalServer_Health'] = $(if ($A.TerminalServerHealth -eq 'AdminOnly') { 'AdminOnly' } else { 'Off' })
        # Remote help (tile and row of the help window) on the terminal server: only On or Off.
        $values['TerminalServer_RemoteHelp'] = $(if ($A.TerminalServerRemoteHelp -eq 'On') { 'On' } else { 'Off' })
        # The status icon on the terminal server: only On or Off (any other value of an answer file is Off). Show_Tray_Icon must stay True too.
        $values['TerminalServer_Tray'] = $(if ($A.TerminalServerTray -eq 'On') { 'On' } else { 'Off' })
        # The fixed support address of the terminal server (ticket, support e-mail, help window; no ticket routing there).
        $values['TerminalServer_Support_Mail'] = $A.TerminalServerSupportMail
    }
    if ($A.TicketEnabled) { $values['Ticket_Mail'] = $A.TicketMail; $values['Ticket_Subject_Tag'] = $A.TicketSubjectTag }
    if ($A.CopilotEnabled) { $values['Copilot_Audience'] = $A.CopilotAudience; $values['Copilot_Clear_Clipboard'] = [bool]$A.CopilotClearClipboard }
    $values['Wiki_Enabled'] = [bool]$A.WikiEnabled
    if ($A.WikiEnabled) { $values['Wiki_Url'] = $A.WikiUrl; $values['Wiki_Name'] = $A.WikiName }
    # Accent Pink or Blue (the default look; with a company color it colors only the status icon). Only the two names; an answer file without it keeps Pink.
    $values['Ui_Accent'] = $(if ($A.UiAccent -ceq 'Blue') { 'Blue' } else { 'Pink' })
    if ($A.AccentColor) {
        $values['Brand_Accent_Color'] = $A.AccentColor
        $values['Brand_TitleBar_Color'] = $A.AccentColor
        $values['Brand_Run_Button_Color'] = ''
        $values['Brand_Info_Button_Color'] = ''
    }
    if ($A.Expert) {
        $values['Log_Retention_Days'] = $A.LogRetention
        $values['Service_FileCheck'] = $A.FileCheck
        $values['Service_Privileges'] = $A.Privileges
    }
    return $values
}

# Kind of an image by its first bytes (never by the extension alone): png, jpg or ico; $null for anything else.
function Get-WizardImageKind {
    param([byte[]]$Bytes)
    if ($Bytes.Length -ge 8 -and $Bytes[0] -eq 0x89 -and $Bytes[1] -eq 0x50 -and $Bytes[2] -eq 0x4E -and $Bytes[3] -eq 0x47 -and $Bytes[4] -eq 0x0D -and $Bytes[5] -eq 0x0A -and $Bytes[6] -eq 0x1A -and $Bytes[7] -eq 0x0A) { return 'png' }
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xD8 -and $Bytes[2] -eq 0xFF) { return 'jpg' }
    if ($Bytes.Length -ge 6 -and $Bytes[0] -eq 0 -and $Bytes[1] -eq 0 -and $Bytes[2] -eq 1 -and $Bytes[3] -eq 0 -and ($Bytes[4] -ne 0 -or $Bytes[5] -ne 0)) { return 'ico' }
    return $null
}

# Reads and checks a logo file once: a normal file of at most 2 MB, extension png, jpg, jpeg or ico, and the first bytes are a png, jpg or ico
# image of the same kind. Returns the bytes and the kind; throws a plain message otherwise. Used by Copy-WizardLogo and by the preview of the
# window (SelfXWizardGui.ps1), so both apply the same rules.
function Read-WizardLogo {
    param([Parameter(Mandatory = $true)][string]$LogoPath)
    $item = Get-Item -LiteralPath $LogoPath -Force -ErrorAction Stop
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The logo must be a normal file.' }
    if ($item.Extension -notmatch '^\.(png|jpg|jpeg|ico)$') { throw 'The logo must be png, jpg or ico.' }
    if ($item.Length -gt $script:WizardMaxLogoBytes) { throw 'The logo is larger than 2 MB.' }
    $bytes = [IO.File]::ReadAllBytes($item.FullName)
    if ($bytes.Length -gt $script:WizardMaxLogoBytes) { throw 'The logo is larger than 2 MB.' }
    $kind = Get-WizardImageKind -Bytes $bytes
    if ($null -eq $kind) { throw 'The logo is not a png, jpg or ico image (the file header does not match).' }
    $extensionKind = $item.Extension.TrimStart('.').ToLowerInvariant().Replace('jpeg', 'jpg')
    if ($extensionKind -ne $kind) { throw "The logo has the extension $($item.Extension) but is a $kind image." }
    return [pscustomobject]@{ Bytes = $bytes; Kind = $kind }
}

# Copies the logo into <configuration folder>\Branding and returns the relative path for Brand_Logo (relative to the configuration
# folder: Branding\<name>, resolved by SelfXPaths.ps1 on the device). The file is read and checked once by Read-WizardLogo. The copy gets
# the name logo.<kind> from the checked bytes.
function Copy-WizardLogo {
    param([string]$LogoPath, [string]$SourcesFolder)
    $logo = Read-WizardLogo -LogoPath $LogoPath
    $folder = Join-Path $SourcesFolder 'Branding'
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    foreach ($old in @(Get-ChildItem -LiteralPath $folder -File -Force)) { Remove-Item -LiteralPath $old.FullName -Force }
    $name = "logo.$($logo.Kind)"
    [IO.File]::WriteAllBytes((Join-Path $folder $name), $logo.Bytes)
    return "Branding\$name"
}

# The folder of the configuration files in a copy of the package: Config (package layout App/Config) or Sources (layout of the
# repository, sorted into App and Config by New-SelfXIntuneWin.ps1).
function Get-WizardConfigFolder {
    param([Parameter(Mandatory = $true)][string]$PackageFolder)
    $config = Join-Path $PackageFolder 'Config'
    if (Test-Path -LiteralPath $config -PathType Container) { return $config }
    $sources = Join-Path $PackageFolder 'Sources'
    if (Test-Path -LiteralPath $sources -PathType Container) { return $sources }
    throw 'The package has neither a folder Config nor a folder Sources.'
}

# Writes the answers into a copy of the package folder (Tool_Config.xml, Ticket_Config.xml, logo in Config or Sources).
function Set-WizardPackageConfiguration {
    param([Parameter(Mandatory = $true)][string]$PackageFolder, [Parameter(Mandatory = $true)][hashtable]$Answers)
    $sources = Get-WizardConfigFolder -PackageFolder $PackageFolder
    $values = Get-WizardToolConfigValues -A $Answers
    if ($Answers.LogoPath) { $values['Brand_Logo'] = Copy-WizardLogo -LogoPath $Answers.LogoPath -SourcesFolder $sources }
    else {
        $values['Brand_Logo'] = ''
        $placeholder = Join-Path $sources 'Branding\company_logo.png'
        if (Test-Path -LiteralPath $placeholder -PathType Leaf) { Remove-Item -LiteralPath $placeholder -Force }
    }
    Set-SelfXToolConfigValues -Path (Join-Path $sources 'Tool_Config.xml') -Values $values
    $ticketConfig = Join-Path $sources 'Ticket_Config.xml'
    Set-SelfXTicketConfig -Path $ticketConfig -Assignments @($Answers.Assignments)
    Test-WizardTicketConfigFile -PackageFolder $PackageFolder -Path $ticketConfig -Assignments @($Answers.Assignments)
    # Without NetworkEnabled the delivered Network_Test_Config.xml stays as it is (measurements off).
    if ($Answers.NetworkEnabled) {
        Set-SelfXNetworkTestConfig -Path (Join-Path $sources 'Network_Test_Config.xml') -Enabled $true -Microsoft ([bool]$Answers.NetworkMicrosoft) -HostNames ([bool]$Answers.NetworkHostNames) -Drives ([bool]$Answers.NetworkDrives) -Targets @($Answers.NetworkTargets)
    }
    # The inventory file of the service (Health_Config.xml, element Inventory); an answer file without the answer keeps it off.
    Set-SelfXHealthInventory -Path (Join-Path $sources 'Health_Config.xml') -Enabled ([bool]$Answers.HealthInventory)
    # The switches of the checks IME, Defender and BitLocker; an answer file without the answer keeps the check on.
    # Without an answer the default of the question applies (HealthIme: off for WindowsServer).
    foreach ($checkPair in @(@('HealthIme', 'IME'), @('HealthDefender', 'Defender'), @('HealthBitLocker', 'BitLocker'))) {
        $on = $(if ($null -ne $Answers[$checkPair[0]]) { [bool]$Answers[$checkPair[0]] } elseif ($checkPair[0] -eq 'HealthIme') { $Answers.TargetOS -ne 'WindowsServer' } else { $true })
        Set-SelfXHealthEnabled -Path (Join-Path $sources 'Health_Config.xml') -Element $checkPair[1] -Enabled $on
    }
}

function Get-WizardSummary {
    param([hashtable]$A)
    $lines = New-Object System.Collections.Generic.List[string]
    $choiceTexts = @{}
    foreach ($group in @((Get-WizardQuestions), (Get-WizardTargetQuestions))) { foreach ($question in $group) { if ($question.ChoiceTexts) { $choiceTexts[$question.Id] = $true } } }
    # A choice with texts shows the text of the wizard language; the stored value stays English.
    $choiceText = { param([string]$Id, $Value) if ($choiceTexts.ContainsKey($Id) -and (Test-WizardTextExists "$Id.choice.$Value")) { return (Get-WText "$Id.choice.$Value") }; return "$Value" }
    # Left: the label of the language and, in brackets, the name of the answer for the answer file ("Netzwerkmessung (NetworkEnabled)").
    $names = @{}
    foreach ($key in $A.Keys) { $names["$key"] = $(if (Test-WizardTextExists "$key.label") { '{0} ({1})' -f (Get-WText "$key.label"), $key } else { "$key" }) }
    $width = 0
    foreach ($name in $names.Values) { if ($name.Length -gt $width) { $width = $name.Length } }
    # Sorted by what the user reads (the label of the language), not by the name of the answer.
    foreach ($key in ($A.Keys | Where-Object { $_ -ne 'Assignments' -and $_ -ne 'NetworkTargets' } | Sort-Object -Property @{ Expression = { $names["$_"] } })) {
        $shown = $(if ($A[$key] -is [string]) { & $choiceText $key $A[$key] } else { Format-WizardValue $A[$key] -Long })
        $lines.Add(('  {0} {1}' -f $names["$key"].PadRight($width), $shown))
    }
    foreach ($target in @($A.NetworkTargets)) {
        $port = $(if ($target.Port) { ':' + $target.Port } else { '' })
        $kind = $(if ($target.Kind) { ' (' + (& $choiceText 'TargetKind' $target.Kind) + ')' } else { '' })
        $lines.Add((Get-WText 'summary.target' @($target.Label, $target.Host, $port, (& $choiceText 'TargetGroup' $target.Group), $kind)))
    }
    # The assignments in the order SelfX checks them: an assignment with a category wins over the same one without (column of the winner).
    $assignments = @($A.Assignments | Where-Object { $null -ne $_ })
    if ($assignments.Count) {
        $lines.Add((Get-WText 'summary.assignments'))
        foreach ($line in (Format-WizardAssignmentTable -Assignments $assignments -Indent '  ')) { $lines.Add($line) }
    }
    return $lines.ToArray()
}

# ---------------------------------------------------------------- one-step package build

# Answers (hashtable of Read-WizardAnswers, or an object with the same properties) -> the Source of Read-WizardAnswers (the shape of
# selfx-answers.json). Assignments have the keys Kind, Value, Category, Mail, Cc, Phone and Hours (New-WizardAssignment and answer file alike).
function ConvertTo-WizardAnswerSource {
    param([Parameter(Mandatory = $true)]$Answers)
    $source = @{}
    if ($Answers -is [System.Collections.IDictionary]) { foreach ($key in $Answers.Keys) { $source["$key"] = $Answers[$key] } }
    elseif ($Answers -is [psobject]) { foreach ($property in $Answers.PSObject.Properties) { $source[$property.Name] = $property.Value } }
    else { throw 'The answers must be a hashtable or an object.' }
    if ($source.ContainsKey('Assignments')) { $source['Assignments'] = @(@($source['Assignments']) | Where-Object { $null -ne $_ }) }
    return $source
}


# Checks all answers again like an answer file (every value normalized, unknown answers refused) and returns the normalized answers.
# There is no place for a password or a key: such a name is an unknown answer and stops the build.
function Test-WizardAnswerSet {
    param([Parameter(Mandatory = $true)]$Answers)
    $source = ConvertTo-WizardAnswerSource -Answers $Answers
    Assert-WizardNoRetiredAnswers -Source $source
    # TimestampServer is not an answer here: the build gets the address as the parameter -TimestampServer.
    $known = @((Get-WizardQuestions) | ForEach-Object { $_.Id }) + @('Assignments', 'NetworkTargets', 'WizardLanguage')
    foreach ($key in $source.Keys) { if ($known -notcontains $key) { throw (Get-WText 'err.answer.unknown' @($key)) } }
    $previous = $script:WizardInteractive
    $script:WizardInteractive = $false
    try { return (Read-WizardAnswers -Source $source) }
    finally { $script:WizardInteractive = $previous }
}

# The keys of selfx-answers.json besides the questions. TimestampServer is a build setting (Get-WizardAnswerFileTimestamp), not a setting
# of the package.
$script:WizardAnswerFileExtraKeys = @('Assignments', 'NetworkTargets', 'WizardLanguage', 'TimestampServer')

# Answers of the unit model of earlier wizard versions (never released). They are refused with a plain message instead of "unknown answer":
# the ticket routing is now a list of assignments (Assignments), and the kind of each assignment replaces the three questions.
$script:WizardRetiredAnswers = @('Units', 'HybridJoin', 'UseGroupTags', 'UseDeviceClass')
function Assert-WizardNoRetiredAnswers {
    param([Parameter(Mandatory = $true)][System.Collections.IDictionary]$Source)
    # Teams chat of versions before 3.1.3. Their saved answer files have the line also without a contact: an empty one is taken out of Source.
    # A value stops, so that nobody loses the contact without noticing; the message names the reason, never the value.
    if ($Source.Contains('SupportTeams')) {
        $oldTeams = $Source['SupportTeams']
        if ($null -ne $oldTeams -and -not ($oldTeams -is [string] -and $oldTeams.Trim() -eq '')) { throw (Get-WText 'err.retired.teams') }
        $Source.Remove('SupportTeams')
    }
    $found = @($script:WizardRetiredAnswers | Where-Object { $Source.Contains($_) })
    if ($found.Count) {
        throw (Get-WText 'err.retired' @($found -join ', '))
    }
}

# Takes the address of the time stamp service out of the answers of an answer file (Source of Read-WizardAnswers) and returns it, or ''.
# The address is only used while the package is built: it never reaches Read-WizardAnswers, so no settings file of the package gets it.
function Get-WizardAnswerFileTimestamp {
    param([Parameter(Mandatory = $true)][hashtable]$Source)
    if (-not $Source.ContainsKey('TimestampServer')) { return '' }
    $raw = $Source['TimestampServer']
    $Source.Remove('TimestampServer')
    if ($null -ne $raw -and $raw -isnot [string]) { throw (Get-WText 'err.timestamp.text') }
    try { return (ConvertTo-WizardValue -Kind 'timestamp' -Value $raw) }
    catch { throw (Get-WText 'err.answer.invalid' @('TimestampServer', $_.Exception.Message)) }
}

# Writes the answers (without any secret) as selfx-answers.json. -TimestampServer (optional) is saved as the build setting TimestampServer.
function Save-WizardAnswers {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][hashtable]$Answers, [string]$Language = 'en', [string]$TimestampServer)
    $stamp = ConvertTo-WizardValue -Kind 'timestamp' -Value $TimestampServer
    $saved = [ordered]@{ WizardLanguage = $Language }
    foreach ($key in ($Answers.Keys | Where-Object { $_ -ne 'Assignments' -and $_ -ne 'NetworkTargets' } | Sort-Object)) { $saved[$key] = $Answers[$key] }
    if ($stamp -ne '') { $saved['TimestampServer'] = $stamp }
    $saved['NetworkTargets'] = @($Answers.NetworkTargets | ForEach-Object { [ordered]@{ Label = $_.Label; Host = $_.Host; Port = $_.Port; Group = $_.Group; Kind = $_.Kind } })
    $saved['Assignments'] = @($Answers.Assignments | Where-Object { $null -ne $_ } | ForEach-Object { [ordered]@{ Kind = $_.Kind; Value = $_.Value; Category = $_.Category; Mail = $_.Mail; Cc = $_.Cc; Phone = $_.Phone; Hours = $_.Hours } })
    [IO.File]::WriteAllText($Path, ($saved | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
}

# Writes the Intune platform scripts of the ticket routing into Folder (Get-SelfXRoutingScriptList) and returns their file names.
function Write-SelfXRoutingScripts {
    param([Parameter(Mandatory = $true)][hashtable]$Answers, [Parameter(Mandatory = $true)][string]$Folder)
    $scriptFiles = New-Object System.Collections.Generic.List[string]
    foreach ($entry in (Get-SelfXRoutingScriptList -Assignments @($Answers.Assignments))) {
        # With a byte order mark: the header comment is in the language of the wizard, and Windows PowerShell 5.1 reads a file without one as ANSI.
        [IO.File]::WriteAllText((Join-Path $Folder $entry.File), (New-SelfXRoutingValueScript -Name $entry.Name -Value $entry.Value), (New-Object System.Text.UTF8Encoding($true)))
        $scriptFiles.Add($entry.File)
    }
    return , $scriptFiles.ToArray()
}

# Runs one of the rule scripts (New-SelfXAppLockerRules.ps1, New-SelfXWdacPolicy.ps1) in Windows PowerShell 5.1 (AppLocker and ConfigCI exist
# only there) as a child process. Every value is its own argument (no command line is built from text). Throws with the end of the output
# when the script fails. Tests replace this function.
function Invoke-SelfXRuleScript {
    param([Parameter(Mandatory = $true)][string]$Script, [Parameter(Mandatory = $true)][string[]]$Arguments)
    $windowsPowerShell = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) { throw 'Windows PowerShell 5.1 was not found (needed for the AppLocker and App Control rules).' }
    # Without PSModulePath (B7): a wizard that was started from PowerShell 7 must not hand that module path to the rule script.
    $run = Invoke-SelfXWindowsPowerShell -Path $windowsPowerShell -Arguments (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $Script) + @($Arguments))
    if ($run.ExitCode -ne 0) { throw "$(Split-Path -Leaf $Script) failed (exit code $($run.ExitCode)): $((@($run.Output | Select-Object -Last 4)) -join ' / ')" }
}

# After signing the programs in Bin the hashes in Bin\SelfX.Binaries.json must be the signed ones (Install.ps1 compares them).
function Update-SelfXBinariesManifest {
    param([Parameter(Mandatory = $true)][string]$Package)
    $path = Join-Path $Package 'Bin\SelfX.Binaries.json'
    $manifest = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    $binaries = [ordered]@{}
    foreach ($property in @($manifest.Binaries.PSObject.Properties)) {
        $file = Join-Path (Join-Path $Package 'Bin') $property.Name.Replace('/', '\')
        $binaries[$property.Name] = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    }
    $result = [ordered]@{}
    foreach ($property in @($manifest.PSObject.Properties)) {
        if ($property.Name -eq 'Binaries') { $result['Binaries'] = $binaries }
        elseif ($property.Name -eq 'Sources') { $sources = [ordered]@{}; foreach ($source in @($property.Value.PSObject.Properties)) { $sources[$source.Name] = $source.Value }; $result['Sources'] = $sources }
        else { $result[$property.Name] = $property.Value }
    }
    [IO.File]::WriteAllText($path, ($result | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
}

# W1: the default name of the answer file carries the version of the package, like the other file names of a run:
# selfx-answers-<version>.json. Without a valid version (Test-SelfXVersionText) the name stays selfx-answers.json.
function Get-WizardAnswersFileName {
    param([string]$Version)
    if ($Version -and (Test-SelfXVersionText $Version)) { return "selfx-answers-$Version.json" }
    return 'selfx-answers.json'
}

# W1: true for the name of an answer file of an earlier run: selfx-answers.json (before W1) or selfx-answers-<version>.json with a version of
# the characters of Test-SelfXVersionText only (letters, digits, dot, hyphen; no path part, no other file).
function Test-WizardAnswersFileName {
    param([string]$Name)
    return ($Name -match '^selfx-answers(-[0-9A-Za-z.\-]{1,30})?\.json\z')
}

# W1: the version for the name of the answer file before a build (save dialog of the window): Version.txt of the package folder of the
# repository (Get-SelfXVersionFromFile) or ToolVersion of App\SelfX.Code.json of an unpacked payload, checked with Test-SelfXVersionText as
# for the names of the package files. Returns '' when the folder has neither or the value is not valid (the name is then selfx-answers.json).
function Get-WizardPayloadVersion {
    param([string]$PayloadFolder)
    if (-not $PayloadFolder) { return '' }
    try {
        $versionFile = Join-Path $PayloadFolder 'Version.txt'
        if (Test-Path -LiteralPath $versionFile -PathType Leaf) { return (Get-SelfXVersionFromFile -Path $versionFile) }
        $listPath = Get-SelfXListPath -Stage $PayloadFolder -ListName 'SelfX.Code.json'
        if (Test-Path -LiteralPath $listPath -PathType Leaf) {
            $version = "$((Get-Content -LiteralPath $listPath -Raw | ConvertFrom-Json).ToolVersion)"
            if (Test-SelfXVersionText $version) { return $version }
        }
    }
    catch { Write-Verbose "The version of the payload folder is not readable: $($_.Exception.Message)" }
    return ''
}

# F4/F55: deletes a folder of the build only when no other account can change it (Test-SelfXPrivateTree), without following a link
# (Remove-SelfXTreeNoLink). A folder that another account can change (for example an output folder of a version before 3.1.2 below C:\) stays
# where it is; the warning names it so the operator can check and delete it. Never stops the build.
function Remove-WizardFolder {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Kind)
    if (-not (Test-SelfXPrivateTree -Path $Path)) {
        Write-Warning "The $Kind is not deleted because another account can change it or it holds a link. Check it and delete it by hand: $Path"
        return $false
    }
    try { Remove-SelfXTreeNoLink -Path $Path; return $true }
    catch { Write-Warning "The $Kind could not be deleted completely ($($_.Exception.Message)): $Path"; return $false }
}

function Test-WizardOutputFolder {
    # The output folder is new, empty or the result of an earlier run (it then has an answer file, Test-WizardAnswersFileName, or a folder
    # package); anything else is not touched. It must not be inside the payload and must not contain it.
    param([Parameter(Mandatory = $true)][string]$OutputFolder, [Parameter(Mandatory = $true)][string]$PayloadFolder)
    $out = [IO.Path]::GetFullPath($OutputFolder).TrimEnd('\', '/')
    $payload = [IO.Path]::GetFullPath($PayloadFolder).TrimEnd('\', '/')
    if ([IO.Path]::GetPathRoot($out + '\') -eq ($out + '\')) { throw 'The output folder must not be the root of a drive.' }
    if ($out -ieq $payload -or $out.StartsWith($payload + '\', [StringComparison]::OrdinalIgnoreCase) -or $payload.StartsWith($out + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'The output folder and the payload folder must not contain each other.'
    }
    if (Test-Path -LiteralPath $out) {
        $item = Get-Item -LiteralPath $out -Force
        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The output path is not a normal folder.' }
        $entries = @(Get-ChildItem -LiteralPath $out -Force)
        if ($entries.Count -gt 0 -and -not (@($entries | Where-Object { ((Test-WizardAnswersFileName $_.Name) -and -not $_.PSIsContainer) -or ($_.Name -ieq 'package' -and $_.PSIsContainer) }).Count)) {
            throw 'The output folder is not empty and holds no earlier SelfX result. Use an empty folder.'
        }
    }
    return $out
}

function Invoke-SelfXPackageBuild {
    <#
    .SYNOPSIS
        Builds the configured Intune package in one run, without a question.

    .DESCRIPTION
        Order: check the answers, the tool (not for a package for Windows Server) and the certificate; copy the package part of the unpacked payload; check the copy against
        App\SelfX.Code.json; write the settings and the logo; trust mode Signature (with -Certificate): sign every program and script,
        rewrite Bin\SelfX.Binaries.json and App\SelfX.Code.json, write SelfX.Code.cat from the package without Config; then
        Config\SelfX.Config.json (and in the mode Signature Config\SelfX.Config.cat); pack with IntuneWinAppUtil.exe (Microsoft signature
        checked; omitted for a package for Windows Server: TargetOS = WindowsServer builds no .intunewin file and needs no tool); write Detection.ps1 with the digests (signed in the mode Signature); AppLocker and App Control files for the mode;
        platform scripts, the files of the monitoring (tools\Intune: detection script of Intune Remediations, sample data collection rule of the
        inventory file), instructions and selfx-answers-<version>.json.

        -PackageKind: Full (default), FullSeparateConfig (the full package for a setup with a separate configuration package: its
        detection script does not compare the configuration) or ConfigOnly (the configuration package: Install.ps1, Detection.ps1 and
        Config; Install.ps1 -ConfigOnly; no programs, no AppLocker or App Control files; the file list names MinCodeVersion).

        Everything is built in a work folder next to the output folder. Only when every step worked, the result replaces the output
        folder; an error leaves no half-finished output (an earlier result stays as it was). Errors are exceptions with a plain text.
        The caller disposes -Certificate; the function never reads, stores or logs a password.

        Progress: -OnProgress is called as & $OnProgress <step id> <text>. Step ids: check, copy, config, sign, catalog, pack,
        detection, rules, guide, finish (pack not for a package for Windows Server).

        Time stamp (trust mode Signature): -TimestampServer is the address of a time stamp service (http or https, no user information,
        at most 300 characters). It is used only while the package is built (files and catalogs) and saved in selfx-answers.json as the
        build setting TimestampServer, never in a settings file of the package. Before the first file is signed, one test signature
        (Assert-SelfXTimestampService) checks the service: no time stamp = the run stops with a plain text. Without -TimestampServer the
        run needs -NoTimestamp (explicit confirmation); -NoTimestamp without a certificate or together with -TimestampServer is an error.

        -AdditionalSigner: SHA1 thumbprints of further signers that the devices shall accept besides the certificate (change of the
        certificate: the new one is announced before the first package signed with it). They only go into -TrustedSigner of the install
        command; nothing is signed with them. At most 9 (Install.ps1 accepts 10 thumbprints). Needs -Certificate.

    .OUTPUTS
        An object with OutputFolder, Version, Mode (Hash or Signature), PackageFile, DetectionFile, RuleFiles, ScriptFiles, MonitoringFiles
        (Detect-SelfXHealth.ps1 and SelfX-Inventory-DCR.json when chosen), GuideFile, GuideText,
        TrustedSigner (the thumbprints of the install command) and GuideSteps (Get-SelfXIntuneGuideSteps: the same instructions as steps with
        the values to copy), AnswersFile (the name of the answer file, selfx-answers-<version>.json). PackageFile is empty for a package for
        Windows Server (no .intunewin file).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Answers,
        [Parameter(Mandatory = $true)][string]$PayloadFolder,
        [Parameter(Mandatory = $true)][string]$OutputFolder,
        [string]$ToolPath,
        [System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        [string]$TimestampServer,
        [switch]$NoTimestamp,
        [string[]]$AdditionalSigner = @(),
        [scriptblock]$OnProgress,
        [string]$Language = 'en',
        [switch]$ConfigureOnly,
        [ValidateSet('Full', 'FullSeparateConfig', 'ConfigOnly')][string]$PackageKind = 'Full'
    )
    $configPackage = ($PackageKind -eq 'ConfigOnly')
    $progress = { param([string]$id) if ($null -ne $OnProgress) { & $OnProgress $id (Get-WText "step.$id") } }
    $signed = ($null -ne $Certificate)
    $additional = @($AdditionalSigner | Where-Object { "$_".Trim() })

    # ---- input, before anything is written
    & $progress 'check'
    $a = Test-WizardAnswerSet -Answers $Answers
    if ($ConfigureOnly -and $signed) { throw 'A package that is only configured is not signed: do not combine -ConfigureOnly with a certificate.' }
    if ($TimestampServer -and -not $signed) { throw 'A time stamp server needs a certificate.' }
    if ($NoTimestamp -and -not $signed) { throw 'Signing without a time stamp (-NoTimestamp) needs a certificate.' }
    if ($NoTimestamp -and $TimestampServer) { throw 'Give either a time stamp server or -NoTimestamp, not both.' }
    # A signature without a time stamp becomes invalid when the certificate expires: it is only made when it was confirmed explicitly.
    if ($signed -and -not $TimestampServer -and -not $NoTimestamp) {
        throw 'No time stamp server was given. Without a time stamp the signatures become invalid when the certificate expires, and SelfX then starts nothing on the devices. Give a time stamp server, or confirm signing without a time stamp (-NoTimestamp).'
    }
    # Intune cannot install apps on Windows Server: its package folder is installed by hand, so no .intunewin file and no packing tool.
    $serverPackage = ($a.TargetOS -eq 'WindowsServer')
    if (-not $ConfigureOnly -and -not $serverPackage) { Assert-SelfXIntuneWinTool -ToolPath $ToolPath }
    if ($signed) {
        $problem = Get-SelfXSigningCertificateProblem $Certificate
        if ($null -ne $problem) { throw "The certificate cannot be used for code signing: $problem." }
        if ($TimestampServer -and -not (Test-SelfXTimestampUrl $TimestampServer)) { throw "The time stamp server must be an absolute http or https address without user information, of at most $($script:SelfXTimestampUrlMaxLength) characters." }
    }
    # The signers of the install command: the certificate first, then the additional ones (normalized, duplicates removed, at most 10).
    if ($additional.Count -and -not $signed) { throw 'Additional signers need a certificate (trust mode Signature).' }
    $trustedSigners = @()
    if ($signed) {
        # ConvertTo-SelfXThumbprintList returns one array (return , ...): not wrapped in @() again.
        $trustedSigners = [string[]](ConvertTo-SelfXThumbprintList -Thumbprint (@($Certificate.Thumbprint) + $additional))
        if ($trustedSigners.Count -gt 10) { throw 'At most 9 additional signers are allowed (Install.ps1 accepts 10 thumbprints).' }
    }
    $final = Test-WizardOutputFolder -OutputFolder $OutputFolder -PayloadFolder $PayloadFolder
    $parent = Split-Path -Parent $final
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

    $work = Join-Path $parent ('.selfx-build-' + [guid]::NewGuid().ToString('N').Substring(0, 12))
    $out = Join-Path $work 'out'
    $tmp = Join-Path $work 'tmp'
    $backup = $null
    try {
        # F4/F55: only this account, SYSTEM and the administrators can open the work folder from the first moment (the parent may let other
        # accounts write); out and tmp inherit these rights, and so does the result that replaces the output folder.
        $null = New-SelfXPrivateFolder -Path $work
        New-Item -ItemType Directory -Path $out, $tmp | Out-Null
        $package = Join-Path $out 'package'
        # One test signature first: a time stamp service that does not answer stops the run at once with a plain text (instead of
        # failing every file of the package after its own wait).
        if ($signed -and $TimestampServer) { Assert-SelfXTimestampService -Certificate $Certificate -TimestampServer $TimestampServer -Folder $tmp }

        # ---- copy and check
        & $progress 'copy'
        Copy-SelfXPayloadPackage -PayloadFolder $PayloadFolder -Target $package
        $payload = Test-SelfXPayloadFolder -Package $package
        $version = $payload.Version
        if ($signed) {
            # Signature mode: a file that already carries a signature of another signer is never re-signed (AGENTS.md 3.5). Checked here,
            # before anything is changed; Set-SelfXCodeSignature checks again before it signs.
            $signTypes = @('.exe', '.dll', '.ps1', '.psm1', '.psd1')
            $foreign = @(Get-ChildItem -LiteralPath $package -Recurse -File -Force | Where-Object { $signTypes -contains $_.Extension.ToLowerInvariant() } |
                ForEach-Object { Test-SelfXForeignSignature -Path $_.FullName -Thumbprint $Certificate.Thumbprint } | Where-Object { $null -ne $_ })
            if ($foreign.Count -gt 0) { throw (Get-WText 'sign.foreign' @((@($foreign | Select-Object -First 5 | ForEach-Object { "$($_.Name) ($($_.Signer))" })) -join ', ')) }
        }

        # ---- settings and logo
        & $progress 'config'
        Set-WizardPackageConfiguration -PackageFolder $package -Answers $a
        if ($configPackage) { Convert-SelfXPackageToConfigOnly -Stage $package }

        # The detection script is made from the unsigned file with the lists of the finished package (a signature block is not copied).
        $detectStage = Join-Path $tmp 'detect'
        New-Item -ItemType Directory -Path (Join-Path $detectStage 'App'), (Join-Path $detectStage 'Config') -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $package 'Detection.ps1') -Destination (Join-Path $detectStage 'Detection.ps1')

        if ($signed) {
            & $progress 'sign'
            $types = @('.exe', '.dll', '.ps1', '.psm1', '.psd1')
            $files = @(Get-ChildItem -LiteralPath $package -Recurse -File -Force | Where-Object { $types -contains $_.Extension.ToLowerInvariant() } | ForEach-Object { $_.FullName })
            $signArguments = @{ Path = $files; Certificate = $Certificate }
            if ($TimestampServer) { $signArguments.TimestampServer = $TimestampServer }
            $null = Set-SelfXCodeSignature @signArguments
            if (-not $configPackage) {
                Update-SelfXBinariesManifest -Package $package
                $null = New-SelfXCodeManifest -Stage $package -Version $version

                # SelfX.Code.cat covers everything outside Config: Config is set aside while the catalog is made, and the catalog must lie outside
                # the folder it covers until it is moved in.
                & $progress 'catalog'
                $held = Join-Path $tmp 'config-held'
                Move-Item -LiteralPath (Join-Path $package 'Config') -Destination $held
                try {
                    $catalogArguments = @{ Path = $package; CatalogFilePath = (Join-Path $tmp 'SelfX.Code.cat'); Certificate = $Certificate }
                    if ($TimestampServer) { $catalogArguments.TimestampServer = $TimestampServer }
                    $null = New-SelfXSignedCatalog @catalogArguments
                }
                finally { Move-Item -LiteralPath $held -Destination (Join-Path $package 'Config') }
                Move-Item -LiteralPath (Join-Path $tmp 'SelfX.Code.cat') -Destination (Join-Path $package 'SelfX.Code.cat')
            }
        }

        # The configuration package names the code version it is made for (the version of the payload).
        if ($configPackage) { $null = New-SelfXConfigManifest -Stage $package -MinCodeVersion $version }
        else { $null = New-SelfXConfigManifest -Stage $package }
        if ($signed) {
            $configCatalogArguments = @{ Path = (Join-Path $package 'Config'); CatalogFilePath = (Join-Path $tmp 'SelfX.Config.cat'); Certificate = $Certificate }
            if ($TimestampServer) { $configCatalogArguments.TimestampServer = $TimestampServer }
            $null = New-SelfXSignedCatalog @configCatalogArguments
            Move-Item -LiteralPath (Join-Path $tmp 'SelfX.Config.cat') -Destination (Join-Path $package 'Config\SelfX.Config.cat')
        }

        # The names are also named in the instructions of a package that is only configured.
        $namePrefix = $(if ($configPackage) { 'SelfX-Config' } else { 'SelfX-Service' })
        $packageName = $(if ($serverPackage) { '' } else { "$namePrefix-$version.intunewin" })
        $detectionName = "$namePrefix-$version.Detection.ps1"
        $packageFile = $null
        $detectionFile = $null
        $ruleFiles = New-Object System.Collections.Generic.List[string]
        if (-not $ConfigureOnly) {
            # ---- pack (not for Windows Server: the folder package is the result there)
            if (-not $serverPackage) {
                & $progress 'pack'
                $packageFile = $packageName
                $toolOutput = Join-Path $tmp 'tool'
                New-Item -ItemType Directory -Path $toolOutput -Force | Out-Null
                New-SelfXIntuneWinFile -ToolPath $ToolPath -Stage $package -SetupFile 'Install.ps1' -OutputDir $toolOutput -Target (Join-Path $out $packageFile)
            }

            # ---- detection script with the digests
            & $progress 'detection'
            $detectionFile = $detectionName
            if (-not $configPackage) { Copy-Item -LiteralPath (Get-SelfXListPath -Stage $package -ListName 'SelfX.Code.json') -Destination (Get-SelfXListPath -Stage $detectStage -ListName 'SelfX.Code.json') }
            Copy-Item -LiteralPath (Get-SelfXListPath -Stage $package -ListName 'SelfX.Config.json') -Destination (Get-SelfXListPath -Stage $detectStage -ListName 'SelfX.Config.json')
            $detectionKind = $(if ($configPackage) { 'ConfigOnly' } elseif ($PackageKind -eq 'FullSeparateConfig') { 'FullWithoutConfig' } else { 'Full' })
            $null = New-SelfXDetectionScript -Stage $detectStage -Target (Join-Path $out $detectionFile) -Kind $detectionKind
            if ($signed) {
                $detectSign = @{ Path = @((Join-Path $out $detectionFile)); Certificate = $Certificate }
                if ($TimestampServer) { $detectSign.TimestampServer = $TimestampServer }
                $null = Set-SelfXCodeSignature @detectSign
            }

            # ---- AppLocker and App Control files for the mode
            & $progress 'rules'
            $mode = $(if ($signed) { 'Publisher' } else { 'Hash' })
            if ($a.AppLockerRules -and -not $configPackage) {
                $programs = @(((Get-Content -LiteralPath (Join-Path $package 'Bin\SelfX.Binaries.json') -Raw | ConvertFrom-Json).Binaries.PSObject.Properties) | ForEach-Object { Join-Path $package ('Bin\' + $_.Name.Replace('/', '\')) })
                if ($signed) { $programs += (Join-Path $package 'Install.ps1') }
                if ($programs | Where-Object { $_ -match '\|' }) { throw 'A file name contains the character |.' }
                Invoke-SelfXRuleScript -Script (Join-Path $script:WizardToolsFolder 'New-SelfXAppLockerRules.ps1') -Arguments @(
                    '-PathList', ($programs -join '|'), '-OutputFile', (Join-Path $out 'SelfX.AppLocker.xml'), '-RuleNamePrefix', $(if ($signed) { 'SelfX' } else { "SelfX $version" }), '-Mode', $mode)
                $ruleFiles.Add('SelfX.AppLocker.xml')
            }
            if ($a.WdacBasePolicyId -and -not $configPackage) {
                Invoke-SelfXRuleScript -Script (Join-Path $script:WizardToolsFolder 'New-SelfXWdacPolicy.ps1') -Arguments @(
                    '-BasePolicyId', $a.WdacBasePolicyId, '-Level', $mode, '-PackageFolder', $package, '-DetectionFile', (Join-Path $out $detectionFile), '-OutputFolder', (Join-Path $out 'AppControl'))
                $ruleFiles.Add('AppControl\')
            }
        }

        # ---- platform scripts, answers, instructions
        & $progress 'guide'
        # The function returns one array (return , ...); @() around it would nest it and join the names into one line of the instructions.
        $scriptFiles = [string[]](Write-SelfXRoutingScripts -Answers $a -Folder $out)
        # Monitoring (Intune Remediations, inventory file): fixed files of tools\Intune. In the mode Signature the detection script is signed
        # too, so the script package can enforce the signature check.
        $monitoringFiles = [string[]](Copy-SelfXMonitoringFiles -Answers $a -Folder $out)
        if ($signed -and $monitoringFiles -contains 'Detect-SelfXHealth.ps1') {
            $monitorSign = @{ Path = @((Join-Path $out 'Detect-SelfXHealth.ps1')); Certificate = $Certificate }
            if ($TimestampServer) { $monitorSign.TimestampServer = $TimestampServer }
            $null = Set-SelfXCodeSignature @monitorSign
        }
        $answersName = Get-WizardAnswersFileName -Version $version
        Save-WizardAnswers -Path (Join-Path $out $answersName) -Answers $a -Language $Language -TimestampServer $TimestampServer
        $available = @(Get-WizardLanguages -Folder $script:WizardFolder | ForEach-Object { $_.Culture })
        $guideLanguage = $(if ($available -contains $Language) { $Language } elseif ($Language.Contains('-') -and $available -contains $Language.Split('-')[0]) { $Language.Split('-')[0] } else { 'en' })
        $guideArguments = @{ Answers = $a; Version = $version; PackageFile = $packageName; DetectionFile = $detectionName; ScriptFiles = $scriptFiles
            AnswersFile = $answersName; TrustedSigner = $trustedSigners; RuleFiles = @($ruleFiles); PackageKind = $PackageKind; MonitoringFiles = $monitoringFiles }
        $guideText = New-SelfXIntuneGuide @guideArguments
        $guideSteps = Get-SelfXIntuneGuideSteps @guideArguments -OutputFolder $final
        $guideFile = $(if ($a.TargetOS -eq 'WindowsServer') { "SelfX-Server-Guide.$guideLanguage.txt" } else { "SelfX-Intune-Guide.$guideLanguage.txt" })
        [IO.File]::WriteAllText((Join-Path $out $guideFile), $guideText, (New-Object System.Text.UTF8Encoding($true)))

        # ---- the result replaces the output folder in one move
        # F3: Directory.Move fails when the name exists (Move-Item would move the result INTO a folder that another account created there in
        # the meantime). After the move the folder at that path must be the private one that was built; otherwise the run fails.
        & $progress 'finish'
        if (Test-Path -LiteralPath $final) {
            # Checked again: a folder that appeared during the run and is no earlier result is not replaced.
            $null = Test-WizardOutputFolder -OutputFolder $OutputFolder -PayloadFolder $PayloadFolder
            $backup = Join-Path $parent ('.selfx-old-' + [guid]::NewGuid().ToString('N').Substring(0, 12))
            [IO.Directory]::Move($final, $backup)
        }
        try { [IO.Directory]::Move($out, $final) }
        catch {
            # The way back also takes only a free name; when it is taken, the earlier result stays under the name of the backup.
            if ($null -ne $backup) {
                $kept = $backup
                $backup = $null
                try { [IO.Directory]::Move($kept, $final) } catch { Write-Warning "The earlier output folder is kept as $kept" }
            }
            throw
        }
        if (-not (Test-SelfXPrivateTree -Path $final)) {
            throw "Another account can change the output folder or put another folder in its place. Do not use its content: $final"
        }
        return [pscustomobject]@{
            OutputFolder  = $final
            Version       = $version
            Mode          = $(if ($signed) { 'Signature' } else { 'Hash' })
            PackageKind   = $PackageKind
            PackageFile   = $packageFile
            DetectionFile = $detectionFile
            RuleFiles     = @($ruleFiles)
            ScriptFiles   = $scriptFiles
            MonitoringFiles = $monitoringFiles
            GuideFile     = $guideFile
            TargetOS      = $(if ($a.TargetOS -eq 'WindowsServer') { 'WindowsServer' } else { 'Windows11' })
            GuideText     = $guideText
            TrustedSigner = $trustedSigners
            GuideSteps    = $guideSteps
            AnswersFile   = $answersName
        }
    }
    finally {
        # F4/F55: no Remove-Item -Recurse (Windows PowerShell 5.1 follows a junction). The work folder and the earlier output folder are deleted
        # only when no other account can change them, and without following a link; otherwise they stay and a warning names them.
        if (Test-Path -LiteralPath $work) { $null = Remove-WizardFolder -Path $work -Kind 'work folder' }
        if ($null -ne $backup -and (Test-Path -LiteralPath $backup)) { $null = Remove-WizardFolder -Path $backup -Kind 'earlier output folder' }
    }
}

# ---------------------------------------------------------------- certificate details for the window

# Host names that only exist inside a company network: no dot, a reserved private suffix, localhost or a private IPv4 address.
function Test-WizardInternalHost {
    param([string]$HostName)
    $name = "$HostName".Trim().TrimEnd('.').ToLowerInvariant()
    if (-not $name -or $name -eq 'localhost' -or -not $name.Contains('.')) { return $true }
    if ($name -match '\.(local|lan|internal|intranet|intra|corp|home|home\.arpa|localdomain)$') { return $true }
    if ($name -match '^(10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+|127\.\d+\.\d+\.\d+|169\.254\.\d+\.\d+)$') { return $true }
    return $false
}

# What the window shows of a signing certificate: subject, issuer, end of validity, thumbprint and the addresses of the revocation lists
# (CRL distribution points) of the certificate and its chain, with warnings: no address at all, no http address (devices outside the
# network cannot reach an ldap or file address), only internal names. The chain is built without a revocation check and, where .NET
# allows it, without downloads; nothing is sent to the addresses. Text ids of the warnings: wizard texts gui.crl.none, gui.crl.nohttp,
# gui.crl.internal.
function Get-WizardCertificateInfo {
    param([Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate)
    $chain = New-Object System.Security.Cryptography.X509Certificates.X509Chain
    $chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::NoCheck
    $chain.ChainPolicy.VerificationFlags = [System.Security.Cryptography.X509Certificates.X509VerificationFlags]::AllowUnknownCertificateAuthority
    $chain.ChainPolicy.UrlRetrievalTimeout = [TimeSpan]::FromSeconds(2)
    $downloads = $chain.ChainPolicy.GetType().GetProperty('DisableCertificateDownloads')
    if ($null -ne $downloads) { $downloads.SetValue($chain.ChainPolicy, $true) }
    $certificates = New-Object System.Collections.Generic.List[System.Security.Cryptography.X509Certificates.X509Certificate2]
    try {
        $null = $chain.Build($Certificate)
        foreach ($element in $chain.ChainElements) { $certificates.Add($element.Certificate) }
    }
    catch { $certificates.Clear() }
    finally { $chain.Reset() }
    if ($certificates.Count -eq 0) { $certificates.Add($Certificate) }
    $urls = New-Object System.Collections.Generic.List[string]
    foreach ($certificate in $certificates) {
        foreach ($extension in $certificate.Extensions) {
            if ($extension.Oid.Value -ne '2.5.29.31') { continue }
            foreach ($match in [regex]::Matches($extension.Format($false), '(?i)\b(?:https?|ldap|file|ftp)://[^\s,;]+')) {
                $url = ($match.Value -replace '[\x00-\x1F\x7F]', '')
                if ($url.Length -gt 300) { $url = $url.Substring(0, 300) }
                if (-not $urls.Contains($url)) { $urls.Add($url) }
            }
        }
    }
    $warnings = New-Object System.Collections.Generic.List[string]
    $http = @($urls | Where-Object { $_ -match '(?i)^https?://' })
    if ($urls.Count -eq 0) { $warnings.Add('gui.crl.none') }
    elseif ($http.Count -eq 0) { $warnings.Add('gui.crl.nohttp') }
    if ($urls.Count -gt 0) {
        $public = @($urls | Where-Object {
                $uri = $null
                [Uri]::TryCreate($_, [UriKind]::Absolute, [ref]$uri) -and -not (Test-WizardInternalHost $uri.Host)
            })
        if ($public.Count -eq 0) { $warnings.Add('gui.crl.internal') }
    }
    return [pscustomobject]@{
        Subject    = $Certificate.Subject
        Issuer     = $Certificate.Issuer
        NotAfter   = $Certificate.NotAfter
        Thumbprint = $Certificate.Thumbprint
        CrlUrls    = $urls.ToArray()
        Warnings   = $warnings.ToArray()
    }
}

# ---------------------------------------------------------------- shared by the console and the window

# Default build settings, the same for New-SelfXPackage.ps1 and SelfXWizardGui.ps1. ToolsFolder is the folder tools (of the repository or of
# the unpacked payload archive). Without PayloadFolder the package comes from the payload around tools (it has App\SelfX.Code.json) or from
# the package folder "SelfX Service" of the repository (FromRepository: it is brought into the payload layout before the build).
function Get-WizardBuildDefaults {
    param([Parameter(Mandatory = $true)][string]$ToolsFolder, [string]$PayloadFolder)
    $root = Split-Path -Parent $ToolsFolder
    $source = $root
    $fromRepository = -not (Test-Path -LiteralPath (Join-Path $root 'App\SelfX.Code.json') -PathType Leaf)
    if ($fromRepository) { $source = Join-Path $root 'SelfX Service' }
    if ($PayloadFolder) { $source = $PayloadFolder; $fromRepository = $false }
    return [pscustomobject]@{
        PayloadFolder  = $source
        FromRepository = $fromRepository
        OutputFolder   = $(if ($fromRepository) { Join-Path $root 'build\SelfX-Guided' } else { Join-Path (Split-Path -Parent $root) 'SelfX-Guided' })
        ToolPath       = (Join-Path $ToolsFolder 'IntuneWinAppUtil.exe')
    }
}

# Builds the package from a payload folder or (FromRepository) from the package folder of the repository with a built folder Bin: the
# repository package is copied into the payload layout in a temporary folder first, which is removed afterwards. Everything else is
# Invoke-SelfXPackageBuild; the parameters are passed on unchanged.
function Invoke-SelfXWizardBuild {
    param(
        [Parameter(Mandatory = $true)]$Answers,
        [Parameter(Mandatory = $true)][string]$PayloadFolder,
        [switch]$FromRepository,
        [Parameter(Mandatory = $true)][string]$OutputFolder,
        [string]$ToolPath,
        [System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        [string]$TimestampServer,
        [switch]$NoTimestamp,
        [string[]]$AdditionalSigner = @(),
        [scriptblock]$OnProgress,
        [string]$Language = 'en',
        [switch]$ConfigureOnly,
        [ValidateSet('Full', 'FullSeparateConfig', 'ConfigOnly')][string]$PackageKind = 'Full'
    )
    $temporaryPayload = $null
    try {
        $source = $PayloadFolder
        if ($FromRepository) {
            $temporaryPayload = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-Payload-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
            $null = New-SelfXPayloadFromRepository -SourceFolder $PayloadFolder -Target $temporaryPayload
            $source = $temporaryPayload
        }
        return (Invoke-SelfXPackageBuild -Answers $Answers -PayloadFolder $source -OutputFolder $OutputFolder -ToolPath $ToolPath -Certificate $Certificate `
                -TimestampServer $TimestampServer -NoTimestamp:$NoTimestamp -AdditionalSigner $AdditionalSigner -OnProgress $OnProgress -Language $Language -ConfigureOnly:$ConfigureOnly -PackageKind $PackageKind)
    }
    finally {
        if ($temporaryPayload -and (Test-Path -LiteralPath $temporaryPayload)) { $null = Remove-WizardFolder -Path $temporaryPayload -Kind 'temporary payload' }
    }
}
