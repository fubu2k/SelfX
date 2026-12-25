<#
.SYNOPSIS
    Tests the package wizard (New-SelfXPackage.ps1, Wizard\SelfXWizard.ps1) without building a package.

.DESCRIPTION
    Isolated: works in a temporary folder, changes no repository file, sends nothing, needs no .NET SDK and no
    IntuneWinAppUtil.exe. Checks the language files, the validation of every kind of answer (including injection
    attempts), the patching of Tool_Config.xml and Ticket_Config.xml, the generated Intune scripts and the
    instructions, and the failure of invalid answer files. Invoke-SelfXPackageBuild runs on a fake payload (dummy programs) with a
    dummy for IntuneWinAppUtil.exe and without the AppLocker and ConfigCI cmdlets (the rule scripts are replaced by a recorder): a complete
    run, the files of the result, an abort in the middle (no half-finished output), a second run (SelfX.Code.json unchanged), a changed
    payload, the logo check and answers with a secret. A run in the trust mode Signature (real signatures) needs a trusted test root
    (GitHub Actions with administrator rights, or SELFX_TEST_ALLOW_ROOT_IMPORT=1) and is skipped otherwise.
    Works in Windows PowerShell 5.1 and PowerShell 7.

.NOTES
    Name    : Test-SelfXPackageWizard.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 1.48.0
    History : 1.48.0 (2026-12-25, fubu2k) F3: a folder of someone else at the output place stops the run; F4: IntuneWinAppUtil runs from a private copy that holds only the program
    History : 1.47.1 (2026-12-08, fubu2k) Folder Program Files\SelfXService in the guide
    History : 1.47.0 (2026-12-07, fubu2k) F5: questions NetworkDrives and NetworkDrivePaths (off by default, on, missing in an answer file, NetworkDrives without the measurement)
    History : 1.46.0 (2026-12-07, fubu2k) F3: question SupportAgent (agent ID, the rule of Test-SelfXAgentId, only for Windows11); an empty SupportTeams in an answer file is skipped, a value is refused with its reason, without the value
    History : 1.45.0 (2026-12-06, fubu2k) F4/F55: New-SelfXPrivateFolder (protected rights from the first moment, an existing path is refused), Test-SelfXPrivateTree (private tree, a Users write rule on a file, a junction below it), Remove-SelfXTreeNoLink (a junction below the tree is removed and its target stays, a read-only file, a missing folder, a file, a relative path) and Remove-WizardFolder (a tree that Users may change stays, a warning names it); the wizard creates the work folder private and has no Remove-Item -Recurse (static)
    History : 1.44.0 (2026-12-05, fubu2k) R7: the fake payload lists every part of the service (folder Service\SelfXService) in SelfX.Binaries.json; a changed part and a part that the manifest does not list are refused
    History : 1.43.0 (2026-12-05, fubu2k) licence texts in every package: the full package has the nine licence texts in App\Licenses, the configuration package has them in Licenses at the top (same content as the payload) and Install.ps1 -ConfigOnly knows the same names; a payload without a licence text (file and list entry removed) is refused; Convert-SelfXPackageToConfigOnly refuses a missing, an unexpected or a sub folder entry in App\Licenses and a folder Licenses at the top
    History : 1.42.0 (2026-12-04, fubu2k) R4-R: question ShowSupportPhone (yes/no, default yes, always asked, writes Show_Support_Phone; an answer file without it keeps True, no writes False and keeps the phone number, another value stops the build; texts in en and de; page Support after SupportPhone); the summary in the console and in the window says that a policy comes before the answers (en and de)
    History : 1.41.0 (2026-12-04, fubu2k) R6b-R5: the step Program of the guide of the full package and of the configuration package holds the line of the return codes (guide.s2d) in de and en, and the text names 1618 and the 24 hours
    History : 1.40.0 (2026-12-04, fubu2k) R5b-R: question TerminalServerTray (Off or On, default Off, only for WindowsServer, writes TerminalServer_Tray; Windows11 writes nothing; another value is refused or written as Off; texts in en and de; page Basics)
    History : 1.39.0 (2026-12-03, fubu2k) W1: the answer file of a run is selfx-answers-<version>.json (result AnswersFile, console run, round trip); an output folder with selfx-answers.json (before W1) or selfx-answers-<version>.json is an earlier result and is replaced; names with other characters, a path part or another extension are not (Test-WizardAnswersFileName); Get-WizardPayloadVersion (repository, payload, invalid)
    History : 1.38.0 (2026-12-03, fubu2k) B54 review: a missing switch element and the answer no adds the element (after Inventory, else first child, indentation, rest byte for byte); Inventory is never added; HealthIme default by TargetOS (console, answer file, explicit answer); loop variable not $switch
    History : 1.37.0 (2026-12-03, fubu2k) B54: questions HealthIme, HealthDefender, HealthBitLocker (yes/no, default yes), Set-SelfXHealthEnabled (only the attribute, missing element, two elements, DTD), package with the checks off and an answer file without the answers
    History : 1.36.0 (2026-12-03, fubu2k) B-9b review: line of a broken answer file without the text of the parser (Get-WizardJsonErrorLine, console run), an error of the list of assignments without "not valid"
    History : 1.35.0 (2026-12-03, fubu2k) B-9b review: red check for both palettes, contrast of the error color of Get-SelfXAsrEvents.ps1, static check over all of tools\ (all spellings, self-test, no exceptions), Get-WizardErrorPrefix and Write-WizardError never fail
    History : 1.34.0 (2026-12-03, fubu2k) B-9b: error color of the console lines (Yellow; Red fails 4.5:1 on the 5.1 blue), red check, static check of direct colors in tools\
    History : 1.33.0 (2026-12-02, fubu2k) The summary is sorted by the label of the language
    History : 1.32.0 (2026-12-02, fubu2k) B-7 review: choice texts of all choice questions, answer file errors in both languages (also through New-SelfXPackage.ps1), summary labels
    History : 1.31.0 (2026-12-02, fubu2k) B-7: tests for choice texts, summary, answer file errors in both languages, copy button names, ASR count in the docs
    History : 1.30.0 (2026-12-02, fubu2k) B11: fourth background (5.1 blue with the legacy palette; the 5.1 shortcut redefines slots 5 and 6), every color of
                                         WizardConsoleColors checked directly, the written colors must come from the table, static check: no fixed color in
                                         Write-WizardHelp and Get-WizardAnswer
    History : 1.29.0 (2026-12-02, fubu2k) B11: console colors of the explanation and question lines reach 4.5:1 on the blue of Windows PowerShell 5.1,
                                         the classic blue and the Windows Terminal black (one color table)
    History : 1.28.0 (2026-12-02, fubu2k) B7: Invoke-SelfXWindowsPowerShell, Get-WizardForeignCoreModule and Assert-WizardCoreModules (module path of PowerShell 7)
              1.1.0 (2026-11-27, fubu2k) tests of Invoke-SelfXPackageBuild; the console tests use a fake payload (layout App/Config)
              1.2.0 (2026-11-27, fubu2k) configuration package and the full package of a setup with a configuration package (-PackageKind)
              1.3.0 (2026-11-27, fubu2k) question EnvironmentMode: default Client, TerminalServer written, other values refused
              1.4.0 (2026-11-28, fubu2k) question TerminalServerHealth: only with TerminalServer, default Off, AdminOnly written
              1.5.0 (2026-11-28, fubu2k) question TargetOS instead of EnvironmentMode (no Environment_Mode written); package for Windows Server:
                                         SelfX-Server-Guide without Intune (commands with System32, Configuration Manager, no ticket routing)
              1.6.0 (2026-11-28, fubu2k) question TerminalServerSupportMail: only for WindowsServer, required, default Support mail
              1.7.0 (2026-11-28, fubu2k) package for WindowsServer: no step pack, no .intunewin file, no tool needed; Windows11 unchanged
              1.8.0 (2026-11-28, fubu2k) question DisturbWarning: default yes, writes Disturb_Warning
              1.9.1 (2026-11-28, fubu2k) the configuration package of the wizard passes the layout rule of Install.ps1 -ConfigOnly
              1.9.0 (2026-11-28, fubu2k) time stamp: kind timestamp, TimestampServer in the answer file (console, saved, refused when invalid, in no
                                         file of the package), -NoTimestamp needed without a service, test signature first, unreachable service
              1.11.0 (2026-11-28, fubu2k) question GreetingName: FirstName or Off, default FirstName, writes Greeting_Name
              1.10.0 (2026-11-28, fubu2k) monitoring: questions HealthRemediation and HealthInventory, Set-SelfXHealthInventory, files of
                                         tools\Intune in the output folder, guide step (Windows 11 and Windows Server)
              1.12.0 (2026-11-28, fubu2k) fake payload with Native/SelfXNative.dll; the guide names six files for the Defender ASR exclusion
              1.13.0 (2026-11-28, fubu2k) questions ProviderName and ProviderUrl (Provider_Name, Provider_Url); units with Phone and Hours in
                                         Ticket_Config.xml; CopilotEnabled not asked for WindowsServer
              1.14.0 (2026-11-29, fubu2k) AI help (Assist_Config.xml): answers, cross-check with the device policy, confirmation never saved
              1.15.0 (2026-11-29, fubu2k) fake payload with Assist/SelfX.Assist.exe; the guide names seven files for the Defender ASR exclusion
              1.16.0 (2026-11-29, fubu2k) fake payload with Search/SelfXSearch.dll
              1.17.0 (2026-11-29, fubu2k) on-premises AI interface removed: no Assist questions, an answer file with them is refused, no
                                         Assist_Config.xml and no Ai_EntryMode in the package; six files for the Defender ASR exclusion
              1.18.0 (2026-11-29, fubu2k) Windows SDK projection removed: no question GreetingName and no Greeting_Name; the retired answer
                                         GreetingName is read (FirstName/Off, then skipped with a hint), any other value stops the build; five
                                         files for the Defender ASR exclusion; the signature mode refuses a file with a signature of another signer
              1.19.0 (2026-11-30, fubu2k) question TerminalServerRemoteHelp: only for WindowsServer, default Off, Off or On, writes
                                         TerminalServer_RemoteHelp; Windows11 writes nothing; on the page Basics
              1.20.0 (2026-11-30, fubu2k) question UiAccent (Pink or Blue, default Pink): Ui_Accent is written, other values are refused, the company color
                                         stays a separate answer
              1.21.0 (2026-11-30, fubu2k) UiAccent with odd values (spaces, line breaks, control characters, number, list, null); Tool_Color empty in the delivered Tool_Config.xml
              1.22.0 (2026-12-01, fubu2k) field help (step 26e): metadata of every question (File, Settings, Doc), settings against Get-WizardToolConfigValues, four texts in en and de (600 characters, no link), anchors and headings of the configuration documents, a question mark in the console and in an answer file, no default line without a default, English fallback, unknown document key
              1.23.0 (2026-12-01, fubu2k) OU entry limit (one constant, 150 in the input and in Test-WizardUnitValues, 151 refused, 150 accepted); field help (step 26e-2): every question with a foldout (main, unit and target questions) has all four texts in en and de; the list of help ids has exactly four ids per question; the sub-fields of units and targets are covered
              1.24.0 (2026-12-01, fubu2k) no retired answers: GreetingName is an unknown answer (console and answer file), Remove-WizardRetiredAnswers is gone
              1.27.0 (2026-12-01, fubu2k) THIRD-PARTY-NOTICES.txt at the top of a payload is a licence text and not part of the package
              1.26.0 (2026-12-01, fubu2k) collisions before the build (rows, no values), support hours with direction marks and line separators,
                                         the forbidden characters compared with TicketMail.ps1, the check of the written Ticket_Config.xml with an error
                                         of the reader and with older readers, assignments with MultiOrg or the ticket off refused
              1.26.0 (2026-12-01, fubu2k) ticket routing by assignments: fields and keys, one assignment as a whole (kind, value, OU components, DC= only, control
                                         characters, 400 characters, category, required mail), the same assignment twice, 200 and 201, scripts one per group tag
                                         and per category that set only their value, file name collisions, guide with group rules and table, answer files with
                                         Assignments, old answer files (Units, HybridJoin, UseDeviceClass) refused, Ticket_Config.xml checked
              1.25.0 (2026-12-01, fubu2k) ticket routing: an OU does not match a longer OU name (OU=Berlin, OU=Berlin-Nord); no generated script sets TicketMail or TicketCc; a device set up by the scripts shows Phone and Hours of its assignment in the help window
    Exit code: 0 = all tests passed, 1 = at least one failed
#>
$ErrorActionPreference = 'Stop'
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder
$WizardFolder = Join-Path $ScriptFolder 'Wizard'
. (Join-Path $WizardFolder 'SelfXWizard.ps1')
. (Join-Path $RepositoryRoot 'SelfX Service\Sources\TicketMail.ps1')
. (Join-Path $RepositoryRoot 'SelfX Service\Sources\TicketSend.ps1')
. (Join-Path $ScriptFolder 'SelfXTestCertificate.ps1')
$hostExe = (Get-Process -Id $PID).Path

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

# W1: the answer file of a run carries the version of the package (the fake payloads take it from Version.txt of the repository).
$script:AnswersName = 'selfx-answers-' + (Get-SelfXVersionFromFile -Path (Join-Path $RepositoryRoot 'SelfX Service\Version.txt')) + '.json'

function Remove-PeSignature {
    # Makes a copy of a system file signable: removes the embedded signature (certificate table) of a PE file and adds unique trailing bytes,
    # so the file no longer matches the Windows catalog of the original (Get-AuthenticodeSignature would still report that signature).
    param([string]$Path)
    $bytes = [IO.File]::ReadAllBytes($Path)
    $peOffset = [BitConverter]::ToInt32($bytes, 0x3C)
    $optional = $peOffset + 24
    $directory = $optional + $(if ([BitConverter]::ToUInt16($bytes, $optional) -eq 0x20B) { 112 } else { 96 }) + 4 * 8
    $tableStart = [BitConverter]::ToUInt32($bytes, $directory)
    $tableSize = [BitConverter]::ToUInt32($bytes, $directory + 4)
    if ($tableStart -ne 0 -and $tableSize -ne 0) {
        for ($i = 0; $i -lt 8; $i++) { $bytes[$directory + $i] = 0 }
        if ($tableStart + $tableSize -ge $bytes.Length) { $bytes = $bytes[0..($tableStart - 1)] }
    }
    $bytes = $bytes + [Guid]::NewGuid().ToByteArray()
    [IO.File]::WriteAllBytes($Path, $bytes)
}

function New-FakePayload {
    # A payload as the release archive has it (App and Config, Bin with dummy programs and SelfX.Binaries.json, tools and licence texts),
    # made from the repository package folder. Real = copy real PE files for the programs (needed to sign them).
    param([string]$Folder, [switch]$RealPrograms)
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
        if ($RealPrograms) { Copy-Item -LiteralPath $(if ($name -like '*.exe') { Join-Path $env:SystemRoot 'System32\whoami.exe' } else { Join-Path $env:SystemRoot 'System32\version.dll' }) -Destination $path; Remove-PeSignature -Path $path }
        else { [IO.File]::WriteAllText($path, "binary $name") }
        $binaries[$name] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        # R7: the source of the service is the folder Service/SelfXService (every .cs file in it, Get-SelfXProgramSourceFiles).
        foreach ($sourceFile in (Get-SelfXProgramSourceFiles -PackageFolder $repo -Source $programs[$name])) { $sources[$sourceFile] = (Get-FileHash -LiteralPath (Join-Path $repo $sourceFile.Replace('/', '\')) -Algorithm SHA256).Hash }
    }
    $manifest = [ordered]@{ ManifestVersion = 3; ToolVersion = 'test'; BuiltUtc = ''; Sources = $sources; Binaries = $binaries; Licenses = $licences }
    [IO.File]::WriteAllText((Join-Path $bin 'SelfX.Binaries.json'), ($manifest | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
    $payload = Join-Path $Folder 'payload'
    $version = Get-SelfXVersionFromFile -Path (Join-Path $repo 'Version.txt')
    $null = New-SelfXPayloadFromRepository -SourceFolder $repo -Target $payload -LicenseSource $RepositoryRoot
    New-Item -ItemType Directory -Path (Join-Path $payload 'tools') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $payload 'tools\note.txt'), 'tools')
    [IO.File]::WriteAllText((Join-Path $payload 'LICENSE.md'), 'licence')
    [IO.File]::WriteAllText((Join-Path $payload 'THIRD-PARTY-NOTICES.txt'), 'licence')
    Remove-Item -LiteralPath $repo -Recurse -Force
    return $payload
}

# Reads Network_Test_Config.xml without DTD (SystemInfo.ps1 is PowerShell 7 only; this test also runs in Windows PowerShell 5.1).
function Read-NetTestFile {
    param([string]$Path)
    $xml = New-Object Xml.XmlDocument; $xml.XmlResolver = $null; $xml.Load($Path)
    $settings = $xml.SelectSingleNode('/Network_Test_Config/Settings')
    return [pscustomobject]@{
        Enabled = ($settings.GetAttribute('Enabled') -eq 'True'); Microsoft = ($settings.GetAttribute('Microsoft') -eq 'True'); HostNames = ($settings.GetAttribute('HostNames') -eq 'True'); Drives = ($settings.GetAttribute('Drives') -eq 'True')
        Targets = @($xml.SelectNodes('/Network_Test_Config/Targets/Target') | ForEach-Object { [pscustomobject]@{ Label = $_.GetAttribute('Label'); Host = $_.GetAttribute('Host'); Group = $_.GetAttribute('Group'); Kind = $_.GetAttribute('Kind') } })
    }
}
function Get-TreeDigest {
    param([string]$Folder)
    $root = (Get-Item -LiteralPath $Folder).FullName.TrimEnd('\')
    $lines = foreach ($file in @(Get-ChildItem -LiteralPath $Folder -Recurse -File -Force | Sort-Object FullName)) { '{0}={1}' -f $file.FullName.Substring($root.Length), (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash }
    return ($lines -join ';')
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-WizardTest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    # ---------------------------------------------------------- language files
    Write-Host 'Language files'
    $en = Read-WizardTextFile -Path (Join-Path $WizardFolder 'Wizard.en.xml')
    $questionIds = @((Get-WizardQuestions) | ForEach-Object { $_.Id }) + @((Get-WizardAssignmentQuestions) | ForEach-Object { $_.Id }) + @('AssignmentMore', 'Tool', 'BuildBinaries', 'Output', 'summary')
    $missing = @($questionIds | Where-Object { -not $en.ContainsKey("$_.ask") -or -not $en.ContainsKey("$_.rec") })
    Assert ($missing.Count -eq 0) ("English has .ask and .rec for every question" + $(if ($missing) { ': ' + ($missing -join ',') }))
    foreach ($language in @(Get-WizardLanguages -Folder $WizardFolder)) {
        $table = Read-WizardTextFile -Path $language.Path
        $unknown = @($table.Keys | Where-Object { -not $en.ContainsKey($_) })
        Assert ($unknown.Count -eq 0) "$($language.Culture): only known Ids"
        $bad = @($table.Keys | Where-Object { $en.ContainsKey($_) -and (([regex]::Matches($table[$_], '\{\d+\}') | ForEach-Object Value | Sort-Object) -join ',') -ne (([regex]::Matches($en[$_], '\{\d+\}') | ForEach-Object Value | Sort-Object) -join ',') })
        Assert ($bad.Count -eq 0) "$($language.Culture): same placeholders as English" 
        if ($language.Culture -ne 'en') { Assert ($table.Count -eq $en.Count) "$($language.Culture): complete ($($table.Count) of $($en.Count) texts)" }
    }
    # ---------------------------------------------------------- field help (step 26e)
    Write-Host 'Field help'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $allQuestions = Get-WizardAllQuestions
    $withoutMetadata = @($allQuestions | Where-Object { -not $_.ContainsKey('File') } | ForEach-Object { $_.Id })
    Assert ($withoutMetadata.Count -eq 0) ('every question has File and Settings' + $(if ($withoutMetadata) { ': ' + ($withoutMetadata -join ',') }))
    $metadataProblems = @($allQuestions | ForEach-Object { $problem = @(Test-WizardQuestionMetadata -Question $_); if ($problem.Count) { "$($_.Id): $($problem -join ', ')" } })
    Assert ($metadataProblems.Count -eq 0) ('the metadata of every question is valid' + $(if ($metadataProblems) { ': ' + ($metadataProblems -join '; ') }))
    Assert (@($allQuestions | Where-Object { $_.File -ne 'BuildOnly' -and $_.File -ne 'Tool_Config.xml' -and $_.File -ne 'Ticket_Config.xml' -and $_.File -ne 'Network_Test_Config.xml' -and $_.File -ne 'Health_Config.xml' -and $_.File -ne 'Assist_Config.xml' }).Count -eq 0) 'File is one of the known files'
    $badQuestion = @{ Id = 'X'; Kind = 'text'; File = 'Evil.xml'; Settings = @('A') }
    Assert (@(Test-WizardQuestionMetadata -Question $badQuestion).Count -gt 0) 'metadata: an unknown file is refused'
    Assert (@(Test-WizardQuestionMetadata -Question @{ Id = 'X'; Kind = 'text'; File = 'BuildOnly'; Settings = @('A') }).Count -gt 0) 'metadata: BuildOnly with settings is refused'
    Assert (@(Test-WizardQuestionMetadata -Question @{ Id = 'X'; Kind = 'text'; File = 'Tool_Config.xml'; Settings = @() }).Count -gt 0) 'metadata: a file without settings is refused'
    Assert (@(Test-WizardQuestionMetadata -Question @{ Id = 'X'; Kind = 'text'; File = 'Tool_Config.xml'; Settings = @('A'); Doc = '..\x' }).Count -gt 0) 'metadata: a document key with path characters is refused'
    Assert-Throws { Get-WizardHelpFacts -Question $badQuestion } 'facts: invalid metadata throws'
    # The settings of the questions that write Tool_Config.xml are the settings that Get-WizardToolConfigValues writes (every branch switched on).
    $allOn = @{ TargetOS = 'WindowsServer'; TicketEnabled = $true; ProviderName = 'Contoso'; CopilotEnabled = $true; WikiEnabled = $true; NetworkEnabled = $true; TerminalServerHealth = 'AdminOnly'; TerminalServerRemoteHelp = 'On'; TerminalServerSupportMail = 'ts@example.com'; Expert = $true; AccentColor = '#112233' }
    $writtenKeys = @((Get-WizardToolConfigValues -A $allOn).Keys | Sort-Object -Unique)
    # Brand_Logo is written by Set-WizardPackageConfiguration (it copies the file), not by Get-WizardToolConfigValues.
    $declaredKeys = @($allQuestions | Where-Object { $_.File -eq 'Tool_Config.xml' } | ForEach-Object { $_.Settings } | Where-Object { $_ -cne 'Brand_Logo' } | Sort-Object -Unique)
    $notDeclared = @($writtenKeys | Where-Object { $declaredKeys -cnotcontains $_ -and $_ -cne 'Brand_Logo' })
    $notWritten = @($declaredKeys | Where-Object { $writtenKeys -cnotcontains $_ })
    Assert ($notDeclared.Count -eq 0) ('every key written to Tool_Config.xml belongs to a question' + $(if ($notDeclared) { ': ' + ($notDeclared -join ',') }))
    Assert ($notWritten.Count -eq 0) ('every setting named by a question is written' + $(if ($notWritten) { ': ' + ($notWritten -join ',') }))
    # The questions of the four sections have the four texts in English and in German, each at most 600 characters, no control characters, no link.
    $enTable = Read-WizardTextFile -Path (Join-Path $WizardFolder 'Wizard.en.xml')
    $deTable = Read-WizardTextFile -Path (Join-Path $WizardFolder 'Wizard.de.xml')
    # No link, no UNC path, no path of the documents and no command in any text of the field help (all help.* and doc.* texts and the four texts of a question).
    $linkPattern = '(?i)https?://|www\.|\\\\|docs\\|Start-Process|Invoke-'
    $helpIds = @(Get-WizardHelpIdList)
    Assert ($helpIds.Count -gt 0 -and $helpIds.Count % 4 -eq 0) "the list of help text ids has a multiple of four entries ($($helpIds.Count))"
    $foldoutQuestions = @($allQuestions | Where-Object { $_.ContainsKey('File') })
    Assert ($helpIds.Count -eq 4 * $foldoutQuestions.Count) "every question with a foldout has four help text ids ($($foldoutQuestions.Count) questions, $($helpIds.Count) ids)"
    foreach ($question in $foldoutQuestions) {
        foreach ($pair in @(@('en', $enTable), @('de', $deTable))) {
            $missingParts = @($script:WizardHelpParts | Where-Object { -not $pair[1].ContainsKey("$($question.Id).help.$_") -or -not $pair[1]["$($question.Id).help.$_"] })
            Assert ($missingParts.Count -eq 0) (("$($pair[0]): $($question.Id) has all four texts") + $(if ($missingParts) { ' (missing: ' + ($missingParts -join ',') + ')' }))
        }
    }
    foreach ($name in 'AssignmentMail', 'AssignmentCategory', 'TargetHost', 'TargetKind') { Assert ($helpIds -contains "$name.help.empty") "the sub-field $name is covered by the help ids" }
    foreach ($id in $helpIds) {
        foreach ($pair in @(@('en', $enTable), @('de', $deTable))) {
            $text = $pair[1][$id]
            $ok = ($null -ne $text -and $text.Length -ge 3 -and $text.Length -le 600 -and $text -notmatch '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]' -and $text -notmatch $linkPattern)
            Assert $ok "help text $($pair[0]) $id (present, 3 to 600 characters, no control characters, no link)"
        }
    }
    foreach ($key in @($allQuestions | Where-Object { $_.ContainsKey('Doc') -and $_.Doc } | ForEach-Object { $_.Doc } | Sort-Object -Unique)) {
        Assert ($key -cmatch '^[a-z0-9-]{1,60}\z') "document key $key is plain"
        foreach ($doc in @(@('en', 'docs\Configuration.md', $enTable), @('de', 'docs\de\Configuration.md', $deTable))) {
            $lines = [IO.File]::ReadAllLines((Join-Path $RepositoryRoot $doc[1]), [Text.Encoding]::UTF8)
            $index = [Array]::IndexOf($lines, "<a id=`"$key`"></a>")
            Assert ($index -ge 0 -and $index + 1 -lt $lines.Count) "$($doc[0]): anchor $key exists in $($doc[1])"
            if ($index -ge 0 -and $index + 1 -lt $lines.Count) { Assert ($lines[$index + 1] -match '^#{2,3} (.+)$' -and $Matches[1].Trim() -ceq $doc[2]["doc.$key"]) "$($doc[0]): the heading below anchor $key equals the text doc.$key" }
        }
    }
    # The console: "?" asks for the explanation, the facts name the file and the settings.
    $toolName = @($allQuestions | Where-Object { $_.Id -eq 'ToolName' })[0]
    $facts = @(Get-WizardHelpFacts -Question $toolName)
    Assert (($facts -join "`n") -match 'Tool_Config\.xml' -and ($facts -join "`n") -match 'Tool_Name') 'facts: the file and the settings of ToolName are named'
    Assert (($facts -join "`n") -match 'SelfX Service' -and ($facts -join "`n") -match 'docs/Configuration\.md') 'facts: default and document are named'
    $orgFacts = @(Get-WizardHelpFacts -Question (@($allQuestions | Where-Object { $_.Id -eq 'OrgName' })[0]))
    Assert ($orgFacts[0] -eq (Get-WText 'help.buildonly')) 'facts: a build setting says that it is only used when building'
    # Texts of the mechanism and the document titles: no link, no control character (in both languages).
    $commonIds = @(Get-WizardHelpCommonIds -Questions @())
    $allTextIds = @(@($commonIds) + @($enTable.Keys | Where-Object { $_ -like 'help.*' -or $_ -like 'doc.*' }) | Sort-Object -Unique)
    foreach ($id in $allTextIds) {
        foreach ($pair in @(@('en', $enTable), @('de', $deTable))) {
            $text = $pair[1][$id]
            Assert ($null -ne $text -and $text -notmatch '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]' -and $text -notmatch $linkPattern) "text $($pair[0]) $id exists, has no control character and no link"
        }
    }
    Assert ((Format-WizardHelpText ('a' + [char]27 + '[31mb' + [char]7)) -ceq 'a[31mb') 'Format-WizardHelpText removes an escape character (negative test)'
    # A question without a Default key shows no default line; Default = '' still shows "(empty)".
    $noDefault = @{ Id = 'X'; Kind = 'bool'; File = 'BuildOnly'; Settings = @() }
    Assert ($null -eq (Format-WizardHelpDefault -Question $noDefault)) 'default: a question without a Default key has no default line'
    Assert (@(Get-WizardHelpFacts -Question $noDefault | Where-Object { $_ -eq (Get-WText 'help.default' @((Get-WText 'help.value.empty'))) -or $_ -like 'Default:*' }).Count -eq 0) 'facts: no default line without a Default key'
    $emptyDefault = @{ Id = 'X'; Kind = 'text'; File = 'Tool_Config.xml'; Settings = @('Tool_Name'); Default = '' }
    Assert ((Format-WizardHelpDefault -Question $emptyDefault) -eq (Get-WText 'help.default' @((Get-WText 'help.value.empty')))) 'default: Default = empty still shows (empty)'
    Assert (@($allQuestions | Where-Object { $_.File -eq 'BuildOnly' -and -not $_.ContainsKey('Default') -and $null -ne (Format-WizardHelpDefault -Question $_) }).Count -eq 0) 'default: no question without a Default key has a default line'
    # An unknown document key with a valid shape is refused: its title is missing.
    $unknownDoc = @{ Id = 'X'; Kind = 'text'; File = 'Tool_Config.xml'; Settings = @('Tool_Name'); Doc = 'no-such-section' }
    Assert ((@(Test-WizardQuestionMetadata -Question $unknownDoc)) -contains 'document title is missing') 'metadata: an unknown document key is refused (title is missing)'
    # A help text that is missing in German falls back to English (copy of the language files in an own folder below the temporary folder).
    $fallbackFolder = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-WizardFallback-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        $null = New-Item -ItemType Directory -Path $fallbackFolder
        Copy-Item -LiteralPath (Join-Path $WizardFolder 'Wizard.en.xml') -Destination $fallbackFolder
        $deLines = [IO.File]::ReadAllLines((Join-Path $WizardFolder 'Wizard.de.xml'), [Text.Encoding]::UTF8) | Where-Object { $_ -notmatch '<T Id="ToolName\.help\.example"' }
        [IO.File]::WriteAllLines((Join-Path $fallbackFolder 'Wizard.de.xml'), $deLines, (New-Object Text.UTF8Encoding($true)))
        Initialize-WizardTexts -Folder $fallbackFolder -Culture 'de'
        Assert ((Get-WText 'ToolName.help.example') -ceq $enTable['ToolName.help.example']) 'fallback: a help text missing in German is the English text'
        Assert ((Get-WText 'ToolName.help.for') -ceq $deTable['ToolName.help.for']) 'fallback: the other German texts stay German'
    } finally { Remove-Item -LiteralPath $fallbackFolder -Recurse -Force -ErrorAction SilentlyContinue }
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $interactiveBefore = $script:WizardInteractive
    $script:WizardInteractive = $false
    foreach ($kind in @('bool', 'int', 'choice', 'culture')) {
        $questionMark = @{ Id = 'X'; Kind = $kind; Default = $(if ($kind -eq 'int') { 1 } else { 'a' }); Choices = @('a'); Min = 0; Max = 5 }
        Assert-Throws { Get-WizardAnswer -Question $questionMark -Answers @{} -Source @{ X = '?' } } "a question mark is refused from an answer file ($kind)"
    }
    $textAnswer = Get-WizardAnswer -Question @{ Id = 'X'; Kind = 'text'; Max = 20; Default = '' } -Answers @{} -Source @{ X = '?' }
    Assert ($textAnswer -eq '?') 'a text field keeps a question mark from an answer file'
    # Interactive console (Write-Host and Read-Host are replaced): "?" shows the four texts and the facts, then the question is asked again.
    $script:WizardInteractive = $true
    $script:HostLines = New-Object System.Collections.Generic.List[string]
    $script:HostReplies = New-Object System.Collections.Generic.Queue[string]
    function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) $script:HostLines.Add("$Object") }
    function Read-Host { param($Prompt) if ($script:HostReplies.Count -eq 0) { throw 'The console asked more often than expected.' }; return $script:HostReplies.Dequeue() }
    foreach ($reply in @('?', 'Contoso Help')) { $script:HostReplies.Enqueue($reply) }
    $consoleError = $null
    try {
        $consoleAnswer = Get-WizardAnswer -Question $toolName -Answers @{}
        $shown = $script:HostLines -join "`n"
        $script:HostLines.Clear()
        $script:HostReplies.Enqueue('?'); $script:HostReplies.Enqueue('')
        $null = Get-WizardAnswer -Question @{ Id = 'NoHelpTexts'; Kind = 'text'; Max = 20; Default = 'x' } -Answers @{}
        $shownWithoutHelp = $script:HostLines -join "`n"
        $repliesLeft = $script:HostReplies.Count
    } catch { $consoleError = $_.Exception.Message }
    finally { Remove-Item function:Write-Host, function:Read-Host }
    # The asserts come after the replacement is removed, so that their output is not swallowed.
    Assert ($null -eq $consoleError) ("console: the questions run without an error" + $(if ($consoleError) { ': ' + $consoleError }))
    Assert ($consoleAnswer -eq 'Contoso Help') 'console: after the question mark the question is asked again and the next answer counts'
    foreach ($part in $script:WizardHelpParts) { Assert ($shown.Contains((Get-WText "ToolName.help.$part"))) "console: the text $part of ToolName is shown" }
    Assert ($shown -match 'Tool_Config\.xml') 'console: the facts are shown'
    Assert (($shownWithoutHelp -notmatch '\[NoHelpTexts\.help') -and $shownWithoutHelp.Contains((Get-WText 'help.none')) -and $repliesLeft -eq 0) 'console: a question without help data and texts says so and shows no "[id]" of a help text'
    $script:WizardInteractive = $interactiveBefore
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    Assert ((@(Get-WizardHelpFacts -Question $toolName) -join "`n") -match 'Schreibt: Tool_Config\.xml' -and (@(Get-WizardHelpFacts -Question $toolName) -join "`n") -match 'docs/de/Configuration\.md') 'facts in German name the German document'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'xx-YY'
    Assert ((Get-WText 'yes') -eq 'y') 'unknown culture falls back to English'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de-CH'
    Assert ((Get-WText 'yes') -eq 'j') 'de-CH uses de'

    # ---------------------------------------------------------- validation
    Write-Host 'Validation'
    Assert ((ConvertTo-WizardValue -Kind 'bool' -Value 'ja') -eq $true) 'bool ja'
    Assert ((ConvertTo-WizardValue -Kind 'bool' -Value 'n') -eq $false) 'bool n'
    Assert-Throws { ConvertTo-WizardValue -Kind 'bool' -Value 'vielleicht' } 'bool rejects other text'
    Assert ((ConvertTo-WizardValue -Kind 'mail' -Value 'it@example.com') -eq 'it@example.com') 'mail ok'
    foreach ($badMail in 'a@b', "a@example.com`nBcc: x@example.com", 'a@example.com;b@example.com', 'Name <a@example.com>', 'a b@example.com') {
        Assert-Throws { ConvertTo-WizardValue -Kind 'mail' -Value $badMail } "mail rejects '$($badMail -replace "`n", '\n')'"
    }
    Assert-Throws { ConvertTo-WizardValue -Kind 'url' -Value 'http://example.com' } 'url rejects http'
    Assert-Throws { ConvertTo-WizardValue -Kind 'url' -Value 'https://user:pw@example.com' } 'url rejects user info'
    Assert-Throws { ConvertTo-WizardValue -Kind 'url' -Value 'javascript:alert(1)' } 'url rejects javascript'
    Assert ((ConvertTo-WizardValue -Kind 'url' -Value 'https://support.example.com/x') -eq 'https://support.example.com/x') 'url https ok'
    Assert ((ConvertTo-WizardValue -Kind 'agent' -Value ' P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD ') -ceq 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD' -and (ConvertTo-WizardValue -Kind 'agent' -Value '') -eq '') 'agent: an agent ID stays as it is, empty is allowed'
    foreach ($badAgent in 'team@example.com', 'https://m365.cloud.microsoft/chat/agent/P_1.2', 'P_1', 'P_1.2/..', 'P_1.2?q=x', 'P_1.2#x', 'P_1.2%0A', 'P_1 .2', '{P_1.2}', 'javascript:alert(1)', ('P_' + [char]0x0661 + '.2'), 'Off') {
        Assert-Throws { ConvertTo-WizardValue -Kind 'agent' -Value $badAgent } "agent rejects '$badAgent'"
    }
    $linksFile = @((Join-Path (Split-Path -Parent $WizardFolder) '..\SelfX Service\Sources\SupportLinks.ps1'))[0]
    Assert ([IO.File]::ReadAllText($linksFile).Contains("'" + $script:AgentIdPattern + "'")) 'agent: the rule is the one of Test-SelfXAgentId (SupportLinks.ps1)'
    Assert-Throws { ConvertTo-WizardValue -Kind 'color' -Value 'red' } 'color rejects names'
    Assert ((ConvertTo-WizardValue -Kind 'color' -Value '#e20074') -eq '#E20074') 'color normalized'
    Assert-Throws { ConvertTo-WizardValue -Kind 'tag' -Value 'a b' } 'subject tag rejects space'
    Assert ((ConvertTo-WizardValue -Kind 'category' -Value '') -eq '' -and (ConvertTo-WizardValue -Kind 'category' -Value ' Kiosk ') -eq 'Kiosk') 'category: empty or one name'
    Assert-Throws { ConvertTo-WizardValue -Kind 'category' -Value 'Kiosk;Tablet' } 'category rejects ; (one category only)'
    Assert-Throws { ConvertTo-WizardValue -Kind 'category' -Value ('k' * 65) } 'category rejects 65 characters'
    Assert-Throws { ConvertTo-WizardValue -Kind 'int' -Value '0' -Min 1 -Max 3650 } 'int below minimum'
    Assert-Throws { ConvertTo-WizardValue -Kind 'int' -Value '99999' -Min 1 -Max 3650 } 'int above maximum'
# Network targets (kind netTarget)
$shippedNet = New-Object Xml.XmlDocument; $shippedNet.XmlResolver = $null; $shippedNet.Load((Join-Path $RepositoryRoot 'SelfX Service\Sources\Network_Test_Config.xml'))
Assert (@($shippedNet.SelectNodes('/Network_Test_Config/Targets/Target')).Count -eq $script:NetDeliveredTargets) 'the number of delivered network targets in the wizard matches Network_Test_Config.xml'
$netOk = ConvertTo-WizardValue -Kind 'netTarget' -Value ([pscustomobject]@{ Label = 'VPN gateway'; Host = 'vpn.contoso.example'; Port = '443'; Group = 'company'; Kind = 'vpn' })
Assert ($netOk.Label -eq 'VPN gateway' -and $netOk.Host -eq 'vpn.contoso.example' -and $netOk.Port -eq 443 -and $netOk.Group -eq 'Company' -and $netOk.Kind -eq 'Vpn') 'netTarget: values are normalized (group and kind spelling)'
$netBase = @{ Label = 'T'; Host = 'host.contoso.example'; Port = 443; Group = 'Company'; Kind = '' }
function New-NetTarget { param([hashtable]$Change) $copy = @{} + $netBase; foreach ($k in $Change.Keys) { $copy[$k] = $Change[$k] }; return $copy }
Assert ((ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Port = 0 })).Port -eq 0) 'netTarget: port 0 means name lookup only'
Assert ((ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = '192.168.1.20'; Port = 9100; Group = 'Local' })).Host -eq '192.168.1.20') 'netTarget: IPv4 address with a port'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = 'https://host.contoso.example' }) } 'netTarget rejects a scheme in the host'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = 'host.contoso.example/path' }) } 'netTarget rejects a path in the host'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = 'host.contoso.example:443' }) } 'netTarget rejects a port in the host'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = '\\server\share' }) } 'netTarget rejects a UNC path'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = '' }) } 'netTarget rejects an empty host'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = '300.1.1.1'; Port = 443 }) } 'netTarget rejects an invalid IPv4 address'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Host = '192.168.1.20'; Port = 0 }) } 'netTarget: an IPv4 address without a port is refused'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Port = 65536 }) } 'netTarget rejects port 65536'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Port = -1 }) } 'netTarget rejects a negative port'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Port = 'abc' }) } 'netTarget rejects a port that is no number'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Group = 'Everyone' }) } 'netTarget rejects an unknown group'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Group = '' }) } 'netTarget rejects an empty group'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Kind = 'Wifi' }) } 'netTarget rejects an unknown kind'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Group = 'Internet'; Kind = 'Vpn' }) } 'netTarget: a kind needs the group Company'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Label = '' }) } 'netTarget rejects an empty label'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Label = '<script>' }) } 'netTarget rejects markup in the label'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value (New-NetTarget @{ Label = ('x' * 41) }) } 'netTarget rejects a label of 41 characters'
Assert-Throws { ConvertTo-WizardValue -Kind 'netTarget' -Value 'vpn.contoso.example' } 'netTarget rejects a plain text'
Assert-Throws { Test-WizardNetworkTargets -Targets @(1..13 | ForEach-Object { [pscustomobject]@{ Label = "t$_" } }) } 'network targets: 13 targets are refused'
Assert-Throws { Test-WizardNetworkTargets -Targets @(1..9 | ForEach-Object { [pscustomobject]@{ Label = "t$_" } }) -Existing 4 } 'network targets: the delivered targets count too (9 + 4)'
Assert-Throws { Test-WizardNetworkTargets -Targets @([pscustomobject]@{ Label = 'VPN' }, [pscustomobject]@{ Label = 'vpn' }) } 'network targets: a label twice (upper and lower case count as equal) is refused'
Assert-Throws { Test-WizardNetworkTargets -Targets @([pscustomobject]@{ Label = 'Intune service' }) -ExistingLabels @('intune service') } 'network targets: a label of the delivered targets is refused'
    Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value 'Everything' -Choices @('Enforce', 'Audit') } 'choice rejects unknown'
    Assert ((ConvertTo-WizardValue -Kind 'choice' -Value 'audit' -Choices @('Enforce', 'Audit')) -eq 'Audit') 'choice case insensitive'
    $targetQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'TargetOS' })
    Assert ($targetQuestion.Count -eq 1 -and $targetQuestion[0].Default -eq 'Windows11' -and (($targetQuestion[0].Choices) -join ',') -eq 'Windows11,WindowsServer') 'TargetOS: one question, default Windows11, choices Windows11 and WindowsServer'
    Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value 'TerminalServer' -Choices $targetQuestion[0].Choices } 'TargetOS: another value is refused'
    Assert (@((Get-WizardQuestions) | Where-Object { $_.Id -eq 'EnvironmentMode' }).Count -eq 0) 'TargetOS: the question EnvironmentMode is gone (SelfX takes the mode from Windows)'
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer' }).Contains('Environment_Mode') -and -not (Get-WizardToolConfigValues -A @{}).Contains('Environment_Mode')) 'TargetOS: Environment_Mode is never written'
    $healthQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'TerminalServerHealth' })
    Assert ($healthQuestion.Count -eq 1 -and $healthQuestion[0].Default -eq 'Off' -and ((& $healthQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $true) -and ((& $healthQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $false) -and ((& $healthQuestion[0].When @{}) -eq $false)) 'TerminalServerHealth: one question, default Off, asked only for WindowsServer'
    Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value 'Everyone' -Choices $healthQuestion[0].Choices } 'TerminalServerHealth: another value is refused'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerHealth = 'AdminOnly' }).TerminalServer_Health -eq 'AdminOnly') 'TerminalServerHealth: AdminOnly is written'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer' }).TerminalServer_Health -eq 'Off') 'TerminalServerHealth: WindowsServer without the answer writes Off'
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11'; TerminalServerHealth = 'AdminOnly' }).Contains('TerminalServer_Health')) 'TerminalServerHealth: Windows11 writes nothing (the delivered Off stays)'
    $remoteQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'TerminalServerRemoteHelp' })
    Assert ($remoteQuestion.Count -eq 1 -and $remoteQuestion[0].Kind -eq 'choice' -and $remoteQuestion[0].Default -eq 'Off' -and (($remoteQuestion[0].Choices -join ',') -ceq 'Off,On') -and ((& $remoteQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $true) -and ((& $remoteQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $false) -and ((& $remoteQuestion[0].When @{}) -eq $false)) 'TerminalServerRemoteHelp: one question Off or On, default Off, asked only for WindowsServer'
    foreach ($badRemote in 'Yes', 'AdminOnly', 'C:\Program Files\Remote Help\RemoteHelp.exe', '..\x.exe', 'On;calc') { Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value $badRemote -Choices $remoteQuestion[0].Choices } "TerminalServerRemoteHelp: the value '$badRemote' is refused" }
    # Color variant (step 26d): one choice question with the two names, default Pink, always asked; Ui_Accent gets only Pink or Blue.
    $accentQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'UiAccent' })
    Assert ($accentQuestion.Count -eq 1 -and $accentQuestion[0].Kind -eq 'choice' -and $accentQuestion[0].Default -eq 'Pink' -and (($accentQuestion[0].Choices -join ',') -ceq 'Pink,Blue') -and $null -eq $accentQuestion[0].When -and $accentQuestion[0].ChoiceTexts) 'UiAccent: one choice question, Pink or Blue, default Pink, always asked, with a text for each value'
    foreach ($badAccent in 'Brand', 'Green', 'Pink; calc', '..\x.xaml', '#E20074', 'Blue,Pink', '') { Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value $badAccent -Choices $accentQuestion[0].Choices } "UiAccent: '$badAccent' is refused" }
    Assert ((ConvertTo-WizardValue -Kind 'choice' -Value 'blue' -Choices $accentQuestion[0].Choices) -ceq 'Blue') 'UiAccent: the spelling is normalized to Blue'
    # Odd values: spaces and line breaks around the name are trimmed and the name is normalized; anything else is refused, and the message never has the value.
    foreach ($pair in @(@(' Blue ', 'Blue'), @("Blue`n", 'Blue'), @("Pink`r`n", 'Pink'), @('PINK', 'Pink'), @(@('Blue'), 'Blue'))) {
        Assert ((ConvertTo-WizardValue -Kind 'choice' -Value $pair[0] -Choices $accentQuestion[0].Choices) -ceq $pair[1]) ('UiAccent: the value is accepted and normalized to ' + $pair[1])
    }
    foreach ($oddAccent in @("Pi`tnk", "Blue`nPink", 'Blue Pink', 'Gr33n-secret', 5, 1.5, $true, @('Blue', 'Pink'), $null)) {
        $message = $null
        try { $null = ConvertTo-WizardValue -Kind 'choice' -Value $oddAccent -Choices $accentQuestion[0].Choices } catch { $message = $_.Exception.Message }
        $leaks = ($oddAccent -is [string]) -and $oddAccent.Trim() -ne '' -and $message -like ('*' + $oddAccent.Trim() + '*')
        Assert ($null -ne $message -and -not $leaks) 'UiAccent: an odd value (control character, number, boolean, list, null) is refused and the message does not repeat it'
    }
    foreach ($weirdAccent in @(' Blue ', "Blue`n", "Pi`tnk", $null, 5, @('Blue'), 'blue', '<x/>', "Blue`0")) {
        Assert ((Get-WizardToolConfigValues -A @{ UiAccent = $weirdAccent; AccentColor = ''; TargetOS = 'Windows11' })['Ui_Accent'] -cin @('Pink', 'Blue')) 'Ui_Accent: whatever the answer is, only Pink or Blue is written'
    }
    # The delivered Tool_Config.xml keeps Tool_Color empty (the wizard does not write it, so the preview shows the color of the package).
    $shippedConfig = New-Object Xml.XmlDocument; $shippedConfig.XmlResolver = $null; $shippedConfig.Load((Join-Path $RepositoryRoot 'SelfX Service\Sources\Tool_Config.xml'))
    Assert ([string]::IsNullOrEmpty($shippedConfig.GUI_Config.Tool_Color) -and [string]::IsNullOrEmpty($shippedConfig.GUI_Config.Brand_Accent_Color) -and -not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11' }).Contains('Tool_Color')) 'Tool_Config.xml: Tool_Color is empty in the delivered file and the wizard does not write it'
    $valuesBlue = Get-WizardToolConfigValues -A @{ UiAccent = 'Blue'; AccentColor = ''; TargetOS = 'Windows11' }
    $valuesNone = Get-WizardToolConfigValues -A @{ AccentColor = ''; TargetOS = 'Windows11' }
    $valuesBad = Get-WizardToolConfigValues -A @{ UiAccent = 'Blue; calc'; AccentColor = ''; TargetOS = 'Windows11' }
    $valuesBoth = Get-WizardToolConfigValues -A @{ UiAccent = 'Blue'; AccentColor = '#E20074'; TargetOS = 'Windows11' }
    Assert ($valuesBlue['Ui_Accent'] -ceq 'Blue' -and -not $valuesBlue.Contains('Brand_Accent_Color')) 'Ui_Accent: Blue is written, no company color'
    Assert ($valuesNone['Ui_Accent'] -ceq 'Pink' -and $valuesBad['Ui_Accent'] -ceq 'Pink') 'Ui_Accent: a missing or an invalid answer gives Pink'
    Assert ($valuesBoth['Ui_Accent'] -ceq 'Blue' -and $valuesBoth['Brand_Accent_Color'] -eq '#E20074' -and $valuesBoth['Brand_TitleBar_Color'] -eq '#E20074') 'Ui_Accent and the company color are two separate settings'
    foreach ($cultureName in 'en', 'de') { $colorTable = Read-WizardTextFile -Path (Join-Path $WizardFolder "Wizard.$cultureName.xml"); foreach ($choice in 'Pink', 'Blue') { Assert ($colorTable.ContainsKey("UiAccent.choice.$choice") -and $colorTable["UiAccent.choice.$choice"]) "${cultureName}: a text for the color variant $choice" } }
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerRemoteHelp = 'On' }).TerminalServer_RemoteHelp -eq 'On') 'TerminalServerRemoteHelp: On is written'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer' }).TerminalServer_RemoteHelp -eq 'Off' -and (Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerRemoteHelp = 'Off' }).TerminalServer_RemoteHelp -eq 'Off') 'TerminalServerRemoteHelp: WindowsServer without the answer or with Off writes Off'
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11'; TerminalServerRemoteHelp = 'On' }).Contains('TerminalServer_RemoteHelp')) 'TerminalServerRemoteHelp: Windows11 writes nothing (the delivered Off stays)'
    # R5b-R (R3): the status icon on a terminal server (TerminalServer_Tray), the same pattern as TerminalServerRemoteHelp.
    $trayQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'TerminalServerTray' })
    Assert ($trayQuestion.Count -eq 1) 'TerminalServerTray: one question'
    if ($trayQuestion.Count -eq 1) {
        Assert ($trayQuestion[0].Kind -eq 'choice' -and $trayQuestion[0].Default -eq 'Off' -and (($trayQuestion[0].Choices -join ',') -ceq 'Off,On') -and $trayQuestion[0].File -eq 'Tool_Config.xml' -and ((@($trayQuestion[0].Settings) -join ',') -ceq 'TerminalServer_Tray') -and ((& $trayQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $true) -and ((& $trayQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $false) -and ((& $trayQuestion[0].When @{}) -eq $false)) 'TerminalServerTray: Off or On, default Off, writes TerminalServer_Tray, asked only for WindowsServer'
        foreach ($badTray in 'Yes', 'True', 'AdminOnly', '1', 'On;calc') { Assert-Throws { ConvertTo-WizardValue -Kind 'choice' -Value $badTray -Choices $trayQuestion[0].Choices } "TerminalServerTray: the value '$badTray' is refused" }
    }
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerTray = 'On' }).TerminalServer_Tray -ceq 'On') 'TerminalServerTray: WindowsServer with On writes On'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer' }).TerminalServer_Tray -ceq 'Off' -and (Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerTray = 'Off' }).TerminalServer_Tray -ceq 'Off') 'TerminalServerTray: WindowsServer without the answer or with Off writes Off'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerTray = 'Yes' }).TerminalServer_Tray -ceq 'Off') 'TerminalServerTray: another value in an answer file is written as Off'
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11'; TerminalServerTray = 'On' }).Contains('TerminalServer_Tray')) 'TerminalServerTray: Windows11 writes nothing (the delivered Off stays)'
    foreach ($cultureName in 'en', 'de') {
        $trayTexts = Read-WizardTextFile -Path (Join-Path $WizardFolder "Wizard.$cultureName.xml")
        foreach ($suffix in 'ask', 'rec', 'label', 'help.for', 'help.where', 'help.example', 'help.empty') { Assert ($trayTexts.ContainsKey("TerminalServerTray.$suffix") -and $trayTexts["TerminalServerTray.$suffix"]) "${cultureName}: text TerminalServerTray.$suffix" }
    }
    Assert ([IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1')) -match "Id = 'basics'; Questions = @\([^)]*'TerminalServerRemoteHelp', 'TerminalServerTray'") 'TerminalServerTray: on the page Basics after TerminalServerRemoteHelp'
    $disturbQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'DisturbWarning' })
    Assert ($disturbQuestion.Count -eq 1 -and $disturbQuestion[0].Kind -eq 'bool' -and $disturbQuestion[0].Default -eq $true -and $null -eq $disturbQuestion[0].When) 'DisturbWarning: one yes/no question, default yes, always asked'
    Assert ((Get-WizardToolConfigValues -A @{ DisturbWarning = $false }).Disturb_Warning -eq $false -and (Get-WizardToolConfigValues -A @{ DisturbWarning = $true }).Disturb_Warning -eq $true) 'DisturbWarning: the answer is written as Disturb_Warning'
    Assert ((Get-WizardToolConfigValues -A @{}).Disturb_Warning -eq $true) 'DisturbWarning: an answer file without it keeps the hint on'
    # F3: support agent: optional, only for Windows11 (never offered on a terminal server), no question about Teams.
    $agentQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'SupportAgent' })
    Assert ($agentQuestion.Count -eq 1 -and $agentQuestion[0].Kind -eq 'agent' -and $agentQuestion[0].Default -eq '' -and -not $agentQuestion[0].Required -and ((@($agentQuestion[0].Settings) -join ',') -ceq 'Support_Agent')) 'SupportAgent: one optional agent ID, empty by default, writes Support_Agent'
    Assert ((& $agentQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $true -and (& $agentQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $false) 'SupportAgent: asked for Windows11 only'
    Assert ((Get-WizardToolConfigValues -A @{}).Support_Agent -ceq '' -and -not (Get-WizardToolConfigValues -A @{}).Contains('Support_Teams')) 'SupportAgent: no answer keeps the agent off; Support_Teams is not written'
    foreach ($cultureName in 'en', 'de') {
        $agentTexts = Read-WizardTextFile -Path (Join-Path $WizardFolder "Wizard.$cultureName.xml")
        Assert (@($agentTexts.Keys | Where-Object { $_ -like 'SupportTeams.*' -or $_ -eq 'gui.kind.teams' }).Count -eq 0 -and "$($agentTexts['SupportAgent.help.where'])" -match '/chat/agent/') "${cultureName}: the texts of SupportAgent say where the ID is; no text of SupportTeams is left"
        Initialize-WizardTexts -Folder $WizardFolder -Culture $cultureName
        foreach ($oldTeams in 'team@contoso.example', 'https://teams.microsoft.com/l/chat/0/0?users=team@contoso.example', $false, 0) {
            $teamsMessage = ''; try { Assert-WizardNoRetiredAnswers -Source @{ OrgName = 'Contoso'; SupportTeams = $oldTeams } } catch { $teamsMessage = "$($_.Exception.Message)" }
            Assert ($teamsMessage -ceq $agentTexts['err.retired.teams'] -and $teamsMessage -match 'SupportAgent' -and $teamsMessage -notmatch 'team@') "${cultureName}: an answer file with SupportTeams '$oldTeams' is refused with the reason, without the value"
        }
    }
    foreach ($emptyTeams in '', '   ', $null) {
        $teamsSource = @{ OrgName = 'Contoso'; SupportTeams = $emptyTeams }
        Assert-WizardNoRetiredAnswers -Source $teamsSource
        Assert (-not $teamsSource.ContainsKey('SupportTeams') -and $teamsSource.Count -eq 1) "an empty SupportTeams ('$emptyTeams') of an earlier answer file is taken out, the other answers stay"
    }
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    # R4: phone numbers in the help window (Show_Support_Phone), asked on every package right after the phone number.
    $phoneQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'ShowSupportPhone' })
    Assert ($phoneQuestion.Count -eq 1 -and $phoneQuestion[0].Kind -eq 'bool' -and $phoneQuestion[0].Default -eq $true -and $null -eq $phoneQuestion[0].When -and $phoneQuestion[0].File -eq 'Tool_Config.xml' -and ((@($phoneQuestion[0].Settings) -join ',') -ceq 'Show_Support_Phone')) 'ShowSupportPhone: one yes/no question, default yes, always asked, writes Show_Support_Phone'
    $questionIds = @((Get-WizardQuestions) | ForEach-Object { $_.Id })
    Assert ([array]::IndexOf($questionIds, 'ShowSupportPhone') -eq ([array]::IndexOf($questionIds, 'SupportPhone') + 1)) 'ShowSupportPhone: asked in the console right after SupportPhone'
    Assert ((Get-WizardToolConfigValues -A @{}).Show_Support_Phone -eq $true -and (Get-WizardToolConfigValues -A @{ ShowSupportPhone = $true }).Show_Support_Phone -eq $true -and (Get-WizardToolConfigValues -A @{ ShowSupportPhone = $false }).Show_Support_Phone -eq $false) 'ShowSupportPhone: no answer and yes write True, no writes False'
    foreach ($goodPhone in @(@('ja', $true), @('nein', $false), @('no', $false), @('1', $true))) { Assert ((ConvertTo-WizardValue -Kind 'bool' -Value $goodPhone[0]) -eq $goodPhone[1]) "ShowSupportPhone: the answer '$($goodPhone[0])' is read as $($goodPhone[1])" }
    foreach ($badPhone in 'vielleicht', 'Hide', 'yes; calc', '2') { Assert-Throws { ConvertTo-WizardValue -Kind 'bool' -Value $badPhone } "ShowSupportPhone: the answer '$badPhone' is refused" }
    foreach ($cultureName in 'en', 'de') {
        $phoneTexts = Read-WizardTextFile -Path (Join-Path $WizardFolder "Wizard.$cultureName.xml")
        foreach ($suffix in 'ask', 'rec', 'label', 'help.for', 'help.where', 'help.example', 'help.empty') { Assert ($phoneTexts.ContainsKey("ShowSupportPhone.$suffix") -and $phoneTexts["ShowSupportPhone.$suffix"]) "${cultureName}: text ShowSupportPhone.$suffix" }
        # The summary of the console and of the window says that a policy comes before these answers on the device.
        $policyWord = $(if ($cultureName -eq 'de') { 'Richtlinie' } else { 'policy' })
        foreach ($summaryId in 'summary.rec', 'gui.page.summary.intro') { Assert ("$($phoneTexts[$summaryId])" -match $policyWord) "${cultureName}: $summaryId names the policy (group policy or Intune)" }
    }
    Assert ([IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1')) -match "Id = 'support'; Questions = @\([^)]*'SupportPhone', 'ShowSupportPhone'") 'ShowSupportPhone: on the page Support after SupportPhone'
# Greeting: no question, no setting and no retired answer; GreetingName is an unknown answer like any other.
Assert (@((Get-WizardQuestions) | Where-Object { $_.Id -eq 'GreetingName' }).Count -eq 0) 'GreetingName: no question'
Assert (-not (Get-WizardToolConfigValues -A @{ GreetingName = 'Off' }).Contains('Greeting_Name')) 'GreetingName: Greeting_Name is not written'
$greetingError = ''; try { [void](Test-WizardAnswerSet -Answers @{ OrgName = 'Contoso'; GreetingName = 'Off' }) } catch { $greetingError = $_.Exception.Message }
Assert ($greetingError.Contains((Get-WText 'err.answer.unknown' @('GreetingName')))) 'GreetingName: an unknown answer'
Assert ($null -eq (Get-Command Remove-WizardRetiredAnswers -ErrorAction SilentlyContinue)) 'No retired answers any more'
# Console colors of the hint, explanation and question lines (B11). Every color of $script:WizardConsoleColors must reach 4.5:1 (WCAG AA, sRGB
# formula) on the blue of Windows PowerShell 5.1 (with the Campbell and with the legacy palette), on the classic console blue and on the black of
# Windows Terminal. The shortcut of Windows PowerShell 5.1 redefines only two slots of the palette: color 5 (DarkMagenta) as #012456, the
# background, and color 6 (DarkYellow) as #EEEDF0, the body text; the other 14 colors come from the console palette (Campbell on current Windows).
$consoleContrastPalettes = @{
    Campbell = @{ Black = '#0C0C0C'; DarkBlue = '#0037DA'; DarkGreen = '#13A10E'; DarkCyan = '#3A96DD'; DarkRed = '#C50F1F'; DarkMagenta = '#881798'; DarkYellow = '#C19C00'; Gray = '#CCCCCC'; DarkGray = '#767676'; Blue = '#3B78FF'; Green = '#16C60C'; Cyan = '#61D6D6'; Red = '#E74856'; Magenta = '#B4009E'; Yellow = '#F9F1A5'; White = '#F2F2F2' }
    Legacy   = @{ Black = '#000000'; DarkBlue = '#000080'; DarkGreen = '#008000'; DarkCyan = '#008080'; DarkRed = '#800000'; DarkMagenta = '#800080'; DarkYellow = '#808000'; Gray = '#C0C0C0'; DarkGray = '#808080'; Blue = '#0000FF'; Green = '#00FF00'; Cyan = '#00FFFF'; Red = '#FF0000'; Magenta = '#FF00FF'; Yellow = '#FFFF00'; White = '#FFFFFF' }
}
$consoleShortcutSlots = @{ DarkMagenta = '#012456'; DarkYellow = '#EEEDF0' }
$consoleContrastCombos = @(
    @{ Name = 'Windows PowerShell 5.1 blue #012456, Campbell palette'; Background = '#012456'; Palette = 'Campbell'; Slots = $consoleShortcutSlots }
    @{ Name = 'Windows PowerShell 5.1 blue #012456, legacy palette'; Background = '#012456'; Palette = 'Legacy'; Slots = $consoleShortcutSlots }
    @{ Name = 'classic console blue #000080, legacy palette'; Background = '#000080'; Palette = 'Legacy'; Slots = @{} }
    @{ Name = 'Windows Terminal black #0C0C0C, Campbell palette'; Background = '#0C0C0C'; Palette = 'Campbell'; Slots = @{} }
)
function Get-ConsoleContrastRatio {
    param([string]$Foreground, [string]$Background)
    $values = @()
    foreach ($hex in @($Foreground, $Background)) {
        $channels = foreach ($offset in 1, 3, 5) {
            $c = [Convert]::ToInt32($hex.Substring($offset, 2), 16) / 255
            if ($c -le 0.03928) { $c / 12.92 } else { [math]::Pow(($c + 0.055) / 1.055, 2.4) }
        }
        $values += (0.2126 * $channels[0]) + (0.7152 * $channels[1]) + (0.0722 * $channels[2])
    }
    $light = [math]::Max($values[0], $values[1]); $dark = [math]::Min($values[0], $values[1])
    return ($light + 0.05) / ($dark + 0.05)
}
function Get-ConsoleColorHex {
    param([hashtable]$Combo, [string]$Color)
    if ($Combo.Slots.ContainsKey($Color)) { return $Combo.Slots[$Color] }
    return $consoleContrastPalettes[$Combo.Palette][$Color]
}
# The colors that Write-WizardHelp and Get-WizardAnswer really write are collected while the Write-Host mock runs; it prints nothing.
$previousInteractive = $script:WizardInteractive
$script:WizardInteractive = $true
$script:ConsoleColorsUsed = New-Object System.Collections.Generic.List[string]
function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) if ($ForegroundColor) { $script:ConsoleColorsUsed.Add("$ForegroundColor") } }
function Read-Host { param($Prompt) return '' }
$consoleColorError = ''
try {
    # Get-WizardQuestions returns the whole list as one array (return ,), so the list is kept in a variable and unrolled from there.
    $colorQuestions = Get-WizardQuestions
    $colorQuestions | ForEach-Object { Write-WizardHelp -Question $_ }
    foreach ($kind in 'bool', 'choice') {
        $colorAsk = @($colorQuestions | Where-Object { $_.Kind -eq $kind } | Select-Object -First 1)
        if ($colorAsk.Count) { $null = Get-WizardAnswer -Question $colorAsk[0] -Answers @{} }
    }
} catch { $consoleColorError = "$($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]" }
finally {
    Remove-Item -Path Function:\Write-Host, Function:\Read-Host -ErrorAction SilentlyContinue
    $script:WizardInteractive = $previousInteractive
}
$consoleColorsUsed = @($script:ConsoleColorsUsed | Sort-Object -Unique)
$consoleColorTable = $script:WizardConsoleColors
Assert ($consoleColorError -eq '') "the help and the question lines are written without an error $consoleColorError"
Assert ($consoleColorsUsed.Count -gt 0) 'the help and the question lines set a console color'
Assert (@($consoleColorsUsed | Where-Object { $_ -notin @($consoleColorTable.Values) }).Count -eq 0) "the colors written by the help and the question lines all come from WizardConsoleColors (written: $($consoleColorsUsed -join ', '))"
Assert (@('Heading', 'Recommendation', 'Explanation', 'Ask', 'Warning', 'Error' | Where-Object { -not $consoleColorTable.ContainsKey($_) }).Count -eq 0) 'WizardConsoleColors has Heading, Recommendation, Explanation, Ask, Warning and Error'
Assert ($consoleColorTable.Explanation -ne 'Gray') 'WizardConsoleColors: the explanation color is not Gray (too close to the body text)'
foreach ($combo in $consoleContrastCombos) {
    foreach ($role in @($consoleColorTable.Keys | Sort-Object)) {
        $color = $consoleColorTable[$role]
        $hex = Get-ConsoleColorHex -Combo $combo -Color $color
        if (-not $hex) { Assert $false "WizardConsoleColors.$role = $color is no console color"; continue }
        $ratio = Get-ConsoleContrastRatio -Foreground $hex -Background $combo.Background
        Assert ($ratio -ge 4.5) ("console color $role = $color on $($combo.Name): $([math]::Round($ratio, 2)):1, 4.5:1 needed")
    }
}
# Red must fail this check (B-9b): on the blue of Windows PowerShell 5.1 neither red of the two palettes reaches 4.5:1, so no error line is red.
Assert ((Get-ConsoleContrastRatio -Foreground '#E74856' -Background '#012456') -lt 4.5) 'red of the Campbell palette #E74856 is below 4.5:1 on the 5.1 blue: errors are not red'
Assert ((Get-ConsoleContrastRatio -Foreground '#FF0000' -Background '#012456') -lt 4.5) 'red of the legacy palette #FF0000 is below 4.5:1 on the 5.1 blue: errors are not red'
# Get-SelfXAsrEvents.ps1 does not load the wizard: its error color is its own constant and must reach 4.5:1 on the four backgrounds too.
$asrSource = Get-Content -LiteralPath (Join-Path $ScriptFolder 'Get-SelfXAsrEvents.ps1') -Raw
$asrColorMatch = [regex]::Match($asrSource, '(?m)^\$script:AsrErrorColor\s*=\s*''([A-Za-z]+)''')
Assert $asrColorMatch.Success 'Get-SelfXAsrEvents.ps1 names its error color in $script:AsrErrorColor'
if ($asrColorMatch.Success) {
    foreach ($combo in $consoleContrastCombos) {
        $asrHex = Get-ConsoleColorHex -Combo $combo -Color $asrColorMatch.Groups[1].Value
        $asrRatio = $(if ($asrHex) { Get-ConsoleContrastRatio -Foreground $asrHex -Background $combo.Background } else { 0 })
        Assert ($asrRatio -ge 4.5) ("Get-SelfXAsrEvents.ps1 error color $($asrColorMatch.Groups[1].Value) on $($combo.Name): $([math]::Round($asrRatio, 2)):1, 4.5:1 needed")
    }
}
# Static check (B-9b): no script in tools\ (all folders, also tools\Intune and tools\Wizard) names an error or warning color of its own: Red, Yellow,
# DarkRed, DarkYellow, Magenta or DarkMagenta as -ForegroundColor or -BackgroundColor (also quoted or with a colon), as [ConsoleColor]::<color> or as
# ForegroundColor = / BackgroundColor = (RawUI). The color table of the wizard is the place for these colors; Get-SelfXAsrEvents.ps1 uses its
# constant. Test scripts (their FAIL lines) are not checked. There is no exception.
$directColorPattern = '(?i)(-(?:Foreground|Background)Color(?:\s*:\s*|\s+)[''"]?|\[(?:System\.)?ConsoleColor\]::|(?:Foreground|Background)Color\s*=\s*[''"]?)(?:Red|Yellow|DarkRed|DarkYellow|Magenta|DarkMagenta)\b'
$directColorFound = @(
    'Write-Host "x" -ForegroundColor Red', "Write-Host 'x' -ForegroundColor 'Yellow'", 'Write-Host x -ForegroundColor "DarkRed"', 'Write-Host x -ForegroundColor:Magenta',
    'Write-Host x -ForegroundColor: DarkYellow', 'Write-Host x -BackgroundColor DarkMagenta', 'Write-Host x -BackgroundColor:"Red"', '$c = [ConsoleColor]::Red',
    '$c = [System.ConsoleColor]::Yellow', '$Host.UI.RawUI.ForegroundColor = ''Red''', '$Host.UI.RawUI.BackgroundColor = "DarkRed"', '$raw.ForegroundColor = Magenta',
    'Write-Host x -foregroundcolor red')
foreach ($sample in $directColorFound) { Assert ($sample -match $directColorPattern) "the direct color check finds: $sample" }
$directColorNotFound = @('Write-Host x -ForegroundColor $script:WizardConsoleColors.Error', 'Write-Host x -ForegroundColor $script:AsrErrorColor', 'Write-Host x -ForegroundColor $color',
    'Write-Host x -ForegroundColor Green', 'Write-Host x -ForegroundColor Cyan', 'Write-Host x -ForegroundColor Redish')
foreach ($sample in $directColorNotFound) { Assert ($sample -notmatch $directColorPattern) "the direct color check does not find: $sample" }
$directColorHits = @()
$directColorFiles = @(Get-ChildItem -LiteralPath $ScriptFolder -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.psm1' -and $_.Name -notlike 'Test-*' })
foreach ($file in $directColorFiles) {
    foreach ($hit in @(Select-String -LiteralPath $file.FullName -Pattern $directColorPattern)) { $directColorHits += "$($file.Name):$($hit.LineNumber)" }
}
Assert ($directColorFiles.Count -gt 10 -and @($directColorFiles | Where-Object { $_.Name -eq 'Detect-SelfXHealth.ps1' }).Count -eq 1) "the direct color check reads all scripts of tools\, also tools\Intune ($($directColorFiles.Count) files)"
Assert ($directColorHits.Count -eq 0) "no script in tools\ names an error or warning color of its own (found: $($directColorHits -join ', '))"
# Error lines never fail themselves (B-9b review): Get-WizardErrorPrefix gives the prefix of the texts, and 'Error:' when the texts cannot be loaded,
# have no error.prefix or Get-WText fails; Write-WizardError writes prefix and message in the error color, Yellow without the color table.
$savedWizardTexts = $script:WizardTexts
$savedGetWText = ${function:Get-WText}
$savedInitializeTexts = ${function:Initialize-WizardTexts}
$savedConsoleColors = $script:WizardConsoleColors
$prefixResults = [ordered]@{}
$script:ErrorLinesWritten = New-Object System.Collections.Generic.List[string]
$prefixRunError = ''
try {
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    $prefixResults.German = Get-WizardErrorPrefix
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $prefixResults.English = Get-WizardErrorPrefix
    $withoutPrefix = @{}
    foreach ($key in @($script:WizardTexts.Keys)) { if ($key -ne 'error.prefix') { $withoutPrefix[$key] = $script:WizardTexts[$key] } }
    $script:WizardTexts = $withoutPrefix
    $prefixResults.UnknownId = Get-WizardErrorPrefix
    Set-Item -Path Function:\Get-WText -Value { throw 'texts not loadable' }
    try { $prefixResults.GetWTextThrows = Get-WizardErrorPrefix } catch { $prefixResults.GetWTextThrows = "exception: $($_.Exception.Message)" }
    Set-Item -Path Function:\Get-WText -Value $savedGetWText
    $script:WizardTexts = @{}
    Set-Item -Path Function:\Initialize-WizardTexts -Value { throw 'language file not loadable' }
    try { $prefixResults.InitializeThrows = Get-WizardErrorPrefix } catch { $prefixResults.InitializeThrows = "exception: $($_.Exception.Message)" }
    Set-Item -Path Function:\Initialize-WizardTexts -Value $savedInitializeTexts
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) $script:ErrorLinesWritten.Add("$ForegroundColor|$Object") }
    Write-WizardError 'broken answer file'
    $script:WizardConsoleColors = $null
    Write-WizardError 'no color table'
} catch { $prefixRunError = "$($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]" }
finally {
    Remove-Item -Path Function:\Write-Host -ErrorAction SilentlyContinue
    Set-Item -Path Function:\Get-WText -Value $savedGetWText
    Set-Item -Path Function:\Initialize-WizardTexts -Value $savedInitializeTexts
    $script:WizardConsoleColors = $savedConsoleColors
    $script:WizardTexts = $savedWizardTexts
}
Assert ($prefixRunError -eq '') "the error prefix checks run without an error $prefixRunError"
Assert ($prefixResults.German -eq 'Fehler:') "error prefix with the German texts: Fehler: (got $($prefixResults.German))"
Assert ($prefixResults.English -eq 'Error:') "error prefix with the English texts: Error: (got $($prefixResults.English))"
Assert ($prefixResults.UnknownId -eq 'Error:') "error prefix without the text error.prefix: Error:, not [error.prefix] (got $($prefixResults.UnknownId))"
Assert ($prefixResults.GetWTextThrows -eq 'Error:') "error prefix when Get-WText fails: Error:, no exception (got $($prefixResults.GetWTextThrows))"
Assert ($prefixResults.InitializeThrows -eq 'Error:') "error prefix when the language file cannot be loaded: Error:, no exception (got $($prefixResults.InitializeThrows))"
Assert ($script:ErrorLinesWritten.Count -eq 2 -and $script:ErrorLinesWritten[0] -eq "$($savedConsoleColors.Error)|Fehler: broken answer file") "Write-WizardError writes prefix and message in the error color of the table (got $($script:ErrorLinesWritten -join ' / '))"
Assert ($script:ErrorLinesWritten.Count -eq 2 -and $script:ErrorLinesWritten[1] -eq 'Yellow|Fehler: no color table') 'Write-WizardError without the color table: Yellow'
# Every error line of the wizard goes through Write-WizardError (B-9b review): no Write-Host writes invalid, error.prefix or Assignment.duplicate itself,
# and the hint after a duplicate assignment is in the same error line (one error, not an error and a separate warning).
$wizardErrorSource = Get-Content -LiteralPath (Join-Path $WizardFolder 'SelfXWizard.ps1') -Raw
Assert (-not ($wizardErrorSource -match 'Write-Host\s*\(\s*\(?\s*Get-WText\s+''(invalid|error\.prefix|Assignment\.duplicate)''')) 'the wizard writes invalid, error.prefix and Assignment.duplicate only through Write-WizardError'
Assert ($wizardErrorSource.Contains('Write-WizardError ($_.Exception.Message + '' '' + (Get-WText ''Assignment.duplicate''))')) 'the hint after a duplicate assignment is in the same error line, without "not valid" (the error concerns the whole assignment)'
# Line of a broken answer file (B-9b review): from the message of PowerShell 7 ("line n, position m") or of Windows PowerShell 5.1 ("(offset):"),
# clamped to the last line; $null when the message names neither. The technical text itself is never shown.
$jsonText = "{`r`n  ""OrgName"": ""Contoso"",`r`n  this is not json`r`n}"
Assert ((Get-WizardJsonErrorLine -Message "Conversion from JSON failed with error: Unexpected character. Path 'OrgName', line 3, position 2." -Text $jsonText) -eq 3) 'JSON error line from the PowerShell 7 message'
Assert ((Get-WizardJsonErrorLine -Message "Unexpected end when deserializing object. Path 'OrgName', line 9, position 0." -Text $jsonText) -eq 4) 'JSON error line past the end of the text: the last line'
$offset5 = $jsonText.IndexOf('this')
Assert ((Get-WizardJsonErrorLine -Message ("Invalid object passed in, ':' or '}}' expected. ({0}): {{ ""OrgName""" -f $offset5) -Text $jsonText) -eq 3) 'JSON error line from the Windows PowerShell 5.1 message (character position)'
Assert ($null -eq (Get-WizardJsonErrorLine -Message 'Invalid JSON primitive: x. (999):' -Text $jsonText)) 'JSON error: a position past the end of the text gives no line'
Assert ($null -eq (Get-WizardJsonErrorLine -Message 'something else' -Text $jsonText)) 'JSON error: a message without a line or position gives no line'
Assert ($null -eq (Get-WizardJsonErrorLine -Message 'Invalid object passed in. (3):' -Text $null)) 'JSON error: no text, no line from a position'
Assert ((Get-WText 'err.answerfile.json' @(3)) -notmatch '\{0\}' -and (Get-WText 'err.answerfile.json.noline') -notmatch '\[err') 'the texts of a broken answer file exist'
# Static check: the help and the question path name no color of its own. A Write-Host there takes its -ForegroundColor (and -BackgroundColor)
# only from $script:WizardConsoleColors.<role>.
$wizardTokens = $null; $wizardParseErrors = $null
$wizardAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $WizardFolder 'SelfXWizard.ps1'), [ref]$wizardTokens, [ref]$wizardParseErrors)
foreach ($functionName in 'Write-WizardHelp', 'Get-WizardAnswer') {
    $functionAst = $wizardAst.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $functionName }, $true)
    $writeHostCalls = @($functionAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Write-Host' }, $true))
    $ownColors = @()
    foreach ($call in $writeHostCalls) {
        $elements = @($call.CommandElements)
        for ($index = 0; $index -lt $elements.Count; $index++) {
            $element = $elements[$index]
            if ($element -isnot [System.Management.Automation.Language.CommandParameterAst] -or $element.ParameterName -notin 'ForegroundColor', 'BackgroundColor') { continue }
            $valueText = if ($element.Argument) { $element.Argument.Extent.Text } elseif ($index + 1 -lt $elements.Count) { $elements[$index + 1].Extent.Text } else { '' }
            if ($valueText -notmatch '^\$script:WizardConsoleColors\.[A-Za-z]+$') { $ownColors += "-$($element.ParameterName) $valueText" }
        }
    }
    Assert ($null -ne $functionAst -and $writeHostCalls.Count -gt 0) "$functionName is found and writes with Write-Host"
    Assert ($ownColors.Count -eq 0) "$functionName has no fixed color of its own ($($ownColors -join '; '))"
}
    # Publisher (step 27): ProviderName text up to 60 characters, ProviderUrl https only and only asked with a name.
    $providerName = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'ProviderName' })
    $providerUrl = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'ProviderUrl' })
    Assert ($providerName.Count -eq 1 -and $providerName[0].Kind -eq 'text' -and $providerName[0].Max -eq 60 -and $providerName[0].Default -eq '' -and $null -eq $providerName[0].When) 'ProviderName: one optional text question, up to 60 characters, asked for both systems'
    Assert ($providerUrl.Count -eq 1 -and $providerUrl[0].Kind -eq 'url' -and ((& $providerUrl[0].When @{ ProviderName = 'Contoso IT' }) -eq $true) -and ((& $providerUrl[0].When @{ ProviderName = '' }) -eq $false) -and ((& $providerUrl[0].When @{}) -eq $false)) 'ProviderUrl: an address question, only asked with a name'
    Assert-Throws { ConvertTo-WizardValue -Kind 'text' -Value ('a' * 61) -Max 60 } 'ProviderName: 61 characters are refused'
    Assert-Throws { ConvertTo-WizardValue -Kind 'text' -Value "Contoso`tIT" -Max 60 } 'ProviderName: control characters are refused'
    foreach ($badUrl in 'http://it.contoso.example', 'https://user:pw@it.contoso.example', 'file:///C:/x', 'javascript:alert(1)') { Assert-Throws { ConvertTo-WizardValue -Kind 'url' -Value $badUrl } "ProviderUrl: '$badUrl' is refused" }
    $providerValues = Get-WizardToolConfigValues -A @{ ProviderName = 'Contoso IT'; ProviderUrl = 'https://it.contoso.example' }
    Assert ($providerValues.Provider_Name -eq 'Contoso IT' -and $providerValues.Provider_Url -eq 'https://it.contoso.example') 'Provider: name and address are written'
    $providerValues = Get-WizardToolConfigValues -A @{ ProviderName = ''; ProviderUrl = 'https://it.contoso.example' }
    Assert ($providerValues.Provider_Name -eq '' -and $providerValues.Provider_Url -eq '') 'Provider: without a name no address is written'
    Assert ((Get-WizardToolConfigValues -A @{}).Provider_Name -eq '') 'Provider: an answer file without it writes an empty name (not shown)'
    # Copilot Chat is never offered on a terminal server: the question is not asked for a package for Windows Server.
    $copilotQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'CopilotEnabled' })
    Assert ($copilotQuestion.Count -eq 1 -and ((& $copilotQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $true) -and ((& $copilotQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $false)) 'CopilotEnabled: asked for Windows11 only'
    $serverAnswers = Test-WizardAnswerSet -Answers @{ OrgName = 'Contoso'; TargetOS = 'WindowsServer'; TerminalServerSupportMail = 'ts@contoso.example'; CopilotEnabled = $true }
    Assert ((Get-WizardToolConfigValues -A $serverAnswers).Copilot_Enabled -eq $false) 'CopilotEnabled: an answer file for WindowsServer with Copilot on writes Copilot_Enabled False'
    # Assignments: kind, value, optional category, required mail, optional Cc, phone and hours; the answer file keys.
    # Get-WizardAssignmentQuestions returns one array (return , ...): not wrapped in @() again.
    $assignmentQuestions = Get-WizardAssignmentQuestions
    Assert ((@($assignmentQuestions | ForEach-Object { $_.Id }) -join ',') -eq 'AssignmentKind,AssignmentValue,AssignmentCategory,AssignmentMail,AssignmentCc,AssignmentPhone,AssignmentHours') 'Assignments: the fields in order'
    Assert ((@($assignmentQuestions | ForEach-Object { $_.Key }) -join ',') -eq 'Kind,Value,Category,Mail,Cc,Phone,Hours') 'Assignments: the keys of the answer file'
    Assert ((@($assignmentQuestions | Where-Object { $_.Required } | ForEach-Object { $_.Id }) -join ',') -eq 'AssignmentKind,AssignmentValue,AssignmentMail') 'Assignments: kind, value and mail are required'
    Assert ((@($assignmentQuestions | Where-Object Id -eq 'AssignmentKind')[0].Choices -join ',') -eq 'GroupTag,OU') 'Assignments: the kind is a choice of GroupTag and OU (no free text)'
    Assert (-not (@((Get-WizardQuestions) | ForEach-Object { $_.Id }) | Where-Object { $_ -in @('HybridJoin', 'UseGroupTags', 'UseDeviceClass') })) 'the questions HybridJoin, UseGroupTags and UseDeviceClass are gone'
    Assert-Throws { ConvertTo-WizardValue -Kind 'phone' -Value '+49 30 1234; x' } 'AssignmentPhone: other characters are refused'
    Assert-Throws { ConvertTo-WizardValue -Kind 'text' -Value ('a' * 61) -Max 60 } 'AssignmentHours: 61 characters are refused'
    # One assignment as a whole: the value depends on the kind.
    $okAssignment = { param([hashtable]$Change) $item = [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER'; Category = ''; Mail = 'it@contoso.example'; Cc = ''; Phone = ''; Hours = '' }; foreach ($k in $Change.Keys) { $item[$k] = $Change[$k] }; [pscustomobject]$item }
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{})).Count -eq 0) 'assignment: a group tag with mail is valid'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Mail = '' })).Contains('AssignmentMail')) 'assignment: the support mail is required'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Mail = 'a@contoso.example;b@contoso.example' })).Contains('AssignmentMail')) 'assignment: exactly one address'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Value = 'DE-BER, DE-MUC' })).Contains('AssignmentValue')) 'assignment: exactly one group tag (no list)'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Value = '' })).Contains('AssignmentValue')) 'assignment: a category alone is impossible (the value is required)'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Kind = 'Category'; Value = 'Kiosk' })).Contains('AssignmentKind')) 'assignment: the kind Category does not exist'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Category = 'Kiosk;x' })).Contains('AssignmentCategory')) 'assignment: a category with ; is refused'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Kind = 'OU'; Value = 'OU=Berlin,OU=Sites' })).Count -eq 0) 'assignment: an OU with two components is valid'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Kind = 'OU'; Value = 'CN=Computers' })).Count -eq 0) 'assignment: a CN= component is valid'
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Kind = 'OU'; Value = 'OU=Smith\, Miller' })).Count -eq 0) 'assignment: an OU with an escaped comma is valid'
    foreach ($badOu in @('DC=contoso,DC=com', 'OU=Berlin,DC=contoso', 'Berlin', 'OU=', 'OU=Berlin,,OU=Sites', "OU=Ber`tlin", ('OU=' + ('a' * 398)), 'OU=Berlin\')) {
        Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Kind = 'OU'; Value = $badOu })).Contains('AssignmentValue')) "assignment: the OU '$($badOu.Substring(0, [Math]::Min(20, $badOu.Length)))' is refused"
    }
    Assert ((ConvertTo-WizardOuValue ' ou = Berlin , OU=Sites ') -eq 'OU=Berlin,OU=Sites') 'OU: spaces around = and , are removed, the type in capitals'
    Assert ((ConvertTo-WizardOuValue ('OU=' + ('a' * 397))).Length -eq 400) 'OU: 400 characters are accepted'
    # The list: no assignment twice (case ignored, an OU by its components), at most 200.
    Test-WizardAssignmentList -Assignments @((& $okAssignment @{}), (& $okAssignment @{ Category = 'Kiosk'; Mail = 'kiosk@contoso.example' }))
    Assert-Throws { Test-WizardAssignmentList -Assignments @((& $okAssignment @{}), (& $okAssignment @{ Value = 'de-it1-ber'; Mail = 'other@contoso.example' })) } 'the same assignment twice is refused (case ignored)'
    Assert-Throws { Test-WizardAssignmentList -Assignments @((& $okAssignment @{ Kind = 'OU'; Value = 'OU=Berlin' }), (& $okAssignment @{ Kind = 'OU'; Value = ' ou = berlin ' })) } 'the same OU twice is refused (compared by components)'
    Assert-Throws { Test-WizardAssignmentList -Assignments @((& $okAssignment @{ Category = 'Kiosk' }), (& $okAssignment @{ Category = 'KIOSK' })) } 'the same assignment with category twice is refused'
    $many = @(1..200 | ForEach-Object { & $okAssignment @{ Value = "TAG-$_" } })
    Test-WizardAssignmentList -Assignments $many
    Assert-Throws { Test-WizardAssignmentList -Assignments @($many + @(& $okAssignment @{ Value = 'TAG-201' })) } '201 assignments are refused (200 accepted)'
    # Ticket_Config.xml: one unit per contact, rules with category first.
    $routing = Get-SelfXTicketRouting -Assignments @((& $okAssignment @{}), (& $okAssignment @{ Kind = 'OU'; Value = 'OU=Berlin' }), (& $okAssignment @{ Category = 'Kiosk'; Mail = 'kiosk@contoso.example' }))
    Assert ((@($routing.Units).Count -eq 2) -and (@($routing.Rules | ForEach-Object { "$($_.Source):$($_.Category):$($_.Unit)" }) -join ',') -eq 'GroupTag:Kiosk:U2,GroupTag::U1,OU::U1') 'routing: two assignments with the same contact share a unit, the rule with category comes first'
    # Platform scripts: one per group tag and one per category; file name collisions stop the build.
    $scriptList = Get-SelfXRoutingScriptList -Assignments @((& $okAssignment @{}), (& $okAssignment @{ Category = 'Kiosk' }), (& $okAssignment @{ Kind = 'OU'; Value = 'OU=Hamburg'; Category = 'kiosk' }), (& $okAssignment @{ Value = 'de-it1-ber'; Category = 'Tablet' }))
    Assert ((@($scriptList | ForEach-Object { $_.File }) -join ',') -eq 'Set-SelfXGroupTag-DE-IT1-BER.ps1,Set-SelfXCategory-Kiosk.ps1,Set-SelfXCategory-Tablet.ps1') 'scripts: one per group tag and one per category (case ignored), none for an OU'
    Assert ($scriptList[0].Rule -eq '(device.devicePhysicalIds -any (_ -eq "[OrderID]:DE-IT1-BER"))' -and $scriptList[1].Rule -eq '(device.deviceCategory -eq "Kiosk")') 'scripts: the dynamic group rule of each (OrderID, deviceCategory)'
    Assert-Throws { Get-SelfXRoutingScriptList -Assignments @((& $okAssignment @{ Value = 'Kiosk 1' }), (& $okAssignment @{ Value = 'Kiosk_1' })) } 'scripts: two values that give the same file name stop the build'
    foreach ($entry in $scriptList) {
        $text = New-SelfXRoutingValueScript -Name $entry.Name -Value $entry.Value
        $parseErrors = $null; $tokens = $null
        $ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
        $names = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ } | Sort-Object -Unique)
        Assert (@($parseErrors).Count -eq 0 -and $text -notmatch 'Ticket(Mail|Cc)' -and $text -match "\`$name = '$($entry.Name)'" -and (@($names | Where-Object { $_ -notin @('Test-Path', 'New-Item', 'New-ItemProperty', 'Out-Null', 'Write-Output') }).Count -eq 0)) "$($entry.File): parses, sets only $($entry.Name), no TicketMail, only the expected commands"
    }
    Assert-Throws { New-SelfXRoutingValueScript -Name 'GroupTag' -Value "T'; Remove-Item C:\ -Recurse; '" } 'scripts: a value outside the rule is refused before the script is written'
    # Collisions of script names are found before the build; the message names the rows, not the values.
    $collisionMessage = ''
    try { Test-WizardAssignmentList -Assignments @((& $okAssignment @{ Value = 'Kiosk 1' }), (& $okAssignment @{ Value = 'Kiosk_1'; Mail = 'b@contoso.example' })) } catch { $collisionMessage = $_.Exception.Message }
    Assert ($collisionMessage -ceq (Get-WText 'err.assignlist.script' @(2, (Get-WText 'err.assignlist.what.GroupTag'), 1)) -and $collisionMessage -notmatch 'Kiosk') "collision before the build: rows named, no values ($collisionMessage)"
    $categoryCollision = @(Get-WizardAssignmentScriptCollisions -Assignments @((& $okAssignment @{ Category = 'Kiosk 1' }), (& $okAssignment @{ Value = 'X'; Category = 'Kiosk_1' })))
    Assert ($categoryCollision.Count -eq 1 -and $categoryCollision[0].Index -eq 1 -and $categoryCollision[0].Field -eq 'AssignmentCategory' -and $categoryCollision[0].Other -eq 0) 'collision of two categories: at the category of the later row'
    Assert (@(Get-WizardAssignmentScriptCollisions -Assignments @((& $okAssignment @{ Value = 'Kiosk' }), (& $okAssignment @{ Value = 'X'; Category = 'Kiosk' }))).Count -eq 0) 'a group tag and a category with the same text are no collision (other script names)'
    Assert (@(Get-WizardAssignmentScriptCollisions -Assignments @((& $okAssignment @{ Category = 'Kiosk' }), (& $okAssignment @{ Value = 'X'; Category = 'KIOSK' }))).Count -eq 0) 'the same category in another case is one value, no collision'
    # Support hours of an assignment: the same characters as SelfX refuses for the help window (one constant, compared with TicketMail.ps1).
    Assert ($script:WizardDisplayTextForbidden -ceq $script:SelfXDisplayTextForbidden) 'support hours: the forbidden characters of the wizard are the ones of TicketMail.ps1'
    foreach ($mark in @([char]0x202E, [char]0x2028, [char]0x200F, [char]0x2066, [char]0x0085)) {
        Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Hours = ('Mo-Fr ' + $mark + '08-16') })).Contains('AssignmentHours')) ("support hours with U+{0:X4} are refused at the field" -f [int]$mark)
    }
    Assert ((Get-WizardAssignmentProblems -Assignment (& $okAssignment @{ Hours = 'Mo.-Fr. <08-16> & Sa.' })).Count -eq 0) 'support hours with < > & are accepted (they are escaped in the file)'
    # The check of the written Ticket_Config.xml: errors of the reader, an older reader and a reader that loses rules stop the build.
    $readerAssignments = @((& $okAssignment @{}), (& $okAssignment @{ Category = 'Kiosk'; Mail = 'kiosk@contoso.example' }), (& $okAssignment @{ Kind = 'OU'; Value = 'OU=Hamburg'; Mail = 'hh@contoso.example' }))
    $readerRoot = Join-Path $work 'reader'
    $readerConfig = Join-Path $readerRoot 'Ticket_Config.xml'
    New-Item -ItemType Directory -Path (Join-Path $readerRoot 'real\Sources'), (Join-Path $readerRoot 'errors\App'), (Join-Path $readerRoot 'old\App'), (Join-Path $readerRoot 'fewer\App'), (Join-Path $readerRoot 'flat\App') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Sources\Ticket_Config.xml') -Destination $readerConfig
    Set-SelfXTicketConfig -Path $readerConfig -Assignments $readerAssignments
    Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Sources\TicketMail.ps1') -Destination (Join-Path $readerRoot 'real\Sources\TicketMail.ps1')
    # Stand-ins for the reader of a package: one with an error, one of an older version (rules without Category and MatchParts), one that loses a
    # rule with a category, one that reads the OU as one text (no components).
    [IO.File]::WriteAllText((Join-Path $readerRoot 'errors\App\TicketMail.ps1'), 'function Read-SelfXTicketConfig { param($Path) [pscustomobject]@{ Units = @{}; Rules = @(); Errors = @(''Rule 1: stand-in error'') } }')
    [IO.File]::WriteAllText((Join-Path $readerRoot 'old\App\TicketMail.ps1'), 'function Read-SelfXTicketConfig { param($Path) [pscustomobject]@{ Units = @{}; Rules = @(1..3 | ForEach-Object { [pscustomobject]@{ Index = $_; Source = ''GroupTag''; Match = ''x''; Regex = $null; Unit = ''U1'' } }); Errors = @() } }')
    [IO.File]::WriteAllText((Join-Path $readerRoot 'fewer\App\TicketMail.ps1'), 'function Read-SelfXTicketConfig { param($Path) [pscustomobject]@{ Units = @{}; Rules = @(1..3 | ForEach-Object { [pscustomobject]@{ Index = $_; Source = ''GroupTag''; Match = ''x''; MatchParts = @(); Regex = $null; Category = ''''; Unit = ''U1'' } }); Errors = @() } }')
    [IO.File]::WriteAllText((Join-Path $readerRoot 'flat\App\TicketMail.ps1'), 'function Read-SelfXTicketConfig { param($Path) [pscustomobject]@{ Units = @{}; Rules = @([pscustomobject]@{ Index = 1; Source = ''GroupTag''; Match = ''x''; MatchParts = @(); Regex = $null; Category = ''Kiosk''; Unit = ''U2'' }, [pscustomobject]@{ Index = 2; Source = ''GroupTag''; Match = ''x''; MatchParts = @(); Regex = $null; Category = ''''; Unit = ''U1'' }, [pscustomobject]@{ Index = 3; Source = ''OU''; Match = ''OU=Hamburg''; MatchParts = @(); Regex = $null; Category = ''''; Unit = ''U3'' }); Errors = @() } }')
    Test-WizardTicketConfigFile -PackageFolder (Join-Path $readerRoot 'real') -Path $readerConfig -Assignments $readerAssignments
    Assert $true 'Ticket_Config.xml check: the reader of the same version accepts the written file'
    $readerMessage = { param($folder) $message = ''; try { Test-WizardTicketConfigFile -PackageFolder (Join-Path $readerRoot $folder) -Path $readerConfig -Assignments $readerAssignments } catch { $message = $_.Exception.Message }; $message }
    Assert ((& $readerMessage 'errors') -like 'The written Ticket_Config.xml is not valid:*') 'Ticket_Config.xml check: an error of the reader stops the build'
    foreach ($folder in 'old', 'fewer', 'flat') {
        $message = & $readerMessage $folder
        Assert ($message -like 'The package is older than this wizard*' -and $message -notmatch '@|DE-IT1-BER|Kiosk|Hamburg') "Ticket_Config.xml check: a reader '$folder' stops the build with a plain message without values"
    }
    $tsMailQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'TerminalServerSupportMail' })
    Assert ($tsMailQuestion.Count -eq 1 -and $tsMailQuestion[0].Kind -eq 'mail' -and $tsMailQuestion[0].Required -and ((& $tsMailQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $true) -and ((& $tsMailQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $false) -and ((& $tsMailQuestion[0].Default @{ SupportMail = 's@contoso.example' }) -eq 's@contoso.example')) 'TerminalServerSupportMail: one required mail question, only for WindowsServer, default the support mail'
    Assert-Throws { ConvertTo-WizardValue -Kind 'mail' -Value 'a@contoso.example;b@contoso.example' } 'TerminalServerSupportMail: a list of addresses is refused'
    Assert ((Get-WizardToolConfigValues -A @{ TargetOS = 'WindowsServer'; TerminalServerSupportMail = 'ts@contoso.example' }).TerminalServer_Support_Mail -eq 'ts@contoso.example') 'TerminalServerSupportMail: written as TerminalServer_Support_Mail'
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11'; TerminalServerSupportMail = 'ts@contoso.example' }).Contains('TerminalServer_Support_Mail')) 'TerminalServerSupportMail: Windows11 writes nothing (the delivered empty value stays)'
    # Instructions for Windows Server: no Intune; the commands run in a 64-bit process (System32, not sysnative). English texts here; the
    # German ones of the tests before are loaded again afterwards.
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $srvGuide = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'WindowsServer'; Assignments = @() } -Version '3.1.0' -PackageFile 'p.intunewin' -DetectionFile 'd.ps1' -OutputFolder 'C:\Out'
    $srvIds = @($srvGuide.Steps | ForEach-Object { $_.Id }) -join ','
    $srvText = (@($srvGuide.Header) + @($srvGuide.Steps | ForEach-Object { $_.Lines })) -join "`n"
    $srvInstall = @($srvGuide.Steps | Where-Object Id -eq 'program' | ForEach-Object { $_.Copies } | Where-Object Label -eq 'gui.copy.install')[0].Value
    Assert ($srvIds -eq 'requirements,files,program,configmgr,asr,test') "server guide: steps without Intune ($srvIds)"
    Assert ($srvInstall -like '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe *-File .\Install.ps1' -and $srvText -notmatch 'sysnative' -and $srvText -notmatch 'intune\.microsoft\.com') 'server guide: install command with System32, no sysnative, no Intune admin center'
    Assert ($srvText -match '20348' -and $srvText -match 'Server Core' -and $srvText -match 'Configuration Manager' -and $srvText -match '(?m)^6\. Test on a pilot server') 'server guide: requirements, Configuration Manager and the test step (6)'
    Assert ((@($srvGuide.Steps | Where-Object Id -eq 'files')[0].Copies[0].Value) -eq 'C:\Out\package') 'server guide: the path of the package folder can be copied'
    Assert ($srvText -notmatch '(?i)intunewin' -and $srvText -notmatch 'p\.intunewin') 'server guide: does not name the .intunewin file'
    $srvSigned = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'WindowsServer'; Assignments = @([pscustomobject]@{ Kind = 'GroupTag'; Value = 'T'; Category = ''; Mail = 'u@contoso.example' }) } -Version '3.1.0' -PackageFile 'p' -DetectionFile 'd' -ScriptFiles @('Set-SelfXGroupTag-T.ps1') -TrustedSigner @(('A' * 40)) -RuleFiles @('SelfX.AppLocker.xml') -PackageKind FullSeparateConfig
    Assert ((@($srvSigned.Steps | ForEach-Object { $_.Id }) -join ',') -eq 'requirements,files,program,configmgr,trust,certchange,rules,asr,test,separate' -and ((@($srvSigned.Steps | ForEach-Object { $_.Lines }) -join "`n") -match "-TrustedSigner $('A' * 40)")) 'server guide: signature, rules and the note of a separate configuration; no Intune platform scripts for the ticket routing'
    $srvConfig = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'WindowsServer'; Assignments = @() } -Version '3.1.0' -PackageFile 'p' -DetectionFile 'd' -PackageKind ConfigOnly
    $srvConfigText = (@($srvConfig.Header) + @($srvConfig.Steps | ForEach-Object { $_.Lines })) -join "`n"
    Assert ((@($srvConfig.Steps | ForEach-Object { $_.Id }) -join ',') -eq 'requirements,files,program,configmgr,test' -and $srvConfigText -match 'Install\.ps1 -ConfigOnly' -and $srvConfigText -match 'configuration package' -and $srvConfigText -notmatch 'Uninstall\.ps1') 'server guide of the configuration package: -ConfigOnly, nothing to uninstall'
    Assert ((@((Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'Windows11'; Assignments = @() } -Version '3.1.0').Steps | ForEach-Object { $_.Id }) -join ',') -eq 'app,program,requirements,detection,dependency,assignment,asr,test') 'Windows11: the Intune guide as before'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de-CH'
    Assert-Throws { ConvertTo-WizardValue -Kind 'text' -Value "a`r`nb" -Max 40 } 'text rejects line breaks'
    Assert-Throws { Test-WizardAssignmentValues -Assignment ([pscustomobject]@{ Kind = 'GroupTag'; Value = 'x;y'; Category = ''; Mail = 'a@contoso.example' }) } 'group tag rejects ;'
    Assert-Throws { ConvertTo-WizardValue -Kind 'list' -Value 'A, B' } 'the kind list is gone (one value per assignment)'

    # ---------------------------------------------------------- XML patching
    Write-Host 'XML patching'
    $xml = "<?xml version=`"1.0`"?>`n<!-- <Name>comment</Name> not here -->`n<R><A>1</A><B></B><C />`n</R>"
    $xmlComment = "<?xml version=`"1.0`"?>`n<!-- keep me -->`n<R><A>1</A><B></B><C />`n</R>"
    $patched = Set-XmlElementText -Xml (Set-XmlElementText -Xml (Set-XmlElementText -Xml $xmlComment -Name 'A' -Value 'x') -Name 'B' -Value 'y') -Name 'C' -Value 'z'
    Assert ($patched -match '<!-- keep me -->' -and $patched -match '<A>x</A><B>y</B><C>z</C>') 'values replaced, comment and layout kept'
    $evil = Set-XmlElementText -Xml $xmlComment -Name 'A' -Value '</A><Evil attr="1"/>&'
    $doc = New-Object Xml.XmlDocument; $doc.LoadXml($evil)
    Assert ($doc.R.A -eq '</A><Evil attr="1"/>&' -and $null -eq $doc.SelectSingleNode('//Evil')) 'XML special characters are escaped (no injection)'
    Assert-Throws { Set-XmlElementText -Xml $xmlComment -Name 'Missing' -Value 'x' } 'missing element is an error'
    Assert-Throws { Set-XmlElementText -Xml '<R><A>1</A><A>2</A></R>' -Name 'A' -Value 'x' } 'duplicate element is an error'

    # ---------------------------------------------------------- end to end (configure only)
    Write-Host 'Wizard run (-ConfigureOnly)'
    $toolConfig = Join-Path $RepositoryRoot 'SelfX Service\Sources\Tool_Config.xml'
    $ticketConfig = Join-Path $RepositoryRoot 'SelfX Service\Sources\Ticket_Config.xml'
    $hashBefore = @((Get-FileHash $toolConfig).Hash, (Get-FileHash $ticketConfig).Hash)
    $fakePayload = New-FakePayload -Folder (Join-Path $work 'fake')
    $logo = Join-Path $work 'logo.png'
    [IO.File]::WriteAllBytes($logo, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
    $answers = [ordered]@{
        WizardLanguage = 'de'; ToolLanguage = 'Auto'; ShowLanguageSetting = $true; OrgName = 'Contoso <&> Test'; ToolName = 'SelfX'
        SupportMail = 'it-support@contoso.example'; SupportPhone = '+49 30 1234'; SupportHours = 'Mo.-Fr. 08:00-17:00'
        SupportWebsite = 'https://support.contoso.example'; SupportAgent = ''; LogoPath = $logo; AccentColor = '#e20074'
        TicketEnabled = $true; TicketMail = 'servicedesk@contoso.example'; TicketSubjectTag = 'SelfX'; MultiOrg = $true
        Assignments = @(
            [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER'; Category = ''; Mail = 'it-berlin@contoso.example'; Cc = ''; Phone = '+49 30 5555'; Hours = 'Mo.-Fr. <08-16> & Sa.' },
            [ordered]@{ Kind = 'OU'; Value = 'OU=Berlin'; Mail = 'it-berlin@contoso.example'; Phone = '+49 30 5555'; Hours = 'Mo.-Fr. <08-16> & Sa.' },
            [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER'; Category = 'Tablet'; Mail = 'it-mobile@contoso.example'; Cc = 'service@contoso.example' }
        )
        CopilotEnabled = $true; CopilotAudience = 'User'; CopilotClearClipboard = $true
        WikiEnabled = $true; WikiUrl = 'https://wiki.contoso.example/start'; WikiName = 'Contoso <Wiki>'
        ProviderName = 'Contoso <IT> & Co'; ProviderUrl = 'https://it.contoso.example'
        TrayIcon = $true; ShortcutDesktop = $false; ShortcutStartMenu = $true; Expert = $false
        NetworkEnabled = $true; NetworkMicrosoft = $true; NetworkHostNames = $false; NetworkDrives = $true; NetworkDrivePaths = $true
        NetworkTargets = @(
            [ordered]@{ Label = 'VPN gateway'; Host = 'vpn.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' },
            [ordered]@{ Label = 'File server'; Host = 'files.contoso.example'; Port = 445; Group = 'Company'; Kind = 'Intranet' }
        )
    }
    function Invoke-Wizard {
        param([hashtable]$Answers, [string]$Folder, [switch]$AsJson, [string]$Language = 'de', [string]$RawText, [string]$FilePath)
        $file = Join-Path $work ([guid]::NewGuid().ToString('N') + '.json')
        if ($FilePath) { $file = $FilePath }
        elseif ($RawText) { [IO.File]::WriteAllText($file, $RawText, (New-Object Text.UTF8Encoding($false))) }
        else { [IO.File]::WriteAllText($file, ($Answers | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false))) }
        $output = & $hostExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ScriptFolder 'New-SelfXPackage.ps1') -AnswerFile $file -OutputFolder $Folder -PayloadFolder $fakePayload -ConfigureOnly -Language $Language 2>&1
        return [pscustomobject]@{ Exit = $LASTEXITCODE; Output = ($output | Out-String) }
    }
    $out = Join-Path $work 'out'
    $run = Invoke-Wizard -Answers $answers -Folder $out
    Assert ($run.Exit -eq 0) ("wizard run exits with 0" + $(if ($run.Exit -ne 0) { ': ' + $run.Output }))
    $hashAfter = @((Get-FileHash $toolConfig).Hash, (Get-FileHash $ticketConfig).Hash)
    Assert (($hashBefore -join ',') -eq ($hashAfter -join ',')) 'repository files are unchanged'

    $cfg = New-Object Xml.XmlDocument; $cfg.XmlResolver = $null; $cfg.Load((Join-Path $out 'package\Config\Tool_Config.xml'))
    $g = $cfg.GUI_Config
    Assert ($g.Tool_Language -eq 'Auto' -and $g.Support_Mail -eq 'it-support@contoso.example') 'Tool_Config: language and support mail'
    Assert ($g.Ticket_Enabled -eq 'True' -and $g.Ticket_Mail -eq 'servicedesk@contoso.example') 'Tool_Config: ticket on, default recipient'
    Assert ($g.Copilot_Enabled -eq 'True' -and $g.Copilot_Audience -eq 'User' -and $g.Copilot_Clear_Clipboard -eq 'True') 'Tool_Config: Copilot'
    Assert ($g.Wiki_Enabled -eq 'True' -and $g.Wiki_Url -eq 'https://wiki.contoso.example/start' -and $g.Wiki_Name -eq 'Contoso <Wiki>') 'Tool_Config: wiki button'
    Assert ($g.Shortcut_Desktop -eq 'False' -and $g.Shortcut_StartMenu -eq 'True') 'Tool_Config: shortcuts'
    Assert ($g.Brand_Accent_Color -eq '#E20074' -and $g.Brand_Logo -eq 'Branding\logo.png') 'Tool_Config: branding'
    Assert ($g.Ui_Accent -eq 'Pink') 'Tool_Config: an answer file without UiAccent keeps the color variant Pink next to the company color'
    Assert ((Test-Path (Join-Path $out 'package\Config\Branding\logo.png')) -and -not (Test-Path (Join-Path $out 'package\Config\Branding\company_logo.png'))) 'logo copied, placeholder removed'
    Assert ($g.Service_FileCheck -eq 'Enforce' -and $g.Service_Privileges -eq 'Restricted') 'secure defaults stay without expert mode'
    Assert ($null -eq $g.Environment_Mode -and $g.TerminalServer_Health -eq 'Off') 'Tool_Config: no Environment_Mode (the mode comes from Windows), the delivered TerminalServer_Health Off stays'
    Assert ($g.Disturb_Warning -eq 'True') 'Tool_Config: Disturb_Warning True (default of the question)'
    Assert ($g.Provider_Name -eq 'Contoso <IT> & Co' -and $g.Provider_Url -eq 'https://it.contoso.example') 'Tool_Config: publisher (escaped, read back unchanged)'
    Assert ($g.Show_Support_Phone -eq 'True' -and $g.Support_Phone_number -eq '+49 30 1234') 'Tool_Config: an answer file without ShowSupportPhone keeps Show_Support_Phone True'
    Assert ($g.Support_Agent -eq '' -and $null -eq $g.SelectSingleNode('Support_Teams')) 'Tool_Config: an empty SupportAgent keeps the agent off, no Support_Teams'
    # F3: an agent ID is written unchanged; a wrong ID and a value in the old SupportTeams stop the build before anything is written, without the value; an empty SupportTeams is skipped.
    $agentIndex = 0
    foreach ($agentCase in @(@('SupportAgent', 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD', 0), @('SupportAgent', 'team@contoso.example', 1), @('SupportTeams', 'team@contoso.example', 1), @('SupportTeams', '', 0))) {
        $agentAnswers = @{}; foreach ($key in $answers.Keys) { $agentAnswers[$key] = $answers[$key] }
        $agentAnswers[$agentCase[0]] = $agentCase[1]
        $agentOut = Join-Path $work "out-agent-$agentIndex"; $agentIndex++
        $agentRun = Invoke-Wizard -Answers $agentAnswers -Folder $agentOut
        $agentConfig = Join-Path $agentOut 'package\Config\Tool_Config.xml'
        Assert ($agentRun.Exit -eq $agentCase[2] -and ($agentCase[2] -eq 0 -or "$($agentRun.Output)" -notmatch 'team@contoso')) "$($agentCase[0]) '$($agentCase[1])' in an answer file: exit code $($agentCase[2]), the value is not repeated"
        if ($agentCase[2] -eq 0) {
            $agentCfg = New-Object Xml.XmlDocument; $agentCfg.XmlResolver = $null; $agentCfg.Load($agentConfig)
            Assert ($agentCfg.GUI_Config.Support_Agent -ceq $agentCase[1] -and $null -eq $agentCfg.GUI_Config.SelectSingleNode('Support_Teams')) "Tool_Config: $($agentCase[0]) '$($agentCase[1])' gives the agent ID '$($agentCase[1])' and no Support_Teams"
            Assert ((Get-Content -LiteralPath (Join-Path $agentOut $script:AnswersName) -Raw) -notmatch 'SupportTeams') 'the new answer file has no SupportTeams'
        }
        else { Assert (-not (Test-Path -LiteralPath $agentConfig)) "$($agentCase[0]) '$($agentCase[1])': nothing is written" }
    }
    # R4: ShowSupportPhone no in an answer file writes False and keeps the number; another value stops the build before anything is written.
    $phoneOffAnswers = @{}; foreach ($key in $answers.Keys) { $phoneOffAnswers[$key] = $answers[$key] }
    $phoneOffAnswers.ShowSupportPhone = $false
    $phoneOffOut = Join-Path $work 'out-phone-off'
    $phoneOffRun = Invoke-Wizard -Answers $phoneOffAnswers -Folder $phoneOffOut
    Assert ($phoneOffRun.Exit -eq 0) ('ShowSupportPhone no: the build exits with 0' + $(if ($phoneOffRun.Exit -ne 0) { ': ' + $phoneOffRun.Output }))
    $phoneOffCfg = New-Object Xml.XmlDocument; $phoneOffCfg.XmlResolver = $null; $phoneOffCfg.Load((Join-Path $phoneOffOut 'package\Config\Tool_Config.xml'))
    Assert ($phoneOffCfg.GUI_Config.Show_Support_Phone -eq 'False' -and $phoneOffCfg.GUI_Config.Support_Phone_number -eq '+49 30 1234') 'Tool_Config: ShowSupportPhone no writes Show_Support_Phone False and keeps the phone number'
    Assert ((Get-Content -LiteralPath (Join-Path $phoneOffOut $script:AnswersName) -Raw | ConvertFrom-Json).ShowSupportPhone -eq $false) 'the answer file keeps ShowSupportPhone no'
    $phoneBadAnswers = @{}; foreach ($key in $answers.Keys) { $phoneBadAnswers[$key] = $answers[$key] }
    $phoneBadAnswers.ShowSupportPhone = 'vielleicht'
    $phoneBadOut = Join-Path $work 'out-phone-bad'
    $phoneBadRun = Invoke-Wizard -Answers $phoneBadAnswers -Folder $phoneBadOut
    Assert ($phoneBadRun.Exit -eq 1 -and -not (Test-Path -LiteralPath (Join-Path $phoneBadOut 'package\Config\Tool_Config.xml'))) 'ShowSupportPhone: another value in an answer file stops the build before anything is written'
    # Color variant Blue without a company color; wrong variants stop the build before anything is written.
    $blueAnswers = @{}; foreach ($key in $answers.Keys) { $blueAnswers[$key] = $answers[$key] }
    $blueAnswers.UiAccent = 'Blue'; $blueAnswers.AccentColor = ''
    $blueOut = Join-Path $work 'out-blue'
    $blueRun = Invoke-Wizard -Answers $blueAnswers -Folder $blueOut
    Assert ($blueRun.Exit -eq 0) ('color variant Blue: the build exits with 0' + $(if ($blueRun.Exit -ne 0) { ': ' + $blueRun.Output }))
    $blueCfg = New-Object Xml.XmlDocument; $blueCfg.XmlResolver = $null; $blueCfg.Load((Join-Path $blueOut 'package\Config\Tool_Config.xml'))
    Assert ($blueCfg.GUI_Config.Ui_Accent -eq 'Blue' -and -not $blueCfg.GUI_Config.Brand_Accent_Color) 'Tool_Config: UiAccent Blue writes Ui_Accent Blue and no company color'
    $savedAnswers = Get-Content -LiteralPath (Join-Path $blueOut $script:AnswersName) -Raw | ConvertFrom-Json
    Assert ($savedAnswers.UiAccent -eq 'Blue') 'the answer file keeps the color variant'
    foreach ($badVariant in 'Green', 'Brand', 'Blue; calc') {
        $badAnswers = @{}; foreach ($key in $answers.Keys) { $badAnswers[$key] = $answers[$key] }
        $badAnswers.UiAccent = $badVariant
        $badRun = Invoke-Wizard -Answers $badAnswers -Folder (Join-Path $work ('out-bad-' + [guid]::NewGuid().ToString('N').Substring(0, 6)))
        Assert ($badRun.Exit -eq 1) "color variant '$badVariant' in an answer file stops the build"
    }
    Assert (-not (Test-Path (Join-Path $out 'package\Service\Projects')) -and @(Get-ChildItem (Join-Path $out 'package') -Recurse -Filter 'Test-*.ps1').Count -eq 0) 'copy has no project files and no tests'

    $ticket = Read-SelfXTicketConfig -Path (Join-Path $out 'package\Config\Ticket_Config.xml')
    Assert ($ticket.Errors.Count -eq 0 -and @($ticket.Units.Keys).Count -eq 2 -and @($ticket.Rules).Count -eq 3) 'Ticket_Config: no errors, 2 units (same contact shares one), 3 rules'
    $ticketText = [IO.File]::ReadAllText((Join-Path $out 'package\Config\Ticket_Config.xml'))
    Assert ($ticketText -match '<XML_Version>1\.2\.0</XML_Version>' -and $ticket.Rules[0].Category -eq 'Tablet' -and $ticket.Rules[2].Source -eq 'OU' -and $ticket.Rules[2].Match -eq 'OU=Berlin') 'Ticket_Config: the rule with category comes first, the OU is written as Match'
    $netFile = Join-Path $out 'package\Config\Network_Test_Config.xml'
    $net = Read-NetTestFile -Path $netFile
    Assert ($net.Enabled -and $net.Microsoft -and -not $net.HostNames) 'Network_Test_Config: measurement on, Microsoft targets on, host names off'
    Assert ($net.Drives -and $g.SystemInfo_Drive_Paths -ceq 'True') 'F5: the check of the network drives and their paths are on'
    Assert (@($net.Targets | Where-Object { $_.Group -eq 'Microsoft' }).Count -eq 4 -and @($net.Targets | Where-Object { $_.Group -eq 'Company' -and $_.Kind -eq 'Vpn' -and $_.Host -eq 'vpn.contoso.example' }).Count -eq 1 -and $net.Targets.Count -eq 6) 'Network_Test_Config: the four delivered Microsoft targets and the two own targets'
    Assert ((Get-Content -LiteralPath $netFile -Raw) -match '(?s)<!--.*Network endpoints for Microsoft Intune') 'Network_Test_Config: the comments of the delivered file stay'
    $r1 = Resolve-SelfXTicketUnit -Config $ticket -GroupTag 'DE-IT1-BER' -Category '' -OU ''
    $r2 = Resolve-SelfXTicketUnit -Config $ticket -GroupTag '' -Category '' -OU 'OU=Berlin,DC=contoso,DC=example'
    $r3 = Resolve-SelfXTicketUnit -Config $ticket -GroupTag 'DE-IT1-BER' -Category 'Tablet' -OU ''
    $r4 = Resolve-SelfXTicketUnit -Config $ticket -GroupTag 'XX' -Category 'Tablet' -OU ''
    Assert ($r1.Mail -eq 'it-berlin@contoso.example' -and $r2.Mail -eq 'it-berlin@contoso.example') 'routing by group tag and OU'
    Assert ($r3.Mail -eq 'it-mobile@contoso.example' -and $r3.Cc -eq 'service@contoso.example' -and $r3.WithCategory) 'routing by group tag plus category with Cc'
    Assert ($null -eq $r4) 'the category alone matches nothing: default recipient'
    Assert ($r1.Phone -eq '+49 30 5555' -and $r1.Hours -eq 'Mo.-Fr. <08-16> & Sa.') 'Ticket_Config: Phone and Hours of the assignment (escaped, read back unchanged)'
    Assert ($r3.Phone -eq '' -and $r3.Hours -eq '' -and $ticketText -match '<Unit Id="U2" Mail="it-mobile@contoso.example" Cc="service@contoso.example" />') 'Ticket_Config: a unit without Phone and Hours gets no empty attributes'

    $scripts = @(Get-ChildItem -LiteralPath $out -Filter 'Set-SelfX*.ps1' | Sort-Object Name)
    Assert ((@($scripts | ForEach-Object { $_.Name }) -join ',') -eq 'Set-SelfXCategory-Tablet.ps1,Set-SelfXGroupTag-DE-IT1-BER.ps1') 'one script per group tag and one per category, none for the OU, no combination script'
    foreach ($script in $scripts) {
        $errors = $null; [void][Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$null, [ref]$errors)
        $bytes = [IO.File]::ReadAllBytes($script.FullName)
        Assert (@($errors).Count -eq 0 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) "$($script.Name) parses and has a byte order mark"
    }
    $berlin = Get-Content -LiteralPath (Join-Path $out 'Set-SelfXGroupTag-DE-IT1-BER.ps1') -Raw
    Assert ($berlin -match "\`$Value = 'DE-IT1-BER'" -and $berlin -match "\`$name = 'GroupTag'" -and $berlin -notmatch 'Category') 'the group tag script sets only GroupTag'
    $tablet = Get-Content -LiteralPath (Join-Path $out 'Set-SelfXCategory-Tablet.ps1') -Raw
    Assert ($tablet -match "\`$Value = 'Tablet'" -and $tablet -match "\`$name = 'Category'" -and $tablet -notmatch 'GroupTag') 'the category script sets only Category'
    # (b) OU=Berlin must not route a device of OU=Berlin-Nord; (c) the scripts of the wizard leave the routing to Ticket_Config.xml, so a
    # device set up by them shows Phone and Hours of its assignment in the help window (an address in the registry would skip the rules).
    $r5 = Resolve-SelfXTicketUnit -Config $ticket -GroupTag '' -Category '' -OU 'OU=Berlin-Nord,DC=contoso,DC=example'
    Assert ($null -eq $r5) 'routing (b): the OU OU=Berlin does not match OU=Berlin-Nord'
    $generated = @(Get-ChildItem -LiteralPath $out -Filter '*.ps1' -File | ForEach-Object { [IO.File]::ReadAllText($_.FullName) })
    Assert (@($generated | Where-Object { $_ -match '\bTicket(Mail|Cc)\b' }).Count -eq 0) 'routing (c): no generated script sets TicketMail or TicketCc'
    $registryMail = ''
    foreach ($scriptText in @($generated | Where-Object { $_ -match "'DE-IT1-BER'" })) { if ($scriptText -match "\`$TicketMail\s*=\s*'([^']*)'") { $registryMail = $Matches[1] } }
    $deviceState = [pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = $registryMail; Cc = '' }
    $helpContact = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'it-support@contoso.example' -TicketMail 'servicedesk@contoso.example' -TerminalServerMail ''
    $help = Get-SelfXHelpContact -Contact $helpContact -TicketAvailable $true -Routing $ticket -DeviceValues $deviceState -Phone '' -Hours ''
    Assert ($help.Mail -eq 'it-berlin@contoso.example' -and $help.Phone -eq '+49 30 5555' -and $help.Hours -eq 'Mo.-Fr. <08-16> & Sa.') ('routing (c): the help window shows Phone and Hours of the assignment (got: ' + $help.Source + ', ' + $help.Phone + ')')
    $guide = Get-Content -LiteralPath (Join-Path $out 'SelfX-Intune-Guide.de.txt') -Raw -Encoding UTF8
    Assert ($guide -match 'Contoso <&> Test' -and $guide -match 'Installationsbefehl' -and $guide -match 'Plattformskript' -and $guide -match 'Detection\.ps1') 'German guide mentions app, commands, detection and scripts'
    Assert ($guide -match 'Get-SelfXAsrEvents\.ps1' -and $guide -match '01443614-cd74-433a-b99e-2ecdc07bfc25' -and $guide -match 'ASR Only Per Rule Exclusions') 'German guide has the step about the Defender ASR rule'
    $asrFiles = @([regex]::Matches($guide, '(?m)^   - (C:\\Program Files\\SelfXService\\[^\r\n]+)\r?$') | ForEach-Object { $_.Groups[1].Value })
    Assert ($asrFiles.Count -eq 5 -and @($asrFiles | Where-Object { $_ -notmatch '^C:\\Program Files\\SelfXService\\App\\([A-Za-z]+\\)?[A-Za-z][A-Za-z.]*\.(exe|dll)$' }).Count -eq 0) 'guide names exactly five program files below SelfX\App for the exclusion (no folder, no wildcard)'
    Assert ($guide -match '(?m)^8\. Defender' -and $guide -match '(?m)^9\. Auf einem Pilotger' -and $guide -match '(?m)^7\. Ticket-Zuordnung') 'ASR step comes after the ticket step and before the test step (numbers 8 and 9 with scripts)'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    Assert ($guide -match [regex]::Escape('(device.devicePhysicalIds -any (_ -eq "[OrderID]:DE-IT1-BER"))') -and $guide -match [regex]::Escape('(device.deviceCategory -eq "Tablet")') -and $guide -match 'nicht' -and $guide -match 'OU=Berlin') 'German guide: the group rule of each script, the overlap hint and the table of the assignments'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $enGuide = New-SelfXIntuneGuide -Answers @{ OrgName = 'Contoso'; Assignments = @() } -Version '3.1.0' -PackageFile 'p.intunewin' -DetectionFile 'd.ps1'
    Assert ($enGuide -match '(?m)^7\. Defender attack surface reduction' -and $enGuide -match '(?m)^8\. Test on a pilot device' -and $enGuide -match 'no guarantee') 'English guide without scripts: ASR step 7, test step 8, no promise that signing helps'
    Assert ($enGuide -notmatch '(?m)^   - .*(\*|SelfX\\?$)') 'English guide: no wildcard and no folder entry in the exclusion list'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de-CH'
    Assert ((Test-Path -LiteralPath (Join-Path $out $script:AnswersName) -PathType Leaf) -and -not (Test-Path -LiteralPath (Join-Path $out 'selfx-answers.json'))) "W1: the console writes the answers as $($script:AnswersName), not as selfx-answers.json"
    $saved = Get-Content -LiteralPath (Join-Path $out $script:AnswersName) -Raw | ConvertFrom-Json
    Assert (@($saved.Assignments).Count -eq 3 -and $saved.OrgName -eq 'Contoso <&> Test' -and $null -eq $saved.PSObject.Properties['Units'] -and (@($saved.Assignments[0].PSObject.Properties | ForEach-Object { $_.Name }) -join ',') -eq 'Kind,Value,Category,Mail,Cc,Phone,Hours') 'answers are saved (Assignments with Kind, Value, Category, Mail, Cc, Phone, Hours)'
    # Re-run with the saved file itself (round trip).
    $roundTrip = & $hostExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ScriptFolder 'New-SelfXPackage.ps1') -AnswerFile (Join-Path $out $script:AnswersName) -OutputFolder (Join-Path $work 'round') -PayloadFolder $fakePayload -ConfigureOnly 2>&1
    Assert ($LASTEXITCODE -eq 0) ('saved answers can be used again' + $(if ($LASTEXITCODE) { ': ' + ($roundTrip | Out-String) }))

    $minimal = [ordered]@{} ; foreach ($key in $answers.Keys) { $minimal[$key] = $answers[$key] }
    $minimal.Assignments = @([ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER'; Mail = 'it1@contoso.example' })
    Assert ((Invoke-Wizard -Answers $minimal -Folder (Join-Path $work 'minimal')).Exit -eq 0) 'an assignment with only Kind, Value and Mail is accepted'
    # Old answer files (units of an earlier wizard) are refused with a plain message, also units with categories only.
    foreach ($retired in @(@{ Units = @([ordered]@{ UnitId = 'IT1'; UnitMail = 'it1@contoso.example'; UnitGroupTags = @('DE-IT1-BER') }) }, @{ Units = @([ordered]@{ UnitId = 'IT1'; UnitMail = 'it1@contoso.example'; UnitCategories = @('Tablet') }) }, @{ HybridJoin = $true }, @{ UseDeviceClass = $false })) {
        $old = [ordered]@{} ; foreach ($key in $answers.Keys) { if ($key -ne 'Assignments') { $old[$key] = $answers[$key] } }
        foreach ($key in $retired.Keys) { $old[$key] = $retired[$key] }
        $oldRun = Invoke-Wizard -Answers $old -Folder (Join-Path $work ('retired-' + [guid]::NewGuid().ToString('N').Substring(0, 6)))
        Assert ($oldRun.Exit -eq 1 -and $oldRun.Output -match 'früheren Assistenten' -and $oldRun.Output -match 'Assignments') "an answer file with $(@($retired.Keys)[0]) is refused with a plain message"
    }
    foreach ($case in @(
            @{ Name = 'without Kind'; Entry = [ordered]@{ Value = 'DE-IT1-BER'; Mail = 'it1@contoso.example' } },
            @{ Name = 'without Mail'; Entry = [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER' } },
            @{ Name = 'with an unknown key'; Entry = [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER'; Mail = 'it1@contoso.example'; Unit = 'IT1' } },
            @{ Name = 'with the kind Category'; Entry = [ordered]@{ Kind = 'Category'; Value = 'Kiosk'; Mail = 'it1@contoso.example' } },
            @{ Name = 'with an OU of DC= only'; Entry = [ordered]@{ Kind = 'OU'; Value = 'DC=contoso,DC=example'; Mail = 'it1@contoso.example' } },
            @{ Name = 'with two group tags'; Entry = [ordered]@{ Kind = 'GroupTag'; Value = 'DE-IT1-BER, DE-IT1-MUC'; Mail = 'it1@contoso.example' } })) {
        $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
        $bad.Assignments = @($case.Entry)
        Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work ('asg-' + [guid]::NewGuid().ToString('N').Substring(0, 6)))).Exit -eq 1) "an assignment $($case.Name) fails"
    }
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.Assignments = @()
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-none')).Exit -eq 1) 'MultiOrg yes without an assignment fails'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.MultiOrg = $false
    $offRun = Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-off')
    Assert ($offRun.Exit -eq 1 -and $offRun.Output.Contains((Get-WText 'err.assignments.needs'))) 'MultiOrg no with assignments in the answer file fails (not ignored)'
    $bad.TicketEnabled = $false
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-ticketoff')).Exit -eq 1) 'the ticket off with assignments in the answer file fails'
    $bad.Assignments = @()
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-ticketoff-empty')).Exit -eq 0) 'the ticket off with an empty list of assignments is accepted'
    $bad.TicketEnabled = $true
    $bad.MultiOrg = $true
    $bad.Assignments = @(1..201 | ForEach-Object { [ordered]@{ Kind = 'GroupTag'; Value = "TAG-$_"; Mail = 'it1@contoso.example' } })
    $limitRun = Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-201')
    Assert ($limitRun.Exit -eq 1 -and $limitRun.Output.Contains((Get-WText 'err.assignments.max' @(200)))) '201 assignments fail at the limit'
    Write-Host 'Answer file errors from the console in the language of the wizard (B-7 review)'
    $badKey = [ordered]@{}; foreach ($key in $answers.Keys) { $badKey[$key] = $answers[$key] }; $badKey['Bogus'] = 1
    $dupAssignment = [ordered]@{}; foreach ($key in $answers.Keys) { $dupAssignment[$key] = $answers[$key] }
    $dupAssignment.Assignments = @([ordered]@{ Kind = 'GroupTag'; Value = 'Berlin'; Mail = 'a@contoso.example' }, [ordered]@{ Kind = 'GroupTag'; Value = 'Berlin'; Mail = 'b@contoso.example' })
    $missingFile = Join-Path $work 'does-not-exist.json'
    $childCases = @(
        @{ Name = 'an unknown answer'; Args = @{ Answers = $badKey }
           De = "Unbekannte Antwort 'Bogus'"; En = "Unknown answer 'Bogus'" },
        @{ Name = 'the same assignment twice'; Args = @{ Answers = $dupAssignment }
           De = 'Zuordnung 2 ist dieselbe wie Zuordnung 1'; En = 'Assignment 2 is the same as assignment 1' },
        @{ Name = 'a file that is no JSON'; Args = @{ RawText = '{ this is not json' }
           De = 'Die Antwortdatei ist kein gültiges JSON'; En = 'The answer file is not valid JSON' },
        @{ Name = 'a missing answer file'; Args = @{ FilePath = $missingFile }
           De = 'Die Antwortdatei wurde nicht gefunden'; En = 'Answer file not found' }
    )
    foreach ($case in $childCases) {
        foreach ($language in 'de', 'en') {
            $folder = Join-Path $work ('child-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
            $childArgs = $case.Args
            $result = Invoke-Wizard @childArgs -Folder $folder -Language $language
            $expected = $(if ($language -eq 'de') { $case.De } else { $case.En })
            $other = $(if ($language -eq 'de') { $case.En } else { $case.De })
            Assert ($result.Exit -eq 1 -and $result.Output.Contains($expected) -and -not $result.Output.Contains($other)) "console -AnswerFile -Language $language`: $($case.Name) gives the text in that language and exit code 1"
            Assert (-not (Test-Path -LiteralPath $folder)) "console -AnswerFile -Language $language`: $($case.Name) builds nothing"
        }
    }

    # A broken answer file (B-9b review): one error line with the line of the error, no technical text of the parser and no piece of the file.
    $jsonRun = Invoke-Wizard -RawText "{`n  ""OrgName"": ""Contoso"",`n  this is not json`n}" -Folder (Join-Path $work 'json-line') -Language de
    Assert ($jsonRun.Exit -eq 1 -and $jsonRun.Output.Contains('Die Antwortdatei ist kein gültiges JSON (Zeile 3)') -and $jsonRun.Output -notmatch 'Fehler:.*Fehler:' -and -not $jsonRun.Output.Contains('this is not json') -and $jsonRun.Output -notmatch 'Unexpected|ungültiges Objekt|Konvertierung|Invalid object') "console -AnswerFile: a broken file names line 3, once Fehler:, no parser text, no piece of the file ($("$($jsonRun.Output)".Trim()))"
    $bad.Assignments = @([ordered]@{ Kind = 'GroupTag'; Value = 'Kiosk 1'; Mail = 'a@contoso.example' }, [ordered]@{ Kind = 'GroupTag'; Value = 'Kiosk_1'; Mail = 'b@contoso.example' })
    $collision = Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'asg-collision')
    Assert ($collision.Exit -eq 1 -and $collision.Output -match 'Zuordnung 2: Der Group Tag ergibt denselben Skriptnamen wie Zuordnung 1' -and $collision.Output -notmatch 'Kiosk[ _]1') 'two group tags that give the same script name stop the run before the build (rows, no values)'

    # ---- the on-premises AI interface was removed: no question, no setting, no file, no text of it
    Write-Host 'No on-premises AI interface'
    $removedIds = @((Get-WizardQuestions) | Where-Object { $_.Id -like 'Assist*' -or $_.Id -eq 'AiEntryMode' -or $_.Section -eq 'assist' } | ForEach-Object { $_.Id })
    Assert ($removedIds.Count -eq 0) ('no question of the AI interface' + $(if ($removedIds) { ': ' + ($removedIds -join ', ') }))
    foreach ($oldKey in 'AssistEnabled', 'AiEntryMode') {
        $oldAnswers = @{} + $answers
        $oldAnswers[$oldKey] = $(if ($oldKey -eq 'AssistEnabled') { $true } else { 'Auto' })
        $message = ''
        try { $null = Test-WizardAnswerSet -Answers $oldAnswers } catch { $message = "$($_.Exception.Message)" }
        Assert ($message.Contains((Get-WText 'err.answer.unknown' @($oldKey)))) "an answer file with $oldKey is refused as an unknown answer ($message)"
    }
    Assert (-not (Get-WizardToolConfigValues -A @{ TargetOS = 'Windows11'; CopilotEnabled = $true }).Contains('Ai_EntryMode')) 'Tool_Config.xml values: no Ai_EntryMode'
    Assert (-not (Test-Path -LiteralPath (Join-Path $work 'out\package\Config\Assist_Config.xml'))) 'the package has no Assist_Config.xml'
    $outTool = [IO.File]::ReadAllText((Join-Path $work 'out\package\Config\Tool_Config.xml'))
    Assert ($outTool -notmatch '<Ai_EntryMode|<Assist_') 'Tool_Config.xml of the package: no setting of the AI interface'
    foreach ($name in 'Get-WizardAssistConfigValues', 'Get-WizardAssistPolicyPath', 'Test-WizardAssistAnswers') { Assert ($null -eq (Get-Command -Name $name -ErrorAction SilentlyContinue)) "the wizard has no function $name" }
    Assert ($script:SelfXAsrExclusionFiles.Count -eq 5 -and @($script:SelfXAsrExclusionFiles | Where-Object { $_ -match 'Assist|WinRT' }).Count -eq 0) 'the ASR exclusion list has five files, no AI help client and no WinRT library'
    foreach ($culture in 'de', 'en') {
        $xmlText = [IO.File]::ReadAllText((Join-Path $WizardFolder "Wizard.$culture.xml"))
        Assert ($xmlText -notmatch 'Id="(Assist[A-Za-z]+|AiEntryMode)\.|Id="section\.assist"|Id="gui\.page\.assist|Id="gui\.assist\.') "Wizard.$culture.xml has no text of the AI interface"
        Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
        Assert ((Get-WText 'section.basics') -match '^1/9 ' -and (Get-WText 'section.copilot') -match '^6/9 ' -and (Get-WText 'section.behavior') -match '^7/9 ' -and (Get-WText 'section.build') -match '^9/9 ') "sections are numbered to 9 in $culture"
    }
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de-CH'

    # ---- time stamp service: a build setting of the answer file, never a setting of the package
    Write-Host 'Time stamp service in the answer file'
    $stampUrl = 'https://timestamp.contoso.example/tsa'
    Assert ((ConvertTo-WizardValue -Kind 'timestamp' -Value '') -eq '' -and (ConvertTo-WizardValue -Kind 'timestamp' -Value " $stampUrl ") -eq $stampUrl) 'kind timestamp: empty stays empty, an address is trimmed'
    foreach ($bad in 'ftp://ts.example', 'https://user:pw@ts.example/', 'ts.example', 'file:///C:/ts', "https://ts.example/`r`nX: 1", ('https://ts.example/' + ('a' * 290))) {
        Assert-Throws { ConvertTo-WizardValue -Kind 'timestamp' -Value $bad } "kind timestamp refuses '$(($bad -replace '[\x00-\x1F]', '?').Substring(0, [Math]::Min(30, $bad.Length)))'"
    }
    $stampSource = @{ OrgName = 'C'; TimestampServer = $stampUrl }
    Assert ((Get-WizardAnswerFileTimestamp -Source $stampSource) -eq $stampUrl -and -not $stampSource.ContainsKey('TimestampServer')) 'the address is taken out of the answers before they are read'
    Assert ((Get-WizardAnswerFileTimestamp -Source @{ OrgName = 'C' }) -eq '' -and (Get-WizardAnswerFileTimestamp -Source @{ TimestampServer = '' }) -eq '') 'no or an empty address: no time stamp service'
    foreach ($bad in @('https://user:secret@ts.example/', 'ftp://ts.example', 42, @('https://a.example', 'https://b.example'))) {
        $thrown = $null; try { $null = Get-WizardAnswerFileTimestamp -Source @{ TimestampServer = $bad } } catch { $thrown = $_.Exception.Message }
        Assert ($thrown -like "*'TimestampServer'*" -and $thrown -notmatch 'secret') "an invalid address in the answer file is refused without repeating it ($thrown)"
    }
    $savedFile = Join-Path $work 'saved-stamp.json'
    Save-WizardAnswers -Path $savedFile -Answers @{ OrgName = 'C'; Assignments = @(); NetworkTargets = @() } -TimestampServer $stampUrl
    Assert ((Get-Content -LiteralPath $savedFile -Raw | ConvertFrom-Json).TimestampServer -eq $stampUrl) 'Save-WizardAnswers writes the address as TimestampServer'
    Save-WizardAnswers -Path $savedFile -Answers @{ OrgName = 'C'; Assignments = @(); NetworkTargets = @() }
    Assert ($null -eq (Get-Content -LiteralPath $savedFile -Raw | ConvertFrom-Json).PSObject.Properties['TimestampServer']) 'without an address the answer file has no TimestampServer'
    Assert-Throws { Save-WizardAnswers -Path $savedFile -Answers @{ OrgName = 'C'; Assignments = @(); NetworkTargets = @() } -TimestampServer 'http://u:p@ts.example/' } 'Save-WizardAnswers refuses an address with user information'
    $thrown = $null; try { $null = Test-WizardAnswerSet -Answers @{ OrgName = 'C'; ToolName = 'SelfX'; TimestampServer = $stampUrl } } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -ceq (Get-WText 'err.answer.unknown' @('TimestampServer'))) 'the answers of the build do not carry the address (it is the parameter -TimestampServer)'
    $withStamp = [ordered]@{} ; foreach ($key in $answers.Keys) { $withStamp[$key] = $answers[$key] }
    $withStamp.TimestampServer = $stampUrl
    $stampOut = Join-Path $work 'stamp-console'
    $stampRun = Invoke-Wizard -Answers $withStamp -Folder $stampOut
    Assert ($stampRun.Exit -eq 0) ('console: an answer file with TimestampServer is accepted' + $(if ($stampRun.Exit -ne 0) { ': ' + $stampRun.Output }))
    $leaked = @(Get-ChildItem -LiteralPath (Join-Path $stampOut 'package') -Recurse -File | Where-Object { [IO.File]::ReadAllText($_.FullName).Contains('timestamp.contoso.example') })
    Assert ($leaked.Count -eq 0) 'console: the address is in no file of the package (configuration folder included)'
    $withStamp.TimestampServer = 'https://admin:secret@timestamp.contoso.example/'
    $badStampRun = Invoke-Wizard -Answers $withStamp -Folder (Join-Path $work 'stamp-bad')
    Assert ($badStampRun.Exit -eq 1 -and $badStampRun.Output -match 'TimestampServer' -and $badStampRun.Output -notmatch 'secret') 'console: an address with user information stops the run and is not repeated'

    # The limit of an OU is one constant: the input field and the check of an assignment agree (400 accepted, 401 refused).
    Assert ($script:WizardOuMaxLength -eq 400 -and (@((Get-WizardAssignmentQuestions) | Where-Object Id -eq 'AssignmentValue')[0].Max -eq 400)) 'OU limit: the constant and the field are 400'

    # ---------------------------------------------------------- injection in text answers
    $evilAnswers = [ordered]@{} ; foreach ($key in $answers.Keys) { $evilAnswers[$key] = $answers[$key] }
    $evilAnswers.ToolName = 'Self</Tool_Name><Evil/>X'
    $evilAnswers.Assignments = @([ordered]@{ Kind = 'GroupTag'; Value = "T'; Remove-Item C:\ -Recurse; '"; Mail = 'it1@contoso.example' })
    $run = Invoke-Wizard -Answers $evilAnswers -Folder (Join-Path $work 'evil')
    Assert ($run.Exit -eq 1) 'group tag with a quote is refused'
    $evilAnswers.Assignments = @([ordered]@{ Kind = 'GroupTag'; Value = 'T'; Category = "K'; calc; '"; Mail = 'it1@contoso.example' })
    Assert ((Invoke-Wizard -Answers $evilAnswers -Folder (Join-Path $work 'evil-cat')).Exit -eq 1) 'category with a quote is refused'
    $evilAnswers.Assignments = @([ordered]@{ Kind = 'OU'; Value = 'OU=A"/><Rule Source="OU" Regex=".*" Unit="U1'; Mail = 'it1@contoso.example' })
    $run = Invoke-Wizard -Answers $evilAnswers -Folder (Join-Path $work 'evil2')
    Assert ($run.Exit -eq 0) 'XML characters in OU name are accepted as text'
    $cfgEvil = New-Object Xml.XmlDocument; $cfgEvil.XmlResolver = $null; $cfgEvil.Load((Join-Path $work 'evil2\package\Config\Tool_Config.xml'))
    Assert ($cfgEvil.GUI_Config.Tool_Name -eq 'Self</Tool_Name><Evil/>X' -and $null -eq $cfgEvil.SelectSingleNode('//Evil')) 'Tool_Name with XML is stored as text'
    $ticketEvil = Read-SelfXTicketConfig -Path (Join-Path $work 'evil2\package\Config\Ticket_Config.xml')
    Assert (@($ticketEvil.Rules).Count -eq 1 -and @($ticketEvil.Errors).Count -eq 0 -and $null -eq $ticketEvil.Rules[0].Regex) 'OU with XML characters stays one rule (Match, no Regex)'

    # ---------------------------------------------------------- invalid answer files
    Write-Host 'Invalid answer files'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.SupportMail = "a@example.com`nBcc: x@example.com"
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad1')).Exit -eq 1) 'invalid mail address fails'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.Unknown = 'x'
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad2')).Exit -eq 1) 'unknown answer fails (typo protection)'
    # GreetingName is no answer any more: an answer file with it fails like any unknown answer.
    $old = [ordered]@{} ; foreach ($key in $answers.Keys) { $old[$key] = $answers[$key] }
    $old.GreetingName = 'Off'
    $oldRun = Invoke-Wizard -Answers $old -Folder (Join-Path $work 'retired')
    Assert ($oldRun.Exit -eq 1 -and $oldRun.Output.Contains("Unbekannte Antwort 'GreetingName'")) 'answer file with GreetingName fails (unknown answer)'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.OrgName = ''
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad3')).Exit -eq 1) 'missing organisation name fails'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.Assignments = @($answers.Assignments[0], [ordered]@{ Kind = 'GroupTag'; Value = 'de-it1-ber'; Mail = 'other@contoso.example' })
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad4')).Exit -eq 1) 'the same assignment twice fails'
    $netCases = [ordered]@{
        'a scheme in the host'  = @{ Label = 'X'; Host = 'https://x.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' }
        'a path in the host'    = @{ Label = 'X'; Host = 'x.contoso.example/a'; Port = 443; Group = 'Company'; Kind = 'Vpn' }
        'port 0 for an address' = @{ Label = 'X'; Host = '10.0.0.1'; Port = 0; Group = 'Company'; Kind = 'Vpn' }
        'port 65536'            = @{ Label = 'X'; Host = 'x.contoso.example'; Port = 65536; Group = 'Company'; Kind = 'Vpn' }
        'an unknown group'      = @{ Label = 'X'; Host = 'x.contoso.example'; Port = 443; Group = 'Everyone'; Kind = '' }
        'a kind outside Company' = @{ Label = 'X'; Host = 'x.contoso.example'; Port = 443; Group = 'Internet'; Kind = 'Vpn' }
    }
    $netIndex = 0
    foreach ($case in $netCases.Keys) {
        $netIndex++
        $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
        $bad.NetworkTargets = @($netCases[$case])
        Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work "badnet$netIndex")).Exit -eq 1) "network target with $case fails"
    }
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.NetworkTargets = @(1..13 | ForEach-Object { @{ Label = "T$_"; Host = "h$_.contoso.example"; Port = 443; Group = 'Company'; Kind = 'Vpn' } })
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'badnet13')).Exit -eq 1) 'network targets: 13 own targets fail'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.NetworkTargets = @(1..9 | ForEach-Object { @{ Label = "T$_"; Host = "h$_.contoso.example"; Port = 443; Group = 'Company'; Kind = 'Vpn' } })
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'badnet9')).Exit -eq 1) 'network targets: 9 own targets plus the 4 delivered ones fail (limit 12 in the file)'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.NetworkEnabled = $false
    $bad.Remove('NetworkMicrosoft'); $bad.Remove('NetworkHostNames'); $bad.Remove('NetworkDrives')
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'badnetoff')).Exit -eq 1) 'network targets without the switched-on measurement are refused (not ignored)'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.NetworkTargets = @(@{ Label = 'Same'; Host = 'a.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' }, @{ Label = 'same'; Host = 'b.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' })
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'badnetdup')).Exit -eq 1) 'network targets: a label twice fails'
    $off = [ordered]@{} ; foreach ($key in $answers.Keys) { $off[$key] = $answers[$key] }
    $off.NetworkEnabled = $false; $off.Remove('NetworkMicrosoft'); $off.Remove('NetworkHostNames'); $off.Remove('NetworkTargets'); $off.Remove('NetworkDrives'); $off.Remove('NetworkDrivePaths')
    $offRun = Invoke-Wizard -Answers $off -Folder (Join-Path $work 'netoff')
    $offNet = Read-NetTestFile -Path (Join-Path $work 'netoff\package\Config\Network_Test_Config.xml')
    Assert ($offRun.Exit -eq 0 -and -not $offNet.Enabled -and $offNet.Targets.Count -eq 4) 'measurement off: the delivered Network_Test_Config.xml stays as it is'
    $offTool = New-Object Xml.XmlDocument; $offTool.XmlResolver = $null; $offTool.Load((Join-Path $work 'netoff\package\Config\Tool_Config.xml'))
    Assert (-not $offNet.Drives -and $offTool.GUI_Config.SystemInfo_Drive_Paths -ceq 'False') 'F5: an answer file without the two answers keeps the check of the network drives and their paths off'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.LogoPath = (Join-Path $work 'logo.exe'); [IO.File]::WriteAllText($bad.LogoPath, 'x')
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad5')).Exit -eq 1) 'logo with another extension fails'
    $bad = [ordered]@{} ; foreach ($key in $answers.Keys) { $bad[$key] = $answers[$key] }
    $bad.Expert = $true; $bad.FileCheck = 'Off'
    Assert ((Invoke-Wizard -Answers $bad -Folder (Join-Path $work 'bad6')).Exit -eq 1) 'invalid file check mode fails'

    # ---------------------------------------------------------- logo check (file header)
    Write-Host 'Logo check'
    $pngBytes = [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0)
    $jpgBytes = [byte[]](0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10)
    $icoBytes = [byte[]](0, 0, 1, 0, 1, 0, 16, 16)
    $logoTarget = Join-Path $work 'logo-target'
    New-Item -ItemType Directory -Path $logoTarget | Out-Null
    foreach ($case in @(@('a.png', $pngBytes, 'logo.png'), @('b.jpg', $jpgBytes, 'logo.jpg'), @('c.jpeg', $jpgBytes, 'logo.jpg'), @('d.ico', $icoBytes, 'logo.ico'))) {
        $file = Join-Path $work $case[0]; [IO.File]::WriteAllBytes($file, [byte[]]$case[1])
        Assert ((Copy-WizardLogo -LogoPath $file -SourcesFolder $logoTarget) -eq ('Branding\' + $case[2])) "logo $($case[0]) is accepted as $($case[2])"
    }
    Assert (@(Get-ChildItem (Join-Path $logoTarget 'Branding')).Count -eq 1) 'an earlier logo is replaced, not added'
    $fake = Join-Path $work 'fake.png'; [IO.File]::WriteAllText($fake, 'this is not an image')
    Assert-Throws { Copy-WizardLogo -LogoPath $fake -SourcesFolder $logoTarget } 'a text file named .png is refused (file header)'
    $wrongKind = Join-Path $work 'wrong.jpg'; [IO.File]::WriteAllBytes($wrongKind, $pngBytes)
    Assert-Throws { Copy-WizardLogo -LogoPath $wrongKind -SourcesFolder $logoTarget } 'a png named .jpg is refused'
    $gif = Join-Path $work 'x.gif'; [IO.File]::WriteAllBytes($gif, [byte[]](0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0))
    Assert-Throws { Copy-WizardLogo -LogoPath $gif -SourcesFolder $logoTarget } 'a gif is refused (only png, jpg, ico)'
    $big = Join-Path $work 'big.png'; [IO.File]::WriteAllBytes($big, ([byte[]]$pngBytes + (New-Object byte[] (2MB + 1))))
    Assert-Throws { Copy-WizardLogo -LogoPath $big -SourcesFolder $logoTarget } 'a logo over 2 MB is refused'
    Assert-Throws { Copy-WizardLogo -LogoPath $work -SourcesFolder $logoTarget } 'a folder is refused as logo'
    Assert-Throws { Copy-WizardLogo -LogoPath (Join-Path $work 'missing.png') -SourcesFolder $logoTarget } 'a missing logo is refused'

    # ---------------------------------------------------------- Invoke-SelfXPackageBuild
    Write-Host 'Invoke-SelfXPackageBuild (dummy IntuneWinAppUtil, rule scripts recorded)'
    $payloadRoot = Join-Path $work 'build-test'
    $payload = New-FakePayload -Folder $payloadRoot
    $payloadBefore = Get-TreeDigest -Folder $payload

    # Dummy for IntuneWinAppUtil.exe: a batch file that writes <output folder>\Install.intunewin (arguments: -c <stage> -s Install.ps1 -o <out> -q).
    $dummyTool = Join-Path $work 'IntuneWinAppUtil.cmd'
    [IO.File]::WriteAllText($dummyTool, "@echo off`r`necho packed from %~2> `"%~6\Install.intunewin`"`r`nexit /b 0`r`n", [Text.Encoding]::ASCII)
    $failingTool = Join-Path $work 'IntuneWinAppUtilFail.cmd'
    [IO.File]::WriteAllText($failingTool, "@echo off`r`necho tool error 1>&2`r`nexit /b 3`r`n", [Text.Encoding]::ASCII)
    $unsignedTool = Join-Path $work 'IntuneWinAppUtil.exe'
    [IO.File]::WriteAllText($unsignedTool, 'not a program')

    # The real signature check of the tool (before it is replaced by a stub for the dummy).
    $realToolCheck = ${function:Assert-SelfXIntuneWinTool}
    Assert-Throws { & $realToolCheck -ToolPath $unsignedTool } 'IntuneWinAppUtil.exe without a Microsoft signature is refused'
    Assert-Throws { & $realToolCheck -ToolPath (Join-Path $work 'nothing.exe') } 'a missing IntuneWinAppUtil.exe is refused'
    function Assert-SelfXIntuneWinTool { param([string]$ToolPath) if (-not (Test-Path -LiteralPath $ToolPath -PathType Leaf)) { throw "IntuneWinAppUtil.exe not found: $ToolPath" } }

    # The rule scripts need AppLocker and ConfigCI (Windows PowerShell 5.1 with the modules): here the call is recorded and a file written.
    $script:RuleCalls = New-Object System.Collections.Generic.List[object]
    $script:RuleFail = $false
    function Invoke-SelfXRuleScript {
        param([string]$Script, [string[]]$Arguments)
        if ($script:RuleFail) { throw 'rule script failed (test)' }
        $script:RuleCalls.Add([pscustomobject]@{ Script = (Split-Path -Leaf $Script); Arguments = $Arguments })
        $index = [array]::IndexOf($Arguments, '-OutputFile'); if ($index -ge 0) { [IO.File]::WriteAllText($Arguments[$index + 1], '<AppLockerPolicy />') }
        $index = [array]::IndexOf($Arguments, '-OutputFolder'); if ($index -ge 0) { New-Item -ItemType Directory -Path $Arguments[$index + 1] -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $Arguments[$index + 1] 'policy.xml'), '<SiPolicy />') }
    }

    $buildAnswers = [ordered]@{} ; foreach ($key in $answers.Keys) { if ($key -ne 'WizardLanguage') { $buildAnswers[$key] = $answers[$key] } }
    $buildAnswers.LogoPath = $logo
    $finalOut = Join-Path $work 'result\out'
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $steps = New-Object System.Collections.Generic.List[string]
    $result = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $finalOut -ToolPath $dummyTool -Language 'en' -OnProgress { param($id, $text) $steps.Add("$id|$text") }
    $version = $result.Version
    Assert ($result.Mode -eq 'Hash' -and $result.PackageFile -eq "SelfX-Service-$version.intunewin") 'result: mode Hash, package file name from the version'
    Assert ($result.AnswersFile -ceq "selfx-answers-$version.json" -and -not (Test-Path -LiteralPath (Join-Path $finalOut 'selfx-answers.json'))) "W1: the answer file carries the version ($($result.AnswersFile)), there is no selfx-answers.json"
    Assert ((Get-Content -LiteralPath (Join-Path $finalOut 'SelfX-Intune-Guide.en.txt') -Raw).Contains("selfx-answers-$version.json")) 'W1: the guide names the answer file with the version'
    foreach ($name in $result.PackageFile, $result.DetectionFile, $result.AnswersFile, 'SelfX-Intune-Guide.en.txt', 'SelfX.AppLocker.xml') {
        Assert (Test-Path -LiteralPath (Join-Path $finalOut $name) -PathType Leaf) "result has $name"
    }
    Assert (Test-Path -LiteralPath (Join-Path $finalOut 'package\Install.ps1')) 'result has the configured package folder'
    Assert (-not (Test-Path -LiteralPath (Join-Path $finalOut 'AppControl'))) 'no App Control files without a base policy ID'
    Assert (@($steps | ForEach-Object { $_.Split('|')[0] }) -join ',' -eq 'check,copy,config,pack,detection,rules,guide,finish') 'progress steps in order (Hash mode: no signing steps)'
    Assert (@($steps | Where-Object { $_ -match '\[' }).Count -eq 0) 'every step has a text'
    Assert ((Get-TreeDigest -Folder $payload) -eq $payloadBefore) 'the payload folder is unchanged'
    Assert (@(Get-ChildItem -LiteralPath (Split-Path -Parent $finalOut) -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'no work folder is left'
    Assert (-not (Test-Path -LiteralPath (Join-Path $finalOut 'package\tools')) -and -not (Test-Path -LiteralPath (Join-Path $finalOut 'package\LICENSE.md')) -and -not (Test-Path -LiteralPath (Join-Path $finalOut 'package\THIRD-PARTY-NOTICES.txt'))) 'tools and licence texts are not part of the package'
    # The licence texts are in the package as App\Licenses (installed into %ProgramFiles%\SelfXService\App\Licenses), exactly the listed names.
    $expectedLicenceNames = @($script:SelfXLicenseFileNames | ForEach-Object { $_.Substring('Licenses/'.Length) } | Sort-Object)
    $fullLicenceNames = @(Get-ChildItem -LiteralPath (Join-Path $finalOut 'package\App\Licenses') -Force | ForEach-Object { $_.Name } | Sort-Object)
    Assert (($fullLicenceNames -join '|') -eq ($expectedLicenceNames -join '|')) "full package: App\Licenses holds the nine licence texts ($($fullLicenceNames -join ', '))"
    Assert ((Get-FileHash (Join-Path $finalOut 'package\App\SelfX.Code.json')).Hash -eq (Get-FileHash (Join-Path $payload 'App\SelfX.Code.json')).Hash) 'Hash mode: SelfX.Code.json is the one of the payload'
    $configList = Get-Content -LiteralPath (Join-Path $finalOut 'package\Config\SelfX.Config.json') -Raw | ConvertFrom-Json
    Assert ($null -ne $configList.Files.PSObject.Properties['Tool_Config.xml'] -and $null -ne $configList.Files.PSObject.Properties['Branding/logo.png']) 'SelfX.Config.json lists the configuration and the logo'
    $detection = Get-Content -LiteralPath (Join-Path $finalOut $result.DetectionFile) -Raw
    $expectedCode = Get-SelfXListDigest -Stage (Join-Path $finalOut 'package') -ListName 'SelfX.Code.json'
    $expectedConfig = Get-SelfXListDigest -Stage (Join-Path $finalOut 'package') -ListName 'SelfX.Config.json'
    Assert ($detection -match "ExpectedCodeHash = '$expectedCode'" -and $detection -match "ExpectedConfigHash = '$expectedConfig'" -and $detection -notmatch 'ExpectedCodeHash = ''__' -and $detection -notmatch 'ExpectedConfigHash = ''__') 'detection script has both digests instead of the placeholders'
    $errors = $null; [void][Management.Automation.Language.Parser]::ParseInput($detection, [ref]$null, [ref]$errors)
    Assert (@($errors).Count -eq 0) 'detection script parses'
    Assert ((Get-Content -LiteralPath (Join-Path $finalOut 'package\Detection.ps1') -Raw) -match "= '__SELFX_CODE_HASH__'") 'the Detection.ps1 in the package keeps the placeholders'
    Assert ((Get-Content -LiteralPath (Join-Path $finalOut $result.PackageFile) -Raw) -match 'packed from') 'the dummy tool was called with the package folder'
    $applocker = @($script:RuleCalls | Where-Object { $_.Script -eq 'New-SelfXAppLockerRules.ps1' })
    Assert ($applocker.Count -eq 1 -and $applocker[0].Arguments[$applocker[0].Arguments.IndexOf('-Mode') + 1] -eq 'Hash') 'AppLocker rules requested in the mode Hash'
    $pathList = $applocker[0].Arguments[$applocker[0].Arguments.IndexOf('-PathList') + 1]
    Assert ($pathList -match 'SelfXService\.exe' -and $pathList -match 'SelfXAudio\.dll' -and $pathList -notmatch 'Install\.ps1') 'AppLocker hash rules for the programs of Bin only'
    $guideText = Get-Content -LiteralPath (Join-Path $finalOut 'SelfX-Intune-Guide.en.txt') -Raw
    Assert ($guideText -match 'SelfX\.AppLocker\.xml' -and $guideText -match 'hash rules' -and $guideText -notmatch '-TrustedSigner') 'guide names the rule file and has no -TrustedSigner in the mode Hash'
    $answersJson = Get-Content -LiteralPath (Join-Path $finalOut $result.AnswersFile) -Raw
    Assert ($answersJson -notmatch '(?i)password|pfx|secret|privatekey|thumbprint') 'selfx-answers.json has no password, key or certificate'
    $savedKeys = @((ConvertFrom-Json $answersJson).PSObject.Properties.Name)
    $allowedKeys = @((Get-WizardQuestions) | ForEach-Object { $_.Id }) + @('Assignments', 'NetworkTargets', 'WizardLanguage')
    Assert (@($savedKeys | Where-Object { $allowedKeys -notcontains $_ }).Count -eq 0) 'selfx-answers.json has only known answers'

    # Second run, same input, same output folder: SelfX.Code.json unchanged, the earlier result is replaced.
    $codeHashFirst = (Get-FileHash (Join-Path $finalOut 'package\App\SelfX.Code.json')).Hash
    $script:RuleCalls.Clear()
    $second = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $finalOut -ToolPath $dummyTool -Language 'en'
    Assert ((Get-FileHash (Join-Path $finalOut 'package\App\SelfX.Code.json')).Hash -eq $codeHashFirst) 'second run with the same input: SelfX.Code.json is unchanged'
    Assert ($second.Version -eq $version -and (Test-Path -LiteralPath (Join-Path $finalOut $second.PackageFile))) 'second run replaced the output folder with a complete result'
    Assert (@(Get-ChildItem -LiteralPath (Split-Path -Parent $finalOut) -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'no old or work folder is left after the second run'

    # F3: another folder that appears at the output place during the run: the result is not moved into it, the run fails.
    $takenOut = Join-Path $work 'result\taken'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $takenOut -ToolPath $dummyTool -Language 'en' -OnProgress {
            param($id) if ($id -eq 'finish') { New-Item -ItemType Directory -Path $takenOut | Out-Null; [IO.File]::WriteAllText((Join-Path $takenOut 'other.txt'), 'x') }
        } } 'a folder of someone else at the output place stops the run'
    Assert ((@(Get-ChildItem -LiteralPath $takenOut -Force | ForEach-Object { $_.Name }) -join ',') -eq 'other.txt') 'the result was not moved into the other folder and that folder was not replaced'
    $wizardText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizard.ps1'))
    Assert ($wizardText.Contains('[IO.Directory]::Move($out, $final)') -and -not ($wizardText -match 'Move-Item -LiteralPath \$(out|final|backup)\b')) 'the result is moved with a call that fails when the name exists'
    Assert (@(Get-ChildItem -LiteralPath (Join-Path $work 'result') -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'no work folder is left after that'

    # F4: the tool runs from a private copy that holds only the program; a file next to the original has no effect.
    $f4 = Join-Path $work 'f4'
    New-Item -ItemType Directory -Path (Join-Path $f4 'tool'), (Join-Path $f4 'out') -Force | Out-Null
    $f4Tool = Join-Path $f4 'tool\IntuneWinAppUtil.cmd'
    [IO.File]::WriteAllText($f4Tool, "@echo off`r`necho %~dp0> `"%~6\Install.intunewin`"`r`ndir /b `"%~dp0`">> `"%~6\Install.intunewin`"`r`nexit /b 0`r`n", [Text.Encoding]::ASCII)
    [IO.File]::WriteAllText((Join-Path $f4 'tool\IntuneWinAppUtil.exe.config'), '<configuration />')
    New-SelfXIntuneWinFile -ToolPath $f4Tool -Stage $payload -SetupFile 'Install.ps1' -OutputDir (Join-Path $f4 'out') -Target (Join-Path $f4 'result.txt')
    $f4Lines = @(Get-Content -LiteralPath (Join-Path $f4 'result.txt') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    Assert ($f4Lines[0] -like '*\out.tool\') "the tool runs from the private copy ($($f4Lines[0]))"
    Assert (($f4Lines[1..($f4Lines.Count - 1)] -join ',') -eq 'IntuneWinAppUtil.cmd') 'the private folder holds only the program'
    Assert (Test-SelfXPrivateTree -Path (Join-Path $f4 'out.tool')) 'only this account, administrators and SYSTEM can change the copy'

    # W1: an output folder of a run before W1 (only selfx-answers.json, no folder package) is an earlier result: it is replaced without an error.
    $oldOut = Join-Path $work 'result\old-answers'
    New-Item -ItemType Directory -Path $oldOut | Out-Null
    [IO.File]::WriteAllText((Join-Path $oldOut 'selfx-answers.json'), '{}')
    [IO.File]::WriteAllText((Join-Path $oldOut 'SelfX-Intune-Guide.en.txt'), 'old')
    $oldRun = $null; $oldError = $null
    try { $oldRun = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $oldOut -ToolPath $dummyTool -Language 'en' } catch { $oldError = $_.Exception.Message }
    Assert ($null -eq $oldError -and $oldRun.AnswersFile -ceq "selfx-answers-$version.json" -and (Test-Path -LiteralPath (Join-Path $oldOut $oldRun.AnswersFile)) -and -not (Test-Path -LiteralPath (Join-Path $oldOut 'selfx-answers.json'))) "W1: an output folder with selfx-answers.json is recognized and replaced ($oldError)"
    # W1: an output folder with only selfx-answers-<version>.json is an earlier result too.
    $versionOut = Join-Path $work 'result\version-answers'
    New-Item -ItemType Directory -Path $versionOut | Out-Null
    [IO.File]::WriteAllText((Join-Path $versionOut 'selfx-answers-3.0.9-beta.json'), '{}')
    Assert ((Test-WizardOutputFolder -OutputFolder $versionOut -PayloadFolder $payload) -eq [IO.Path]::GetFullPath($versionOut).TrimEnd('\')) 'W1: an output folder with selfx-answers-<version>.json is an earlier result'
    # W1: only the strict names count; anything else in a folder keeps it from being used as output.
    foreach ($good in 'selfx-answers.json', 'SELFX-ANSWERS.JSON', 'selfx-answers-3.1.0.json', 'selfx-answers-3.1.0-rc.1.json', 'selfx-answers-test.json') {
        Assert (Test-WizardAnswersFileName $good) "W1: '$good' is the name of an answer file"
    }
    foreach ($bad in 'selfx-answers-..\x.json', 'selfx-answers-../x.json', 'selfx-answers-.json', 'selfx-answers-3.1 0.json', 'selfx-answers-3.1_0.json', 'selfx-answers-3.1.0.json.ps1',
        'selfx-answers-3.1.0.txt', 'my-selfx-answers.json', 'selfx-answers.json:x', "selfx-answers.json`n", ('selfx-answers-' + ('1' * 31) + '.json'), 'selfx-answers-3.1.0$.json', '') {
        Assert (-not (Test-WizardAnswersFileName $bad)) "W1: '$($bad.Replace("`n", '\n'))' is not the name of an answer file"
    }
    foreach ($foreignName in 'selfx-answers-3.1_0.json', 'selfx-answers-3.1.0.txt', 'my-selfx-answers.json') {
        $foreignOut = Join-Path $work ('result\foreign-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path $foreignOut | Out-Null
        [IO.File]::WriteAllText((Join-Path $foreignOut $foreignName), 'keep me')
        Assert-Throws { Test-WizardOutputFolder -OutputFolder $foreignOut -PayloadFolder $payload } "W1: a folder with only '$foreignName' is not an earlier result"
    }
    $dirOut = Join-Path $work 'result\answers-folder'
    New-Item -ItemType Directory -Path (Join-Path $dirOut 'selfx-answers.json') -Force | Out-Null
    Assert-Throws { Test-WizardOutputFolder -OutputFolder $dirOut -PayloadFolder $payload } 'W1: a folder named selfx-answers.json does not make a folder an earlier result'
    # W1: the name of the answer file from the version; without a valid version the old name.
    Assert ((Get-WizardAnswersFileName -Version '3.1.0') -ceq 'selfx-answers-3.1.0.json' -and (Get-WizardAnswersFileName -Version '') -ceq 'selfx-answers.json' -and (Get-WizardAnswersFileName -Version '..\x') -ceq 'selfx-answers.json' -and (Get-WizardAnswersFileName -Version 'a b') -ceq 'selfx-answers.json') 'W1: Get-WizardAnswersFileName uses only a valid version'
    # W1: the version of a payload folder (save dialog of the window): payload, repository package folder, nothing readable.
    Assert ((Get-WizardPayloadVersion -PayloadFolder $payload) -ceq $version) 'W1: Get-WizardPayloadVersion reads ToolVersion of App\SelfX.Code.json of a payload'
    Assert ((Get-WizardPayloadVersion -PayloadFolder (Join-Path $RepositoryRoot 'SelfX Service')) -ceq (Get-SelfXVersionFromFile -Path (Join-Path $RepositoryRoot 'SelfX Service\Version.txt'))) 'W1: Get-WizardPayloadVersion reads Version.txt of the repository package folder'
    $badVersion = Join-Path $work 'bad-version'
    New-Item -ItemType Directory -Path (Join-Path $badVersion 'App') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $badVersion 'App\SelfX.Code.json'), '{ "ManifestVersion": 1, "ToolVersion": "..\\x", "Files": {} }')
    $brokenVersion = Join-Path $work 'broken-version'
    New-Item -ItemType Directory -Path $brokenVersion -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $brokenVersion 'Version.txt'), "1.0`n2.0")
    Assert ((Get-WizardPayloadVersion -PayloadFolder $badVersion) -eq '' -and (Get-WizardPayloadVersion -PayloadFolder $brokenVersion) -eq '' -and (Get-WizardPayloadVersion -PayloadFolder (Join-Path $work 'nothing-here')) -eq '' -and (Get-WizardPayloadVersion -PayloadFolder '') -eq '') 'W1: Get-WizardPayloadVersion gives an empty text for an invalid version, two lines, a missing folder or no folder'

    # App Control only with a base policy ID.
    $withWdac = [ordered]@{} ; foreach ($key in $buildAnswers.Keys) { $withWdac[$key] = $buildAnswers[$key] }
    $withWdac.WdacBasePolicyId = '{12345678-1234-1234-1234-123456789ABC}'; $withWdac.AppLockerRules = $false
    $script:RuleCalls.Clear()
    $wdacOut = Join-Path $work 'result\wdac'
    $wdacResult = Invoke-SelfXPackageBuild -Answers $withWdac -PayloadFolder $payload -OutputFolder $wdacOut -ToolPath $dummyTool
    $wdac = @($script:RuleCalls | Where-Object { $_.Script -eq 'New-SelfXWdacPolicy.ps1' })
    Assert ($wdac.Count -eq 1 -and $script:RuleCalls.Count -eq 1) 'with a base policy ID and without AppLocker rules only the App Control script runs'
    Assert ($wdac[0].Arguments[$wdac[0].Arguments.IndexOf('-BasePolicyId') + 1] -eq '12345678-1234-1234-1234-123456789abc' -and $wdac[0].Arguments[$wdac[0].Arguments.IndexOf('-Level') + 1] -eq 'Hash') 'base policy ID is normalized, level Hash'
    Assert ((Test-Path -LiteralPath (Join-Path $wdacOut 'AppControl\policy.xml')) -and -not (Test-Path -LiteralPath (Join-Path $wdacOut 'SelfX.AppLocker.xml'))) 'App Control result in the output folder, no AppLocker file'
    $detectionArgument = $wdac[0].Arguments[$wdac[0].Arguments.IndexOf('-DetectionFile') + 1]
    Assert ($detectionArgument -like "$($work)*" -and $detectionArgument -like '*Detection.ps1') 'App Control scans the generated detection script'

    # ---- monitoring: Set-SelfXHealthInventory, Intune Remediations (Windows 11 only) and the inventory file
    $remQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'HealthRemediation' })
    Assert ($remQuestion.Count -eq 1 -and $remQuestion[0].Kind -eq 'bool' -and $remQuestion[0].Default -eq $false -and ((& $remQuestion[0].When @{ TargetOS = 'Windows11' }) -eq $true) -and ((& $remQuestion[0].When @{ TargetOS = 'WindowsServer' }) -eq $false)) 'HealthRemediation: yes/no, default no, not asked for WindowsServer'
    $invQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'HealthInventory' })
    Assert ($invQuestion.Count -eq 1 -and $invQuestion[0].Kind -eq 'bool' -and $invQuestion[0].Default -eq $false -and $null -eq $invQuestion[0].When) 'HealthInventory: yes/no, default no, asked for both systems'
    $healthFile = Join-Path $work 'Health_Config.test.xml'
    Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Sources\Health_Config.xml') -Destination $healthFile
    $healthBefore = [IO.File]::ReadAllText($healthFile)
    Set-SelfXHealthInventory -Path $healthFile -Enabled $true
    $healthOn = [IO.File]::ReadAllText($healthFile)
    Assert ($healthOn -match '<Inventory Enabled="true" MaxSizeKB="1024" />' -and $healthOn.Replace('<Inventory Enabled="true"', '<Inventory Enabled="false"') -eq $healthBefore) 'Set-SelfXHealthInventory: only the attribute Enabled changes, comments and MaxSizeKB stay'
    Set-SelfXHealthInventory -Path $healthFile -Enabled $false
    Assert ([IO.File]::ReadAllText($healthFile) -eq $healthBefore) 'Set-SelfXHealthInventory: false gives the delivered file back'
    [IO.File]::WriteAllText($healthFile, '<HealthConfig><Background /></HealthConfig>')
    Set-SelfXHealthInventory -Path $healthFile -Enabled $false
    Assert ([IO.File]::ReadAllText($healthFile) -eq '<HealthConfig><Background /></HealthConfig>') 'Set-SelfXHealthInventory: a file without the element stays unchanged when the inventory is off'
    Assert-Throws { Set-SelfXHealthInventory -Path $healthFile -Enabled $true } 'Set-SelfXHealthInventory: a file without the element cannot switch it on'
    [IO.File]::WriteAllText($healthFile, '<HealthConfig><Inventory Enabled="false" /><Inventory Enabled="false" /></HealthConfig>')
    Assert-Throws { Set-SelfXHealthInventory -Path $healthFile -Enabled $true } 'Set-SelfXHealthInventory: two elements are refused'
    [IO.File]::WriteAllText($healthFile, '<!DOCTYPE HealthConfig [<!ENTITY e "x">]><HealthConfig><Inventory Enabled="false" /></HealthConfig>')
    Assert-Throws { Set-SelfXHealthInventory -Path $healthFile -Enabled $true } 'Set-SelfXHealthInventory: a file with DTD is refused'

    # ---- B54: switches of the checks IME, Defender and BitLocker (Health_Config.xml, default on)
    foreach ($checkPair in @(@('HealthIme', 'IME'), @('HealthDefender', 'Defender'), @('HealthBitLocker', 'BitLocker'))) {
        $q = @((Get-WizardQuestions) | Where-Object { $_.Id -eq $checkPair[0] })
        Assert ($q.Count -eq 1 -and $q[0].Kind -eq 'bool' -and $(if ($checkPair[1] -eq 'IME') { $q[0].Default -is [scriptblock] } else { $q[0].Default -eq $true }) -and $null -eq $q[0].When -and $q[0].File -eq 'Health_Config.xml' -and (@($q[0].Settings) -join ',') -eq "$($checkPair[1]) (Enabled)") "B54: $($checkPair[0]): yes/no, default yes (IME: by the system), asked for both systems, writes $($checkPair[1]) (Enabled)"
        Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Sources\Health_Config.xml') -Destination $healthFile -Force
        $before = [IO.File]::ReadAllText($healthFile)
        Assert ($before.Contains("<$($checkPair[1]) Enabled=`"true`" />")) "B54: the delivered Health_Config.xml has <$($checkPair[1]) Enabled=`"true`" />"
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false
        $off = [IO.File]::ReadAllText($healthFile)
        Assert ($off.Replace("<$($checkPair[1]) Enabled=`"false`" />", "<$($checkPair[1]) Enabled=`"true`" />") -eq $before -and $off -ne $before) "B54: Set-SelfXHealthEnabled $($checkPair[1]) false changes only this attribute"
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $true
        Assert ([IO.File]::ReadAllText($healthFile) -eq $before) "B54: Set-SelfXHealthEnabled $($checkPair[1]) true gives the delivered file back"
        [IO.File]::WriteAllText($healthFile, '<HealthConfig><Background /></HealthConfig>')
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $true
        Assert ([IO.File]::ReadAllText($healthFile) -eq '<HealthConfig><Background /></HealthConfig>') "B54: a file without $($checkPair[1]) stays unchanged while the check stays on (missing = on)"
        # B54 review: a file without the element and the answer no: the element is added on its own line, after Inventory, else as the
        # first child of HealthConfig, with the indentation of the neighbour line; the rest of the file stays byte for byte.
        Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Sources\Health_Config.xml') -Destination $healthFile -Force
        $delivered = [IO.File]::ReadAllText($healthFile)
        $nl = $(if ($delivered.Contains("`r`n")) { "`r`n" } else { "`n" })
        $withoutLine = [regex]::Replace($delivered, "\r?\n[ \t]*<$($checkPair[1]) Enabled=`"true`" />", '')
        [IO.File]::WriteAllText($healthFile, $withoutLine)
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false
        $added = [IO.File]::ReadAllText($healthFile)
        $inventoryLine = [regex]::Match($withoutLine, "(?m)^([ \t]*)<Inventory\s[^>]*/>")
        $insertion = $nl + $inventoryLine.Groups[1].Value + "<$($checkPair[1]) Enabled=`"false`" />"
        Assert ($inventoryLine.Success -and $added -eq $withoutLine.Insert($inventoryLine.Index + $inventoryLine.Length, $insertion)) "B54 review: a missing $($checkPair[1]) and the answer no: the element is added after Inventory with its indentation, the rest stays"
        Assert (([regex]::Matches($added, "<$($checkPair[1])\s")).Count -eq 1) "B54 review: after the insert $($checkPair[1]) is there exactly once"
        [IO.File]::WriteAllText($healthFile, "<HealthConfig>`n  <Background />`n</HealthConfig>")
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false
        Assert ([IO.File]::ReadAllText($healthFile) -ceq "<HealthConfig>`n  <$($checkPair[1]) Enabled=`"false`" />`n  <Background />`n</HealthConfig>") "B54 review: without Inventory the element is the first child of HealthConfig, with the indentation of the next line ($($checkPair[1]))"
        [IO.File]::WriteAllText($healthFile, '<HealthConfig><Background /></HealthConfig>')
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false
        $oneLine = [IO.File]::ReadAllText($healthFile)
        Assert (([regex]::Matches($oneLine, "<$($checkPair[1]) Enabled=`"false`" />")).Count -eq 1 -and $oneLine.Replace("`n<$($checkPair[1]) Enabled=`"false`" />", '') -ceq '<HealthConfig><Background /></HealthConfig>') "B54 review: a file in one line gets the element on its own line ($($checkPair[1]))"
        [IO.File]::WriteAllText($healthFile, "<HealthConfig><$($checkPair[1]) /></HealthConfig>")
        Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false
        Assert ([IO.File]::ReadAllText($healthFile) -eq "<HealthConfig><$($checkPair[1]) Enabled=`"false`" /></HealthConfig>") "B54: an element without Enabled gets the attribute ($($checkPair[1]))"
        [IO.File]::WriteAllText($healthFile, "<HealthConfig><$($checkPair[1]) Enabled=`"true`" /><$($checkPair[1]) Enabled=`"true`" /></HealthConfig>")
        Assert-Throws { Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false } "B54: two elements $($checkPair[1]) are refused"
        [IO.File]::WriteAllText($healthFile, "<!DOCTYPE HealthConfig [<!ENTITY e `"x`">]><HealthConfig><$($checkPair[1]) Enabled=`"true`" /></HealthConfig>")
        Assert-Throws { Set-SelfXHealthEnabled -Path $healthFile -Element $checkPair[1] -Enabled $false } "B54: a file with DTD is refused ($($checkPair[1]))"
    }
    Assert-Throws { Set-SelfXHealthEnabled -Path $healthFile -Element 'Updates' -Enabled $false } 'B54: Set-SelfXHealthEnabled accepts only Inventory, IME, Defender and BitLocker'
    [IO.File]::WriteAllText($healthFile, '<HealthConfig><Background /></HealthConfig>')
    Assert-Throws { Set-SelfXHealthEnabled -Path $healthFile -Element Inventory -Enabled $true } 'B54 review: a missing Inventory is never added (switching it on still needs the element)'
    # B54 review: the question HealthIme has the default no for Windows Server (no Intune Management Extension there), yes for Windows 11;
    # also for an answer file without the answer. An explicit answer wins.
    $imeQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'HealthIme' })[0]
    Assert ((& $imeQuestion.Default @{ TargetOS = 'WindowsServer' }) -eq $false -and (& $imeQuestion.Default @{ TargetOS = 'Windows11' }) -eq $true) 'B54 review: HealthIme default: no for WindowsServer, yes for Windows11'
    $serverSet = @{}; foreach ($key in $buildAnswers.Keys) { if ($key -ne 'HealthIme') { $serverSet[$key] = $buildAnswers[$key] } }
    $serverSet.TargetOS = 'WindowsServer'; $serverSet.TerminalServerSupportMail = 'ts@contoso.example'
    $clientSet = @{}; foreach ($key in $buildAnswers.Keys) { if ($key -ne 'HealthIme') { $clientSet[$key] = $buildAnswers[$key] } }
    $clientSet.TargetOS = 'Windows11'
    Assert ((Test-WizardAnswerSet -Answers $serverSet).HealthIme -eq $false) 'B54 review: an answer file for WindowsServer without HealthIme switches the check off'
    Assert ((Test-WizardAnswerSet -Answers $clientSet).HealthIme -eq $true) 'B54 review: an answer file for Windows11 without HealthIme keeps the check on'
    $serverSet.HealthIme = $true
    Assert ((Test-WizardAnswerSet -Answers $serverSet).HealthIme -eq $true) 'B54 review: an explicit answer HealthIme yes for WindowsServer is kept'

    Assert ([IO.File]::ReadAllText((Join-Path $finalOut 'package\Config\Health_Config.xml')) -match '<Inventory Enabled="false"') 'monitoring: the inventory stays off without the answer'
    $builtHealth = [IO.File]::ReadAllText((Join-Path $finalOut 'package\Config\Health_Config.xml'))
    Assert ($builtHealth.Contains('<IME Enabled="true" />') -and $builtHealth.Contains('<Defender Enabled="true" />') -and $builtHealth.Contains('<BitLocker Enabled="true" />')) 'B54: an answer file without the answers keeps the checks IME, Defender and BitLocker on'
    Assert (@($result.MonitoringFiles).Count -eq 0 -and -not (Test-Path -LiteralPath (Join-Path $finalOut 'Detect-SelfXHealth.ps1'))) 'monitoring: no files without the answers'
    $withMonitoring = [ordered]@{} ; foreach ($key in $buildAnswers.Keys) { $withMonitoring[$key] = $buildAnswers[$key] }
    $withMonitoring.HealthRemediation = $true; $withMonitoring.HealthInventory = $true
    $withMonitoring.HealthIme = $false; $withMonitoring.HealthDefender = $true; $withMonitoring.HealthBitLocker = $false
    $monOut = Join-Path $work 'result\monitoring'
    $monResult = Invoke-SelfXPackageBuild -Answers $withMonitoring -PayloadFolder $payload -OutputFolder $monOut -ToolPath $dummyTool
    Assert ((@($monResult.MonitoringFiles) -join ',') -eq 'Detect-SelfXHealth.ps1,SelfX-Inventory-DCR.json') 'monitoring: both files in the result'
    Assert ((Get-FileHash (Join-Path $monOut 'Detect-SelfXHealth.ps1')).Hash -eq (Get-FileHash (Join-Path $ScriptFolder 'Intune\Detect-SelfXHealth.ps1')).Hash) 'monitoring: the detection script is the one of tools\Intune (not signed in the mode Hash)'
    Assert ((Get-FileHash (Join-Path $monOut 'SelfX-Inventory-DCR.json')).Hash -eq (Get-FileHash (Join-Path $ScriptFolder 'Intune\SelfX-Inventory-DCR.json')).Hash) 'monitoring: the sample data collection rule is copied'
    Assert ([IO.File]::ReadAllText((Join-Path $monOut 'package\Config\Health_Config.xml')) -match '<Inventory Enabled="true" MaxSizeKB="1024" />') 'monitoring: Health_Config.xml of the package switches the inventory on'
    $monHealth = [IO.File]::ReadAllText((Join-Path $monOut 'package\Config\Health_Config.xml'))
    Assert ($monHealth.Contains('<IME Enabled="false" />') -and $monHealth.Contains('<Defender Enabled="true" />') -and $monHealth.Contains('<BitLocker Enabled="false" />')) 'B54: the package writes the answers HealthIme, HealthDefender and HealthBitLocker into Health_Config.xml'
    $monSteps = @($monResult.GuideSteps.Steps)
    $monStep = @($monSteps | Where-Object { $_.Id -eq 'monitoring' })
    Assert ($monStep.Count -eq 1 -and ($monStep[0].Lines -join ' ') -match 'Detect-SelfXHealth\.ps1' -and ($monStep[0].Lines -join ' ') -match 'SelfX-Inventory-DCR\.json' -and ($monStep[0].Lines -join ' ') -match 'Remediations') 'monitoring: one guide step names both files'
    $numbers = @($monSteps | ForEach-Object { if ("$($_.Lines[0])" -match '^(\d+)\.') { [int]$Matches[1] } })
    Assert ((($numbers | ForEach-Object { $_ }) -join ',') -eq ((1..$numbers.Count) -join ',')) "monitoring: the steps of the guide stay numbered 1..n ($($numbers -join ','))"
    Assert ((Get-Content -LiteralPath (Join-Path $monOut 'SelfX-Intune-Guide.en.txt') -Raw) -match 'Detect-SelfXHealth\.ps1') 'monitoring: the text file of the guide names the detection script'
    $serverMonitoring = [ordered]@{} ; foreach ($key in $withMonitoring.Keys) { $serverMonitoring[$key] = $withMonitoring[$key] }
    $serverMonitoring.TargetOS = 'WindowsServer'; $serverMonitoring.TerminalServerSupportMail = 'ts@contoso.example'
    $srvMonOut = Join-Path $work 'result\monitoring-server'
    $srvMonResult = Invoke-SelfXPackageBuild -Answers $serverMonitoring -PayloadFolder $payload -OutputFolder $srvMonOut
    Assert ((@($srvMonResult.MonitoringFiles) -join ',') -eq 'SelfX-Inventory-DCR.json' -and -not (Test-Path -LiteralPath (Join-Path $srvMonOut 'Detect-SelfXHealth.ps1'))) 'monitoring: WindowsServer gets no Intune Remediations, only the inventory file'
    $srvMonStep = @($srvMonResult.GuideSteps.Steps | Where-Object { $_.Id -eq 'monitoring' })
    Assert ($srvMonStep.Count -eq 1 -and ($srvMonStep[0].Lines -join ' ') -notmatch 'Remediations' -and ($srvMonStep[0].Lines -join ' ') -match 'SelfX-Inventory-DCR\.json') 'monitoring: the server guide names only the inventory file'
    $srvNumbers = @($srvMonResult.GuideSteps.Steps | ForEach-Object { if ("$($_.Lines[0])" -match '^(\d+)\.') { [int]$Matches[1] } })
    Assert ((($srvNumbers | ForEach-Object { $_ }) -join ',') -eq ((1..$srvNumbers.Count) -join ',')) "monitoring: the server guide stays numbered 1..n ($($srvNumbers -join ','))"
    Assert ([IO.File]::ReadAllText((Join-Path $srvMonOut 'package\Config\Health_Config.xml')) -match '<Inventory Enabled="true"') 'monitoring: the server package switches the inventory on'

    # ---- abort in the middle: no half-finished output, an earlier result stays
    $guideBefore = (Get-FileHash (Join-Path $finalOut 'SelfX-Intune-Guide.en.txt')).Hash
    $treeBefore = Get-TreeDigest -Folder $finalOut
    $newOut = Join-Path $work 'result\never'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $newOut -ToolPath $failingTool } 'a failing IntuneWinAppUtil stops the run'
    Assert (-not (Test-Path -LiteralPath $newOut)) 'abort in the packing step: no output folder'
    $script:RuleFail = $true
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $newOut -ToolPath $dummyTool } 'a failing rule script stops the run (after packing)'
    Assert (-not (Test-Path -LiteralPath $newOut)) 'abort after packing: no output folder'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $finalOut -ToolPath $dummyTool } 'a failing rule script stops a rerun'
    $script:RuleFail = $false
    Assert ((Get-TreeDigest -Folder $finalOut) -eq $treeBefore -and (Get-FileHash (Join-Path $finalOut 'SelfX-Intune-Guide.en.txt')).Hash -eq $guideBefore) 'abort of a rerun leaves the earlier result untouched'
    Assert (@(Get-ChildItem -LiteralPath (Join-Path $work 'result') -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'no work folder is left after the aborts'
    $badLogo = [ordered]@{} ; foreach ($key in $buildAnswers.Keys) { $badLogo[$key] = $buildAnswers[$key] }
    $badLogo.LogoPath = $fake
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $badLogo -PayloadFolder $payload -OutputFolder $newOut -ToolPath $dummyTool } 'a logo that is no image stops the run'
    Assert (-not (Test-Path -LiteralPath $newOut)) 'abort in the settings step: no output folder'

    # ---- input is checked before anything is written
    $withSecret = [ordered]@{} ; foreach ($key in $buildAnswers.Keys) { $withSecret[$key] = $buildAnswers[$key] }
    $withSecret.PfxPassword = 'x'
    $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $withSecret -PayloadFolder $payload -OutputFolder $newOut -ToolPath $dummyTool } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -like "Unknown answer 'PfxPassword'*" -and $thrown -notmatch 'x$') 'an answer with a password is refused as unknown (and not repeated)'
    $badMail = [ordered]@{} ; foreach ($key in $buildAnswers.Keys) { $badMail[$key] = $buildAnswers[$key] }
    $badMail.SupportMail = "a@example.com`nBcc: x@example.com"
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $badMail -PayloadFolder $payload -OutputFolder $newOut -ToolPath $dummyTool } 'an invalid answer stops the run'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $newOut -ToolPath (Join-Path $work 'nothing.exe') } 'a missing tool stops the run'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $newOut -ToolPath $dummyTool -TimestampServer 'https://timestamp.example' } 'a time stamp server without certificate is refused'
    $foreign = Join-Path $work 'result\foreign'
    New-Item -ItemType Directory -Path $foreign | Out-Null; [IO.File]::WriteAllText((Join-Path $foreign 'important.txt'), 'keep me')
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $foreign -ToolPath $dummyTool } 'a folder with foreign content is not used as output'
    Assert ((Get-Content -LiteralPath (Join-Path $foreign 'important.txt') -Raw) -eq 'keep me') 'the foreign content is untouched'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder (Join-Path $payload 'out') -ToolPath $dummyTool } 'an output folder inside the payload is refused'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder (Join-Path $payload 'App') -OutputFolder $newOut -ToolPath $dummyTool } 'a payload folder that is only a part is refused'

    # ---- changed or unexpected payload
    $changed = New-FakePayload -Folder (Join-Path $work 'changed')
    $appFile = @(Get-ChildItem (Join-Path $changed 'App') -Filter '*.ps1' | Select-Object -First 1)[0]
    Add-Content -LiteralPath $appFile.FullName -Value '# changed'
    $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $changed -OutputFolder $newOut -ToolPath $dummyTool } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -match 'does not match App\\SelfX\.Code\.json' -and $thrown -match [regex]::Escape($appFile.Name)) 'a changed code file is refused with its name'
    Assert (-not (Test-Path -LiteralPath $newOut)) 'a changed payload leaves no output'
    $extra = New-FakePayload -Folder (Join-Path $work 'extra')
    [IO.File]::WriteAllText((Join-Path $extra 'App\Extra.ps1'), 'Write-Host x')
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $extra -OutputFolder $newOut -ToolPath $dummyTool } 'an added code file is refused'
    $top = New-FakePayload -Folder (Join-Path $work 'top')
    [IO.File]::WriteAllText((Join-Path $top 'evil.ps1'), 'Write-Host x')
    $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $top -OutputFolder $newOut -ToolPath $dummyTool } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -match 'not part of SelfX') 'an unknown entry at the top of the payload is refused'
    $binChanged = New-FakePayload -Folder (Join-Path $work 'binchanged')
    [IO.File]::WriteAllText((Join-Path $binChanged 'Bin\SelfXService.exe'), 'replaced')
    $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $binChanged -OutputFolder $newOut -ToolPath $dummyTool } catch { $thrown = $_.Exception.Message }
    Assert ($thrown -match 'SelfXService\.exe') 'a changed program in Bin is refused'
    $sourceChanged = New-FakePayload -Folder (Join-Path $work 'srcchanged')
    Add-Content -LiteralPath (Join-Path $sourceChanged 'Service\SelfXService\SelfXService.Pipe.cs') -Value '// changed'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $sourceChanged -OutputFolder $newOut -ToolPath $dummyTool } 'a changed source is refused'
    # R7: a part of the service that Bin\SelfX.Binaries.json does not list (the program was not built from it) is refused as well.
    $sourceAdded = New-FakePayload -Folder (Join-Path $work 'srcadded')
    [IO.File]::WriteAllText((Join-Path $sourceAdded 'Service\SelfXService\SelfXService.Extra.cs'), '// extra part')
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $sourceAdded -OutputFolder $newOut -ToolPath $dummyTool } 'R7: a part of the service that the manifest does not list is refused'
    $oldLayout = New-FakePayload -Folder (Join-Path $work 'old')
    New-Item -ItemType Directory -Path (Join-Path $oldLayout 'Sources') | Out-Null
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $oldLayout -OutputFolder $newOut -ToolPath $dummyTool } 'the old layout (Sources) is refused'
    $signedAlready = New-FakePayload -Folder (Join-Path $work 'signed')
    [IO.File]::WriteAllText((Join-Path $signedAlready 'SelfX.Code.cat'), 'x')
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $signedAlready -OutputFolder $newOut -ToolPath $dummyTool } 'an already signed payload is refused'
    $noPlaceholder = New-FakePayload -Folder (Join-Path $work 'noph')
    $detectionPath = Join-Path $noPlaceholder 'Detection.ps1'
    [IO.File]::WriteAllText($detectionPath, ([IO.File]::ReadAllText($detectionPath).Replace("= '__SELFX_CODE_HASH__'", "= 'ABC'")))
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $noPlaceholder -OutputFolder $newOut -ToolPath $dummyTool } 'a Detection.ps1 without the placeholder is refused'
    Assert (-not (Test-Path -LiteralPath $newOut)) 'none of the refused payloads left an output folder'

    # ---- ConfigureOnly
    $configOnly = Join-Path $work 'result\configonly'
    $co = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $configOnly -ConfigureOnly
    Assert ($null -eq $co.PackageFile -and (Test-Path (Join-Path $configOnly 'package\Config\SelfX.Config.json')) -and @(Get-ChildItem $configOnly -Filter '*.intunewin').Count -eq 0) '-ConfigureOnly: package folder only, no .intunewin, no tool needed'

    # ---- configuration package (-PackageKind ConfigOnly) and the full package of a setup with a separate configuration package
    $script:RuleCalls.Clear()
    $cfgOut = Join-Path $work 'result\cfgpkg'
    $cfgSteps = New-Object System.Collections.Generic.List[string]
    $cfg = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $cfgOut -ToolPath $dummyTool -Language 'en' -PackageKind ConfigOnly -OnProgress { param($id, $text) $cfgSteps.Add($id) }
    Assert ($cfg.PackageKind -eq 'ConfigOnly' -and $cfg.PackageFile -eq "SelfX-Config-$($cfg.Version).intunewin" -and $cfg.DetectionFile -eq "SelfX-Config-$($cfg.Version).Detection.ps1") 'config package: file names SelfX-Config-<version>'
    $cfgTop = @(Get-ChildItem -LiteralPath (Join-Path $cfgOut 'package') -Force | ForEach-Object { $_.Name } | Sort-Object)
    Assert (($cfgTop -join ',') -eq 'Config,Detection.ps1,Install.ps1,Licenses') 'config package: only Install.ps1, Detection.ps1, Config and the licence texts in Licenses are packaged'
    $cfgLicences = @(Get-ChildItem -LiteralPath (Join-Path $cfgOut 'package\Licenses') -Force)
    Assert ((@($cfgLicences | ForEach-Object { $_.Name } | Sort-Object) -join '|') -eq ($expectedLicenceNames -join '|') -and @($cfgLicences | Where-Object { $_.PSIsContainer }).Count -eq 0) 'config package: Licenses holds the nine licence texts and nothing else'
    Assert (@($cfgLicences | Where-Object { (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath (Join-Path $payload ('App\Licenses\' + $_.Name)) -Algorithm SHA256).Hash }).Count -eq 0) 'config package: the licence texts are the ones of the payload (App\Licenses)'
    Assert (-not (Test-Path -LiteralPath (Join-Path $cfgOut 'package\Config\Licenses'))) 'config package: the licence texts are not part of the configuration (not in Config, not in SelfX.Config.json)'
    # The layout rule of Install.ps1 -ConfigOnly (taken out of Install.ps1, not run) accepts what the wizard builds.
    $installAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $RepositoryRoot 'SelfX Service\Install.ps1'), [ref]$null, [ref]$null)
    $layoutRule = $installAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-SelfXConfigPackageLayout' }, $true)
    Assert ($null -ne $layoutRule) 'Install.ps1 defines Test-SelfXConfigPackageLayout'
    if ($null -ne $layoutRule) {
        . ([scriptblock]::Create($layoutRule.Extent.Text))
        $layoutAnswer = 'accepted'; try { Test-SelfXConfigPackageLayout -PackageFolder (Join-Path $cfgOut 'package') } catch { $layoutAnswer = $_.Exception.Message }
        Assert ($layoutAnswer -eq 'accepted') "config package: Install.ps1 -ConfigOnly accepts the layout of the wizard ($layoutAnswer)"
        # Install.ps1 -ConfigOnly knows exactly the names of the licence texts of the package (no missing and no additional name).
        $installLicenceNames = @([regex]::Matches([regex]::Match($layoutRule.Extent.Text, '(?s)\$LicenceNames = @\((.*?)\)').Groups[1].Value, "'([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
        Assert (($installLicenceNames -join '|') -ceq ($expectedLicenceNames -join '|')) "Install.ps1 -ConfigOnly allows the names of `$script:SelfXLicenseFileNames in Licenses ($($installLicenceNames -join ', '))"
    }
    $cfgList = Get-Content -LiteralPath (Join-Path $cfgOut 'package\Config\SelfX.Config.json') -Raw | ConvertFrom-Json
    Assert ($cfgList.MinCodeVersion -eq $cfg.Version) 'config package: MinCodeVersion is the code version of the payload'
    Assert ($null -ne $cfgList.Files.PSObject.Properties['Tool_Config.xml'] -and $null -ne $cfgList.Files.PSObject.Properties['Branding/logo.png']) 'config package: the list names the configuration and the logo'
    Assert (@($cfgList.Files.PSObject.Properties.Name | Where-Object { $_ -like 'SelfX.*' }).Count -eq 0) 'config package: the lists are not listed in themselves'
    $cfgDetection = Get-Content -LiteralPath (Join-Path $cfgOut $cfg.DetectionFile) -Raw
    $cfgDigest = Get-SelfXListDigest -Stage (Join-Path $cfgOut 'package') -ListName 'SelfX.Config.json'
    Assert ($cfgDetection -match "PackageKind = 'ConfigOnly'" -and $cfgDetection -match "ExpectedConfigHash = '$cfgDigest'" -and $cfgDetection -match "ExpectedCodeHash = '__SELFX_CODE_HASH__'") 'config package: detection checks the configuration digest only'
    Assert ($script:RuleCalls.Count -eq 0) 'config package: no AppLocker or App Control files (no programs)'
    Assert (($cfgSteps -join ',') -eq 'check,copy,config,pack,detection,rules,guide,finish') 'config package: progress steps'
    $cfgGuide = Get-Content -LiteralPath (Join-Path $cfgOut 'SelfX-Intune-Guide.en.txt') -Raw
    Assert ($cfgGuide -match 'Install\.ps1 -ConfigOnly' -and $cfgGuide -match 'Supersedence' -and $cfgGuide -match 'Never set supersedence between the configuration package and the full app' -and $cfgGuide -notmatch '-TrustedSigner') 'config guide: install command with -ConfigOnly, supersedence explained, no -TrustedSigner'
    Assert (@($cfg.GuideSteps.Steps | ForEach-Object { $_.Id }) -join ',' -eq 'app,program,requirements,detection,dependency,assignment,supersedence,test') 'config guide: steps'
    Assert ((Get-TreeDigest -Folder $payload) -eq $payloadBefore) 'config package: the payload folder is unchanged'
    $fullPackageBefore = $result.PackageFile
    $sep = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\sep') -ToolPath $dummyTool -Language 'en' -PackageKind FullSeparateConfig
    $sepDetection = Get-Content -LiteralPath (Join-Path $work 'result\sep' | Join-Path -ChildPath $sep.DetectionFile) -Raw
    Assert ($sep.PackageFile -eq $fullPackageBefore -and $sepDetection -match "PackageKind = 'FullWithoutConfig'" -and $sepDetection -notmatch "ExpectedCodeHash = '__") 'separate config: the full package keeps its names and its detection does not compare the configuration'
    Assert (@($sep.GuideSteps.Steps | ForEach-Object { $_.Id }) -contains 'separate' -and ((Get-Content -LiteralPath (Join-Path $work 'result\sep\SelfX-Intune-Guide.en.txt') -Raw) -match 'separate configuration package')) 'separate config: the full guide has the note'
    Assert ((Get-Content -LiteralPath (Join-Path $work 'result\sep\package\Install.ps1') -Raw) -eq (Get-Content -LiteralPath (Join-Path $finalOut 'package\Install.ps1') -Raw)) 'separate config: the full package itself is the same'
    # Package for Windows Server: the same package, TerminalServer_Health from the answer, instructions without Intune in their own file.
    $srvAnswers = [ordered]@{}; foreach ($key in $buildAnswers.Keys) { $srvAnswers[$key] = $buildAnswers[$key] }; $srvAnswers.TargetOS = 'WindowsServer'; $srvAnswers.TerminalServerHealth = 'AdminOnly'; $srvAnswers.TerminalServerSupportMail = 'ts-support@contoso.example'
    $srvBuild = Invoke-SelfXPackageBuild -Answers $srvAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv') -ToolPath $dummyTool -Language 'en'
    $srvTool = ([xml](Get-Content -LiteralPath (Join-Path $work 'result\srv\package\Config\Tool_Config.xml') -Raw)).GUI_Config
    Assert ($srvBuild.TargetOS -eq 'WindowsServer' -and $srvBuild.GuideFile -eq 'SelfX-Server-Guide.en.txt' -and (Test-Path -LiteralPath (Join-Path $work 'result\srv\SelfX-Server-Guide.en.txt')) -and -not (Test-Path -LiteralPath (Join-Path $work 'result\srv\SelfX-Intune-Guide.en.txt'))) 'server package: the instructions are SelfX-Server-Guide.en.txt'
    $srvFiles = @(Get-ChildItem -LiteralPath (Join-Path $work 'result\srv') -Recurse -File -Force | Where-Object { $_.Extension -eq '.intunewin' })
    Assert ($srvBuild.PackageFile -eq $null -and $srvFiles.Count -eq 0 -and (Test-Path -LiteralPath (Join-Path $work 'result\srv\package\Install.ps1') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $work ('result\srv\' + $srvBuild.DetectionFile)) -PathType Leaf) -and $srvBuild.GuideFile -eq 'SelfX-Server-Guide.en.txt') 'server package: no .intunewin file; package folder, detection script and instructions exist'
    Assert ((Get-Content -LiteralPath (Join-Path $work 'result\srv\SelfX-Server-Guide.en.txt') -Raw) -notmatch '(?i)intunewin' -and (Get-Content -LiteralPath (Join-Path $work ('result\srv\' + $srvBuild.AnswersFile)) -Raw) -notmatch '(?i)intunewin') 'server package: neither the instructions nor the answer file name a .intunewin file'
    # No tool: a missing path, no path at all and a tool that would fail are all the same for a server package (the tool is never looked at or started).
    $srvSteps = New-Object System.Collections.Generic.List[string]
    $srvNoTool = Invoke-SelfXPackageBuild -Answers $srvAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv-notool') -Language 'en' -OnProgress { param($id, $text) $srvSteps.Add($id) }
    Assert ((@($srvSteps) -join ',') -eq 'check,copy,config,detection,rules,guide,finish' -and $null -eq $srvNoTool.PackageFile) 'server package: builds without a tool path; the progress has no step pack'
    $srvMissingTool = Invoke-SelfXPackageBuild -Answers $srvAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv-missingtool') -ToolPath (Join-Path $work 'nothing.exe') -Language 'en'
    $srvFailingTool = Invoke-SelfXPackageBuild -Answers $srvAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv-failingtool') -ToolPath $failingTool -Language 'en'
    Assert ($null -eq $srvMissingTool.PackageFile -and $null -eq $srvFailingTool.PackageFile) 'server package: a missing tool path or a tool that exits with an error does not matter (the tool is not started)'
    $srvConfigPkg = Invoke-SelfXPackageBuild -Answers $srvAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv-config') -Language 'en' -PackageKind ConfigOnly
    Assert ($null -eq $srvConfigPkg.PackageFile -and @(Get-ChildItem -LiteralPath (Join-Path $work 'result\srv-config') -Recurse -File -Force | Where-Object { $_.Extension -eq '.intunewin' }).Count -eq 0 -and $srvConfigPkg.TargetOS -eq 'WindowsServer') 'server configuration package: builds without a tool, no .intunewin file'
    Assert ((Get-ChildItem -LiteralPath (Join-Path $work 'result') -Directory -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0 -and $result.PackageFile -eq "SelfX-Service-$version.intunewin" -and (Test-Path -LiteralPath (Join-Path $finalOut $result.PackageFile) -PathType Leaf)) 'Windows 11 package unchanged: still has its .intunewin file; no work folder is left'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\win11-notool') -Language 'en' } 'Windows 11 package without a tool path is refused'
    Assert (-not (Test-Path -LiteralPath (Join-Path $work 'result\win11-notool'))) 'Windows 11 package without a tool path leaves no output'
    Assert ($srvTool.TerminalServer_Health -eq 'AdminOnly' -and $null -eq $srvTool.Environment_Mode -and $srvTool.TerminalServer_Support_Mail -eq 'ts-support@contoso.example') 'server package: TerminalServer_Health AdminOnly, the fixed support address, no Environment_Mode'
    $srvMissing = [ordered]@{}; foreach ($key in $srvAnswers.Keys) { if ($key -ne 'TerminalServerSupportMail') { $srvMissing[$key] = $srvAnswers[$key] } }; $srvMissing.SupportMail = ''
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $srvMissing -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\srv-nomail') -ToolPath $dummyTool -Language 'en' } 'server package: without a fixed support address (and without a support mail as default) the build stops'
    Assert ((Get-Content -LiteralPath (Join-Path $work 'result\srv\SelfX-Server-Guide.en.txt') -Raw) -match 'Intune cannot install apps on Windows Server' -and $result.TargetOS -eq 'Windows11') 'server package: the guide explains why there is no Intune step; a package for Windows 11 says Windows11'
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder (Join-Path $work 'result\bad') -ToolPath $dummyTool -PackageKind 'Other' } 'an unknown package kind is refused'
    $cfgNoInstall = Join-Path $work 'build-cfg-noinstall'; Copy-Item -LiteralPath $payload -Destination $cfgNoInstall -Recurse; Remove-Item -LiteralPath (Join-Path $cfgNoInstall 'Install.ps1')
    Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $cfgNoInstall -OutputFolder (Join-Path $work 'result\bad') -ToolPath $dummyTool -PackageKind ConfigOnly } 'config package: a payload without Install.ps1 is refused'
    Assert (-not (Test-Path -LiteralPath (Join-Path $work 'result\bad'))) 'config package: a refused run leaves no output folder'
    # The config folder tool: a link or a file of the class Code in Config is refused; the manifest without MinCodeVersion keeps the old format.
    $manifestStage = Join-Path $work 'manifest-stage'
    New-Item -ItemType Directory -Path (Join-Path $manifestStage 'Config') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $manifestStage 'Config\Tool_Config.xml'), '<GUI_Config />')
    Assert-Throws { New-SelfXConfigManifest -Stage $manifestStage -MinCodeVersion '3.1.0-beta' } 'MinCodeVersion with a suffix is refused'
    Assert-Throws { New-SelfXConfigManifest -Stage $manifestStage -MinCodeVersion '3' } 'MinCodeVersion with one number is refused'
    [IO.File]::WriteAllText((Join-Path $manifestStage 'Config\Self_X.ps1'), 'x')
    Assert-Throws { New-SelfXConfigManifest -Stage $manifestStage -MinCodeVersion '3.1.0' } 'a code file in the configuration package is refused (class Code)'
    Remove-Item -LiteralPath (Join-Path $manifestStage 'Config\Self_X.ps1')
    Assert ((New-SelfXConfigManifest -Stage $manifestStage -MinCodeVersion '3.1.0') -eq 1) 'the configuration manifest of one file lists one file'
    Assert-Throws { Convert-SelfXPackageToConfigOnly -Stage $manifestStage } 'a stage without Install.ps1 is not converted'
    # The licence texts of the configuration package come from App\Licenses: exactly the listed texts, nothing else (fail closed).
    foreach ($case in @(
            @{ Name = 'a missing licence text'; Change = { param($stage) Remove-Item -LiteralPath (Join-Path $stage 'App\Licenses\NOTICE.md') } },
            @{ Name = 'an unexpected file in App\Licenses'; Change = { param($stage) [IO.File]::WriteAllText((Join-Path $stage 'App\Licenses\other.txt'), 'x') } },
            @{ Name = 'a sub folder in App\Licenses'; Change = { param($stage) New-Item -ItemType Directory -Path (Join-Path $stage 'App\Licenses\sub') | Out-Null } },
            @{ Name = 'no App\Licenses'; Change = { param($stage) Remove-Item -LiteralPath (Join-Path $stage 'App\Licenses') -Recurse -Force } },
            @{ Name = 'a folder Licenses at the top'; Change = { param($stage) New-Item -ItemType Directory -Path (Join-Path $stage 'Licenses') | Out-Null } })) {
        $licenceStage = Join-Path $work ('licence-stage-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path (Join-Path $licenceStage 'Config'), (Join-Path $licenceStage 'App\Licenses') -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $licenceStage 'Install.ps1'), '# install')
        [IO.File]::WriteAllText((Join-Path $licenceStage 'Config\Tool_Config.xml'), '<GUI_Config />')
        foreach ($licence in $expectedLicenceNames) { [IO.File]::WriteAllText((Join-Path $licenceStage ('App\Licenses\' + $licence)), "licence $licence") }
        & $case.Change $licenceStage
        Assert-Throws { Convert-SelfXPackageToConfigOnly -Stage $licenceStage } "config package: $($case.Name) is refused"
        Assert (Test-Path -LiteralPath (Join-Path $licenceStage 'Install.ps1')) "config package: $($case.Name) leaves the stage as it was"
    }
    # A payload without a licence text (the file and its entry in App\SelfX.Code.json removed, so the list still matches) builds no package.
    $noLicencePayload = Join-Path $work 'build-nolicence'
    Copy-Item -LiteralPath $payload -Destination $noLicencePayload -Recurse
    Remove-Item -LiteralPath (Join-Path $noLicencePayload 'App\Licenses\THIRD-PARTY-NOTICES.txt')
    $noLicenceList = Get-Content -LiteralPath (Join-Path $noLicencePayload 'App\SelfX.Code.json') -Raw | ConvertFrom-Json
    $noLicenceList.Files.PSObject.Properties.Remove('Licenses/THIRD-PARTY-NOTICES.txt')
    [IO.File]::WriteAllText((Join-Path $noLicencePayload 'App\SelfX.Code.json'), ($noLicenceList | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
    $noLicenceAnswer = 'built'
    try { $null = Test-SelfXPayloadFolder -Package $noLicencePayload } catch { $noLicenceAnswer = $_.Exception.Message }
    Assert ($noLicenceAnswer -match 'has no licence text App\\Licenses\\THIRD-PARTY-NOTICES\.txt') "a payload without a licence text is refused by the payload check ($noLicenceAnswer)"
    foreach ($kind in 'Full', 'ConfigOnly') {
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $noLicencePayload -OutputFolder (Join-Path $work "result\nolicence-$kind") -ToolPath $dummyTool -Language 'en' -PackageKind $kind } "a payload without a licence text builds no $kind package"
        Assert (-not (Test-Path -LiteralPath (Join-Path $work "result\nolicence-$kind"))) "a payload without a licence text leaves no output ($kind)"
    }

    # ---- the guide with a signer
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $thumb = ('AB' * 20)
    $signedGuide = New-SelfXIntuneGuide -Answers @{ OrgName = 'Contoso'; Assignments = @() } -Version '3.1.0' -PackageFile 'p.intunewin' -DetectionFile 'd.ps1' -TrustedSigner @($thumb.ToLower()) -RuleFiles @('SelfX.AppLocker.xml', 'AppControl\')
    Assert ($signedGuide -match "Install\.ps1 -TrustedSigner $thumb" -and $signedGuide -match 'stay the same for every version' -and $signedGuide -match '-AllowHashMode') 'guide: -TrustedSigner with the thumbprint, publisher rules, way back'
    Assert-Throws { New-SelfXIntuneGuide -Answers @{ OrgName = 'C'; Assignments = @() } -Version '3.1.0' -PackageFile 'p' -DetectionFile 'd' -TrustedSigner @('1234; calc') } 'guide refuses a thumbprint that is not 40 hex characters'

    # ---------------------------------------------------------- trust mode Signature (real signatures; trusted test root needed)
    Write-Host 'Trust mode Signature'
    $root = Get-SelfXTestRootLocation
    if (-not $root.Allowed) {
        Write-Host '  SKIP no trusted test root allowed (GitHub Actions with administrator rights or SELFX_TEST_ALLOW_ROOT_IMPORT=1)'
    }
    else {
        $testCertificate = $null
        try {
            $testCertificate = New-SelfXTestCertificate -Name 'Wiz'
            Add-SelfXTestRoot -Certificate $testCertificate -Location $root.Location
            $realPayload = New-FakePayload -Folder (Join-Path $work 'real') -RealPrograms
            $signedOut = Join-Path $work 'result\signed'
            $steps.Clear()
            $script:RuleCalls.Clear()
            $signedResult = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $realPayload -OutputFolder $signedOut -ToolPath $dummyTool -Certificate $testCertificate -NoTimestamp -OnProgress { param($id, $text) $steps.Add($id) }
            Assert ($signedResult.Mode -eq 'Signature' -and (@($steps) -join ',') -eq 'check,copy,config,sign,catalog,pack,detection,rules,guide,finish') 'signed run: mode Signature, steps in order'
            $signedPackage = Join-Path $signedOut 'package'
            $bad = @(Get-ChildItem $signedPackage -Recurse -File | Where-Object { '.exe', '.dll', '.ps1' -contains $_.Extension } | Where-Object { $s = Get-AuthenticodeSignature -LiteralPath $_.FullName; $s.Status -ne 'Valid' -or $s.SignerCertificate.Thumbprint -ne $testCertificate.Thumbprint })
            Assert ($bad.Count -eq 0) 'every program and script of the package has a valid signature of the certificate'
            $allowed = @($testCertificate.Thumbprint)
            Assert ((Test-SelfXSignedCatalog -Path (Join-Path $signedPackage 'Config') -CatalogFilePath (Join-Path $signedPackage 'Config\SelfX.Config.cat') -AllowedThumbprint $allowed).IsValid) 'Config\SelfX.Config.cat is valid and covers the folder Config'
            $codeCatalog = [IO.File]::ReadAllBytes((Join-Path $signedPackage 'SelfX.Code.cat'))
            Assert ($null -ne $codeCatalog -and (Get-AuthenticodeSignature -LiteralPath (Join-Path $signedPackage 'SelfX.Code.cat')).Status -eq 'Valid') 'SelfX.Code.cat is signed'
            $binaries = Get-Content -LiteralPath (Join-Path $signedPackage 'Bin\SelfX.Binaries.json') -Raw | ConvertFrom-Json
            Assert ($binaries.Binaries.'SelfXService.exe' -eq (Get-FileHash (Join-Path $signedPackage 'Bin\SelfXService.exe')).Hash) 'SelfX.Binaries.json has the hashes of the signed programs'
            $codeList = Get-Content -LiteralPath (Join-Path $signedPackage 'App\SelfX.Code.json') -Raw | ConvertFrom-Json
            Assert ($codeList.Files.'SelfXService.exe' -eq (Get-FileHash (Join-Path $signedPackage 'Bin\SelfXService.exe')).Hash) 'SelfX.Code.json lists the signed programs'
            $signedDetection = Get-AuthenticodeSignature -LiteralPath (Join-Path $signedOut $signedResult.DetectionFile)
            Assert ($signedDetection.Status -eq 'Valid' -and (Get-Content -LiteralPath (Join-Path $signedOut $signedResult.DetectionFile) -Raw) -match 'ExpectedCodeHash = ''[0-9A-F]{64}''') 'the detection script for Intune is signed and has the digests'
            Assert ((@($script:RuleCalls | ForEach-Object { $_.Arguments[$_.Arguments.IndexOf('-Mode') + 1] }) -join ',') -eq 'Publisher') 'AppLocker rules in the mode Publisher'
            Assert ((Get-Content -LiteralPath (Join-Path $signedOut 'SelfX-Intune-Guide.en.txt') -Raw) -match "-TrustedSigner $($testCertificate.Thumbprint)") 'the guide has the install command with -TrustedSigner'
            Assert ((Get-Content -LiteralPath (Join-Path $signedOut $signedResult.AnswersFile) -Raw) -notmatch $testCertificate.Thumbprint) 'the answer file does not name the certificate'
            Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $realPayload -OutputFolder (Join-Path $work 'result\cfgsign') -Certificate $testCertificate -ConfigureOnly } '-ConfigureOnly with a certificate is refused'
        }
        finally {
            if ($null -ne $testCertificate) { Remove-SelfXTestCertificate -Thumbprint $testCertificate.Thumbprint -Location $root.Location }
        }
    }

    # ---------------------------------------------------------- order of the signing steps (signing replaced by a recorder; runs everywhere)
    Write-Host 'Signing order (signing and catalogs replaced by a recorder)'
    $stubCertificate = $null
    try {
        $stubCertificate = New-SelfXTestCertificate -Name 'Ord'
        $script:SignedFiles = New-Object System.Collections.Generic.List[string]
        $script:CatalogCalls = New-Object System.Collections.Generic.List[object]
        function Set-SelfXCodeSignature {
            param([string[]]$Path, $Certificate, [string]$TimestampServer)
            $script:StampSeen = $TimestampServer
            if ($script:StampFails -and $TimestampServer) { throw 'time stamp server not reachable (test)' }
            foreach ($file in $Path) {
                $script:SignedFiles.Add($file)
                if ($file -like '*.ps1') { [IO.File]::AppendAllText($file, "`r`n# SIG # Begin signature block`r`n") } else { [IO.File]::AppendAllText($file, 'S') }
                [pscustomobject]@{ Path = $file; Status = 'Valid'; Thumbprint = $Certificate.Thumbprint; TimeStamped = [bool]$TimestampServer }
            }
        }
        $script:StampFails = $false
        function New-SelfXSignedCatalog {
            param([string]$Path, [string]$CatalogFilePath, $Certificate, [string]$TimestampServer)
            $names = @(Get-ChildItem -LiteralPath $Path -Recurse -File | ForEach-Object { $_.FullName.Substring($Path.TrimEnd('\').Length + 1) })
            $script:CatalogCalls.Add([pscustomobject]@{ Folder = (Split-Path -Leaf $Path); Names = $names; ConfigPresent = (Test-Path -LiteralPath (Join-Path $Path 'Config')); File = $CatalogFilePath; OutsideFolder = (-not $CatalogFilePath.StartsWith($Path.TrimEnd('\') + '\')) })
            [IO.File]::WriteAllText($CatalogFilePath, ($names -join "`n"))
        }
        $script:RuleCalls.Clear()
        $order = Join-Path $work 'result\order'
        $steps.Clear()
        $orderResult = Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $order -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer 'https://timestamp.example/ts' -OnProgress { param($id, $text) $steps.Add($id) }
        Assert ($orderResult.Mode -eq 'Signature' -and (@($steps) -join ',') -eq 'check,copy,config,sign,catalog,pack,detection,rules,guide,finish') 'signature mode: steps in order'
        $pkg = Join-Path $order 'package'
        Assert ($script:StampSeen -eq 'https://timestamp.example/ts') 'the time stamp server is passed on'
        $probes = @($script:SignedFiles | Where-Object { (Split-Path -Leaf $_) -like 'SelfX-TimestampCheck-*.ps1' })
        Assert ($probes.Count -eq 1 -and $script:SignedFiles[0] -eq $probes[0] -and -not $probes[0].Contains('\package\') -and -not (Test-Path -LiteralPath $probes[0])) 'one test signature with the service comes first, outside the package, and is removed'
        $savedOrder = Get-Content -LiteralPath (Join-Path $order $orderResult.AnswersFile) -Raw | ConvertFrom-Json
        Assert ($savedOrder.TimestampServer -eq 'https://timestamp.example/ts') 'the answer file keeps the time stamp service as a build setting'
        $stampInPackage = @(Get-ChildItem -LiteralPath $pkg -Recurse -File | Where-Object { [IO.File]::ReadAllText($_.FullName).Contains('timestamp.example') })
        Assert ($stampInPackage.Count -eq 0) 'the time stamp service is in no file of the package (not in Config, not in Tool_Config.xml)'
        $signedNames = @($script:SignedFiles | ForEach-Object { $_.Substring($_.IndexOf('\package\') + 9) -replace '^.*\\', '' })
        Assert (($signedNames -contains 'Install.ps1') -and ($signedNames -contains 'Detection.ps1') -and ($signedNames -contains 'Uninstall.ps1') -and ($signedNames -contains 'SelfXService.exe') -and ($signedNames -notcontains 'SelfXWinRT.dll') -and ($signedNames -contains 'SelfXAudio.dll') -and ($signedNames -contains 'SelfXDisturb.dll')) 'every program, library and script of the package is signed'
        Assert (@($script:SignedFiles | Where-Object { $_ -match '\.(xml|json|png|cs|cat)$' }).Count -eq 0) 'no data file is signed (they are covered by the catalogs)'
        Assert (@($script:SignedFiles | Where-Object { $_ -like '*Detection.ps1' }).Count -eq 2) 'the Detection.ps1 of the package and the generated detection script are signed'
        $codeCatalog = @($script:CatalogCalls | Where-Object { $_.Folder -eq 'package' })
        $configCatalog = @($script:CatalogCalls | Where-Object { $_.Folder -eq 'Config' })
        Assert ($codeCatalog.Count -eq 1 -and $configCatalog.Count -eq 1 -and $script:CatalogCalls[0].Folder -eq 'package') 'one catalog of the package, then one of the folder Config'
        Assert ((-not $codeCatalog[0].ConfigPresent) -and @($codeCatalog[0].Names | Where-Object { $_ -like 'Config\*' }).Count -eq 0) 'SelfX.Code.cat is made without the folder Config'
        Assert ($codeCatalog[0].Names -contains 'App\SelfX.Code.json' -and $codeCatalog[0].Names -contains 'Bin\SelfX.Binaries.json' -and $codeCatalog[0].Names -contains 'Install.ps1' -and ($codeCatalog[0].Names | Where-Object { $_ -like 'Service\*.cs' })) 'SelfX.Code.cat covers the lists, the scripts and the sources'
        Assert ($codeCatalog[0].OutsideFolder -and $configCatalog[0].OutsideFolder) 'both catalogs are made outside the folder they cover'
        Assert ($configCatalog[0].Names -contains 'SelfX.Config.json' -and $configCatalog[0].Names -contains 'Tool_Config.xml' -and $configCatalog[0].Names -contains 'Branding\logo.png') 'SelfX.Config.cat covers SelfX.Config.json and the configuration'
        Assert ((Test-Path -LiteralPath (Join-Path $pkg 'SelfX.Code.cat')) -and (Test-Path -LiteralPath (Join-Path $pkg 'Config\SelfX.Config.cat')) -and (Test-Path -LiteralPath (Join-Path $pkg 'Config\Tool_Config.xml'))) 'the catalogs are in the package, Config is back in place'
        $binaries = Get-Content -LiteralPath (Join-Path $pkg 'Bin\SelfX.Binaries.json') -Raw | ConvertFrom-Json
        $codeList = Get-Content -LiteralPath (Join-Path $pkg 'App\SelfX.Code.json') -Raw | ConvertFrom-Json
        $hashOk = $true
        foreach ($property in $binaries.Binaries.PSObject.Properties) { if ($property.Value -ne (Get-FileHash -LiteralPath (Join-Path $pkg ('Bin\' + $property.Name.Replace('/', '\'))) -Algorithm SHA256).Hash) { $hashOk = $false } }
        Assert $hashOk 'SelfX.Binaries.json has the hashes of the signed programs'
        Assert ($codeList.Files.'SelfXService.exe' -eq (Get-FileHash -LiteralPath (Join-Path $pkg 'Bin\SelfXService.exe') -Algorithm SHA256).Hash -and $codeList.Files.'Uninstall.ps1' -eq (Get-FileHash -LiteralPath (Join-Path $pkg 'Uninstall.ps1') -Algorithm SHA256).Hash) 'SelfX.Code.json lists the signed files'
        Assert ($codeList.Files.'SelfXService.exe' -ne (Get-Content -LiteralPath (Join-Path $payload 'App\SelfX.Code.json') -Raw | ConvertFrom-Json).Files.'SelfXService.exe') 'SelfX.Code.json differs from the payload (new hashes)'
        $orderDetection = Get-Content -LiteralPath (Join-Path $order $orderResult.DetectionFile) -Raw
        Assert ($orderDetection -match 'ExpectedCodeHash = ''[0-9A-F]{64}''' -and ($orderDetection -split '# SIG # Begin signature block').Count -eq 2) 'the detection script has one signature block and the digests of the finished package'
        Assert ($orderDetection -match ("ExpectedCodeHash = '" + (Get-SelfXListDigest -Stage $pkg -ListName 'SelfX.Code.json') + "'")) 'the digest in the detection script is the one of the final SelfX.Code.json'
        $publisherCall = @($script:RuleCalls | Where-Object { $_.Script -eq 'New-SelfXAppLockerRules.ps1' })
        Assert ($publisherCall.Count -eq 1 -and $publisherCall[0].Arguments[$publisherCall[0].Arguments.IndexOf('-Mode') + 1] -eq 'Publisher' -and $publisherCall[0].Arguments[$publisherCall[0].Arguments.IndexOf('-PathList') + 1] -match 'Install\.ps1') 'AppLocker: mode Publisher with a program, a library and a script'
        Assert ($publisherCall[0].Arguments[$publisherCall[0].Arguments.IndexOf('-RuleNamePrefix') + 1] -eq 'SelfX') 'AppLocker: rule name without a version'
        $orderGuide = Get-Content -LiteralPath (Join-Path $order 'SelfX-Intune-Guide.en.txt') -Raw
        Assert ($orderGuide -match "Install\.ps1 -TrustedSigner $($stubCertificate.Thumbprint)") 'the guide has the install command with the thumbprint'
        Assert ((Get-Content -LiteralPath (Join-Path $order $orderResult.AnswersFile) -Raw) -notmatch $stubCertificate.Thumbprint) 'the answer file does not name the certificate'
        # Monitoring in the mode Signature: the detection script of Intune Remediations in the output folder is signed too.
        $script:SignedFiles.Clear()
        $monSignedOut = Join-Path $work 'result\monitoring-signed'
        $null = Invoke-SelfXPackageBuild -Answers $withMonitoring -PayloadFolder $payload -OutputFolder $monSignedOut -ToolPath $dummyTool -Certificate $stubCertificate -NoTimestamp
        Assert (@($script:SignedFiles | Where-Object { (Split-Path -Leaf $_) -eq 'Detect-SelfXHealth.ps1' -and -not $_.Contains('\package\') }).Count -eq 1 -and (Get-Content -LiteralPath (Join-Path $monSignedOut 'Detect-SelfXHealth.ps1') -Raw).Contains('# SIG # Begin signature block')) 'signature mode: the detection script of Intune Remediations is signed'
        Assert (@($script:SignedFiles | Where-Object { (Split-Path -Leaf $_) -eq 'SelfX-Inventory-DCR.json' }).Count -eq 0) 'signature mode: the sample data collection rule is not signed (data file)'
        # Aborts in the signing steps leave nothing.
        $abortOut = Join-Path $work 'result\abort-sign'
        function New-SelfXSignedCatalog { param([string]$Path, [string]$CatalogFilePath, $Certificate, [string]$TimestampServer) throw 'catalog failed (test)' }
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -NoTimestamp } 'a failing catalog stops the run'
        Assert (-not (Test-Path -LiteralPath $abortOut) -and @(Get-ChildItem -LiteralPath (Join-Path $work 'result') -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'abort while signing: no output and no work folder'
        Assert ((Get-TreeDigest -Folder $payload) -eq $payloadBefore) 'the payload is still unchanged after the signing runs'
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer 'ftp://timestamp.example' } 'a time stamp server that is no http or https address is refused'
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer ('https://timestamp.example/' + ('a' * 280)) } 'a time stamp address of more than 300 characters is refused'
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer 'https://u:p@timestamp.example/' } 'a time stamp address with user information is refused'
        # Without a time stamp service the signature needs the explicit confirmation -NoTimestamp.
        $script:SignedFiles.Clear()
        $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate } catch { $thrown = $_.Exception.Message }
        Assert ($thrown -match 'No time stamp server' -and $thrown -match '-NoTimestamp' -and $script:SignedFiles.Count -eq 0) "signing without a time stamp service and without -NoTimestamp stops before anything is signed ($thrown)"
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer 'https://timestamp.example/ts' -NoTimestamp } '-NoTimestamp together with a time stamp server is refused'
        Assert-Throws { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -NoTimestamp } '-NoTimestamp without a certificate is refused'
        # A time stamp service that gives no time stamp stops the run at the test signature: nothing of the package is signed, no output.
        $script:StampFails = $true
        $script:SignedFiles.Clear()
        $thrown = $null; try { Invoke-SelfXPackageBuild -Answers $buildAnswers -PayloadFolder $payload -OutputFolder $abortOut -ToolPath $dummyTool -Certificate $stubCertificate -TimestampServer 'https://timestamp.example/ts' } catch { $thrown = $_.Exception.Message }
        $script:StampFails = $false
        Assert ($thrown -match 'gave no time stamp' -and $thrown -match 'timestamp\.example' -and $thrown -notmatch 'not reachable \(test\)') "an unreachable time stamp service stops with a plain text ($thrown)"
        Assert ($script:SignedFiles.Count -eq 0 -and -not (Test-Path -LiteralPath $abortOut) -and @(Get-ChildItem -LiteralPath (Join-Path $work 'result') -Force | Where-Object { $_.Name -like '.selfx-*' }).Count -eq 0) 'unreachable time stamp service: nothing signed, no output, no work folder'
    }
    finally {
        if ($null -ne $stubCertificate) { Remove-SelfXTestCertificate -Thumbprint $stubCertificate.Thumbprint }
    }

    # ---------------------------------------------------------- module path of PowerShell 7 (B7)
    Write-Host 'Module path of PowerShell 7'
    $windowsPowerShellExe = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
    function ConvertTo-EncodedCommand { param([string]$Script) return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Script)) }

    # Invoke-SelfXWindowsPowerShell: the child starts without PSModulePath, this process keeps its own value.
    $savedModulePath = $env:PSModulePath
    $machineModulePathBefore = [Environment]::GetEnvironmentVariable('PSModulePath', 'Machine')
    $userModulePathBefore = [Environment]::GetEnvironmentVariable('PSModulePath', 'User')
    try {
        $env:PSModulePath = 'C:\SelfXMarker\Modules;' + $savedModulePath
        $encoded = ConvertTo-EncodedCommand "if (`$env:PSModulePath -like '*SelfXMarker*') { 'marker' } else { 'clean' }; exit 7"
        $child = Invoke-SelfXWindowsPowerShell -Path $windowsPowerShellExe -Arguments @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
        Assert ($child.ExitCode -eq 7) 'the child process: the exit code is returned'
        Assert ((@($child.Output) -join ' ').Trim() -eq 'clean') 'the child process does not get the PSModulePath of this process'
        Assert ($env:PSModulePath -eq ('C:\SelfXMarker\Modules;' + $savedModulePath)) 'the PSModulePath of this process is back after the child ended'
        Assert-Throws { Invoke-SelfXWindowsPowerShell -Path (Join-Path $work 'missing-powershell.exe') -Arguments @('-NoProfile') } 'a program that does not exist throws'
        Assert ($env:PSModulePath -eq ('C:\SelfXMarker\Modules;' + $savedModulePath)) 'the PSModulePath of this process is back after an error'
    }
    finally { $env:PSModulePath = $savedModulePath }
    Assert ([Environment]::GetEnvironmentVariable('PSModulePath', 'Machine') -eq $machineModulePathBefore -and [Environment]::GetEnvironmentVariable('PSModulePath', 'User') -eq $userModulePathBefore) 'the machine and user value of PSModulePath are not changed'

    # Get-WizardForeignCoreModule: which core modules does this Windows PowerShell take from outside its own folder.
    $shellHome = 'C:\Windows\System32\WindowsPowerShell\v1.0'
    $ownModule = { param($Name) [pscustomobject]@{ Name = $Name; ModuleBase = "$shellHome\Modules\$Name\" } }
    $sevenModule = { param($Name) [pscustomobject]@{ Name = $Name; ModuleBase = "C:\Program Files\PowerShell\7\Modules\$Name" } }
    $foundCommand = { param($Name) [pscustomobject]@{ Name = $Name } }
    Assert (@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $ownModule -FindCommand $foundCommand).Count -eq 0) 'core modules: all from the folder of Windows PowerShell, nothing reported'
    Assert (@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome ($shellHome + '\') -FindModule $ownModule -FindCommand $foundCommand).Count -eq 0) 'core modules: a trailing backslash of the home folder does not matter'
    Assert (@(Get-WizardForeignCoreModule -Edition 'Core' -ShellHome 'C:\Program Files\PowerShell\7' -FindModule $sevenModule -FindCommand $foundCommand).Count -eq 0) 'core modules: PowerShell 7 itself is not checked'
    $foreign = @(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $sevenModule -FindCommand $foundCommand)
    Assert ($foreign.Count -eq 3 -and $foreign -contains 'Microsoft.PowerShell.Utility' -and $foreign -contains 'Microsoft.PowerShell.Security') 'core modules: modules of PowerShell 7 are reported by name'
    $onlyUtility = { param($Name) if ($Name -eq 'Microsoft.PowerShell.Utility') { & $sevenModule $Name } else { & $ownModule $Name } }
    Assert ((@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $onlyUtility -FindCommand $foundCommand) -join ',') -eq 'Microsoft.PowerShell.Utility') 'core modules: only the module that comes from PowerShell 7 is reported'
    $lookAlike = { param($Name) [pscustomobject]@{ Name = $Name; ModuleBase = "$shellHome`Evil\Modules\$Name" } }
    Assert (@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $lookAlike -FindCommand $foundCommand).Count -eq 3) 'core modules: a folder that only starts with the same letters is foreign'
    $noModule = { param($Name) $null }
    Assert (@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $noModule -FindCommand $foundCommand).Count -eq 3) 'core modules: a module that is not found is reported'
    $noFileHash = { param($Name) if ($Name -eq 'Get-FileHash') { $null } else { [pscustomobject]@{ Name = $Name } } }
    Assert ((@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $ownModule -FindCommand $noFileHash) -join ',') -eq 'Microsoft.PowerShell.Utility') 'core modules: Get-FileHash that cannot be found reports Microsoft.PowerShell.Utility (the report of B7)'
    $thrower = { param($Name) throw 'lookup failed' }
    Assert (@(Get-WizardForeignCoreModule -Edition 'Desktop' -ShellHome $shellHome -FindModule $thrower -FindCommand $foundCommand).Count -eq 3) 'core modules: a failing lookup is a finding, not a crash'

    # Assert-WizardCoreModules: a plain message with the module names, without a path, in both languages.
    foreach ($culture in @('en', 'de')) {
        Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
        $message = $null
        try { Assert-WizardCoreModules -Edition 'Desktop' -ShellHome $shellHome -FindModule $sevenModule -FindCommand $foundCommand } catch { $message = $_.Exception.Message }
        Assert ($message -and $message -match 'Microsoft\.PowerShell\.Utility' -and $message -match 'PowerShell 7' -and $message -match 'Start-SelfXPackageWizard\.cmd') "message $culture : names the modules, the cause and the way out"
        Assert ($message -and $message -notmatch '\[modules\.' -and $message -notmatch '\\Modules' -and $message -notmatch 'C:\\') "message $culture : no text Id left over and no path"
        $noMessage = $null
        try { Assert-WizardCoreModules -Edition 'Desktop' -ShellHome $shellHome -FindModule $ownModule -FindCommand $foundCommand } catch { $noMessage = $_.Exception.Message }
        Assert ($null -eq $noMessage) "check $culture : nothing thrown when the modules are the own ones"
    }
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'

    # The same check in a real Windows PowerShell 5.1 whose PSModulePath comes from a PowerShell 7 session: the wizard stops with the message.
    function Invoke-FivePointOne {
        param([AllowNull()][string]$ModulePath, [string]$Script)
        $info = New-Object System.Diagnostics.ProcessStartInfo
        $info.FileName = $windowsPowerShellExe
        $info.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + (ConvertTo-EncodedCommand $Script)
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.EnvironmentVariables.Remove('PSModulePath')
        if (-not [string]::IsNullOrEmpty($ModulePath)) { $info.EnvironmentVariables['PSModulePath'] = $ModulePath }
        $process = [System.Diagnostics.Process]::Start($info)
        $text = $process.StandardOutput.ReadToEnd(); $null = $process.StandardError.ReadToEnd()
        if (-not $process.WaitForExit(120000)) { $process.Kill(); throw 'Windows PowerShell did not end within 120 seconds.' }
        return $text
    }
    $fakeSeven = Join-Path $work 'PowerShell7Modules'
    foreach ($coreName in @('Microsoft.PowerShell.Utility', 'Microsoft.PowerShell.Management', 'Microsoft.PowerShell.Security')) {
        $fakeModule = Join-Path $fakeSeven $coreName
        New-Item -ItemType Directory -Path $fakeModule -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $fakeModule "$coreName.psd1"), "@{ ModuleVersion = '7.0.0.0'; PowerShellVersion = '7.0'; CompatiblePSEditions = @('Core'); GUID = '$([guid]::NewGuid())'; RootModule = '$coreName.psm1' }", (New-Object System.Text.UTF8Encoding($false)))
        [IO.File]::WriteAllText((Join-Path $fakeModule "$coreName.psm1"), '# PowerShell 7 only', (New-Object System.Text.UTF8Encoding($false)))
    }
    $defaultModulePath = @((Join-Path $HOME 'Documents\WindowsPowerShell\Modules'), (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules'), (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\Modules')) -join ';'
    $checkScript = "`$ErrorActionPreference = 'Stop'; . '$($WizardFolder.Replace("'", "''"))\SelfXWizard.ps1'; Initialize-WizardTexts -Folder '$($WizardFolder.Replace("'", "''"))' -Culture 'en'; try { Assert-WizardCoreModules; 'OK' } catch { 'MESSAGE ' + `$_.Exception.Message }"
    $polluted = (Invoke-FivePointOne -ModulePath ($fakeSeven + ';' + $defaultModulePath) -Script $checkScript).Trim()
    Assert ($polluted -like 'MESSAGE *' -and $polluted -match 'Microsoft\.PowerShell\.Utility') 'Windows PowerShell 5.1 with the module path of PowerShell 7: the wizard stops with the message'
    $clean = (Invoke-FivePointOne -ModulePath $defaultModulePath -Script $checkScript).Trim()
    Assert ($clean -eq 'OK') 'Windows PowerShell 5.1 with its own module path: the check passes'
    $unset = (Invoke-FivePointOne -ModulePath $null -Script $checkScript).Trim()
    Assert ($unset -eq 'OK') 'Windows PowerShell 5.1 without a PSModulePath: the check passes'
    # The entry points call the check before they do any work.
    $consoleText = [IO.File]::ReadAllText((Join-Path $ScriptFolder 'New-SelfXPackage.ps1'))
    $windowText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1'))
    Assert ($consoleText -match '(?m)^\s+Initialize-WizardTexts -Folder \$WizardFolder -Culture \$Language\r?\n(\s*#[^\n]*\n)*\s+Assert-WizardCoreModules\r?$') 'the console wizard calls Assert-WizardCoreModules right after the texts are loaded'
    Assert ($windowText -match '(?s)function Show-SelfXWizardGui.*?Assert-WizardCoreModules.*?New-WizardGuiWindow') 'the window calls Assert-WizardCoreModules before it builds the window'
    # Every start of Windows PowerShell from the tools goes through Invoke-SelfXWindowsPowerShell.
    foreach ($name in @('Wizard\SelfXWizard.ps1', 'Build-SelfXBinaries.ps1', 'Measure-SelfXRevocationDelay.ps1')) {
        $toolText = [IO.File]::ReadAllText((Join-Path $ScriptFolder $name))
        Assert ($toolText -match 'Invoke-SelfXWindowsPowerShell' -and $toolText -notmatch '&\s+\$(windowsPowerShell|powershellExe)\b') "$name starts Windows PowerShell only through Invoke-SelfXWindowsPowerShell"
    }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- B-7: texts of choices, summary, error texts, documentation
Write-Host 'Choice texts, summary, error texts and documentation (B-7)'
$choiceSets = [ordered]@{
    TargetGroup = @('Local', 'Internet', 'Microsoft', 'Company')
    TargetKind  = @('None', 'Vpn', 'Intranet')
    PackageKind = @('Full', 'FullSeparateConfig', 'ConfigOnly')
}
foreach ($culture in 'de', 'en') {
    Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
    $missing = @(foreach ($id in $choiceSets.Keys) { foreach ($value in $choiceSets[$id]) { if (-not (Test-WizardTextExists "$id.choice.$value")) { "$id.choice.$value" } } })
    Assert ($missing.Count -eq 0) "$culture`: every value of the network target groups and kinds and of the package kind has a text ($($missing -join ', '))"
}
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
$expectedDe = [ordered]@{
    'TargetGroup.choice.Local' = 'Lokal'; 'TargetGroup.choice.Internet' = 'Internet'; 'TargetGroup.choice.Microsoft' = 'Microsoft'; 'TargetGroup.choice.Company' = 'Firma'
    'TargetKind.choice.None' = 'Keine'; 'TargetKind.choice.Vpn' = 'VPN'; 'TargetKind.choice.Intranet' = 'Intranet'
    'PackageKind.choice.Full' = 'Vollständig'; 'PackageKind.choice.FullSeparateConfig' = 'Vollständig, Konfiguration getrennt'; 'PackageKind.choice.ConfigOnly' = 'Nur Konfiguration'
}
foreach ($id in $expectedDe.Keys) { Assert ((Get-WText $id) -ceq $expectedDe[$id]) "de: $id shows '$($expectedDe[$id])'" }
$targetQuestions = @(foreach ($group in @(Get-WizardTargetQuestions)) { foreach ($item in $group) { $item } })
foreach ($id in 'TargetGroup', 'TargetKind') {
    $question = @($targetQuestions | Where-Object { $_.Id -eq $id })[0]
    Assert ($question.ChoiceTexts -eq $true) "the question $id shows the texts of the choices (the stored values stay English)"
}
$guiSource = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizardGui.ps1'))
Assert ($guiSource -match 'Id = ''PackageKind''; Kind = ''choice''; Choices = @\(''Full'', ''FullSeparateConfig'', ''ConfigOnly''\); ChoiceTexts = \$true') 'the window shows texts for the package kind'
# The stored values do not change: an answer file with the English values loads, the German text is no value.
$networkAnswers = Test-WizardAnswerSet -Answers @{ OrgName = 'Contoso'; NetworkEnabled = $true; NetworkTargets = @(@{ Label = 'Gateway'; Host = 'vpn.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' }) }
Assert (@($networkAnswers.NetworkTargets)[0].Group -ceq 'Company' -and @($networkAnswers.NetworkTargets)[0].Kind -ceq 'Vpn') 'an answer file with the English values still loads (Company, Vpn)'
$germanGroup = $null; try { $null = Test-WizardAnswerSet -Answers @{ OrgName = 'Contoso'; NetworkEnabled = $true; NetworkTargets = @(@{ Label = 'Gateway'; Host = 'vpn.contoso.example'; Port = 443; Group = 'Firma'; Kind = '' }) } } catch { $germanGroup = $_.Exception.Message }
Assert ($null -ne $germanGroup) 'the German text of a group is no stored value'

# B5 / B-7 review: the explanations name the text of a choice like the list does. Where a value is typed (console, answer file) and differs
# from the text, the value stands in brackets behind the text ("Firma (Company)"). The package kind is chosen in the window only: no value at all.
$choiceIds = @([regex]::Matches([IO.File]::ReadAllText((Join-Path $WizardFolder 'Wizard.en.xml')), 'Id="([A-Za-z]+)\.choice\.([A-Za-z]+)"') | ForEach-Object { , @($_.Groups[1].Value, $_.Groups[2].Value) })
Assert ($choiceIds.Count -ge 14) "the choice texts are found in Wizard.en.xml ($($choiceIds.Count))"
$explained = 0
foreach ($culture in 'de', 'en') {
    Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
    foreach ($pair in $choiceIds) {
        $questionId = $pair[0]; $value = $pair[1]
        $shown = Get-WText "$questionId.choice.$value"
        # The text starts with the value (OU, Pink ...) or is the value: nothing to tell apart.
        if ($shown -ceq $value -or $shown.StartsWith("$value ")) { continue }
        foreach ($id in @($script:WizardTexts.Keys | Where-Object { $_ -ceq "$questionId.rec" -or $_ -clike "$questionId.help.*" } | Sort-Object)) {
            $text = Get-WText $id
            # GroupTag is also the name of a value on the device ("the value GroupTag"), not the choice.
            $text = $text -creplace '(Wert|value) GroupTag', '$1 -'
            if ($questionId -eq 'PackageKind') {
                Assert ($text -cnotmatch "\b$value\b") "$culture`: $id names the text of the choice, not the value $value"
            }
            else {
                $rest = $text.Replace("$shown ($value)", '')
                Assert ($rest -cnotmatch "(?<![A-Za-z])$value(?![A-Za-z])") "$culture`: $id names the value $value only as '$shown ($value)'"
            }
            $explained++
        }
    }
}
Assert ($explained -ge 30) "the explanations of the questions with choice texts were checked ($explained)"
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
foreach ($id in 'UiAccent.help.for', 'UiAccent.help.example', 'AccentColor.help.where') { Assert ((Get-WText $id) -notmatch '\bBlue\b') "de: $id has no 'Blue' (the list shows Blau)" }
Assert ((Get-WText 'UiAccent.help.for') -match 'Pink oder Blau') 'de: the help of UiAccent names Pink oder Blau'
Assert ((Get-WText 'TargetGroup.help.empty') -match '^Standard ist Firma \(Company\)\.' -and (Get-WText 'TargetKind.help.empty') -match '^Standard ist VPN \(Vpn\)\.' -and (Get-WText 'PackageKind.help.empty') -ceq 'Standard ist Vollständig.') 'de: the defaults are named by their text (value in brackets where it is typed)'
Assert ((Get-WText 'err.target.kindgroup') -ceq 'Art: nur für die Gruppe Firma (Company)') 'de: the kind error names the group by text and value'

# F5: both questions of the network drives are off by default; the check belongs to the measurement, the paths do not.
$driveQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'NetworkDrives' })[0]
$pathQuestion = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'NetworkDrivePaths' })[0]
Assert ($driveQuestion.Default -eq $false -and $pathQuestion.Default -eq $false) 'F5: both questions have the default no'
Assert (-not (& $driveQuestion.When @{ NetworkEnabled = $false }) -and (& $driveQuestion.When @{ NetworkEnabled = $true }) -and $null -eq $pathQuestion.When) 'F5: NetworkDrives only with the measurement, NetworkDrivePaths always'
foreach ($driveCulture in 'de', 'en') { $driveTexts = Read-WizardTextFile -Path (Join-Path $WizardFolder "Wizard.$driveCulture.xml"); Assert ("$($driveTexts['NetworkDrives.rec'])" -match 'TCP 445' -and "$($driveTexts['NetworkDrives.help.where'])" -match 'TCP 445') "${driveCulture}: the texts of NetworkDrives name the firewall port TCP 445" }
# B10: the recommendation fits the default of NetworkHostNames (yes).
$hostNames = @((Get-WizardQuestions) | Where-Object { $_.Id -eq 'NetworkHostNames' })[0]
Assert ($hostNames.Default -eq $true) 'NetworkHostNames: the default is yes'
Assert ((Get-WText 'NetworkHostNames.rec') -match '^Ja ist der Standard') 'de: the recommendation of NetworkHostNames starts with the default Ja'
Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
Assert ((Get-WText 'NetworkHostNames.rec') -match '^Yes is the default') 'en: the recommendation of NetworkHostNames starts with the default yes'

# B8: the summary shows Ja/Nein, the texts of the choices and German lines.
$summaryAnswers = @{
    OrgName = 'Contoso'; NetworkEnabled = $true; NetworkHostNames = $false; UiAccent = 'Blue'
    NetworkTargets = @([pscustomobject]@{ Label = 'Gateway'; Host = 'vpn.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' })
    Assignments = @([pscustomobject]@{ Kind = 'GroupTag'; Value = 'Berlin'; Category = ''; Mail = 'it@contoso.example'; Cc = ''; Phone = ''; Hours = '' })
}
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
$summary = @(Get-WizardSummary -A $summaryAnswers)
Assert (@($summary | Where-Object { $_ -match '^\s+Netzwerkmessung \(NetworkEnabled\)\s+Ja$' }).Count -eq 1 -and @($summary | Where-Object { $_ -match '^\s+Hostnamen anzeigen \(NetworkHostNames\)\s+Nein$' }).Count -eq 1) 'de summary: yes and no are Ja and Nein'
Assert (@($summary | Where-Object { $_ -match '\s(j|n)$' }).Count -eq 0) 'de summary: no line ends with the letter j or n'
Assert (@($summary | Where-Object { $_ -match '^  Name der Organisation \(OrgName\)\s+Contoso$' }).Count -eq 1) 'B8 (de): the label comes first, the name of the answer in brackets, then the value'
$ends = @($summary | Where-Object { $_ -match '^  \S.* \((OrgName|NetworkEnabled|NetworkHostNames|UiAccent)\)' } | ForEach-Object { $_.IndexOf(')') + 1 + ($_.Substring($_.IndexOf(')') + 1).Length - $_.Substring($_.IndexOf(')') + 1).TrimStart().Length) })
Assert (@($ends | Sort-Object -Unique).Count -eq 1) 'B8: the values start in the same column'
$labels = @($summary | Where-Object { $_ -match '^  \S.* \(\w+\)\s' } | ForEach-Object { ($_ -replace '^  (.*?) \(\w+\)\s.*$', '$1') })
Assert ($labels.Count -ge 4 -and (($labels -join '|') -ceq ((@($labels | Sort-Object)) -join '|'))) "de summary: the lines are sorted by the label ($($labels -join ' | '))"
Assert (@($summary | Where-Object { $_ -match '^\s+Farbvariante \(UiAccent\)\s+Blau$' }).Count -eq 1) 'de summary: the color variant shows Blau'
Assert (@($summary | Where-Object { $_ -ceq '  Netzwerkziel Gateway: vpn.contoso.example:443; Gruppe Firma (VPN)' }).Count -eq 1) "de summary: the network target line is German ($($summary -join ' | '))"
Assert (@($summary | Where-Object { $_ -match 'Network target|group Company' }).Count -eq 0) 'de summary: no English network target line'
Assert (@($summary | Where-Object { $_ -match 'Group Tag\s+Berlin' }).Count -eq 1 -and @($summary | Where-Object { $_ -match '\bGroupTag\b' }).Count -eq 0) 'de summary: the table shows Group Tag, not GroupTag'
Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
$summary = @(Get-WizardSummary -A $summaryAnswers)
Assert (@($summary | Where-Object { $_ -match '^\s+Network measurement \(NetworkEnabled\)\s+yes$' }).Count -eq 1 -and @($summary | Where-Object { $_ -match '^\s+Show host names \(NetworkHostNames\)\s+no$' }).Count -eq 1) 'en summary: yes and no'
Assert (@($summary | Where-Object { $_ -ceq '  Network target Gateway: vpn.contoso.example:443; group Company (VPN)' }).Count -eq 1) 'en summary: the network target line'
# The prompt keeps the short letters.
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
Assert ((Format-WizardValue $true) -eq 'j' -and (Format-WizardValue $false) -eq 'n' -and (Format-WizardValue $true -Long) -eq 'Ja') 'de: the prompt shows j/n, the summary Ja/Nein'

# B12: errors of an answer file in the language of the wizard (and English unchanged).
$answerError = {
    param($Answers)
    try { $null = Test-WizardAnswerSet -Answers $Answers } catch { return "$($_.Exception.Message)" }
    return ''
}
$badTarget = @{ OrgName = 'Contoso'; NetworkEnabled = $true; NetworkTargets = @(@{ Label = 'Gateway'; Host = 'https://vpn.contoso.example'; Port = 443; Group = 'Company'; Kind = '' }) }
$cases = @(
    @{ Name = 'a wrong yes/no answer'; Answers = @{ OrgName = 'Contoso'; NetworkEnabled = 'vielleicht' }
       De = "Die Antwort 'NetworkEnabled' ist nicht gültig: Ja oder Nein"; En = "Answer 'NetworkEnabled' is not valid: yes or no" },
    @{ Name = 'a wrong choice'; Answers = @{ OrgName = 'Contoso'; UiAccent = 'Gruen' }
       De = "Die Antwort 'UiAccent' ist nicht gültig: einer von: Pink, Blue"; En = "Answer 'UiAccent' is not valid: one of: Pink, Blue" },
    @{ Name = 'a missing required answer'; Answers = @{ ToolName = 'SelfX' }
       De = "Die Antwort 'OrgName' ist nötig."; En = "Answer 'OrgName' is required." },
    @{ Name = 'an unknown answer'; Answers = @{ OrgName = 'Contoso'; Bogus = 1 }
       De = "Unbekannte Antwort 'Bogus'. Die Antworten enthalten kein Passwort und keinen Schlüssel."; En = "Unknown answer 'Bogus'. The answers contain no password and no key." },
    @{ Name = 'a wrong network target'; Answers = $badTarget
       De = "Antwort 'NetworkTargets', Eintrag 1 ist nicht gültig: Host: ein DNS-Name oder eine IPv4-Adresse, ohne https:// und ohne Port"; En = "Answer 'NetworkTargets' entry 1 is not valid: host: a DNS name or an IPv4 address, without https:// and without a port" },
    @{ Name = 'a network target without the measurement'; Answers = @{ OrgName = 'Contoso'; NetworkTargets = @(@{ Label = 'Gateway'; Host = 'vpn.contoso.example'; Port = 443; Group = 'Company'; Kind = '' }) }
       De = "Die Antwort 'NetworkTargets' braucht 'NetworkEnabled' = true."; En = "Answer 'NetworkTargets' needs 'NetworkEnabled' = true." },
    @{ Name = 'an assignment with a wrong mail'; Answers = @{ OrgName = 'Contoso'; TicketEnabled = $true; TicketMail = 'support@contoso.example'; MultiOrg = $true; Assignments = @(@{ Kind = 'GroupTag'; Value = 'Berlin'; Mail = 'kein-mail' }) }
       De = "Antwort 'Assignments', Eintrag 1: Die Antwort 'AssignmentMail' ist nicht gültig: eine einfache E-Mail-Adresse"; En = "Answer 'Assignments' entry 1: Answer 'AssignmentMail' is not valid: one plain e-mail address" },
    @{ Name = 'the same assignment twice'; Answers = @{ OrgName = 'Contoso'; TicketEnabled = $true; TicketMail = 'support@contoso.example'; MultiOrg = $true; Assignments = @(@{ Kind = 'GroupTag'; Value = 'Berlin'; Mail = 'a@contoso.example' }, @{ Kind = 'GroupTag'; Value = 'Berlin'; Mail = 'b@contoso.example' }) }
       De = 'Zuordnung 2 ist dieselbe wie Zuordnung 1 (Art, Wert und Kategorie).'; En = 'Assignment 2 is the same as assignment 1 (kind, value and category).' },
    @{ Name = 'two group tags with the same script name'; Answers = @{ OrgName = 'Contoso'; TicketEnabled = $true; TicketMail = 'support@contoso.example'; MultiOrg = $true; Assignments = @(@{ Kind = 'GroupTag'; Value = 'Kiosk 1'; Mail = 'a@contoso.example' }, @{ Kind = 'GroupTag'; Value = 'Kiosk_1'; Mail = 'b@contoso.example' }) }
       De = 'Zuordnung 2: Der Group Tag ergibt denselben Skriptnamen wie Zuordnung 1. Ändere einen der beiden Werte.'; En = 'Assignment 2: its group tag gives the same script name as assignment 1. Change one of them.' },
    @{ Name = 'two categories with the same script name'; Answers = @{ OrgName = 'Contoso'; TicketEnabled = $true; TicketMail = 'support@contoso.example'; MultiOrg = $true; Assignments = @(@{ Kind = 'GroupTag'; Value = 'Berlin'; Category = 'Kiosk 1'; Mail = 'a@contoso.example' }, @{ Kind = 'OU'; Value = 'OU=Berlin'; Category = 'Kiosk_1'; Mail = 'b@contoso.example' }) }
       De = 'Zuordnung 2: Die Kategorie ergibt denselben Skriptnamen wie Zuordnung 1. Ändere einen der beiden Werte.'; En = 'Assignment 2: its category gives the same script name as assignment 1. Change one of them.' },
    @{ Name = 'too many network targets'; Answers = @{ OrgName = 'Contoso'; NetworkEnabled = $true; NetworkTargets = @(1..9 | ForEach-Object { @{ Label = "T$_"; Host = "h$_.contoso.example"; Port = 443; Group = 'Company'; Kind = 'Vpn' } }) }
       De = 'Höchstens 12 Netzwerkziele sind insgesamt möglich: 8 eigene Ziele plus die mitgelieferten Microsoft-Ziele.'; En = 'At most 12 network targets are possible in total: 8 own targets plus the delivered Microsoft targets.' },
    @{ Name = 'a network target label twice'; Answers = @{ OrgName = 'Contoso'; NetworkEnabled = $true; NetworkTargets = @(@{ Label = 'Gateway'; Host = 'a.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' }, @{ Label = 'gateway'; Host = 'b.contoso.example'; Port = 443; Group = 'Company'; Kind = 'Vpn' }) }
       De = "Die Bezeichnung 'gateway' wird zweimal verwendet."; En = "The label 'gateway' is used twice." }
)
foreach ($case in $cases) {
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
    $messageDe = & $answerError $case.Answers
    Assert ($messageDe -ceq $case.De) "de: $($case.Name) - $messageDe"
    Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
    $messageEn = & $answerError $case.Answers
    Assert ($messageEn -ceq $case.En) "en: $($case.Name) - $messageEn"
}
# Nothing initialized (a script that loads only the functions): English, never a bare text id.
$script:WizardTexts = @{}
$noTexts = & $answerError @{ OrgName = 'Contoso'; NetworkEnabled = 'vielleicht' }
Assert ($noTexts -ceq "Answer 'NetworkEnabled' is not valid: yes or no") "without initialized texts the messages are English ($noTexts)"
Initialize-WizardTexts -Folder $WizardFolder -Culture 'en'
# Every text id of the error messages exists in both language files.
$scriptText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizard.ps1'))
$errorIds = @([regex]::Matches($scriptText, "Get-WText '(err\.[A-Za-z0-9.]+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
foreach ($culture in 'de', 'en') {
    $xmlText = [IO.File]::ReadAllText((Join-Path $WizardFolder "Wizard.$culture.xml"))
    $absent = @($errorIds | Where-Object { $xmlText -notmatch ('Id="' + [regex]::Escape($_) + '"') })
    Assert ($errorIds.Count -ge 45 -and $absent.Count -eq 0) "Wizard.$culture.xml has the $($errorIds.Count) error texts of the script ($($absent -join ', '))"
}
$packageScriptText = [IO.File]::ReadAllText((Join-Path $ScriptFolder 'New-SelfXPackage.ps1'))
foreach ($source in @(@{ Name = 'SelfXWizard.ps1'; Text = $scriptText }, @{ Name = 'New-SelfXPackage.ps1'; Text = $packageScriptText })) {
    $englishThrow = @([regex]::Matches($source.Text, "throw \(?['""](Answer|Unknown answer|yes or no|one of|a whole number|At most \$|Assignment \$|The label|The answer file)") | ForEach-Object { $_.Value })
    Assert ($englishThrow.Count -eq 0) "$($source.Name) has no English error text of an answer in a throw ($($englishThrow -join ' | '))"
}
Assert ($packageScriptText -notmatch "throw ['""]Answer file not found" -and $packageScriptText -notmatch "throw ['""]Unknown answer") 'New-SelfXPackage.ps1 takes the messages about the answer file from the language files'

# An answer file of an earlier wizard (support units): the message is plain, in the language of the wizard.
foreach ($culture in 'de', 'en') {
    Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
    $retiredMessage = ''; try { Assert-WizardNoRetiredAnswers -Source @{ OrgName = 'Contoso'; Units = @() } } catch { $retiredMessage = "$($_.Exception.Message)" }
    $retiredStart = $(if ($culture -eq 'de') { 'Die Antwortdatei enthält die Support-Einheiten eines früheren Assistenten (Units).' } else { 'The answer file uses the support units of an earlier wizard (Units).' })
    Assert ($retiredMessage.StartsWith($retiredStart) -and $retiredMessage.Contains("'Assignments'")) "$culture`: an answer file with support units is refused in the language of the wizard ($retiredMessage)"
}

# B13: the buttons that copy the output folder have three different names.
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'
$guide = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'Windows11'; Assignments = @([pscustomobject]@{ Kind = 'GroupTag'; Value = 'T'; Category = ''; Mail = 'u@contoso.example' }) } -Version '3.1.0' -PackageFile 'p.intunewin' -DetectionFile 'd.ps1' -ScriptFiles @('Set-SelfXGroupTag-T.ps1') -RuleFiles @('SelfX-AppLocker.xml') -MonitoringFiles @('Detect-SelfXHealth.ps1') -OutputFolder 'C:\Out'
$copyNames = @(foreach ($step in $guide.Steps) { foreach ($copy in @($step.Copies)) { $(if ($null -ne $copy.PSObject.Properties['Arguments'] -and @($copy.Arguments).Count) { Get-WText $copy.Label @($copy.Arguments) } else { Get-WText $copy.Label }) } })
$folderCopies = @(foreach ($step in $guide.Steps) { foreach ($copy in @($step.Copies)) { if ("$($copy.Value)" -eq 'C:\Out') { $copy.Label } } })
Assert ($folderCopies.Count -eq 3 -and @($folderCopies | Sort-Object -Unique).Count -eq 3) "three buttons copy the output folder, each with its own text ($($folderCopies -join ', '))"
Assert (@($copyNames | Group-Object | Where-Object { $_.Count -gt 1 }).Count -eq 0) "no two copy buttons of the guide have the same name ($($copyNames -join ' | '))"

# R6b-R5: the guide of the full package and of the configuration package names the return codes in the step Program (guide.s2d).
foreach ($culture in 'de', 'en') {
    Initialize-WizardTexts -Folder $WizardFolder -Culture $culture
    $returnLine = Get-WText 'guide.s2d'
    Assert ($returnLine -match '1618' -and $returnLine -match '24') "$culture`: the line of the return codes names 1618 and the new offer within 24 hours"
    foreach ($kind in 'Full', 'ConfigOnly') {
        $kindGuide = Get-SelfXIntuneGuideSteps -Answers @{ OrgName = 'C'; TargetOS = 'Windows11'; Assignments = @() } -Version '3.1.0' -PackageFile 'p.intunewin' -DetectionFile 'd.ps1' -PackageKind $kind
        $programLines = @($kindGuide.Steps | Where-Object Id -eq 'program' | ForEach-Object { $_.Lines })
        Assert ($programLines -contains $returnLine) "$culture`: the guide of the package kind $kind names the return codes in the step Program"
    }
}
Initialize-WizardTexts -Folder $WizardFolder -Culture 'de'

# F4/F55: folders of the build machine are created private and deleted without following a link. Rights are set with icacls in a test folder
# only (this account owns it; no administrator rights needed).
Write-Host 'F4/F55 private folders and link-safe delete'
$privateRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-PrivateTree-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
[void][IO.Directory]::CreateDirectory($privateRoot)
try {
    $tree = Join-Path $privateRoot 'tree'
    Assert ((New-SelfXPrivateFolder -Path $tree) -eq $tree) 'F4: New-SelfXPrivateFolder returns the full path'
    Assert (Test-SelfXPrivateTree -Path $tree) 'F4: a new private folder passes Test-SelfXPrivateTree'
    Assert-Throws { New-SelfXPrivateFolder -Path $tree } 'F4: New-SelfXPrivateFolder refuses a path that exists'
    $security = Get-SelfXItemSecurity -Item (New-Object IO.DirectoryInfo $tree)
    Assert ($security.AreAccessRulesProtected) 'F4: the private folder does not inherit the rights of its parent'
    $sids = @($security.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)
    Assert (($sids -join ';') -eq ((@([Security.Principal.WindowsIdentity]::GetCurrent().User.Value, 'S-1-5-18', 'S-1-5-32-544') | Sort-Object -Unique) -join ';')) 'F4: only this account, SYSTEM and the administrators have rights on the private folder'
    [void][IO.Directory]::CreateDirectory((Join-Path $tree 'sub\deeper'))
    [IO.File]::WriteAllText((Join-Path $tree 'sub\deeper\file.txt'), 'x')
    [IO.File]::WriteAllText((Join-Path $tree 'readonly.txt'), 'x')
    (Get-Item -LiteralPath (Join-Path $tree 'readonly.txt')).IsReadOnly = $true
    Assert (Test-SelfXPrivateTree -Path $tree) 'F4: files and folders below a private folder inherit its rights'
    $null = & $icaclsExe (Join-Path $tree 'sub\deeper\file.txt') /grant '*S-1-5-32-545:(M)' 2>&1
    Assert (-not (Test-SelfXPrivateTree -Path $tree)) 'F4: a file below the tree that Users may change makes the tree not private'
    $null = & $icaclsExe (Join-Path $tree 'sub\deeper\file.txt') /remove:g '*S-1-5-32-545' 2>&1
    Assert (Test-SelfXPrivateTree -Path $tree) 'F4: the tree is private again without the Users rule'
    $outside = Join-Path $privateRoot 'outside'
    [void][IO.Directory]::CreateDirectory($outside)
    [IO.File]::WriteAllText((Join-Path $outside 'keep.txt'), 'keep')
    $null = New-Item -ItemType Junction -Path (Join-Path $tree 'sub\link') -Value $outside
    Assert (-not (Test-SelfXPrivateTree -Path $tree)) 'F4: a junction below the tree makes the tree not private'
    Assert (-not (Test-SelfXPrivateTree -Path (Join-Path $privateRoot 'missing'))) 'F4: a missing folder is not private'
    Remove-SelfXTreeNoLink -Path $tree
    Assert (-not (Test-Path -LiteralPath $tree)) 'F4: Remove-SelfXTreeNoLink deletes the tree with a read-only file'
    Assert ((Test-Path -LiteralPath (Join-Path $outside 'keep.txt')) -and [IO.File]::ReadAllText((Join-Path $outside 'keep.txt')) -eq 'keep') 'F4: the target of a junction below the tree stays'
    Remove-SelfXTreeNoLink -Path $tree
    Assert (-not (Test-Path -LiteralPath $tree)) 'F4: Remove-SelfXTreeNoLink of a missing folder does nothing'
    Assert-Throws { Remove-SelfXTreeNoLink -Path (Join-Path $outside 'keep.txt') } 'F4: Remove-SelfXTreeNoLink refuses a file'
    $rootLink = Join-Path $privateRoot 'rootlink'
    $null = New-Item -ItemType Junction -Path $rootLink -Value $outside
    Remove-SelfXTreeNoLink -Path $rootLink
    Assert ((-not (Test-Path -LiteralPath $rootLink)) -and (Test-Path -LiteralPath (Join-Path $outside 'keep.txt'))) 'F4: a junction as the folder itself is removed, its target stays'
    # Remove-WizardFolder: a folder that Users may change (an output folder made below C:\, as before 3.1.2) stays and a warning names it.
    $shared = Join-Path $privateRoot 'shared'
    [void][IO.Directory]::CreateDirectory((Join-Path $shared 'package'))
    $null = & $icaclsExe $shared /grant '*S-1-5-32-545:(OI)(CI)M' 2>&1
    $warnings = @()
    $removed = Remove-WizardFolder -Path $shared -Kind 'earlier output folder' -WarningVariable warnings -WarningAction SilentlyContinue
    Assert (($removed -eq $false) -and (Test-Path -LiteralPath (Join-Path $shared 'package'))) 'F55: Remove-WizardFolder leaves a folder that Users may change'
    Assert (@($warnings).Count -eq 1 -and "$($warnings[0])".Contains($shared)) 'F55: the warning names the folder that stays'
    $own = Join-Path $privateRoot 'own'
    $null = New-SelfXPrivateFolder -Path $own
    [IO.File]::WriteAllText((Join-Path $own 'a.txt'), 'a')
    Assert ((Remove-WizardFolder -Path $own -Kind 'work folder') -eq $true -and -not (Test-Path -LiteralPath $own)) 'F55: Remove-WizardFolder deletes a private folder'
    Assert-Throws { Remove-SelfXTreeNoLink -Path 'relative\folder' } 'F4: Remove-SelfXTreeNoLink refuses a path that is not below a drive root'
} finally {
    foreach ($link in @((Join-Path $privateRoot 'rootlink'), (Join-Path $privateRoot 'tree\sub\link'))) { if (Test-Path -LiteralPath $link) { [IO.Directory]::Delete($link) } }
    Remove-Item -LiteralPath $privateRoot -Recurse -Force -ErrorAction SilentlyContinue
}
$wizardText = [IO.File]::ReadAllText((Join-Path $WizardFolder 'SelfXWizard.ps1'))
Assert ($wizardText -notmatch '(?m)^(?![ \t]*#)[^\r\n#]*Remove-Item[^\r\n]*-Recurse') 'F4/F55: the wizard has no Remove-Item -Recurse (outside comments)'
Assert ($wizardText.IndexOf('$null = New-SelfXPrivateFolder -Path $work') -ge 0 -and $wizardText.IndexOf('$null = New-SelfXPrivateFolder -Path $work') -lt $wizardText.IndexOf('New-Item -ItemType Directory -Path $out, $tmp')) 'F55: the work folder is created private before out and tmp'

# B9: the documentation names the number of the ASR exclusions that the code has.
$asrCount = @($script:SelfXAsrExclusionFiles).Count
$asrWords = @{ en = @{ 4 = 'four'; 5 = 'five'; 6 = 'six'; 7 = 'seven' }; de = @{ 4 = 'vier'; 5 = 'fünf'; 6 = 'sechs'; 7 = 'sieben' } }
$guidedSetup = [IO.File]::ReadAllText((Join-Path $RepositoryRoot 'docs\Guided-Setup.md'))
$assistentDe = [IO.File]::ReadAllText((Join-Path $RepositoryRoot 'docs\de\Assistent.md'))
Assert ($guidedSetup -match "which files to exclude, at most $($asrWords.en[$asrCount])\)") "docs\Guided-Setup.md names $asrCount ASR exclusions like the code"
Assert ($assistentDe -match "höchstens $($asrWords.de[$asrCount]) Dateien ausschließen") "docs\de\Assistent.md names $asrCount ASR exclusions like the code"

Write-Host ''
if ($script:Failed) { Write-Host "$($script:Failed) test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All wizard tests passed.' -ForegroundColor Green
exit 0
