<#
.SYNOPSIS
    Run isolated tests of the SelfX user interface, the tray icon and the theme; one small window out of view for UI Automation.
.DESCRIPTION
    Loads the XAML of the main window and the dialogs (without showing them), checks the theme colors of the
    branding, the notification logic of the tray icon, the per-user cache of the system information and that
    every text used by Self_X.ps1 and SelfX_Tray.ps1 exists in Languages\en.xml.
    One small window is shown out of view (no taskbar button, never activated) for the UI Automation test of the list of solutions,
    the status cards, the ticket dialog and Copilot Chat (B41); no other window is shown, no service is contacted, no process is started and no setting of the user is changed;
    files are written only to a temporary folder. Start-Process and the scheduled task cmdlets are mocked.
    Run in PowerShell 7, as the CI does: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-UI.ps1
.NOTES
    Version: 3.2.0
    History:
    3.1.0  2026-11-27  fubu2k          Environment_Mode: actions not classified Show are hidden with TerminalServer (also the delivered
                                       catalogue), status cards, tray item and the message for a refusal of the service.
    3.1.0  2026-11-28  fubu2k          TerminalServer_Health and the view of the user: device status page, status icon, system information,
                                       ticket.
    3.1.0  2026-11-28  fubu2k          The window and the status icon take the mode from Windows, not from Environment_Mode.
    3.1.0  2026-11-28  fubu2k          Terminal server: fixed support address (Get-SelfXSupportContact), no ticket routing.
    3.1.0    2026-11-28  fubu2k               Answer NotNeeded of the service (When="NotOK") has its own message
    3.1.0  2026-11-28  fubu2k          Greeting: names with markup, braces, control and direction characters, empty name, 40 characters,
                                       hours of the day, Greeting_Name, Off, time limit, right to left, texts in all language files.
    3.1.0  2026-11-28  fubu2k          Taskbar identity and DestroyIcon through SelfXNative.dll (stand-in in the test, no Add-Type in the window).
    3.1.0  2026-11-28  fubu2k          Help window: order, highlighted ticket, empty phone and hours hidden, publisher only as text, no
                                       Copilot on a terminal server.
    3.1.0  2026-11-28  fubu2k          Copilot Chat in three steps (step 27a): order of the steps, entry points, hint in the help window,
                                       texts in all language files, no Start-Process and no clipboard reading in the dialog.
    3.1.0  2026-11-28  fubu2k          A finished user action writes the history line (Write-SelfXActionRecord) with its ID, result and exit code.
    3.1.0  2026-11-29  fubu2k          AI availability (Get-SelfXAiAvailability, Get-SelfXAiEntryMode): Copilot only on Windows 11, off on a terminal server.
    3.1.0  2026-11-29  fubu2k          Device status: a blocked repair (FixBlocked) shows its reason, the button is disabled, never part of Fix all.
    3.1.0  2026-11-29  fubu2k          On-premises AI interface removed: no history line after an action; Copilot availability from
                                       Get-SelfXCopilotAvailability (CopilotPrompt.ps1).
    3.1.0  2026-11-29  fubu2k          Device status: a repair with SettingsPage opens only a page of the fixed list as the user (static check), never in Fix all.
    3.1.0  2026-11-29  fubu2k          Greeting always neutral: UserName.ps1 and the lookup process are gone, no texts with a name, Greeting_Name only
                                       gives a fixed warning, not in the delivered Tool_Config.xml.
    3.1.0  2026-11-29  fubu2k          Rebuild of the Windows search: own button and confirmation (no default button, Escape cancels), texts per
                                       exit code (12-16, 21, 22, general text with ticket), never in Fix all, no cancel and no progress.
    3.1.0  2026-11-29  fubu2k          Run ID of the service: the log line of a System action names it, the last one goes into the ticket, no new
                                       text of the window (the message with the run ID belongs to the redesign).
    3.1.0  2026-11-30  fubu2k          Window frame of Windows (SingleBorderWindow, glass -1, caption buttons of Windows, no own title bar
                                       buttons, transparent title bar), help and settings in the navigation.
    3.1.0  2026-11-30  fubu2k          Review of the window frame: title band painted by the window without a working caption color (place of
                                       the buttons free, right to left, readable title text), transparent with it; help and settings
                                       (Show_Support_Button, Show_About_Button, all combinations of the settings button, names for screen
                                       readers, narrow navigation); no information after a new language, the button is greyed out.
    3.1.0  2026-11-30  fubu2k          UI foundation (26a-2): main window and every dialog in light, dark and high contrast at 200 % text size;
                                       click areas of 40 pixels, focus ring, names for screen readers, no color values, no forbidden XAML
                                       elements, no fixed text heights, text sizes from the type ramp, status with symbol and text, live
                                       regions, headings, keyboard shortcuts, no default button, motion only with animations of Windows.
    3.1.0  2026-11-30  fubu2k          Review of 26a-2: badge of the device status measured at 100/200/225 % narrow and wide (not cut off, inside
                                       the item, below the symbol or right of the text); focus ring not cut off by a ScrollViewer (confirmation,
                                       choice of an app, first tool tile, language list).
    3.1.0  2026-11-30  fubu2k          Accent Pink or Blue: switch Color in the settings (shown with the appearance, hint with a company
                                       color); status icon with the wrench and the ring of the state (Get-TrayAccentName), tooltip "to do
                                       soon" when there are only warnings. Details of the accent and the icon: Test-AccentTray.ps1.
    3.1.0  2026-11-30  fubu2k          Guided start page: status head, label of the search, problem chips and "Show more solutions" in the window,
                                       no category filter and no view switch, new styles AccentButton, ChipButton and LinkButton with 40 pixels
                                       and the focus ring, focus ring of the first chip, the recommendation and "Show more solutions" not cut off,
                                       lock next to a blocked repair. Details of the start page: Test-GuidedStart.ps1.
    3.1.0  2026-11-30  fubu2k          Review of the start page: style Segment removed, round focus ring of the chips, status head at 200 % text
                                       size in a narrow area (recommendation below the sentence).
    3.1.0  2026-11-30  fubu2k          Guided run (26c-3): area of the guided run in both row templates, no stop button, Escape cancels an
                                       open confirmation, result of a user action in its row, confirmation of the search rebuild in the card,
                                       no empty catch in the window, IsDefault only on an allowed list; step tiles removed.
    3.1.0  2026-11-30  fubu2k          Review 26c-3: one announcement of a result (title with title and sentence as name, live region only
                                       without focus), line above the pages as a live region, run ID without a repeating name; no language
                                       change while a user action or a guided run runs.
    3.1.0  2026-11-30  fubu2k          Help window (26c-4): remote help row below the ticket (only with a tool of the offer), kinds of the
                                       rows, quiet contacts, intro that points to the ticket, new texts in en.xml.
    3.1.0  2026-11-30  fubu2k          Review 26c-4: remote help button below the sentence with wrapping text, failure in the row
                                       (Support_Remote_Failed, live region, no message bar), sentence no tab stop, names and heading.
    3.1.1  2026-12-01  fubu2k          Turning symbol: 24 fixed frames swap the whole transform (no animation of the angle, no transform in the
                                       style); negative test with a frozen transform (old animation fails, new one turns); display errors of the
                                       animation system are handled (Test-SelfXDisplayError, Invoke-SelfXDisplayErrorGuard), the dispatcher goes on,
                                       other errors are not hidden. Greeting_Name: nothing reads it any more. Hint below the confirmation:
                                       key and answer bold ([b]...[/b], Split-SelfXBoldText, five runs, all 24 language files, own texts).
    3.1.1  2026-12-02  fubu2k          B24: the ticket dialog takes its recipient from Get-SelfXResponsibleTarget (same function as the help window).
    3.1.1  2026-12-02  fubu2k          Follow-up to B24: help window, ticket, Copilot Chat ("No") and device logs e-mail ask Update-SelfXHelpContact
                                       each time; behaviour test of Update-SelfXHelpContact (determined again, fallback to the default recipient).
    3.1.1  2026-12-02  fubu2k          B33: whole confirmation in view (Show-SelfXConfirmWhole), retry and log line, focus frame of the
                                       confirmation, page request read once, Get-SelfXForegroundTarget of the status icon.
    3.1.1  2026-12-02  fubu2k          B33, review: request to the open window (Send-SelfXWindowRequest with a test event), start time of the window
                                       (Get-SelfXOpenWindowId), frame twice as thick, no retry for a card without its repair button.
    3.1.1  2026-12-02  fubu2k          B41: UI Automation test with a window out of view and a client on a second thread: every row keeps its
                                       buttons, confirmation, phases and result after each change and a search, a press hits its own row;
                                       the ticket dialog is a dialog below its window with a named description box; no Items.Refresh.
    3.1.1  2026-12-02  fubu2k          B41, review: a client that holds a row across drawings (same element back, parts there, no press of
                                       another row); status cards built twice with new objects; Copilot Chat as a dialog with named boxes,
                                       help texts and the focus of each step; handler checks through the syntax tree; runs in PowerShell 7.
    3.1.2  2026-12-02  fubu2k          B17, B21, B25, B31: static test for templated buttons without a name, UI Automation test of the list and status names, help dialog names,
                                       tray text after two status changes
    3.1.3  2026-12-02  fubu2k          A7 review: B31 tray tests for Show-TrayIcon (empty first tooltip, no hiding for a new text)
    3.1.4  2026-12-03  fubu2k          Help: the remote help row is named by its tool (Set-SelfXHelpRemoteRow -Name)
    3.1.5  2026-12-03  fubu2k          B44: static checks of Escape, the Fix all filter and FixEnabled follow the inline question; names of its lists;
                                       the banner and the question lie in the scroll area of the status cards; Fix all problems moves below the banner
                                       text at 200 % text size in a narrow page
    3.1.6  2026-12-03  fubu2k          B32: tray tests load Set-TrayIconImage and Show-TrayBalloon (no host: the icon of PowerShell); B31 checks of
                                       Show-TrayIcon on its own text and of the empty first tooltip in SelfXTrayIcon
    3.1.7  2026-12-03  fubu2k          B46: the run ID of the ticket comes from the flow of the result (no session-wide variable); Copilot Chat hands it on
    3.1.8  2026-12-03  fubu2k          B34: the DpiChanged handler plans a re-sync of the window size; the re-sync sets no Width or Height,
                                       checks the layout, stops after a fixed number of tries and skips a minimized window; a maximized window is checked first;
                                       the size saved on closing after a change comes from Get-SelfXClosingBounds.
    3.1.9  2026-12-03  fubu2k          B40: stub for Update-SelfXWindowIcon; the automatic theme tick and the design change redraw the window icon.
    3.1.10 2026-12-03  fubu2k          B35, B36: no word of the navigation breaks inside itself at 100, 150 and 200 % text size in every language with spaces
                                       between words (measured with a probe, all texts of the navigation and its buttons); sizes of the symbols; Get-SelfXScaledSize; width of the
                                       navigation with a needed width, narrow navigation grows with the symbol box.
                                       B35/B36 review: narrow navigation measured at 100, 150, 200 and 225 % (every symbol whole); Thai, Japanese and Chinese texts; counter of the
                                       device status (Italian at 225 %) and the call of the layout in the status view; Get-SelfXNavNarrowNeededWidth.
    3.1.11 2026-12-03  fubu2k          B56: every language of the settings is named by its visible text (item, its peer and the peer of the list for
                                       UI Automation), with entries like those of Get-SelfXLanguageChoices.
    3.1.12 2026-12-03  fubu2k          B57: the status icon passes the right to come to the front on as soon as a new window process is ready
                                       (Invoke-SelfXForegroundGrant, bounded); the window activates itself once at its first rendering.
    3.1.13 2026-12-03  fubu2k          R1: the settings show the switch "Detailed logging (24 hours)" with its hint (helpers of the window loaded).
    3.1.14 2026-12-03  fubu2k          B69: the symbols of the status head, the hint bar and the button "Help and support" follow the text size
                                       (IconStatusHead 18, IconBar 15, IconSmall 14) at 100, 150, 200 and 225 %. B67: the re-sync of a maximized
                                       window uses Invoke-SelfXMaximizedResync.
    3.1.15 2026-12-04  fubu2k          R8b-R: the timer of the user actions with the session report: exit code of the missing folder shows Report_Folder_Failed_Text
    3.1.16 2026-12-04  fubu2k          R4-R: the settings button is always shown; the status cards offer no repair whose script or part of the user
                                       the policy blocks (blocked scripts taken before the catalog entries are removed); the note of the policy
                                       uses Test-SelfXPolicyNoteShown and keeps its name for screen readers.
    3.1.17 2026-12-04  fubu2k          R4-R2: the functions of the status icon get the switch of the design choice (Tray_Show_Theme); the view
                                       checks follow the shared rule of the device status (Test-SelfXStatusPageShown, Tray_StatusShown); the
                                       default language of the choice "Automatic" is the display language of Windows (Tool_Language Auto), not German.
    3.1.18 2026-12-05  fubu2k          V1: VlanID of the CIM adapter (ConvertTo-SelfXVlanId, Get-SelfXVlanIds): 1 to 4094 only, adapters that are up,
                                       sorted without duplicates; unusable values give no tag.
    3.1.19 2026-12-06  fubu2k          B61: Get-SelfXDisplayTitle (Latin bracket groups in right-to-left titles, removed direction marks, left-to-right
                                       unchanged), order of the drawn characters in a right-to-left TextBlock, card and row titles bind Title
    3.1.20 2026-12-06  fubu2k          F7: hint of the search for some words in a drawn window at 200 % text size (German, French): the pointer to
                                       the device status above the hint (position and order for screen readers), names, live regions, help
                                       button, wrapping, no pointer without a device status, the focus stays in the search field
    3.1.21 2026-12-07  fubu2k          F3: support agent in the help window instead of the Teams chat: row only when it is available, no ID in a text,
                                       start with a mock (link, log lines without ID and link, failure in the row as a live region).
    3.1.22 2026-12-09  fubu2k          SelfX.exe: console program with SelfX.manifest (consoleAllocationPolicy detached) instead of WinExe
    3.1.23 2026-12-13  fubu2k          F1, F22, F37, F38, F39: user actions pass -UserAction; an elevated window starts them only through
                                       StartAsShellUser (static) and starts nothing without SelfXUserStart (stand-in for the elevation check)
    3.1.24 2026-12-25  fubu2k          Links of an elevated window (Open-SelfXUriUnelevated at every place), module path of an elevated process
    3.2.0  2026-12-28  fubu2k          "Did that help?" below a result (elements of the row templates), switch for what was tried in the ticket dialog
#>
$ErrorActionPreference = 'Stop'
Import-Module Microsoft.PowerShell.Utility
Import-Module Microsoft.PowerShell.Management
$PSModuleAutoLoadingPreference = 'None'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing, System.Windows.Forms
$sources = Join-Path $PSScriptRoot 'Sources'

$script:assertions = 0
function Assert-Equal($Actual, $Expected, $Message) {
    $script:assertions++
    if ($Actual -ne $Expected) { throw "$Message : expected '$Expected', got '$Actual'." }
}

function Start-Process { throw 'Start-Process is not allowed in tests' }
function Register-ScheduledTask { throw 'Forbidden in tests' }
function New-ScheduledTask { throw 'Forbidden in tests' }
foreach ($name in 'Start-Process', 'Register-ScheduledTask', 'New-ScheduledTask') { Assert-Equal (Get-Command $name).CommandType Function "Mock resolution: $name" }

. "$sources\Branding.ps1"
. "$sources\Localization.ps1"
. "$sources\SelfXServiceClient.ps1"
. "$sources\SelfXNetwork.ps1"
. "$sources\SystemInfo.ps1"
# Logger functions without Initialize-SelfXLog: they write nothing during the tests.
. "$sources\SelfXLog.ps1"
[void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'en')

function Get-ScriptAst([string]$Path) { [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null) }
function Get-FunctionText($Ast, [string]$Name) {
    $node = $Ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Name }, $true)
    if (-not $node) { throw "Function $Name not found" }
    return $node.Extent.Text
}
function Get-AssignedText($Ast, [string]$Variable) {
    $node = $Ast.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq $Variable -and
        $n.Right.Extent.Text.StartsWith("@'") }, $true)
    if (-not $node) { throw "Assignment $Variable not found" }
    return $node.Right.Expression.Value
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXUiTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
    # --- Theme and branding ---------------------------------------------------------------------
    Assert-Equal (Get-SelfXAccentColor -BrandColor '' -ToolColor 'Teal').ToString() '#FF00ABA9' 'Named Tool_Color'
    Assert-Equal (Get-SelfXAccentColor -BrandColor '' -ToolColor 'Unknown').ToString() '#FF1BA1E2' 'Unknown Tool_Color uses Cyan'
    Assert-Equal (Get-SelfXAccentColor -BrandColor '#E20074' -ToolColor 'Teal').ToString() '#FFE20074' 'Brand_Accent_Color wins'
    $dark = New-SelfXThemeColors -Theme Dark -Accent ([System.Windows.Media.ColorConverter]::ConvertFromString('#003366'))
    Assert-Equal ((Get-SelfXLuminance $dark.AccentText) -gt (Get-SelfXLuminance $dark.Accent)) $true 'Dark accent is lightened for text on the dark theme'
    Assert-Equal $dark.RunButton.ToString() '#FF003366' 'Run button uses the accent by default'
    Assert-Equal $dark.AccentFg.ToString() '#FFFFFFFF' 'White text on a dark accent'
    $light = New-SelfXThemeColors -Theme Light -Accent ([System.Windows.Media.ColorConverter]::ConvertFromString('#FEDE06')) -TitleBarColor '#E20074' -RunButtonColor '#107C10' -InfoButtonColor 'bad'
    Assert-Equal ((Get-SelfXLuminance $light.AccentText) -lt (Get-SelfXLuminance $light.Accent)) $true 'Light accent is darkened for text on the light theme'
    Assert-Equal $light.AccentFg.ToString() '#FF000000' 'Black text on a yellow accent'
    Assert-Equal "$($light.TitleBarBg)/$($light.TitleBarFg)" '#FFE20074/#FFFFFFFF' 'Title bar color with readable text'
    Assert-Equal $light.RunButton.ToString() '#FF107C10' 'Brand_Run_Button_Color'
    Assert-Equal $light.InfoIcon.ToString() $light.AccentText.ToString() 'Invalid info color falls back to the accent text'
    $dictionary = New-Object System.Windows.ResourceDictionary
    Set-SelfXThemeResources -Dictionary $dictionary -Colors $dark
    Assert-Equal ($dictionary['Surface'] -is [System.Windows.Media.SolidColorBrush]) $true 'Theme brushes are WPF brushes'
    Assert-Equal $dictionary['Surface'].IsFrozen $true 'Theme brushes are frozen'

    # --- No console window at start ---------------------------------------------------------------
    # Shortcuts and the Run entry use SelfX.exe; scripts never start powershell.exe or cmd.exe with a console.
    $installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
    Assert-Equal ($installText -match '\$Shortcut\.TargetPath = \$LauncherExe') $true 'Shortcut starts SelfX.exe'
    Assert-Equal ($installText.Contains('''SelfXTray'' -Value "`"$LauncherExe`" /tray"')) $true 'Run entry starts SelfX.exe /tray'
    $launcherProject = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\Projects\SelfXLauncher\SelfXLauncher.csproj'))
    # A console program whose manifest asks for no console: without the .NET runtime it ends without a message box of the native starter.
    Assert-Equal ($launcherProject -match '<OutputType>Exe</OutputType>' -and $launcherProject -match '<ApplicationManifest>SelfX\.manifest</ApplicationManifest>') $true 'SelfX.exe shows no error box of .NET and has its manifest'
    [xml]$launcherManifest = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\Projects\SelfXLauncher\SelfX.manifest'))
    Assert-Equal $launcherManifest.SelectSingleNode("//*[local-name()='consoleAllocationPolicy']").InnerText 'detached' 'SelfX.exe gets no console window'
    Assert-Equal $launcherManifest.SelectSingleNode("//*[local-name()='requestedExecutionLevel']").GetAttribute('level') 'asInvoker' 'SelfX.exe runs with the rights of the user'
    foreach ($file in 'Self_X.ps1', 'SelfX_Tray.ps1') {
        $text = [IO.File]::ReadAllText("$sources\$file")
        Assert-Equal ($text -match '(?i)Start-Process[^\r\n]*(powershell|cmd)\.exe') $false "$file starts no console process with Start-Process"
    }
    $launcherSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXLauncher.cs'))
    Assert-Equal ($launcherSource.Contains('start.CreateNoWindow = true;')) $true 'Launcher creates no console'
    Add-Type -TypeDefinition $launcherSource
    Assert-Equal ([SelfX.Launcher].GetMethod('Main').ReturnType) ([int]) 'Launcher compiles'
    $hidden = (Get-Command Start-SelfXHiddenPowerShell).ScriptBlock.ToString()
    Assert-Equal ($hidden.Contains('$start.CreateNoWindow = $true')) $true 'Start-SelfXHiddenPowerShell creates no console'
    Assert-Equal ($hidden.Contains('Get-SelfXPowerShellPath')) $true 'Start-SelfXHiddenPowerShell starts PowerShell 7 from the fixed path'
    # F1, F22, F37, F38, F39: a user action never runs elevated. In an elevated window it starts only through StartAsShellUser (the
    # unelevated token of the desktop shell of the same user); without SelfXUserStart nothing starts. Test-SelfXProcessElevated fails closed.
    $elevatedFn = (Get-Command Test-SelfXProcessElevated).ScriptBlock.ToString()
    Assert-Equal ($elevatedFn.Contains("'S-1-5-32-544'") -and $elevatedFn -match 'catch\s*\{\s*return \$true\s*\}') $true 'F1: Test-SelfXProcessElevated checks Administrators by SID and counts an unreadable token as elevated'
    Assert-Equal ($hidden -match '(?s)if \(\$UserAction -and \(Test-SelfXProcessElevated\)\) \{.*?StartAsShellUser.*?return\s*\}\s*\$process = \[System\.Diagnostics\.Process\]::Start') $true 'F1: an elevated user action starts only through StartAsShellUser, before Process.Start'
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    $userStarts = [regex]::Matches($guiText, 'Start-SelfXHiddenPowerShell -Path \$Script_Path[^\r\n]*')
    Assert-Equal $userStarts.Count 4 'F1: the window starts user scripts at four places (user action three times, user part of a repair)'
    Assert-Equal (@($userStarts | Where-Object { $_.Value -notmatch '-UserAction\b' }).Count) 0 'F1: every start of a user script passes -UserAction'
    $nativeSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXNative.cs'))
    Assert-Equal ($nativeSource.Contains('EqualSid(') -and $nativeSource.Contains('TokenElevationClass') -and $nativeSource.Contains('TokenSessionIdClass')) $true 'F1: StartAsShellUser checks user, session and elevation of the shell token'
    Assert-Equal ($nativeSource -match 'throw new InvalidOperationException\("The desktop shell runs elevated\."\)') $true 'F1: an elevated shell token is refused'
    # Links: an elevated window hands them to the desktop shell; when that cannot be checked or done, nothing opens (fail closed).
    $uriFn = (Get-Command Open-SelfXUriUnelevated).ScriptBlock.ToString()
    Assert-Equal ($uriFn.Contains('[SelfX.SelfXUserStart]::OpenUriAsShellUser($Uri)') -and $uriFn -notmatch 'Start-Process') $true 'Links: an elevated window opens them only with the token of the desktop'
    $linkStarts = @([regex]::Matches($guiText, '(?m)^.*Start-Process (-FilePath )?(\$Safe_Uri|\$Link\.Uri|\$Uri|\$Copilot_Url|''ms-quick-assist:''|"intunemanagementextension:).*$') | ForEach-Object { $_.Value })
    Assert-Equal ($linkStarts.Count -ge 9) $true "Links: the places are found ($($linkStarts.Count))"
    Assert-Equal @($linkStarts | Where-Object { $_ -notmatch 'If\(-not \(Open-SelfXUriUnelevated ' }).Count 0 'Links: every place that opens an address asks Open-SelfXUriUnelevated first'
    foreach ($modulePath in @(@("$sources\Self_X.ps1", '$Global:SelfX_ModulePath'), @("$sources\SelfX_Tray.ps1", '$Global:Tray_ModulePath'))) {
        $moduleText = [IO.File]::ReadAllText($modulePath[0])
        Assert-Equal ($moduleText.Contains(". $($modulePath[1])") -and $moduleText.Contains("$($modulePath[1]).ToString() + ")) $true "Module path of an elevated process: $(Split-Path -Leaf $modulePath[0]) and its background scripts"
    }
    $f1Real = ${function:Test-SelfXProcessElevated}
    try {
        ${function:Test-SelfXProcessElevated} = { $true }
        $f1Started = $false
        if ('SelfX.SelfXUserStart' -as [type]) { $f1Started = 'skipped' } else {
            try { $null = Start-SelfXHiddenPowerShell -Path (Join-Path $temp 'none.ps1') -WorkingDirectory $temp -PassThru -UserAction; $f1Started = $true } catch { $f1Started = $false }
        }
        if ($f1Started -ne 'skipped') { Assert-Equal $f1Started $false 'F1: an elevated window without SelfXUserStart starts no user action (fail closed)' }
    } finally { ${function:Test-SelfXProcessElevated} = $f1Real }
    Assert-Equal ($launcherSource.Contains('@"PowerShell\7\pwsh.exe"')) $true 'Launcher starts pwsh.exe from Program Files'
    Assert-Equal ($launcherSource -match '(?i)windowspowershell') $false 'Launcher no longer starts Windows PowerShell'

    # --- XAML of the main window, the templates and the dialogs (loaded, never shown) -------------
    $gui = Get-ScriptAst "$sources\Self_X.ps1"
    $Global:SelfX_StylesXaml = Get-AssignedText $gui '$Global:SelfX_StylesXaml'
    # The area of the guided run (confirmation, phases, result) is put into both row templates when the window loads (step 26c-3).
    $Global:SelfX_TemplatesXaml = (Get-AssignedText $gui '$Global:SelfX_TemplatesXaml').Replace('<!--__FLOW__-->', (Get-AssignedText $gui '$Global:SelfX_FlowXaml')).Replace('<!--__FLOW_TRIGGERS__-->', (Get-AssignedText $gui '$Global:SelfX_FlowTriggersXaml'))
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('__FLOW')) $false 'Guided run: both placeholders of the templates are filled'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXSpinnerXaml')))
    $main = (Get-AssignedText $gui '$MainXaml').Replace('__STYLES__', $Global:SelfX_StylesXaml).Replace('__TEMPLATES__', $Global:SelfX_TemplatesXaml)
    $main = $main.Replace('__SPIN_STATUS__', (Get-SelfXSpinnerXaml 'Status_Spinner')).Replace('__SPIN_INFO__', (Get-SelfXSpinnerXaml 'SysInfo_Spinner'))
    [xml]$mainXml = $main
    $window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $mainXml))
    $window.Resources.MergedDictionaries.Add($dictionary)
    foreach ($name in 'Nav_Actions', 'Nav_Status', 'Nav_Info', 'ActionsList', 'StatusCards', 'InfoCards', 'FilterTextBox', 'StatusHead', 'StatusHead_Text', 'StatusHead_Action',
        'StatusHead_Glyph', 'SearchLabel', 'ChipsLabel', 'ProblemChips', 'Btn_MoreSolutions', 'MoreSolutions', 'MoreSolutions_Hint', 'Page_Actions_Scroll',
        'Btn_Help', 'Btn_Settings', 'NavTextHelp', 'NavTextSettings', 'TitleBar', 'TitleContent', 'BodyBg', 'Btn_CheckAll', 'SysInfo_Refresh', 'SysInfo_Copy', 'SysInfo_Export', 'SysInfo_SendLogs', 'Btn_SendLogs', 'Btn_Ticket', 'Btn_Copilot', 'NavText5', 'NavText6',
        'RunBar', 'RunBar_Text', 'RunBar_Show', 'RunBar_Busy', 'RunBar_Done', 'Page_Status_Scroll', 'Chain_Card', 'Chain_Stages', 'Chain_Recheck', 'Chain_Verdict',
        'InfoBar', 'Status_Banner', 'InfoBar_Copilot', 'Btn_StatusCopilot', 'Status_Spinner', 'SysInfo_Spinner', 'Brand_Logo', 'ServiceDot', 'NavBadge') {
        Assert-Equal ($window.FindName($name) -ne $null) $true "Main window control $name"
    }
    # B44-R: the question of "Fix all problems" lies in the scroll area of the status cards (large text, small window: its buttons stay reachable), not in a row of its own outside it.
    $fixAllNode = $mainXml.SelectSingleNode("//*[@Name='FixAllConfirm']")
    $fixAllParent = $fixAllNode.ParentNode
    while ($fixAllParent -and -not ($fixAllParent.LocalName -eq 'ScrollViewer')) { $fixAllParent = $fixAllParent.ParentNode }
    Assert-Equal ($fixAllParent -ne $null -and $fixAllParent.GetAttribute('Name') -eq 'Page_Status_Scroll') $true 'Fix all: the question lies in the scroll area of the status page'
    Assert-Equal ($fixAllNode.HasAttribute('Grid.Row')) $false 'Fix all: the question has no row of its own outside the scroll area'
    $bannerNode = $mainXml.SelectSingleNode("//*[@Name='Status_Banner']")
    Assert-Equal ($bannerNode.ParentNode -eq $fixAllNode.ParentNode -and -not $bannerNode.HasAttribute('Grid.Row')) $true 'Banner: scrolls with the question and the cards (only the page title stays fixed)'
    Assert-Equal ([array]::IndexOf(@($bannerNode.ParentNode.ChildNodes | Where-Object { $_ -is [System.Xml.XmlElement] }), $bannerNode) -lt [array]::IndexOf(@($fixAllNode.ParentNode.ChildNodes | Where-Object { $_ -is [System.Xml.XmlElement] }), $fixAllNode)) $true 'Banner: stands above the question of Fix all problems'
    foreach ($name in 'FixAll_Yes', 'FixAll_No') { Assert-Equal ($fixAllNode.SelectSingleNode(".//*[@Name='$name']") -ne $null) $true "Fix all: $name is part of the question" }
    foreach ($key in 'ActionTemplate', 'StatusTemplate', 'InfoTemplate', 'PrimaryButton', 'IconButton', 'AccentIconButton', 'AccentButton', 'ChipButton', 'LinkButton', 'Switch', 'Pill', 'NavItem') {
        Assert-Equal ($window.TryFindResource($key) -ne $null) $true "Resource $key"
    }
    Assert-Equal $window.ResizeMode 'CanResize' 'Window is resizable'
    Assert-Equal "$($window.MinWidth)x$($window.MinHeight)" '640x480' 'Minimum window size'
    # Windows draws the caption buttons (Snap layouts, Alt+Space); the glass frame covers the whole window for Mica.
    Assert-Equal $window.WindowStyle 'SingleBorderWindow' 'Window frame of Windows (not WindowStyle None)'
    $chrome = [System.Windows.Shell.WindowChrome]::GetWindowChrome($window)
    Assert-Equal $chrome.UseAeroCaptionButtons $true 'Caption buttons of Windows'
    Assert-Equal "$($chrome.GlassFrameThickness)" '-1,-1,-1,-1' 'Glass frame over the whole window'
    foreach ($name in 'Btn_Min', 'Btn_Max', 'Btn_Close', 'Btn_About') { Assert-Equal ($window.FindName($name) -eq $null) $true "No own title bar button $name" }
    # Guided start page: the category filter and the switch simplified / detailed are gone ("Show more solutions" instead).
    foreach ($name in 'Mode_Simple', 'Mode_Detailed', 'Btn_ViewHelp', 'Categories', 'StepText1', 'StepText2', 'StepText3') { Assert-Equal ($window.FindName($name) -eq $null) $true "Start page without $name" }
    # Guided run: the row templates carry the confirmation, the phases and the result; no stop button anywhere.
    foreach ($template in 'ActionTemplate', 'StatusTemplate') {
        $probeRow = New-Object System.Windows.Controls.ContentPresenter
        $probeRow.ContentTemplate = $window.FindResource($template)
        $probeRow.Content = [pscustomobject]@{ FlowPhase = 'Confirm' }
        [void]$window.FindName('Page_Actions').Children.Add($probeRow)
        [void]$probeRow.ApplyTemplate()
        foreach ($name in 'FlowPanel', 'ConfirmPanel', 'ConfirmText', 'ConfirmYes', 'ConfirmNo', 'PhasePanel', 'RunText', 'FlowElapsed', 'ResultPanel', 'ResultTitle', 'ResultRunId', 'FlowTicket', 'FlowCopilot', 'FlowRetry', 'FlowClose', 'FreePanel', 'HelpedPanel', 'HelpedText', 'HelpedAsk', 'HelpedYes', 'HelpedNo', 'HelpedNext', 'FlowNext', 'HelpedTicket') {
            Assert-Equal ($probeRow.ContentTemplate.FindName($name, $probeRow) -ne $null) $true "$template has $name"
        }
        Assert-Equal ($probeRow.ContentTemplate.FindName('ConfirmYes', $probeRow).IsDefault) $false "$template`: the confirmation has no default button"
        $window.FindName('Page_Actions').Children.Remove($probeRow)
    }
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '(?i)Name="[^"]*(Stop|Abort|CancelRun)[^"]*"') $false 'Guided run: no stop button'
    # S7: one announcement of a result. The title carries title and sentence as its name (focus or live region of the title), the sentence
    # is no live region of its own, the run ID has no name that repeats its value.
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<TextBlock Name="ResultTitle" [^>]*AutomationProperties\.Name="\{Binding ResultSpeech\}"[^>]*AutomationProperties\.LiveSetting="Polite"') $true 'Result title: name from title and sentence, live region'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<TextBlock Name="ResultText" [^>]*LiveSetting') $false 'Result sentence: no live region of its own'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<TextBox Name="ResultRunId" [^>]*AutomationProperties\.Name') $false 'Run ID: no name that repeats the value'
    $focusFn = Get-FunctionText $gui 'Set-SelfXFlowFocus'
    Assert-Equal ($focusFn.Contains('$Focused_Now = [bool]$Element.Focus()') -and $focusFn.Contains('If($Request.Announce -and -not $Focused_Now -and ')) $true 'Live region of the row only when the focus did not read the element'
    Assert-Equal ($focusFn -match "'ResultText'") $false 'The sentence is not announced on its own'
    Assert-Equal ($focusFn.Contains('-not $Focused_Now -and (Test-SelfXFlowRowVisible $Global:SelfX_Flows[$Request.Key])')) $true 'A row out of view is announced by the line above the pages only (no second announcement)'
    # B33: the whole confirmation (panel, and the head of its row when it fits) is scrolled into view, not only its question; a row that
    # is not drawn yet is tried again after the next render, a limited number of times; a failure leaves one log line.
    $wholeFn = Get-FunctionText $gui 'Show-SelfXConfirmWhole'
    Assert-Equal ($focusFn.Contains("FindName('ConfirmPanel', `$Container)") -and $focusFn.Contains('Show-SelfXConfirmWhole -Flow $Flow -Container $Container -Panel $Panel')) $true 'Confirmation: the panel is shown whole after the focus'
    Assert-Equal ($wholeFn.Contains('Get-SelfXRevealOffset') -and $wholeFn.Contains('.ScrollToVerticalOffset(') -and $wholeFn.Contains('.UpdateLayout()')) $true 'Confirmation: the scroll area moves by Get-SelfXRevealOffset after an up-to-date layout'
    Assert-Equal ($focusFn.Contains('Get-SelfXFlowFocusStep -Attempt') -and $focusFn.Contains('[System.Windows.Threading.DispatcherPriority]::ContextIdle')) $true 'Row not drawn yet: tried again after the next render'
    Assert-Equal ($focusFn -match "'Fail'[\s\S]{0,400}?Write-SelfXLog [^\r\n]*not brought into view") $true 'Confirmation not shown after the last try: one log line'
    Assert-Equal ($focusFn.IndexOf("If(`$Request.Target -in @('ConfirmText', 'Start'))") -gt 0 -and $focusFn.IndexOf("If(`$Request.Target -in @('ConfirmText', 'Start'))") -lt $focusFn.IndexOf('If(-not $Container) { return }')) $true 'Confirmation and cancel: a row that is not drawn is tried again and logged before the silent return of the other targets'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<Border Name="ConfirmPanel"[\s\S]{0,1500}?<Trigger Property="IsKeyboardFocusWithin" Value="True">\s*<Setter Property="BorderBrush" Value="\{DynamicResource FocusOuter\}"/>\s*<Setter Property="BorderThickness" Value="2"/>\s*<Setter Property="Padding" Value="13,11"/>') $true 'Confirmation: visible frame while the keyboard is in it (also after a focus set by the window), twice as thick, nothing moves'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<Border Name="ConfirmPanel"[^>]*\s(BorderBrush|BorderThickness|Padding)=') $false 'Confirmation: frame and padding only in the style (a value on the element would win over the trigger)'
    Assert-Equal ($focusFn.Contains('-Expected ([bool]$Expected)') -and $focusFn.Contains('[bool]$Container.Content.HasFix')) $true 'Repair button of a card that is not there: no retry and no log line'
    Assert-Equal ($focusFn.Contains('If(-not $Focused_Now -and $Form.IsActive -and $Element.IsEnabled)')) $true 'Focus not taken: logged only for the active window and an enabled element'
    $requestFn = Get-FunctionText $gui 'Invoke-SelfXPageRequest'
    Assert-Equal ($requestFn.Contains('Get-SelfXPageRequestAction') -and -not $requestFn.Contains("Show-SelfXPage 'SystemInfo'")) $true 'Send logs of the status icon: no detour over the system information (a page change closed the open confirmation)'
    $guiAll = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal ($guiAll -match 'Invoke-SelfXPageRequest \(Receive-SelfXPageRequest\)') $true 'Second start: the request is read once and removed'
    $firstStart = $guiAll.Substring($guiAll.IndexOf('If(-not $IsFirstInstance)'))
    Assert-Equal ($firstStart.IndexOf("Remove-SelfXUserSetting 'ShowPage'") -gt 0 -and $firstStart.IndexOf("Remove-SelfXUserSetting 'ShowPage'") -lt $firstStart.IndexOf('$Global:SelfX_AppId = ')) $true 'First start: an old request is removed'
    $trayText = [IO.File]::ReadAllText("$sources\SelfX_Tray.ps1")
    $trayAst = Get-ScriptAst "$sources\SelfX_Tray.ps1"
    Assert-Equal ($trayText.Contains('[SelfX.SelfXNative]::AllowForeground(') -and $trayText.Contains('Get-SelfXForegroundTarget')) $true 'Status icon: the window may come to the front (AllowSetForegroundWindow for one process)'
    Assert-Equal ($trayText.Contains("`$Global:Tray_ShowEventName = 'Local\SelfX.Gui.Show'") -and $guiAll.Contains("[System.Threading.EventResetMode]::AutoReset, 'Local\SelfX.Gui.Show')")) $true 'Status icon and window use the same event'
    Assert-Equal ($trayText.Contains("`$Global:Tray_ShowPageName = 'ShowPage'") -and $guiAll.Contains("Get-SelfXUserSetting 'ShowPage' ''")) $true 'Status icon and window use the same value for the page'
    Assert-Equal ($guiAll.Contains("Set-SelfXUserSetting 'WindowProcessStart' (") -and $guiAll.Contains("Remove-SelfXUserSetting 'WindowProcessStart'") -and $guiAll.Contains("Remove-SelfXUserSetting 'WindowProcessId'")) $true 'Window: process ID and start time are written at the start and removed when it closes'
    $openFn = Get-FunctionText $trayAst 'Open-SelfX'
    Assert-Equal ($openFn.IndexOf('Send-SelfXWindowRequest') -gt 0 -and $openFn.IndexOf('Send-SelfXWindowRequest') -lt $openFn.IndexOf('Start-SelfXHiddenPowerShell')) $true 'Status icon: an open window is asked directly; PowerShell starts only without one'
    # The functions of the status icon in a scope of their own: their mocks do not reach the rest of this test.
    & {
        foreach ($name in 'Get-SelfXOpenWindowId', 'Get-SelfXForegroundTarget', 'Send-SelfXWindowRequest') { . ([scriptblock]::Create((Get-FunctionText $trayAst $name))) }
        $start = [datetime]::new(2026, 12, 2, 10, 0, 0, [DateTimeKind]::Utc)
        $stamp = "$($start.ToFileTimeUtc())"
        $window = { param($id, $name, $session, $time) [pscustomobject]@{ Id = $id; ProcessName = $name; SessionId = $session; StartTime = $time } }
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 3 $start) -WindowStart $stamp -SessionId 3 -OwnId 99) 4242 'Status icon: the open window of the user is found'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'notepad' 3 $start) -WindowStart $stamp -SessionId 3 -OwnId 99) 0 'Status icon: a process ID of another program is not used'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 5 $start) -WindowStart $stamp -SessionId 3 -OwnId 99) 0 'Status icon: a process of another session is not used'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 3 $start.AddSeconds(1)) -WindowStart $stamp -SessionId 3 -OwnId 99) 0 'Status icon: a process ID that Windows gave to a later process is not used (start time differs)'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 3 $start) -WindowStart '' -SessionId 3 -OwnId 99) 0 'Status icon: no start time stored, the process ID alone does not count'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 3 $start) -WindowStart $stamp -SessionId 3 -OwnId 4242) 0 'Status icon: never the status icon itself'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window -1 'pwsh' 3 $start) -WindowStart $stamp -SessionId 3 -OwnId 99) 0 'Status icon: never ASFW_ANY'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess (& $window 4242 'pwsh' 3 'x') -WindowStart 'x' -SessionId 3 -OwnId 99) 0 'Status icon: a start time that cannot be read does not count'
        Assert-Equal (Get-SelfXOpenWindowId -WindowProcess $null -WindowStart $stamp -SessionId 3 -OwnId 99) 0 'Status icon: the process of the stored ID does not run'
        Assert-Equal (Get-SelfXForegroundTarget -WindowId 4242 -ChildProcessId 77) 4242 'Status icon: the open window comes to the front'
        Assert-Equal (Get-SelfXForegroundTarget -WindowId 0 -ChildProcessId 77) 77 'Status icon: no window open, the new start comes to the front'
        Assert-Equal (Get-SelfXForegroundTarget -WindowId 0 -ChildProcessId 0) 0 'Status icon: nothing started, nobody gets the right'
        Assert-Equal (Get-SelfXForegroundTarget -WindowId -1 -ChildProcessId -1) 0 'Status icon: no right for an ID below 1'
        # Request to the open window: right first, then the page, then the event (a test event of this run, never the one of SelfX).
        $script:traySent = New-Object System.Collections.Generic.List[string]
        function Set-TrayUserSetting { param($Name, $Value) $script:traySent.Add("$Name=$Value") }
        function Set-SelfXForegroundRight { param($ProcessId, $Kind) $script:traySent.Add("Front:$ProcessId/$Kind") }
        function Write-SelfXLog { param($Message, $Level) $script:traySent.Add("Log:$Level") }
        $Global:Tray_ShowPageName = 'ShowPage'
        $Global:Tray_ShowEventName = 'Local\SelfX.Test.Show.' + [guid]::NewGuid().ToString('N')
        $testEvent = $null
        try {
            Assert-Equal (Send-SelfXWindowRequest -WindowId 4242 -Page 'SendLogs') $false 'Status icon: no event of a window, nothing is sent (SelfX is started)'
            Assert-Equal $script:traySent.Count 0 'Status icon: without the event no value is written and no right is passed'
            $testEvent = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, $Global:Tray_ShowEventName)
            Assert-Equal (Send-SelfXWindowRequest -WindowId 4242 -Page 'SendLogs') $true 'Status icon: the request reaches the open window'
            Assert-Equal ($script:traySent -join ',') 'Front:4242/open window,ShowPage=SendLogs' 'Status icon: the right first, then the page'
            Assert-Equal ($testEvent.WaitOne(0)) $true 'Status icon: the event of the window is set'
            $script:traySent.Clear()
            Assert-Equal (Send-SelfXWindowRequest -WindowId 4242 -Page '') $true 'Status icon: request without a page'
            Assert-Equal ($script:traySent -join ',') 'Front:4242/open window,ShowPage=Activate' 'Status icon: without a page the window only comes to the front'
        }
        finally {
            if ($testEvent) { $testEvent.Dispose() }
            Remove-Variable -Name Tray_ShowEventName, Tray_ShowPageName -Scope Global -ErrorAction SilentlyContinue
        }
        # B57: right after the start the new PowerShell process is not ready for the right yet (AllowSetForegroundWindow fails with
        # ERROR_INVALID_PARAMETER, 87; measured 1 to 10 ms after the start). The icon tries again for the same process only, a few times.
        $grantText = try { Get-FunctionText $trayAst 'Invoke-SelfXForegroundGrant' } catch { '' }
        Assert-Equal ([bool]$grantText) $true 'B57: SelfX_Tray.ps1 defines Invoke-SelfXForegroundGrant'
        if ($grantText) {
            . ([scriptblock]::Create($grantText))
            $script:asked = New-Object System.Collections.Generic.List[int]; $script:waits = 0
            $answers = New-Object System.Collections.Generic.Queue[object]
            $allow = { param($Id) $script:asked.Add($Id); $answers.Dequeue() }
            $wait = { $script:waits++ }
            foreach ($a in @(@{ Ok = $false; Error = 87 }, @{ Ok = $false; Error = 87 }, @{ Ok = $true; Error = 0 })) { $answers.Enqueue([pscustomobject]$a) }
            $grant = Invoke-SelfXForegroundGrant -ProcessId 77 -Allow $allow -Wait $wait -MaxTries 10
            Assert-Equal "$($grant.Granted)|$($grant.Tries)|$($grant.Error)|$($script:waits)|$(($script:asked | Select-Object -Unique) -join ',')" 'True|3|0|2|77' 'B57: the right is passed on as soon as the new process is ready (always the same process)'
            $answers.Clear(); $script:asked.Clear(); $script:waits = 0
            1..12 | ForEach-Object { $answers.Enqueue([pscustomobject]@{ Ok = $false; Error = 87 }) }
            $grant = Invoke-SelfXForegroundGrant -ProcessId 77 -Allow $allow -Wait $wait -MaxTries 10
            Assert-Equal "$($grant.Granted)|$($grant.Tries)|$($grant.Error)|$($script:waits)" 'False|10|87|9' 'B57: at most MaxTries tries, then False with the error code'
            $answers.Clear(); $script:asked.Clear(); $script:waits = 0
            $answers.Enqueue([pscustomobject]@{ Ok = $false; Error = 5 }); $answers.Enqueue([pscustomobject]@{ Ok = $true; Error = 0 })
            $grant = Invoke-SelfXForegroundGrant -ProcessId 77 -Allow $allow -Wait $wait -MaxTries 10
            Assert-Equal "$($grant.Granted)|$($grant.Tries)|$($grant.Error)|$($script:waits)" 'False|1|5|0' 'B57: another error (the icon has no right itself) ends at once, no waiting'
            $answers.Clear(); $script:asked.Clear()
            $grant = Invoke-SelfXForegroundGrant -ProcessId 0 -Allow $allow -Wait $wait -MaxTries 10
            Assert-Equal "$($grant.Granted)|$($grant.Tries)|$($script:asked.Count)" 'False|0|0' 'B57: no process, nothing is asked (never ASFW_ANY)'
        }
        $rightFn = Get-FunctionText $trayAst 'Set-SelfXForegroundRight'
        Assert-Equal ($rightFn.Contains('Invoke-SelfXForegroundGrant') -and $rightFn.Contains('[SelfX.SelfXNative]::AllowForeground(')) $true 'B57: the right goes through the bounded retry, only through AllowForeground of SelfXNative.dll'
        Assert-Equal ($rightFn -match 'SelfX may come to the front: False \(\$Kind, error \$\(\$Grant\.Error\)\)') $true 'B57: the log line names the error code when the right was not passed on'
    }
    # B57: WPF shows a window that was started hidden (CreateNoWindow, -WindowStyle Hidden) without activating it, also when the process
    # may set the foreground window (measured). The window activates itself once at its first rendering, only when it is not active.
    $guiRendered = @($guiAll.Substring($guiAll.LastIndexOf('$Form.Add_ContentRendered({')) -split "`n" | Select-Object -First 6) -join "`n"
    Assert-Equal ($guiRendered -match 'If\(-not \$Form\.IsActive\)\s*\{[^}]*\$Form\.Activate\(\)') $true 'B57: the window activates itself once at its first rendering when it is not active'
    $runspaceFn = Get-FunctionText $gui 'New-SelfXActionRunspace'
    Assert-Equal ($runspaceFn -match 'Catch\s*\{[^}]*\$Runspace\.Dispose\(\)[^}]*throw') $true 'A runspace that cannot be opened is freed'
    # S6: the line above the pages is a live region (a result on another page is announced).
    Assert-Equal ([string]$window.FindName('RunBar_Text').GetValue([System.Windows.Automation.AutomationProperties]::LiveSettingProperty)) 'Polite' 'Line above the pages: live region'
    Assert-Equal ([IO.File]::ReadAllText("$sources\Self_X.ps1") -match 'foreach\(\$Live in [^\r\n]*\$RunBar_Text\)') $true 'Line above the pages: announced when its text changes'
    Assert-Equal ($Global:SelfX_StylesXaml -match 'x:Key="ChromeButton"') $false 'No style for own caption buttons'
    # Windows draws its caption buttons only where the window is transparent: the window, the root and the title bar paint nothing there.
    Assert-Equal "$($window.Background)/$($window.FindName('Root').Background)/$($window.FindName('TitleBar').Background)" '#00FFFFFF/#00FFFFFF/#00FFFFFF' 'Window, root and title bar are transparent (caption buttons visible)'
    $window.Close()
    $Form = [pscustomobject]@{ IsLoaded = $false; FlowDirection = 'LeftToRight'; Language = [System.Windows.Markup.XmlLanguage]::GetLanguage('en') }
    $Global:SelfX_Theme = $dictionary
    . ([scriptblock]::Create((Get-FunctionText $gui 'New-SelfXDialog')))
    . ([scriptblock]::Create((Get-FunctionText $gui 'Restore-SelfXFocus')))
    $Global:SelfX_DialogOpeners = New-Object 'System.Collections.Generic.Dictionary[System.Windows.Window,object]'
    $dialog = New-SelfXDialog -Title 'Test' -ContentXaml '<TextBlock Name="Probe" Text="x"/>'
    Assert-Equal $dialog.FindName('DialogTitle').Text 'Test' 'Dialog title'
    Assert-Equal ($dialog.FindName('Probe') -ne $null) $true 'Dialog content'
    $dialog.Close()

    # --- UI foundation (step 26a-2): tokens, focus, keyboard, screen readers, status, sizes, motion --------------------------------
    # Every XAML text of the window: styles, templates, main window, dialog frame, the content of every dialog and the help row.
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    $allXaml = @($gui.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
        $n.StringConstantType -eq 'SingleQuotedHereString' -and $n.Value.TrimStart().StartsWith('<') }, $true) | ForEach-Object { $_.Value })
    Assert-Equal ($allXaml.Count -ge 12) $true 'All XAML texts of the window found'
    $dialogContents = @($allXaml | Where-Object { -not $_.Contains('xmlns=') -and -not $_.Contains('x:Key="ActionTemplate"') -and -not $_.Contains('x:Key="BaseButton"') -and
        -not $_.Contains('Name="FlowPanel"') -and -not $_.Contains('<DataTrigger Binding="{Binding FlowPhase}"') })
    $standalone = @($allXaml | Where-Object { $_.Contains('xmlns=') -and -not $_.Contains('<Window') })
    # Light, dark and the high contrast mode (colors of the contrast theme Night sky; the mode itself cannot be switched in a test).
    $nightSky = @{ Window = [System.Windows.Media.Colors]::Black; WindowText = [System.Windows.Media.Colors]::White; Highlight = [System.Windows.Media.ColorConverter]::ConvertFromString('#D6B4FD')
        HighlightText = [System.Windows.Media.ColorConverter]::ConvertFromString('#2B2B2B'); HotTrack = [System.Windows.Media.ColorConverter]::ConvertFromString('#8080FF'); GrayText = [System.Windows.Media.Colors]::Gray
        Control = [System.Windows.Media.Colors]::Black; ControlText = [System.Windows.Media.Colors]::White }
    $pink = [System.Windows.Media.ColorConverter]::ConvertFromString('#D6336C')
    $modes = [ordered]@{ Light = (New-SelfXThemeColors -Theme Light -Accent $pink); Dark = (New-SelfXThemeColors -Theme Dark -Accent $pink); HighContrast = (New-SelfXHighContrastColors -System $nightSky) }
    foreach ($mode in $modes.Keys) {
        $modeDictionary = New-Object System.Windows.ResourceDictionary
        Set-SelfXThemeResources -Dictionary $modeDictionary -Colors $modes[$mode] -TextScale 200
        $Global:SelfX_Theme = $modeDictionary
        $modeWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
        $modeWindow.Resources.MergedDictionaries.Add($modeDictionary)
        Assert-Equal ($modeWindow.FindName('Page_Actions') -ne $null) $true "$mode`: main window loads"
        Assert-Equal $modeWindow.FontSize 28 "$mode`: the base text size follows the text size of Windows (200 %)"
        # Click areas: every button, choice and switch of the main window is at least 40 pixels high (also at 200 %).
        $clickables = New-Object System.Collections.Generic.List[object]
        $walk = { param($node) foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($node)) { if ($child -is [System.Windows.DependencyObject]) { if ($child -is [System.Windows.Controls.Primitives.ButtonBase]) { $clickables.Add($child) }; & $walk $child } } }
        & $walk $modeWindow
        Assert-Equal ($clickables.Count -ge 20) $true "$mode`: buttons of the main window found"
        foreach ($clickable in $clickables) {
            $size = [Math]::Max([double]$(if ([double]::IsNaN($clickable.Height)) { 0 } else { $clickable.Height }), [double]$clickable.MinHeight)
            Assert-Equal ($size -ge 40) $true "$mode`: click area of $($clickable.Name) ($($clickable.GetType().Name)) is at least 40 pixels high"
        }
        # Every style for clickable elements reaches 40 pixels.
        foreach ($styleKey in 'BaseButton', 'PrimaryButton', 'IconButton', 'OutlineIconButton', 'AccentIconButton', 'AccentButton', 'ChipButton', 'LinkButton', 'NavButton', 'ToolTile', 'NavItem', 'Pill', 'Switch') {
            $style = $modeWindow.FindResource($styleKey)
            $probe = New-Object ($style.TargetType)
            $probe.Style = $style
            $holder = $modeWindow.FindName('ActionsList')
            [void]$modeWindow.FindName('Page_Actions').Children.Add($probe)
            $size = [Math]::Max([double]$(if ([double]::IsNaN($probe.Height)) { 0 } else { $probe.Height }), [double]$probe.MinHeight)
            Assert-Equal ($size -ge 40) $true "$mode`: style $styleKey has a click area of at least 40 pixels"
            $focusKey = $(if ($styleKey -eq 'ChipButton') { 'SelfXFocusPill' } else { 'SelfXFocus' })
            Assert-Equal ($probe.FocusVisualStyle -eq $modeWindow.FindResource($focusKey)) $true "$mode`: style $styleKey shows the focus ring of SelfX ($focusKey)"
            $modeWindow.FindName('Page_Actions').Children.Remove($probe)
        }
        $modeWindow.Close()
        foreach ($content in $dialogContents) {
            $probeDialog = New-SelfXDialog -Title 'Probe' -ContentXaml $content
            Assert-Equal ([System.Windows.Automation.AutomationProperties]::GetIsDialog($probeDialog)) $true "$mode`: dialog marked as dialog for screen readers"
            Assert-Equal ([System.Windows.Input.KeyboardNavigation]::GetTabNavigation($probeDialog)) 'Cycle' "$mode`: Tab stays inside the dialog"
            $probeDialog.Close()
        }
        foreach ($content in $standalone) {
            $part = [Windows.Markup.XamlReader]::Parse($content)
            $part.Resources.MergedDictionaries.Add($modeDictionary)
            Assert-Equal ($part -ne $null) $true "$mode`: XAML part loads"
        }
    }
    $Global:SelfX_Theme = $dictionary
    Assert-Equal ($dialogContents.Count -ge 7) $true 'Content of every dialog found (confirmation, apps, ticket, Copilot, help, settings, about)'

    foreach ($xamlText in $allXaml) {
        # Colors only from the theme dictionary (Branding.ps1): no color value, no named color in the XAML.
        Assert-Equal ($xamlText -match '(?<!&)#[0-9A-Fa-f]{6,8}\b') $false 'XAML has no color value (only DynamicResource of Branding.ps1)'
        Assert-Equal ($xamlText -match '="(White|Black|Red|Green|Blue|Yellow|Gray|Grey|Orange|Pink)"') $false 'XAML has no named color'
        # No element that loads code, types or data from elsewhere.
        Assert-Equal ($xamlText -match 'ObjectDataProvider|XmlDataProvider|x:Code|clr-namespace|x:Static|x:Type|ResourceDictionary\s+Source|pack://siteoforigin|<Frame|WebBrowser|MediaElement') $false 'XAML has no forbidden element (data providers, code, CLR types, external sources)'
        # Every button, switch and choice with its own content has a name for screen readers (WPF finds none in a template).
        foreach ($match in [regex]::Matches($xamlText, '<(Button|CheckBox|RadioButton)\b([^>]*?)(/?)>')) {
            if ($match.Groups[3].Value -eq '/') { continue }
            Assert-Equal ($match.Groups[2].Value.Contains('AutomationProperties.Name=')) $true "Element with content has a name for screen readers: $($match.Groups[2].Value.Trim())"
        }
        # No fixed height of a text and no click area below 40 pixels.
        foreach ($match in [regex]::Matches($xamlText, '<(TextBlock|Button|RadioButton|CheckBox|StackPanel|DockPanel|WrapPanel)\b[^>]*?\s(Height|MaxHeight)="[0-9]')) {
            throw "Fixed height on a $($match.Groups[1].Value): $($match.Value)"
        }
        foreach ($match in [regex]::Matches($xamlText, '<TextBox\b[^>]*?\s(Height|MaxHeight)="[0-9]+"[^>]*>')) {
            Assert-Equal ($match.Value -match 'Name="(TicketText|CopilotText|CopilotPreview)"' -and $match.Value.Contains('VerticalScrollBarVisibility="Auto"')) $true "Only the scrolling input boxes have a fixed height: $($match.Value)"
        }
        foreach ($match in [regex]::Matches($xamlText, '<(Button|RadioButton|CheckBox)\b[^>]*?\s(Width|Height)="([0-9]+)"')) {
            Assert-Equal ([int]$match.Groups[3].Value -ge 40) $true "Click area at least 40 pixels: $($match.Value)"
        }
        Assert-Equal ($xamlText -match 'IsDefault="True"[^>]*Name="DialogYes"|Name="DialogYes"[^>]*IsDefault') $false 'Confirmation has no default button'
        # Turning symbols only through the style BusyGlyph (it stops when Windows has animations off).
        Assert-Equal ([regex]::Matches($xamlText, 'RepeatBehavior="Forever"').Count -le $(if ($xamlText.Contains('x:Key="BusyGlyph"')) { 1 } else { 0 })) $true 'Endless animation only in BusyGlyph'
        Assert-Equal ($xamlText -match 'RoutedEvent="FrameworkElement.Loaded"') $false 'No animation that starts on its own when an element loads'
    }
    foreach ($old in 'MaxHeight="40"', 'MaxHeight="96"', 'Height="44"', 'Width="136"', 'Width="26"', 'MaxWidth="150"', 'MaxWidth="160"', 'LineHeight="20"') {
        Assert-Equal ($guiText.Contains($old)) $false "Fixed size removed: $old"
    }
    # Text sizes only from the type ramp; numbers only for symbols (Segoe Fluent Icons keep their size like in Windows).
    foreach ($xamlText in $allXaml) {
        foreach ($match in [regex]::Matches($xamlText, '<(\w+)\b[^>]*?FontSize="[0-9][^>]*>')) {
            Assert-Equal ($match.Value -match 'Glyph|Icons|Segoe Fluent') $true "Text size from the type ramp (DynamicResource Font...): $($match.Value)"
        }
    }

    # Focus, motion, live regions, headings and status in the styles and templates.
    Assert-Equal ($Global:SelfX_StylesXaml -match '(?s)x:Key="SelfXFocus".*FocusOuter.*FocusInner') $true 'Focus ring with two colors of its own'
    Assert-Equal ($Global:SelfX_StylesXaml -match '(?s)x:Key="BusyGlyph".*?<Setter Property="Text" Value="&#xE916;"/>.*?\(SystemParameters\.ClientAreaAnimation\)\}" Value="True".*?\(SystemParameters\.HighContrast\)\}" Value="False".*?&#xE895;') $true 'Running symbol: resting clock, turning only with animations of Windows and without high contrast'
    # Turning symbol (3.1.1): 24 fixed frames swap the whole RenderTransform; no transform is changed or cloned in place.
    $busyGuiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    # The package wizard reads the styles as one constant text (Get-WizardGuiSharedStyles): the frames are written out, nothing is filled in.
    Assert-Equal ([regex]::Matches($busyGuiText, '(?m)^\$Global:SelfX_StylesXaml\s*=').Count) 1 'Turning symbol: the styles are assigned once, as a constant text'
    Assert-Equal ($busyGuiText.Contains('RotateTransform.Angle)')) $false 'Turning symbol: no animation of the angle of a transform'
    $busyStyle = $window.FindResource('BusyGlyph')
    Assert-Equal (@($busyStyle.Setters | Where-Object { $_.Property -eq [System.Windows.UIElement]::RenderTransformProperty }).Count) 0 'Turning symbol: the style sets no transform (the resting clock stands upright)'
    $busySpin = @(@($busyStyle.Triggers)[0].EnterActions)[0].Storyboard
    $busyAnimation = @($busySpin.Children)[0]
    Assert-Equal ($busyAnimation -is [System.Windows.Media.Animation.ObjectAnimationUsingKeyFrames]) $true 'Turning symbol: key frames of whole objects'
    Assert-Equal ([System.Windows.Media.Animation.Storyboard]::GetTargetProperty($busyAnimation).Path) 'RenderTransform' 'Turning symbol: the animation sets the RenderTransform itself (simple path)'
    Assert-Equal "$($busyAnimation.Duration)/$($busyAnimation.RepeatBehavior)" '00:00:01.2000000/Forever' 'Turning symbol: one turn in 1.2 seconds, endless'
    $busyFrames = @($busyAnimation.KeyFrames)
    Assert-Equal $busyFrames.Count 24 'Turning symbol: 24 frames'
    Assert-Equal (($busyFrames | ForEach-Object { $_.Value.Angle }) -join ',') ((0..23 | ForEach-Object { 15 * $_ }) -join ',') 'Turning symbol: steps of 15 degrees'
    Assert-Equal (($busyFrames | ForEach-Object { [Math]::Round($_.KeyTime.TimeSpan.TotalMilliseconds) }) -join ',') ((0..23 | ForEach-Object { 50 * $_ }) -join ',') 'Turning symbol: one frame every 50 ms'
    Assert-Equal (@($busyFrames | Where-Object { -not $_.Value.IsFrozen }).Count) 0 'Turning symbol: the frames are fixed objects'

    # Negative test of the crash of 3.1.0: a frozen transform whose value does not sit on the element itself (in the window: the template
    # of a row that is drawn again; here: a resource reference) cannot be animated in place. The old animation of the angle fails with
    # "cannot animate an immutable object"; the frames swap the transform and work. The frozen transform itself never changes.
    function New-BusyTestTarget {
        $frozenTurn = [System.Windows.Media.RotateTransform]::new()
        $frozenTurn.Freeze()
        $target = [System.Windows.Controls.TextBlock]::new()
        $target.Resources['FrozenTurn'] = $frozenTurn
        $target.SetResourceReference([System.Windows.UIElement]::RenderTransformProperty, 'FrozenTurn')
        return $target
    }
    $oldSpin = [Windows.Markup.XamlReader]::Parse('<Storyboard xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1.2" RepeatBehavior="Forever"/></Storyboard>')
    $animationError = $null
    try { $oldSpin.Begin((New-BusyTestTarget), $true) } catch { $animationError = $_.Exception }
    Assert-Equal ($null -ne $animationError -and $animationError.GetBaseException() -is [System.InvalidOperationException]) $true 'Negative test: the old animation of the angle fails on a frozen transform'
    $newTarget = New-BusyTestTarget
    $frozenBefore = $newTarget.RenderTransform
    $newError = $null
    try { $busySpin.Begin($newTarget, $true); $busySpin.SeekAlignedToLastTick($newTarget, [timespan]::FromMilliseconds(300), [System.Windows.Media.Animation.TimeSeekOrigin]::BeginTime) } catch { $newError = $_.Exception }
    Assert-Equal ($null -eq $newError) $true 'Turning symbol: the frames start on the same frozen transform'
    Assert-Equal "$($newTarget.RenderTransform.Angle)/$($frozenBefore.Angle)" '90/0' 'Turning symbol: after 300 ms the symbol stands at 90 degrees, the frozen transform is unchanged'
    $busySpin.Stop($newTarget)

    # Display errors: an error of the animation system is marked handled and logged with its type only; every other error is not touched.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Test-SelfXDisplayError')))
    . ([scriptblock]::Create((Get-FunctionText $gui 'Invoke-SelfXDisplayErrorGuard')))
    Assert-Equal (Test-SelfXDisplayError $animationError) $true 'Display error: an error of the animation system'
    Assert-Equal (Test-SelfXDisplayError (New-Object System.InvalidOperationException 'other')) $false 'Display error: another InvalidOperationException is none'
    Assert-Equal (Test-SelfXDisplayError (New-Object System.ArgumentException 'other')) $false 'Display error: an ArgumentException is none'
    Assert-Equal "$(Test-SelfXDisplayError $null)/$(Test-SelfXDisplayError 'text')" 'False/False' 'Display error: nothing or a text is none'
    $guardLog = New-Object System.Collections.Generic.List[string]
    $displayArgs = [pscustomobject]@{ Exception = $animationError; Handled = $false }
    $otherArgs = [pscustomobject]@{ Exception = (New-Object System.ArgumentException 'C:\Users\someone\secret'); Handled = $false }
    & {
        function Write-SelfXLog { param($Message, $Level) $guardLog.Add("$Level|$Message") }
        Assert-Equal (Invoke-SelfXDisplayErrorGuard -ErrorArgs $displayArgs) $true 'Display error: the guard takes it'
        Assert-Equal (Invoke-SelfXDisplayErrorGuard -ErrorArgs $otherArgs) $false 'Display error: the guard leaves any other error'
        Assert-Equal (Invoke-SelfXDisplayErrorGuard -ErrorArgs $null) $false 'Display error: the guard without arguments does nothing'
    }
    Assert-Equal "$($displayArgs.Handled)/$($otherArgs.Handled)" 'True/False' 'Display error: only the display error is marked handled'
    Assert-Equal ($guardLog -join '#') 'Warning|Display error handled, the window stays open (InvalidOperationException).' 'Display error: one log line with the type only (no message, no path)'
    Assert-Equal ($busyGuiText.Contains('$Form.Dispatcher.Add_UnhandledException({ param($Sender, $DisplayError) [void](Invoke-SelfXDisplayErrorGuard -ErrorArgs $DisplayError) })')) $true 'Display error: the guard is registered on the dispatcher of the window'
    Assert-Equal ($busyGuiText.IndexOf('$Form.Dispatcher.Add_UnhandledException(') -lt $busyGuiText.IndexOf('[void]$Form.ShowDialog()')) $true 'Display error: the guard is registered before the window is shown'

    # Hint below the confirmation (3.1.1): the key and the answer are bold. The language text marks them with [b]...[/b]; the window splits
    # it into five runs (plain, bold, plain, bold, plain) and never reads a text as XAML.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Split-SelfXBoldText')))
    Assert-Equal ((Split-SelfXBoldText '[b]Esc[/b] cancels. Nothing happens without your “[b]Yes[/b]”.') -join '|') '|Esc| cancels. Nothing happens without your “|Yes|”.' 'Bold hint: five parts'
    Assert-Equal ((Split-SelfXBoldText 'Press [b]Esc[/b] to stop, [b]Yes[/b]') -join '|') 'Press |Esc| to stop, |Yes|' 'Bold hint: the last part may be empty'
    foreach ($case in @(
        @('', '||||'), @('Esc cancels.', 'Esc cancels.||||'), @('[b]Esc[/b] cancels.', 'Esc cancels.||||'), @('[b]Esc[/b] [b]Yes[/b] [b]No[/b]', 'Esc Yes No||||'),
        @('[b][b]Esc[/b][/b] and [b]Yes[/b]', 'Esc and Yes||||'), @('[b]Esc and [b]Yes[/b]', 'Esc and Yes||||'), @('[b][/b] and [b]Yes[/b]', ' and Yes||||'),
        @('<Run Text="x"/> [b]{0}[/b] &amp; [b]Yes[/b]', '<Run Text="x"/> |{0}| &amp; |Yes|'))) {
        Assert-Equal ((Split-SelfXBoldText $case[0]) -join '|') $case[1] "Bold hint: '$($case[0])'"
    }
    Assert-Equal (@(Split-SelfXBoldText 'x').Count) 5 'Bold hint: always five parts'
    Assert-Equal ($busyGuiText.Contains('$EscHintParts = Split-SelfXBoldText ([string](Get-SelfXString ''Flow_Confirm_EscHint''))') -and $busyGuiText.Contains('$Global:SelfX_Theme[''Str_Flow_Confirm_EscHint''] = -join $EscHintParts')) $true 'Bold hint: the window splits the text and keeps the plain text without marks'
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('{DynamicResource Str_Flow_Confirm_EscHint}')) $false 'Bold hint: no template shows the text with its marks'
    $hintRuns = [regex]::Match((Get-AssignedText $gui '$Global:SelfX_FlowXaml'), '<TextBlock Style="\{StaticResource Caption\}"[^>]*>((?:<Run [^>]*/>){5})</TextBlock>')
    Assert-Equal $hintRuns.Success $true 'Bold hint: five runs next to each other (no space between them)'
    Assert-Equal ([regex]::Matches($hintRuns.Value, 'FontWeight="Bold" Foreground="\{DynamicResource TextPrimary\}"').Count) 2 'Bold hint: the key and the answer bold in the main text color'
    foreach ($index in 0..4) { Assert-Equal ($hintRuns.Value.Contains("Str_Flow_Confirm_EscHint_$index")) $true "Bold hint: run $index" }
    foreach ($file in Get-ChildItem -LiteralPath "$sources\Languages" -Filter '*.xml') {
        $hintText = "$(([xml][IO.File]::ReadAllText($file.FullName)).SelfX_Language.UI.Flow_Confirm_EscHint)"
        $hintParts = @(Split-SelfXBoldText $hintText)
        Assert-Equal ($hintParts[1].Length -gt 0 -and $hintParts[3].Length -gt 0 -and -not ((-join $hintParts) -match '\[/?b\]')) $true "$($file.Name): the hint marks the key and the answer bold"
    }
    # In the dispatcher (where WPF draws the window): after a display error the next work item still runs, so the window stays open; any
    # other error still ends the dispatcher as before.
    $dispatcher = [System.Windows.Threading.Dispatcher]::CurrentDispatcher
    $guardHandler = [System.Windows.Threading.DispatcherUnhandledExceptionEventHandler]{ param($Sender, $DisplayError) [void](Invoke-SelfXDisplayErrorGuard -ErrorArgs $DisplayError) }
    $dispatcher.add_UnhandledException($guardHandler)
    try {
        $script:busyNext = $false
        $script:busyFrame = New-Object System.Windows.Threading.DispatcherFrame
        [void]$dispatcher.BeginInvoke([Action]{ $oldSpin.Begin((New-BusyTestTarget), $true) })
        [void]$dispatcher.BeginInvoke([Action]{ $script:busyNext = $true; $script:busyFrame.Continue = $false })
        $escaped = $null
        try { [System.Windows.Threading.Dispatcher]::PushFrame($script:busyFrame) } catch { $escaped = $_.Exception }
        Assert-Equal "$($null -eq $escaped)/$script:busyNext" 'True/True' 'Display error in the dispatcher: handled, the next work item runs (the window stays open)'
        $script:busyFrame = New-Object System.Windows.Threading.DispatcherFrame
        [void]$dispatcher.BeginInvoke([Action]{ throw (New-Object System.ArgumentException 'other') })
        [void]$dispatcher.BeginInvoke([Action]{ $script:busyFrame.Continue = $false })
        $escaped = $null
        try { [System.Windows.Threading.Dispatcher]::PushFrame($script:busyFrame) } catch { $escaped = $_.Exception }
        Assert-Equal ($null -ne $escaped -and $escaped.GetBaseException() -is [System.ArgumentException]) $true 'Any other error in the dispatcher is not hidden'
        $script:busyFrame = New-Object System.Windows.Threading.DispatcherFrame
        [void]$dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [Action]{ $script:busyFrame.Continue = $false })
        [System.Windows.Threading.Dispatcher]::PushFrame($script:busyFrame)
    } finally {
        $dispatcher.remove_UnhandledException($guardHandler)
    }
    Assert-Equal ($Global:SelfX_StylesXaml -match '(?s)x:Key="PageTitle".*?HeadingLevel" Value="Level1"') $true 'Page titles are headings of level 1'
    Assert-Equal ($Global:SelfX_StylesXaml -match '(?s)x:Key="CardTitle".*?HeadingLevel" Value="Level2"') $true 'Card titles are headings of level 2'
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('Name="RunningText"') -and $Global:SelfX_TemplatesXaml -match 'Name="RunningText"[^>]*LiveSetting="Polite"') $true '"Running" of an action is a live region'
    foreach ($live in 'InfoBar_Text', 'Status_BannerTitle', 'SysInfo_Status') {
        Assert-Equal ($main -match "Name=""$live""[^>]*LiveSetting=""Polite""") $true "$live is a live region"
        Assert-Equal ($guiText.Contains('$InfoBar_Text, $Status_BannerTitle, $SysInfo_Status')) $true "$live announces every new text"
    }
    foreach ($state in @('Pending', '&#xE7BA;', 'Str_Health_Pending'), @('Error', '&#xEA39;', 'Str_Health_Error'), @('Unknown', '&#xE9CE;', 'Str_Health_Unknown')) {
        Assert-Equal ($Global:SelfX_TemplatesXaml -match "(?s)Binding=""\{Binding Status\}"" Value=""$($state[0])"">\s*<Setter TargetName=""Chip""[^\r\n]*\r?\n[^\r\n]*\r?\n[^\r\n]*$($state[2])[^\r\n]*\r?\n[^\r\n]*$($state[1])") $true "Status $($state[0]): color, symbol and text"
    }
    Assert-Equal ($Global:SelfX_TemplatesXaml -match 'Name="ChipGlyph"[^>]*Text="&#xE73E;"' -and $Global:SelfX_TemplatesXaml -match 'Name="ChipText" Text="\{DynamicResource Str_Health_OK\}"') $true 'Status OK: color, symbol and text'
    Assert-Equal ($main -match '<TextBlock Name="ServiceDot" Style="\{StaticResource Glyph\}"') $true 'State of the service: symbol (no colored dot alone)'
    Assert-Equal ($guiText.Contains("`$ServiceDot.Text = [string][char]0xE73E") -and $guiText.Contains("`$ServiceDot.Text = [string][char]0xEA39")) $true 'State of the service: symbol per state next to the text'
    Assert-Equal ($guiText.Contains("[System.Windows.Automation.AutomationProperties]::SetHelpText(`$Nav_Status, `$Badge_Text)") -and $main -match 'Name="NavBadgeText"[^>]*Foreground="\{DynamicResource ErrSolidFg\}"') $true 'Badge: number and color, a sentence for screen readers, readable text color'
    $look = (Get-FunctionText $gui 'Show-SelfXMessageBar')
    Assert-Equal ($look.Contains("Info = @('InfoBg', 'AccentText', 0xE946); Success = @('OkBg', 'OkFg', 0xE930); Warning = @('WarnBg', 'WarnFg', 0xE7BA); Error = @('ErrBg', 'ErrFg', 0xEA39)")) $true 'Message bar: every kind has its own symbol next to the text'
    Assert-Equal ($look.IndexOf("`$InfoBar.Visibility = 'Visible'") -lt $look.IndexOf("`$InfoBar_Text.Text = `$Text")) $true 'Message bar: visible before the text is set (announced)'
    # High contrast mode: no company color, also not as caption color of Windows; the timer follows the mode and the text size.
    Assert-Equal ((Get-FunctionText $gui 'Update-SelfXWindowMaterial').Contains("If(`$Global:SelfX_HighContrast) { '' } Else { Get-SelfXText ""Brand_TitleBar_Color"" """" }")) $true 'High contrast: no company color as caption color'
    $setTheme = Get-FunctionText $gui 'Set-SelfXTheme'
    Assert-Equal ($setTheme.Contains('If($Global:SelfX_HighContrast) { $Colors = New-SelfXHighContrastColors }') -and $setTheme.Contains('-TextScale $Global:SelfX_TextScale')) $true 'Theme: system colors in the high contrast mode, sizes from the text size of Windows'
    Assert-Equal ((Get-FunctionText $gui 'Update-SelfXAutoTheme') -match 'HighContrast -ne \$Global:SelfX_HighContrast\) -or \(\(Get-SelfXTextScale\) -ne \$Global:SelfX_TextScale\)') $true 'A change of the high contrast mode or the text size is applied while the window is open'
    # Dialogs: the keyboard focus goes back after closing; the confirmation focuses its text.
    $newDialog = Get-FunctionText $gui 'New-SelfXDialog'
    Assert-Equal ($newDialog.Contains('$Global:SelfX_DialogOpeners[$Dialog] = [System.Windows.Input.Keyboard]::FocusedElement') -and $newDialog.Contains('Restore-SelfXFocus $Opener')) $true 'Dialogs give the keyboard focus back'
    Assert-Equal ($newDialog -match '\$Dialog\.Tag') $false 'The opener is not kept in Tag (the ticket and Copilot dialogs use Tag themselves)'
    # The opener of a dialog is found again when the dialog closes and is forgotten afterwards, also when the dialog sets its own Tag.
    $openerButton = New-Object System.Windows.Controls.Button
    $script:restored = $null
    function Restore-SelfXFocus { param($Element) $script:restored = $Element }
    $probeDialog = New-SelfXDialog -Title 'Opener' -ContentXaml '<TextBlock Text="x"/>'
    $Global:SelfX_DialogOpeners[$probeDialog] = $openerButton
    $probeDialog.Tag = 3
    $probeDialog.Close()
    Assert-Equal ([object]::ReferenceEquals($script:restored, $openerButton)) $true 'After closing, the focus goes to the element that opened the dialog, also when the dialog uses Tag'
    Assert-Equal $Global:SelfX_DialogOpeners.ContainsKey($probeDialog) $false 'The opener is forgotten after the dialog closed'
    Assert-Equal ((Get-FunctionText $gui 'Show-SelfXDialog').Contains("FindName('DialogText').Focus()")) $true 'Confirmation: the text has the focus first'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Restore-SelfXFocus')))
    Restore-SelfXFocus $null
    Restore-SelfXFocus 'not an element'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Send-SelfXLiveRegion')))
    Send-SelfXLiveRegion $null
    Send-SelfXLiveRegion (New-Object System.Windows.Controls.TextBlock)

    # Focus ring inside a ScrollViewer: the ring lies 4 pixels outside the element and the ScrollContentPresenter cuts at its edge, so
    # the element must keep 4 pixels to it (confirmation text, choice of an app, first tool tile, a language of the settings).
    function Test-FocusRingInside($Element, [string]$Label) {
        $presenter = $Element
        while ($presenter -and $presenter -isnot [System.Windows.Controls.ScrollContentPresenter]) { $presenter = [System.Windows.Media.VisualTreeHelper]::GetParent($presenter) }
        Assert-Equal ($null -ne $presenter) $true "$Label`: inside a ScrollViewer"
        $rect = $Element.TransformToAncestor($presenter).TransformBounds([System.Windows.Rect]::new(0, 0, $Element.ActualWidth, $Element.ActualHeight))
        $ring = [System.Windows.Rect]::new($rect.X - 4, $rect.Y - 4, $rect.Width + 8, $rect.Height + 8)
        $view = [System.Windows.Rect]::new(0, 0, $presenter.ActualWidth, $presenter.ActualHeight)
        Assert-Equal ($ring.Width -gt 8 -and $view.Contains($ring)) $true "$Label`: the focus ring ($ring) is not cut off ($view)"
    }
    $confirmContent = @($allXaml | Where-Object { $_.Contains('Name="DialogText"') -and $_.Contains('Name="DialogYes"') })[0]
    $confirm = New-SelfXDialog -Title 'Probe' -ContentXaml $confirmContent
    $confirm.FindName('DialogText').Text = 'Text of the confirmation'
    $confirm.Content.Measure([System.Windows.Size]::new(480, 800)); $confirm.Content.Arrange([System.Windows.Rect]::new(0, 0, 480, $confirm.Content.DesiredSize.Height))
    Test-FocusRingInside $confirm.FindName('DialogText') 'Confirmation text'
    $confirm.Close()
    $appsContent = @($allXaml | Where-Object { $_.Contains('Name="DialogApps"') })[0]
    $appsDialog = New-SelfXDialog -Title 'Probe' -ContentXaml $appsContent
    foreach ($appName in 'First app', 'Second app') {
        $choice = New-Object System.Windows.Controls.Button
        $choice.Style = $appsDialog.FindResource('BaseButton'); $choice.HorizontalAlignment = 'Stretch'; $choice.Margin = '0,0,0,6'; $choice.Content = $appName
        [void]$appsDialog.FindName('DialogApps').Children.Add($choice)
    }
    $appsDialog.Content.Measure([System.Windows.Size]::new(480, 800)); $appsDialog.Content.Arrange([System.Windows.Rect]::new(0, 0, 480, $appsDialog.Content.DesiredSize.Height))
    Test-FocusRingInside $appsDialog.FindName('DialogApps').Children[0] 'Choice of an app'
    $appsDialog.Close()
    $tileWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
    $tileWindow.Resources.MergedDictionaries.Add($dictionary)
    $tileWindow.FindName('Page_Actions').Visibility = 'Collapsed'; $tileWindow.FindName('Page_Info').Visibility = 'Visible'
    $tileWindow.Content.Measure([System.Windows.Size]::new(1000, 680)); $tileWindow.Content.Arrange([System.Windows.Rect]::new(0, 0, 1000, 680))
    Test-FocusRingInside $tileWindow.FindName('SysInfo_SyncApps') 'First tool tile'
    $tileWindow.Close()
    # First problem chip, the recommendation of the status head and "Show more solutions" on the start page (one ScrollViewer).
    $startWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
    $startWindow.Resources.MergedDictionaries.Add($dictionary)
    $probeChip = New-Object System.Windows.Controls.Button
    $probeChip.Style = $startWindow.FindResource('ChipButton'); $probeChip.Content = 'Teams will not start'
    [void]$startWindow.FindName('ProblemChips').Children.Add($probeChip)
    $startWindow.FindName('StatusHead_Action').Visibility = 'Visible'
    $startWindow.Content.Measure([System.Windows.Size]::new(1000, 680)); $startWindow.Content.Arrange([System.Windows.Rect]::new(0, 0, 1000, 680))
    Test-FocusRingInside $probeChip 'First problem chip'
    Test-FocusRingInside $startWindow.FindName('StatusHead_Action') 'Recommendation of the status head'
    Test-FocusRingInside $startWindow.FindName('Btn_MoreSolutions') 'Show more solutions'
    $startWindow.Close()
    # Status head at 200 % text size in a narrow content area: the recommendation moves below the sentence, the sentence keeps its width.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXStatusHeadLayout')))
    . ([scriptblock]::Create((Get-FunctionText $gui 'Update-SelfXStatusHeadLayout')))
    $wideDictionary = New-Object System.Windows.ResourceDictionary
    Set-SelfXThemeResources -Dictionary $wideDictionary -Colors (New-SelfXThemeColors -Theme Light -Accent $pink) -TextScale 200
    foreach ($case in @(@(360, 'Below'), @(1400, 'Side'))) {
        $headWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
        $headWindow.Resources.MergedDictionaries.Add($wideDictionary)
        $StatusHead_Grid = $headWindow.FindName('StatusHead_Grid'); $StatusHead_Action = $headWindow.FindName('StatusHead_Action')
        $headWindow.FindName('StatusHead_Text').Text = 'Я вижу 2 проблемы, которые могу исправить (2).'
        $headWindow.FindName('StatusHead_ActionText').Text = 'Посмотреть сейчас'
        $StatusHead_Action.Visibility = 'Visible'
        $head = $headWindow.FindName('StatusHead')
        foreach ($pass in 1, 2) {
            $head.Measure([System.Windows.Size]::new($case[0], 2000)); $head.Arrange([System.Windows.Rect]::new(0, 0, $case[0], $head.DesiredSize.Height))
            Update-SelfXStatusHeadLayout
        }
        # Moving the button changes the layout: measure the status head again (without a shown window there is no layout pass of its own).
        foreach ($element in $StatusHead_Grid, $head) { $element.InvalidateMeasure(); $element.InvalidateArrange() }
        $head.Measure([System.Windows.Size]::new($case[0], 2000)); $head.Arrange([System.Windows.Rect]::new(0, 0, $case[0], $head.DesiredSize.Height))
        $head.UpdateLayout()
        $row = [System.Windows.Controls.Grid]::GetRow($StatusHead_Action)
        Assert-Equal $(if ($row -eq 1) { 'Below' } else { 'Side' }) $case[1] "Status head at 200 % text size, $($case[0]) pixels wide: recommendation $($case[1])"
        $sentence = $headWindow.FindName('StatusHead_Text')
        Assert-Equal ($sentence.ActualWidth -ge ($case[0] - 32) / 2) $true "Status head at 200 %, $($case[0]) pixels: the sentence keeps at least half of the width ($([int]$sentence.ActualWidth))"
        $headWindow.Close()
    }
    # F7: hint of the search for some words in a drawn window (out of view, never activated) at 200 % text size, German and French: the
    # pointer to the device status stands above the hint, also in the order for screen readers; names and live regions; the help button;
    # the text wraps inside the card; without a device status no pointer; the keyboard focus stays in the search field.
    foreach ($hintFunction in 'Get-SelfXSearchWords', 'Test-SelfXActionMatch', 'Get-SelfXSearchHint', 'Update-SelfXSearchHintPanel') { . ([scriptblock]::Create((Get-FunctionText $gui $hintFunction))) }
    foreach ($hintCase in @(@('de', 'update hängt'), @('fr', 'mise à jour bloquée'))) {
        [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language $hintCase[0])
        $hintWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
        $hintWindow.Resources.MergedDictionaries.Add($wideDictionary)
        $hintWindow.WindowStyle = 'None'; $hintWindow.ShowActivated = $false; $hintWindow.ShowInTaskbar = $false; $hintWindow.WindowStartupLocation = 'Manual'
        $hintWindow.Left = -20000; $hintWindow.Top = -20000; $hintWindow.Width = 520; $hintWindow.Height = 1400
        foreach ($hintName in 'FilterTextBox', 'Nav_Status', 'Btn_Help', 'SearchHintPanel', 'NoResultsPanel', 'Btn_SearchHelp', 'StatusPointerPanel', 'NoResults_Text', 'StatusPointer_Text',
            'Btn_SearchClear', 'Btn_SearchStatus', 'Btn_SearchClear_Text', 'Btn_SearchHelp_Text', 'Btn_SearchStatus_Text') { Set-Variable -Name $hintName -Value $hintWindow.FindName($hintName) }
        $Btn_SearchClear_Text.Text = Get-SelfXString 'Search_Clear_Button'; $Btn_SearchHelp_Text.Text = Get-SelfXString 'Nav_Help_Text'; $Btn_SearchStatus_Text.Text = Get-SelfXString 'Search_Status_Button'
        $Nav_Status.Visibility = 'Visible'; $Btn_Help.Visibility = 'Visible'
        $Global:SelfX_FixSearchRows = @([pscustomobject]@{ Id = 'Fix_Updates'; Name = ''; ShortExplanation = ''; Keywords = [string[]]@($hintCase[1]) })
        $FilterTextBox.Text = $hintCase[1]
        $hintWindow.Show()
        [System.Windows.Input.FocusManager]::SetFocusedElement($hintWindow, $FilterTextBox)
        Update-SelfXSearchHintPanel -ShownCount 5 -Partial $true
        $hintWindow.UpdateLayout()
        $label = "Search hint for some words ($($hintCase[0]), 200 %)"
        Assert-Equal "$($SearchHintPanel.IsVisible)|$($StatusPointerPanel.IsVisible)|$($NoResultsPanel.IsVisible)|$($Btn_SearchHelp.IsVisible)" 'True|True|True|True' "$label`: card, pointer, hint and help button are shown"
        Assert-Equal $NoResults_Text.Text ([string](Get-SelfXString 'Search_Partial_Text')) "$label`: the text for some words"
        $pointerTop = $StatusPointerPanel.TranslatePoint([System.Windows.Point]::new(0, 0), $SearchHintPanel).Y
        $hintTop = $NoResultsPanel.TranslatePoint([System.Windows.Point]::new(0, 0), $SearchHintPanel).Y
        Assert-Equal ($pointerTop + $StatusPointerPanel.ActualHeight -le $hintTop) $true "$label`: the pointer stands above the hint ($([int]$pointerTop) / $([int]$hintTop))"
        # A Border and a StackPanel have no peer of their own: UI Automation and Tab follow the order of the visual tree below them.
        $owners = New-Object System.Collections.Generic.List[object]
        $walk = { param($Node) $owners.Add($Node); for ($c = 0; $c -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Node); $c++) { & $walk ([System.Windows.Media.VisualTreeHelper]::GetChild($Node, $c)) } }
        & $walk $SearchHintPanel
        $owners = $owners.ToArray()
        Assert-Equal ([array]::IndexOf($owners, $Btn_SearchStatus) -ge 0 -and [array]::IndexOf($owners, $Btn_SearchStatus) -lt [array]::IndexOf($owners, $NoResults_Text) -and [array]::IndexOf($owners, $NoResults_Text) -lt [array]::IndexOf($owners, $Btn_SearchHelp)) $true "$label`: order for screen readers and Tab: pointer, hint, buttons"
        foreach ($hintButton in @(@($Btn_SearchStatus, 'Search_Status_Button'), @($Btn_SearchClear, 'Search_Clear_Button'), @($Btn_SearchHelp, 'Nav_Help_Text'))) {
            Assert-Equal ([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($hintButton[0]).GetName()) ([string](Get-SelfXString $hintButton[1])) "$label`: name of $($hintButton[0].Name) for screen readers"
        }
        Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetLiveSetting($NoResults_Text))|$([System.Windows.Automation.AutomationProperties]::GetLiveSetting($StatusPointer_Text))" 'Polite|Polite' "$label`: both texts are live regions"
        $lineHeight = $NoResults_Text.FontSize * $NoResults_Text.FontFamily.LineSpacing
        Assert-Equal ($NoResults_Text.ActualHeight -ge 1.8 * $lineHeight -and $NoResults_Text.ActualWidth -le $NoResultsPanel.ActualWidth + 0.5) $true "$label`: the text wraps inside the card ($([int]$NoResults_Text.ActualWidth) px, $([Math]::Round($NoResults_Text.ActualHeight / $lineHeight, 1)) lines)"
        foreach ($hintText in $Btn_SearchClear_Text, $Btn_SearchHelp_Text, $Btn_SearchStatus_Text) { Assert-Equal ($hintText.ActualWidth -gt 0 -and ($hintText.DesiredSize.Width - $hintText.Margin.Left - $hintText.Margin.Right) -le $hintText.ActualWidth + 1) $true "$label`: $($hintText.Name) is not cut off" }
        Assert-Equal ([System.Windows.Input.FocusManager]::GetFocusedElement($hintWindow) -eq $FilterTextBox) $true "$label`: the focus stays in the search field"
        $Nav_Status.Visibility = 'Collapsed'
        Update-SelfXSearchHintPanel -ShownCount 5 -Partial $true
        $hintWindow.UpdateLayout()
        Assert-Equal "$($StatusPointerPanel.IsVisible)|$($NoResultsPanel.IsVisible)|$($NoResultsPanel.Margin.Top)" 'False|True|0' "$label`: without a device status no pointer and no space above the hint"
        $hintWindow.Close()
    }
    [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'en')
    # B44-R: "Fix all problems" in the banner of the device status at 200 % text size: below the text in a narrow page (the text keeps
    # at least half of the width), right of it in a wide one. Same rule as the status head (Get-SelfXStatusHeadLayout).
    . ([scriptblock]::Create((Get-FunctionText $gui 'Update-SelfXBannerLayout')))
    Assert-Equal ($guiText.Contains('$Status_Banner.Add_SizeChanged({ Update-SelfXBannerLayout })') -and $guiText.Contains('$Btn_FixAll.Add_SizeChanged({ Update-SelfXBannerLayout })')) $true 'Banner: the place of "Fix all problems" follows the width of the banner and of the button'
    foreach ($case in @(@(400, 'Bottom'), @(1400, 'Right'))) {
        $bannerWindow = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$main)))
        $bannerWindow.Resources.MergedDictionaries.Add($wideDictionary)
        $Status_Banner = $bannerWindow.FindName('Status_Banner'); $Btn_FixAll = $bannerWindow.FindName('Btn_FixAll')
        $bannerWindow.FindName('Status_BannerTitle').Text = 'Es gibt 4 Probleme auf deinem Gerät.'
        $bannerWindow.FindName('Btn_FixAll_Text').Text = 'Alle Probleme beheben'
        $Btn_FixAll.Visibility = 'Visible'
        foreach ($pass in 1, 2) {
            foreach ($element in $Btn_FixAll, $Status_Banner) { $element.InvalidateMeasure(); $element.InvalidateArrange() }
            $Status_Banner.Measure([System.Windows.Size]::new($case[0], 4000)); $Status_Banner.Arrange([System.Windows.Rect]::new(0, 0, $case[0], $Status_Banner.DesiredSize.Height))
            $Status_Banner.UpdateLayout()
            Update-SelfXBannerLayout
        }
        Assert-Equal ([string][System.Windows.Controls.DockPanel]::GetDock($Btn_FixAll)) $case[1] "Banner at 200 % text size, $($case[0]) pixels wide: Fix all problems $($case[1])"
        $bannerTitle = $bannerWindow.FindName('Status_BannerTitle')
        Assert-Equal ($bannerTitle.ActualWidth -ge ($case[0] - 40) / 2 - 40) $true "Banner at 200 %, $($case[0]) pixels: the text keeps about half of the width or more ($([int]$bannerTitle.ActualWidth))"
        $bannerWindow.Close()
    }
    $settingsContent = @($allXaml | Where-Object { $_.Contains('Name="LanguageList"') })[0]
    $settingsDialog = New-SelfXDialog -Title 'Probe' -ContentXaml $settingsContent
    $languageList = $settingsDialog.FindName('LanguageList')
    # Entries as Get-SelfXLanguageChoices makes them (Culture and Text).
    $languageChoices = @([pscustomobject]@{ Culture = 'Auto'; Text = 'Automatisch (Deutsch)' }, [pscustomobject]@{ Culture = 'de'; Text = 'Deutsch' }, [pscustomobject]@{ Culture = 'en'; Text = 'English' })
    $languageList.ItemsSource = $languageChoices
    $settingsDialog.Content.Measure([System.Windows.Size]::new(480, 1200)); $settingsDialog.Content.Arrange([System.Windows.Rect]::new(0, 0, 480, $settingsDialog.Content.DesiredSize.Height))
    Test-FocusRingInside ($languageList.ItemContainerGenerator.ContainerFromIndex(0)) 'Language in the settings'
    # B56: a screen reader reads every language by its visible text, not by the text of its data object ("@{Culture=en; Text=English}").
    # Checked on the item, on its own peer and on the peer that the list gives to UI Automation.
    $languagePeers = @(([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($languageList)).GetChildren())
    Assert-Equal $languagePeers.Count $languageChoices.Count 'B56: the language list has one UI Automation item per language'
    for ($languageIndex = 0; $languageIndex -lt $languageChoices.Count; $languageIndex++) {
        $languageText = $languageChoices[$languageIndex].Text
        $languageItem = $languageList.ItemContainerGenerator.ContainerFromIndex($languageIndex)
        Assert-Equal ([System.Windows.Automation.AutomationProperties]::GetName($languageItem)) $languageText "B56: language $languageText named by its text"
        Assert-Equal ([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($languageItem).GetName()) $languageText "B56: peer of the language $languageText"
        Assert-Equal $languagePeers[$languageIndex].GetName() $languageText "B56: UI Automation name of the language $languageText in the list"
    }
    $settingsDialog.Close()

    # Keyboard shortcuts (Get-SelfXKeyAction): a table of keys, modifiers and states.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXKeyAction')))
    foreach ($case in @(
            @('F', $true, $false, $false, $false, $false, $true, 'FocusSearch'), @('F', $false, $false, $false, $false, $false, $true, ''), @('F', $true, $true, $false, $false, $false, $true, ''),
            @('F1', $false, $false, $false, $false, $false, $true, 'Help'), @('F1', $false, $false, $false, $false, $false, $false, ''), @('F1', $true, $false, $false, $false, $false, $true, ''),
            @('Escape', $false, $false, $true, $true, $true, $true, 'ClearSearch'), @('Escape', $false, $false, $true, $false, $true, $true, 'CloseMessage'),
            @('Escape', $false, $false, $false, $true, $true, $true, 'CloseMessage'), @('Escape', $false, $false, $false, $false, $false, $true, ''),
            @('Enter', $false, $false, $true, $true, $true, $true, ''), @('Escape', $true, $false, $true, $true, $true, $true, ''))) {
        Assert-Equal (Get-SelfXKeyAction -Key $case[0] -Control $case[1] -Alt $case[2] -SearchFocused $case[3] -SearchHasText $case[4] -MessageVisible $case[5] -HelpAvailable $case[6]) $case[7] "Key $($case[0]) (Ctrl $($case[1]), Alt $($case[2]), search focused $($case[3]), text $($case[4]), message $($case[5]), help $($case[6]))"
    }
    # Guided run: Escape cancels an open confirmation first (also while the search has text or a message is shown); Enter never confirms.
    foreach ($case in @(@('Escape', $false, $false, 'CancelConfirm'), @('Escape', $true, $true, 'CancelConfirm'), @('Enter', $false, $false, ''), @('Escape', $false, $false, 'CancelConfirm'))) {
        Assert-Equal (Get-SelfXKeyAction -Key $case[0] -Control $false -Alt $false -SearchFocused $case[1] -SearchHasText $case[2] -MessageVisible $true -HelpAvailable $true -ConfirmOpen $true) $case[3] "Key $($case[0]) with an open confirmation"
    }
    Assert-Equal (Get-SelfXKeyAction -Key 'Escape' -Control $true -Alt $false -SearchFocused $false -SearchHasText $false -MessageVisible $false -HelpAvailable $true -ConfirmOpen $true) '' 'Ctrl+Escape does not cancel'
    Assert-Equal ($guiText.Contains("'CancelConfirm' { If(`$Global:SelfX_FixAllConfirm) { [void](Close-SelfXFixAllConfirm -Reason Cancel) } Else { Close-SelfXConfirm -Reason Cancel } }")) $true 'Escape with an open confirmation calls Close-SelfXConfirm -Reason Cancel (the question of Fix all problems: Close-SelfXFixAllConfirm)'
    Assert-Equal ($guiText.Contains('$Form.Add_PreviewKeyDown({') -and $guiText.Contains("'FocusSearch'  { If(`$Page_Actions.Visibility -ne 'Visible') { Show-SelfXPage 'Troubleshooting' }; [void]`$FilterTextBox.Focus(); `$FilterTextBox.SelectAll(); `$SearchBox.BringIntoView() }")) $true 'Ctrl+F goes to the search, selects its text and scrolls it into view'
    # Width of the navigation grows with the text size (texts wrap inside it).
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXNavWidth')))
    foreach ($case in @(100, $false, 220), @(150, $false, 250), @(200, $false, 280), @(225, $false, 280), @(999, $false, 220), @(100, $true, 60), @(150, $true, 66), @(200, $true, 76), @(225, $true, 81)) {
        Assert-Equal (Get-SelfXNavWidth -TextScale $case[0] -Narrow $case[1]) $case[2] "Navigation width at $($case[0]) % (narrow $($case[1]))"
    }
    # The width follows the longest word: never below the old width, at least as wide as needed, rounded up.
    foreach ($case in @(@(100, 150, 220), @(100, 230.2, 231), @(150, 200, 250), @(150, 300, 300), @(200, 0, 280), @(200, 340.5, 341))) {
        Assert-Equal (Get-SelfXNavWidth -TextScale $case[0] -Narrow $false -NeededWidth $case[1]) $case[2] "Navigation width at $($case[0]) % with a needed width of $($case[1])"
    }
    # Narrow: the buttons need more than the items (margin 16, padding, border 2 and the symbol): never below 60 and 36 plus the box.
    foreach ($case in @(@(100, 0, 60), @(100, 62, 62), @(150, 72, 72), @(200, 82, 82), @(225, 87, 87), @(200, 40, 76), @(100, 61.2, 62))) {
        Assert-Equal (Get-SelfXNavWidth -TextScale $case[0] -Narrow $true -NarrowNeededWidth $case[1]) $case[2] "Narrow navigation width at $($case[0]) % with a needed width of $($case[1])"
    }
    # Sizes of the symbols and the text: 16 pixels are 16, 24 and 32 at 100, 150 and 200 %.
    foreach ($case in @(@(16, 100, 16), @(16, 150, 24), @(16, 200, 32), @(20, 150, 30), @(20, 200, 40), @(13, 150, 19.5), @(16, 999, 16), @(16, 0, 16))) {
        Assert-Equal (Get-SelfXScaledSize -Base $case[0] -TextScale $case[1]) $case[2] "Size $($case[0]) at a text size of $($case[1]) %"
    }
    # The search shows Ctrl+F in its placeholder; the button that empties it says so.
    Assert-Equal ([string](Get-SelfXString 'Search_Hint_Shortcut' 'X')) 'X (Ctrl+F)' 'Placeholder of the search names Ctrl+F'
    Assert-Equal ([bool](Get-SelfXString 'Search_Clear_Name')) $true 'Name of the button that empties the search'

    # --- Language of the user (SelfX > Settings) --------------------------------------------------
    $languages = "$sources\Languages"
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'Auto' -UserLanguage 'fr' -LanguageFolder $languages) 'fr' 'User language wins'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'it' -UserLanguage 'Auto' -LanguageFolder $languages) 'it' 'Auto uses Tool_Language'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'it' -UserLanguage '' -LanguageFolder $languages) 'it' 'No user choice uses Tool_Language'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage '' -UserLanguage '' -LanguageFolder $languages) 'Auto' 'Empty Tool_Language means Auto'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'it' -UserLanguage 'fr' -AllowUserChoice $false -LanguageFolder $languages) 'it' 'Show_Language_Setting False ignores the user choice'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'Auto' -UserLanguage 'xx' -LanguageFolder $languages) 'Auto' 'Language without file is ignored'
    Assert-Equal (Resolve-SelfXLanguageSetting -ConfigLanguage 'Auto' -UserLanguage '..\..\x' -LanguageFolder $languages) 'Auto' 'Path in the user value is ignored'
    Assert-Equal (Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'de-CH') 'de' 'de-CH uses de.xml'
    Assert-Equal (Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'gsw-CH') 'de' 'Swiss German uses de.xml'
    Assert-Equal (Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'zh-TW') 'zh-Hant' 'zh-TW uses zh-Hant.xml'
    Assert-Equal (Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'fr') 'fr' 'Exact language file'
    Assert-Equal (Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'cs') 'de' 'Language without a file uses German (base language)'
    Assert-Equal (Initialize-SelfXLanguage -LanguageFolder $languages -Language 'cs').Culture 'de' 'No matching file: German is loaded'
    # The following checks use English again.
    [void](Initialize-SelfXLanguage -LanguageFolder $languages -Language 'en')
    $list = @(Get-SelfXLanguageList -LanguageFolder $languages)
    Assert-Equal $list.Count @(Get-ChildItem -LiteralPath $languages -Filter '*.xml').Count 'Every language file is listed'
    Assert-Equal (($list | Where-Object Culture -eq 'de').Name) 'Deutsch' 'Languages are listed by their own name'
    Assert-Equal (($list | Where-Object Culture -eq 'ar').FlowDirection) 'RightToLeft' 'Right-to-left language'
    # B61: titles of cards and rows in a right-to-left window. A Latin bracket group gets a left-to-right mark before and after it.
    $lrm = [string][char]0x200E
    $arXml = New-Object System.Xml.XmlDocument; $arXml.XmlResolver = $null
    $arXml.Load((Join-Path $languages 'ar.xml'))
    $arDisk = $arXml.SelectSingleNode('//Health_Disk').InnerText
    Assert-Equal (Get-SelfXDisplayTitle -Text 'Disk (C:)' -FlowDirection 'LeftToRight') 'Disk (C:)' 'B61: left-to-right title unchanged'
    Assert-Equal (Get-SelfXDisplayTitle -Text "a${lrm}b" -FlowDirection 'LeftToRight') "a${lrm}b" 'B61: left-to-right text is returned as it is'
    Assert-Equal (Get-SelfXDisplayTitle -Text "$arDisk (C:)" -FlowDirection 'RightToLeft') "$arDisk $lrm(C:)$lrm" 'B61: Arabic title with a drive letter'
    Assert-Equal (Get-SelfXDisplayTitle -Text 'BitLocker (C:)' -FlowDirection 'RightToLeft') "BitLocker $lrm(C:)$lrm" 'B61: Latin title with a drive letter in a right-to-left window'
    Assert-Equal (Get-SelfXDisplayTitle -Text "$arDisk (chkdsk)" -FlowDirection 'RightToLeft') "$arDisk $lrm(chkdsk)$lrm" 'B61: Latin word in brackets'
    $arGroup = '(' + [string][char]0x0645 + [string][char]0x0631 + ' Defender)'
    Assert-Equal (Get-SelfXDisplayTitle -Text "$arDisk $arGroup" -FlowDirection 'RightToLeft') "$arDisk $arGroup" 'B61: a group with Arabic letters stays as it is'
    Assert-Equal (Get-SelfXDisplayTitle -Text "$arDisk ( )" -FlowDirection 'RightToLeft') "$arDisk ( )" 'B61: a group without letters or digits stays as it is'
    Assert-Equal (Get-SelfXDisplayTitle -Text $arDisk -FlowDirection 'RightToLeft') $arDisk 'B61: a title without brackets stays as it is'
    Assert-Equal (Get-SelfXDisplayTitle -Text '' -FlowDirection 'RightToLeft') '' 'B61: empty title'
    $bidiMarks = ([string][char]0x202E) + ([string][char]0x2066) + ([string][char]0x200F) + ([string][char]0x061C)
    Assert-Equal (Get-SelfXDisplayTitle -Text "Service (Spo${bidiMarks}oler)" -FlowDirection 'RightToLeft') "Service $lrm(Spooler)$lrm" 'B61: direction marks of the input are removed'
    Assert-Equal (Get-SelfXDisplayTitle -Text "Service ($lrm$lrm)" -FlowDirection 'RightToLeft') 'Service ()' 'B61: a group of only marks is no group'
    # The drawn order: in a right-to-left TextBlock the colon of "C:" must stay right of the C, and the opening bracket left of both.
    function Get-RtlCharacterX([string]$Text) {
        $probeText = New-Object System.Windows.Controls.TextBlock
        $probeText.FlowDirection = 'RightToLeft'; $probeText.FontFamily = 'Segoe UI'; $probeText.FontSize = 16; $probeText.Text = $Text
        $probeHost = New-Object System.Windows.Window
        $probeHost.Content = $probeText; $probeHost.Width = 600; $probeHost.Height = 120; $probeHost.ShowInTaskbar = $false
        $probeHost.WindowStyle = 'None'; $probeHost.ShowActivated = $false; $probeHost.Left = -5000; $probeHost.Top = -5000
        try {
            $probeHost.Show(); $probeText.UpdateLayout()
            $position = $probeText.ContentStart.GetInsertionPosition('Forward'); $x = @{}
            for ($i = 0; $i -lt $Text.Length; $i++) {
                $next = $position.GetNextInsertionPosition('Forward')
                # Right-to-left element: the X axis is mirrored, a larger value is further left.
                $x[$i] = - $position.GetCharacterRect('Forward').Left
                $position = $next
            }
            return $x
        } finally { $probeHost.Close() }
    }
    foreach ($case in @(@("$arDisk (C:)", 'Arabic title'), @('BitLocker (C:)', 'Latin title'))) {
        $shown = Get-SelfXDisplayTitle -Text $case[0] -FlowDirection 'RightToLeft'
        $x = Get-RtlCharacterX $shown
        $open = $shown.IndexOf('('); $c = $shown.IndexOf('C:'); $close = $shown.IndexOf(')')
        Assert-Equal ($x[$open] -lt $x[$c] -and $x[$c] -lt $x[$c + 1] -and $x[$c + 1] -lt $x[$close]) $true "B61: $($case[1]) with a drive letter is drawn as (C:) from left to right"
        $raw = Get-RtlCharacterX $case[0]
        $rawC = $case[0].IndexOf('C:')
        Assert-Equal ($raw[$rawC] -lt $raw[$rawC + 1]) $false "B61: without the marks WPF draws the colon of $($case[1]) left of the C (the case that the fix covers)"
    }
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<TextBlock Text="\{Binding Title\}" Style="\{StaticResource CardTitle\}"/>') $true 'B61: the row title of the solutions binds Title'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match '<TextBlock Text="\{Binding Title\}" Style="\{StaticResource CardTitle\}" Margin="12,1,8,0"/>') $true 'B61: the card title of the device status binds Title'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match 'Binding Property\}" Style="\{StaticResource CardTitle\}"') $false 'B61: no card title binds the plain Property'
    Assert-Equal (($list | ForEach-Object { $_.Name.ToLowerInvariant() }) -join '|') (($list | ForEach-Object { $_.Name.ToLowerInvariant() } | Sort-Object) -join '|') 'Languages are sorted by name'

    $Global:SelfX_LanguageFolder = $languages
    $Show_Language_Setting = $true
    $SelfX_UI_Language = [pscustomobject]@{ Culture = 'en' }
    $script:userSettings = @{}
    function Get-SelfXText($Name, $Default) { $Default }
    function Get-SelfXUserSetting { param($Name, $Default) if ($script:userSettings.ContainsKey($Name)) { $script:userSettings[$Name] } else { $Default } }
    function Set-SelfXUserSetting { param($Name, $Value) $script:userSettings[$Name] = $Value }
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXLanguageChoices')))
    # The test never signals a running status icon of the user.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXUserLanguage').Replace('Local\SelfX.Tray.Command', 'Local\SelfX.Test.' + [guid]::NewGuid().ToString('N'))))
    . ([scriptblock]::Create((Get-FunctionText $gui 'Test-SelfXRunActive')))
    $Global:SelfX_UserRuns = New-Object System.Collections.Generic.List[object]
    $Global:SelfX_Flows = @{}
    $Global:FreeSpace_Active = $false
    $choices = @(Get-SelfXLanguageChoices)
    Assert-Equal $choices[0].Culture 'Auto' 'Automatic is the first choice'
    # The test configuration has no Tool_Language: the default of SelfX is Auto, the display language of Windows (German on a German PC,
    # English on the CI runner).
    $defaultCulture = Get-SelfXLanguageFileCulture -LanguageFolder $languages -Language 'Auto'
    Assert-Equal $choices[0].Text (Get-SelfXString 'Settings_Language_Auto' (($list | Where-Object Culture -eq $defaultCulture).Name)) 'Automatic shows the default language'
    Assert-Equal $choices.Count ($list.Count + 1) 'All languages can be chosen'
    $Nav_Status = [pscustomobject]@{ IsChecked = $true }
    $Nav_Info = [pscustomobject]@{ IsChecked = $false }
    $Global:SvcAction_Running = $false
    $Global:FixAll_Active = $false
    $Global:SelfX_RestartPage = ''
    Assert-Equal (Set-SelfXUserLanguage 'en') $false 'Same language: no restart'
    Assert-Equal "$($script:userSettings['Language'])/$Global:SelfX_RestartPage" 'en/' 'Language is saved for the user'
    $Global:SvcAction_Running = $true
    Assert-Equal (Set-SelfXUserLanguage 'de') $false 'No restart while a repair runs'
    Assert-Equal "$($script:userSettings['Language'])/$Global:SelfX_RestartPage" 'de/' 'Language is saved for the next start'
    $Global:SvcAction_Running = $false
    # H5: a user action or a guided run that runs or waits for its check would lose its result.
    $Global:SelfX_UserRuns.Add([pscustomobject]@{ Name = 'Teams' })
    Assert-Equal (Set-SelfXUserLanguage 'fr') $false 'No restart while a user action runs'
    $Global:SelfX_UserRuns.Clear()
    $Global:SelfX_Flows = @{ 'H:Disk|C:' = [pscustomobject]@{ State = [pscustomobject]@{ Phase = 'Checking' } } }
    Assert-Equal (Set-SelfXUserLanguage 'fr') $false 'No restart while a guided run waits for its check'
    $Global:SelfX_Flows = @{}
    Assert-Equal (Set-SelfXUserLanguage 'fr') $true 'Other language restarts SelfX'
    Assert-Equal $Global:SelfX_RestartPage 'Status' 'Restart on the same page'
    $Global:SelfX_RestartPage = ''
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal ($guiText.Contains('$Global:SelfX_GuiMutex.ReleaseMutex()') -and $guiText.Contains('-Arguments "-Page $Global:SelfX_RestartPage"')) $true 'SelfX starts again after a change of the language'

    $settingsXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="LanguageList"') }, $true).Value
    $dialog = New-SelfXDialog -Title 'Settings' -ContentXaml $settingsXaml
    foreach ($name in 'LanguagePanel', 'LanguageList', 'LanguageHint', 'ThemePanel', 'AccentPanel', 'AccentPink', 'AccentBlue', 'AccentHint', 'TrayPanel', 'SettingsClose', 'SettingsAbout') { Assert-Equal ($dialog.FindName($name) -ne $null) $true "Settings dialog control $name" }
    $listBox = $dialog.FindName('LanguageList')
    $listBox.ItemsSource = $choices
    $listBox.SelectedItem = $choices[1]
    Assert-Equal $listBox.SelectedItem.Culture $choices[1].Culture 'Language list selection'
    Assert-Equal (@('ThemeAuto', 'ThemeDark', 'ThemeLight' | Where-Object { $dialog.FindName($_) -ne $null }).Count) 3 'Theme choices Automatic, Dark and Light'
    $dialog.Close()

    # --- Theme Automatic: follows the app mode of Windows ------------------------------------------
    & {
        $script:appsLight = $null
        function Get-ItemProperty {
            # The window reads the whole key (a missing value is normal and logged nowhere); only this key is allowed.
            param($LiteralPath, $Path, $Name, $ErrorAction)
            $key = $(if ($LiteralPath) { $LiteralPath } else { $Path })
            if ($key -ne 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -or ($Name -and $Name -ne 'AppsUseLightTheme')) { throw "Unexpected registry read $key $Name" }
            if ($null -eq $script:appsLight) { return [pscustomobject]@{ SystemUsesLightTheme = 1 } }
            [pscustomobject]@{ AppsUseLightTheme = $script:appsLight }
        }
        foreach ($name in 'Get-SelfXSystemTheme', 'Resolve-SelfXTheme', 'Set-SelfXTheme', 'Update-SelfXAutoTheme', 'Update-SelfXWindowMaterial', 'Update-SelfXTitleBar') { . ([scriptblock]::Create((Get-FunctionText $gui $name))) }
        # B40: the tick of the timer also asks for the window icon (its drawing is tested in Test-AccentTray.ps1); here only counted.
        $script:iconTicks = 0
        function Update-SelfXWindowIcon { $script:iconTicks++ }
        $Global:SelfX_Accent = [System.Windows.Media.ColorConverter]::ConvertFromString('#003366')
        $script:appsLight = 0
        Assert-Equal (Resolve-SelfXTheme 'Auto') 'Dark' 'Automatic: Windows app mode dark'
        $script:appsLight = 1
        Assert-Equal (Resolve-SelfXTheme 'Auto') 'Light' 'Automatic: Windows app mode light'
        $script:appsLight = $null
        Assert-Equal (Resolve-SelfXTheme 'Auto') 'Light' 'Automatic without the Windows value uses light (Windows default)'
        Assert-Equal "$(Resolve-SelfXTheme 'Dark')/$(Resolve-SelfXTheme 'Light')/$(Resolve-SelfXTheme 'bad')" 'Dark/Light/Light' 'Fixed themes; unknown value follows Windows (Automatic)'
        $script:appsLight = 0
        Set-SelfXTheme 'Auto'
        Assert-Equal "$Global:SelfX_ThemeChoice/$Global:SelfX_CurrentTheme" 'Auto/Dark' 'Automatic applies the theme of Windows'
        $darkSurface = $Global:SelfX_Theme['Surface'].Color.ToString()
        $script:appsLight = 1
        Update-SelfXAutoTheme
        Assert-Equal "$Global:SelfX_ThemeChoice/$Global:SelfX_CurrentTheme" 'Auto/Light' 'Automatic follows a change of Windows while SelfX is open'
        Assert-Equal ($script:iconTicks -ge 1) $true 'B40: the tick of the timer asks for the window icon (accent and tone of the taskbar)'
        Assert-Equal ($Global:SelfX_Theme['Surface'].Color.ToString() -ne $darkSurface) $true 'Colors change with the Windows app mode'
        Set-SelfXTheme 'Dark'
        Update-SelfXAutoTheme
        Assert-Equal "$Global:SelfX_ThemeChoice/$Global:SelfX_CurrentTheme" 'Dark/Dark' 'A fixed theme ignores the Windows app mode'
        Set-SelfXTheme 'bad'
        Assert-Equal "$Global:SelfX_ThemeChoice/$Global:SelfX_CurrentTheme" 'Auto/Light' 'Unknown theme value uses Automatic'
    }
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    $toolConfig = [xml][IO.File]::ReadAllText("$sources\Tool_Config.xml")
    Assert-Equal "$($toolConfig.SelectSingleNode('//Tool_Theme').InnerText)/$($guiText.Contains('(Get-SelfXText "Tool_Theme" "Auto")'))" 'Auto/True' 'Default appearance is Automatic (Tool_Config and fallback)'
    Assert-Equal ($guiText.Contains("Set-SelfXUserSetting 'Theme' 'Auto'") -and $guiText.Contains('$Theme_Timer.Stop()')) $true 'Automatic is saved for the user; the theme timer stops when SelfX closes'
    Assert-Equal ((Get-SelfXString 'Settings_Theme_Auto') -ne 'Settings_Theme_Auto' -and (Get-SelfXString 'Settings_Theme_Auto_ToolTip') -ne 'Settings_Theme_Auto_ToolTip') $true 'Texts of Automatic'

    # --- Title bar painted by the window, help and settings in the navigation ------------------------
    & {
        [xml]$navXml = $main
        $win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $navXml))
        $win.Resources.MergedDictionaries.Add($dictionary)
        foreach ($name in 'TitleBand', 'TitleBar', 'TitleText', 'Btn_Help', 'Btn_Settings', 'NavTextHelp', 'NavTextSettings', 'NavText1', 'NavText2', 'NavText3', 'NavText4',
            'NavText5', 'NavText6', 'NavText7', 'ServiceText', 'NavColumn', 'NavBadge', 'Brand_Logo') { Set-Variable -Name $name -Value $win.FindName($name) }
        . "$sources\SelfXNative.ps1"
        . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXTitleBand')))
        # The band lies behind the title text and the title text uses TitleBarFg.
        $titleGrid = $TitleBand.Parent
        Assert-Equal ($titleGrid.Children.IndexOf($TitleBand) -lt $titleGrid.Children.IndexOf($TitleBar)) $true 'Title band lies behind the title text'
        Assert-Equal ([System.Windows.Controls.Grid]::GetRow($TitleBand)) 0 'Title band is in the title row'
        $Form = [pscustomobject]@{ FlowDirection = 'LeftToRight' }
        # Without the library nothing is applied, so the window paints its title bar: opaque left of the caption buttons, their place free.
        $Global:SelfX_CaptionApplied = (Set-SelfXWindowMaterial -Handle ([IntPtr]::new(1)) -Mode Mica -DarkFrame $true -CaptionColor 0x0072BC).CaptionApplied
        Assert-Equal $Global:SelfX_CaptionApplied $false 'Title band: without the library the caption color does not work'
        Set-SelfXTitleBand -Reserve 153
        Assert-Equal "$($TitleBand.Background.Color)/$($TitleBand.Background.Color.A)" "$($dictionary['TitleBarBg'].Color)/255" 'Title band: without the library opaque in TitleBarBg'
        Assert-Equal "$($TitleBand.Margin)" '0,0,153,0' 'Title band: the place of the caption buttons stays free'
        $Form.FlowDirection = 'RightToLeft'
        Set-SelfXTitleBand -Reserve 153
        Assert-Equal "$($TitleBand.Margin)" '153,0,0,0' 'Title band: right to left keeps the physical right edge free (mirrored layout)'
        # A caption color that works: Windows paints the band, the title bar stays transparent.
        $Global:SelfX_CaptionApplied = $true
        Set-SelfXTitleBand -Reserve 153
        Assert-Equal "$($TitleBand.Background)/$($TitleBand.Margin)" '#00FFFFFF/0,0,0,0' 'Title band: with a working caption color the title bar is transparent'
        $Global:SelfX_CaptionApplied = $false
        $Form.FlowDirection = 'LeftToRight'
        # The title text is readable on the band: light and dark, with and without Brand_TitleBar_Color (WCAG contrast at least 4.5).
        function Get-TestLuminance($c) { $v = foreach ($x in $c.R, $c.G, $c.B) { $s = $x / 255; if ($s -le 0.03928) { $s / 12.92 } else { [Math]::Pow(($s + 0.055) / 1.055, 2.4) } }; 0.2126 * $v[0] + 0.7152 * $v[1] + 0.0722 * $v[2] }
        foreach ($theme in 'Light', 'Dark') {
            foreach ($brand in '#0072BC', '#E8F1FB', '#FFFF00', '#000000', '') {
                $colors = New-SelfXThemeColors -Theme $theme -Accent ([System.Windows.Media.ColorConverter]::ConvertFromString('#003366')) -TitleBarColor $brand
                $l1 = Get-TestLuminance $colors.TitleBarBg; $l2 = Get-TestLuminance $colors.TitleBarFg
                $ratio = ([Math]::Max($l1, $l2) + 0.05) / ([Math]::Min($l1, $l2) + 0.05)
                Assert-Equal ($ratio -ge 4.5) $true "Title text readable on the painted band ($theme, Brand_TitleBar_Color '$brand', contrast $([Math]::Round($ratio, 2)))"
            }
        }
        Assert-Equal ($TitleText.GetValue([System.Windows.Controls.TextBlock]::ForegroundProperty).Color) $dictionary['TitleBarFg'].Color 'Title text uses TitleBarFg'

        # Help and settings: texts, names for screen readers and visibility from Tool_Config.xml.
        $script:config = @{}
        function Get-SelfXText($Name, $Default) { if ($script:config.ContainsKey($Name)) { $script:config[$Name] } else { $Default } }
        . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXNavButtons')))
        Set-SelfXNavButtons
        Assert-Equal "$($Btn_Help.Visibility)/$($Btn_Settings.Visibility)" 'Visible/Visible' 'Navigation: help and settings are shown by default'
        foreach ($button in $Btn_Help, $Btn_Settings) {
            $automationName = [System.Windows.Automation.AutomationProperties]::GetName($button)
            Assert-Equal (-not [string]::IsNullOrWhiteSpace($automationName)) $true "Navigation: $($button.Name) has a name for screen readers ($automationName)"
        }
        $script:config['Show_Support_Button'] = 'False'
        Set-SelfXNavButtons
        Assert-Equal $Btn_Help.Visibility 'Collapsed' 'Navigation: Show_Support_Button False hides help and support'
        # R4-R: the settings are always shown: the switch of detailed logging (and the note of the policy) is always part of them.
        foreach ($themeOn in $true, $false) {
            foreach ($trayOn in $true, $false) {
                foreach ($aboutOn in $true, $false) {
                    $Show_Theme_Setting = $themeOn; $Show_Tray_Setting = $trayOn
                    $script:config['Show_About_Button'] = "$aboutOn"
                    Set-SelfXNavButtons
                    Assert-Equal $Btn_Settings.Visibility 'Visible' "Navigation: settings with appearance $themeOn, status icon $trayOn, information $aboutOn"
                }
            }
        }
        $script:config.Clear()
        $Show_Theme_Setting = $true; $Show_Tray_Setting = $true
        Set-SelfXNavButtons
        # Narrow window (below 900): the navigation shows only icons, also for help and settings.
        $Brand_Logo_Image = $null
        . ([scriptblock]::Create((Get-FunctionText $gui 'Update-SelfXLayout')))
        . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXNavWidth')))
        . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXLongestWordWidth')))
        . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXNavNeededWidth')))
        . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXNavNarrowNeededWidth')))
        $Global:SelfX_TextScale = 100
        $Form = [pscustomobject]@{ ActualWidth = 899; FlowDirection = 'LeftToRight' }
        Update-SelfXLayout
        Assert-Equal "$($NavTextHelp.Visibility)/$($NavTextSettings.Visibility)/$($NavColumn.Width)" 'Collapsed/Collapsed/62' 'Narrow navigation hides the texts of help and settings'
        $Form.ActualWidth = 900
        Update-SelfXLayout
        Assert-Equal "$($NavTextHelp.Visibility)/$($NavTextSettings.Visibility)/$($NavColumn.Width)" 'Visible/Visible/220' 'Wide navigation shows the texts of help and settings'
        # Badge of the device status (two digits): never cut off, inside the item of the navigation, narrow below the symbol, wide right of
        # the text; at a text size of 100, 200 and 225 % (the window is measured and arranged, not shown).
        $navStatus = $win.FindName('Nav_Status')
        $win.FindName('NavBadgeText').Text = '12'
        $NavText2.Text = 'Device status'
        $NavBadge.Visibility = 'Visible'
        foreach ($scale in 100, 200, 225) {
            Set-SelfXTypeResources -Dictionary $dictionary -TextScale $scale
            $Global:SelfX_TextScale = $scale
            foreach ($width in 899, 900) {
                $Form.ActualWidth = $width
                Update-SelfXLayout
                # Without a shown window WPF measures the parents of a changed element only when they are invalid themselves.
                $invalid = $win.FindName('NavBadgeText')
                while ($invalid) { if ($invalid -is [System.Windows.UIElement]) { $invalid.InvalidateMeasure() }; $invalid = [System.Windows.Media.VisualTreeHelper]::GetParent($invalid) }
                $win.Content.Measure([System.Windows.Size]::new($width, 680))
                $win.Content.Arrange([System.Windows.Rect]::new(0, 0, $width, 680))
                $badgeRect = $NavBadge.TransformToAncestor($navStatus).TransformBounds([System.Windows.Rect]::new(0, 0, $NavBadge.ActualWidth, $NavBadge.ActualHeight))
                $itemRect = [System.Windows.Rect]::new(0, 0, $navStatus.ActualWidth, $navStatus.ActualHeight)
                $label = "Badge at $scale % and $width pixels"
                Assert-Equal ($null -eq [System.Windows.Controls.Primitives.LayoutInformation]::GetLayoutClip($NavBadge)) $true "$label`: not cut off"
                $need = $NavBadge.DesiredSize.Width - $NavBadge.Margin.Left - $NavBadge.Margin.Right
                Assert-Equal ($NavBadge.ActualWidth -ge $need - 0.5) $true "$label`: as wide as it needs ($($NavBadge.ActualWidth) of $need)"
                Assert-Equal ($itemRect.Contains($badgeRect)) $true "$label`: inside the item ($badgeRect in $itemRect)"
                if ($width -lt 900) {
                    Assert-Equal ([System.Windows.Controls.DockPanel]::GetDock($NavBadge)) 'Bottom' "$label`: below the symbol"
                } else {
                    $textRect = $NavText2.TransformToAncestor($navStatus).TransformBounds([System.Windows.Rect]::new(0, 0, $NavText2.ActualWidth, $NavText2.ActualHeight))
                    Assert-Equal ($badgeRect.Left -ge $textRect.Right) $true "$label`: right of the text, no overlap"
                    Assert-Equal "$($NavBadge.Margin)" '8,0,0,0' "$label`: the gap to the text stays"
                }
            }
        }
        # B35: no word of the navigation breaks inside the word at 100, 150 and 200 % text size, in every language that separates words with
        # spaces (the widest real words: "Systeminformationen", "Probleemoplossing"); a probe measures each word without wrapping, the
        # text of the item must be at least as wide. The window is measured and arranged, not shown.
        $Form.ActualWidth = 1100
        $buttons = foreach ($name in 'Btn_Ticket', 'Btn_Copilot', 'Btn_Wiki', 'Btn_Help', 'Btn_Settings') { $win.FindName($name) }
        foreach ($button in $buttons) { $button.Visibility = 'Visible'; Set-Variable -Name $button.Name -Value $button }
        $Btn_SendLogs = $win.FindName('Btn_SendLogs'); $NavBadgeText = $win.FindName('NavBadgeText')
        $navTexts = [ordered]@{
            NavText1 = 'Troubleshooting_Tab_Text'; NavText2 = 'Nav_Status_Text'; NavText3 = 'SystemInfo_Tab_Text'; NavText4 = 'SystemInfo_SendLogs_Text'
            NavText5 = 'Help_Ticket_Text'; NavText6 = 'Copilot_Row_Label'; NavText7 = 'Wiki_Row_Label'; NavTextHelp = 'Nav_Help_Text'; NavTextSettings = 'Settings_Title'
        }
        function Get-TestWordWidth($Element, [string]$Word) {
            $probe = [System.Windows.Controls.TextBlock]::new()
            $probe.Text = $Word; $probe.FontFamily = $Element.FontFamily; $probe.FontSize = $Element.FontSize; $probe.FontWeight = [System.Windows.FontWeights]::SemiBold
            $probe.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
            return $probe.DesiredSize.Width
        }
        # Languages without spaces between the words: WPF breaks Japanese and Chinese between characters, so the unit is the widest character
        # (text element); Thai is broken at any character by WPF (also inside a syllable), its unit stays the whole word (remaining risk).
        function Get-TestUnits([string]$Text) {
            foreach ($word in ($Text -split '\s+')) {
                if (-not $word) { continue }
                if ($word -match '^[\u3000-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]+$') { $e = [System.Globalization.StringInfo]::GetTextElementEnumerator($word); while ($e.MoveNext()) { [string]$e.Current } } else { $word }
            }
        }
        $allLanguages = @(Get-ChildItem "$sources\Languages" -Filter '*.xml' | ForEach-Object { $_.BaseName })
        # B35 review: Japanese and Chinese text without spaces counts per character, Thai as a whole word.
        $probeBlock = [System.Windows.Controls.TextBlock]::new(); $probeBlock.FontSize = 20
        $whole = Get-TestWordWidth $probeBlock 'トラブルシューティング'
        $unit = (@('ト', 'ラ', 'ブ', 'ル', 'シ', 'ュ', 'ー', 'テ', 'ィ', 'ン', 'グ') | ForEach-Object { Get-TestWordWidth $probeBlock $_ } | Measure-Object -Maximum).Maximum
        Assert-Equal ([Math]::Abs((Get-SelfXLongestWordWidth $probeBlock 'トラブルシューティング') - $unit) -lt 0.5) $true "Longest unit of Japanese text without spaces is its widest character ($unit, not $whole)"
        Assert-Equal ([Math]::Abs((Get-SelfXLongestWordWidth $probeBlock '设备状态 Copilot 设置') - [Math]::Max((Get-TestWordWidth $probeBlock 'Copilot'), (Get-TestWordWidth $probeBlock '备'))) -lt 0.5) $true 'Longest unit of mixed Chinese and Latin text'
        $thai = Get-TestWordWidth $probeBlock 'การแก้ไขปัญหา'
        Assert-Equal ([Math]::Abs((Get-SelfXLongestWordWidth $probeBlock 'การแก้ไขปัญหา') - $thai) -lt 0.5) $true "Longest unit of Thai text stays the whole word ($thai)"
        $wrapLanguages = @($allLanguages | Where-Object { $_ -notmatch '^(th|ja|zh)' })
        Assert-Equal ($wrapLanguages.Count -ge 18) $true "Navigation words: $($wrapLanguages.Count) languages with spaces between the words"
        Assert-Equal (($allLanguages | Where-Object { $_ -match '^(th|ja|zh)' }).Count) 4 'Navigation words: Thai, Japanese and two Chinese files have their own expectation'
        foreach ($scale in 100, 150, 200) {
            Set-SelfXTypeResources -Dictionary $dictionary -TextScale $scale
            $Global:SelfX_TextScale = $scale
            foreach ($language in $allLanguages) {
                [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language $language)
                foreach ($pair in $navTexts.GetEnumerator()) { (Get-Variable -Name $pair.Key -ValueOnly).Text = Get-SelfXString $pair.Value }
                Update-SelfXLayout
                foreach ($pair in $navTexts.GetEnumerator()) {
                    $invalid = Get-Variable -Name $pair.Key -ValueOnly
                    while ($invalid) { if ($invalid -is [System.Windows.UIElement]) { $invalid.InvalidateMeasure() }; $invalid = [System.Windows.Media.VisualTreeHelper]::GetParent($invalid) }
                }
                $win.Content.Measure([System.Windows.Size]::new(1100, 680))
                $win.Content.Arrange([System.Windows.Rect]::new(0, 0, 1100, 680))
                # Thai at 200 % may need more than 40 % of the window: then the navigation shows only the symbols (nothing is cut off).
                $mayShrink = ($language -eq 'th') -and ($scale -eq 200)
                if (-not $mayShrink) { Assert-Equal "$($NavTextHelp.Visibility)" 'Visible' "Navigation at $scale % and 1100 pixels ($language) stays wide" }
                if ($NavTextHelp.Visibility -ne 'Visible') { continue }
                foreach ($pair in $navTexts.GetEnumerator()) {
                    $element = Get-Variable -Name $pair.Key -ValueOnly
                    $widest = (@(Get-TestUnits $element.Text) | ForEach-Object { Get-TestWordWidth $element $_ } | Measure-Object -Maximum).Maximum
                    Assert-Equal ($element.ActualWidth -ge $widest - 0.5) $true "Navigation at $scale % ($language, $($pair.Key)): longest word of '$($element.Text)' stays in one piece ($([Math]::Round($widest, 1)) of $([Math]::Round($element.ActualWidth, 1)))"
                }
            }
        }
        [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'en')
        # B35 review: the narrow navigation (icons only) shows the whole symbol of every item and button, at 100, 150, 200 and 225 % text
        # size: not cut off (no layout clip, as wide as the symbol alone) and inside its element and inside its content row.
        $Form.ActualWidth = 800
        $narrowElements = foreach ($name in 'Nav_Actions', 'Nav_Status', 'Nav_Info', 'Btn_Ticket', 'Btn_Copilot', 'Btn_Wiki', 'Btn_SendLogs', 'Btn_Help', 'Btn_Settings') { $win.FindName($name) }
        foreach ($scale in 100, 150, 200, 225) {
            Set-SelfXTypeResources -Dictionary $dictionary -TextScale $scale
            $Global:SelfX_TextScale = $scale
            Update-SelfXLayout
            foreach ($element in $narrowElements) {
                $invalid = $element
                while ($invalid) { if ($invalid -is [System.Windows.UIElement]) { $invalid.InvalidateMeasure() }; $invalid = [System.Windows.Media.VisualTreeHelper]::GetParent($invalid) }
            }
            $win.Content.Measure([System.Windows.Size]::new(800, 680))
            $win.Content.Arrange([System.Windows.Rect]::new(0, 0, 800, 680))
            Assert-Equal "$($NavTextHelp.Visibility)" 'Collapsed' "Narrow navigation at $scale %: icons only"
            foreach ($element in $narrowElements) {
                $row = $element.Content
                $glyph = @($row.Children | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.Text.Length -eq 1 })[0]
                $label = "Narrow navigation at $scale % ($($element.Name))"
                $probe = [System.Windows.Controls.TextBlock]::new()
                $probe.Text = $glyph.Text; $probe.FontFamily = $glyph.FontFamily; $probe.FontSize = $glyph.FontSize
                $probe.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
                Assert-Equal ($null -eq [System.Windows.Controls.Primitives.LayoutInformation]::GetLayoutClip($glyph)) $true "$label`: symbol not cut off (no layout clip)"
                Assert-Equal ($glyph.ActualWidth -ge $probe.DesiredSize.Width - 0.5) $true "$label`: symbol as wide as it needs ($($glyph.ActualWidth) of $($probe.DesiredSize.Width))"
                $glyphRect = $glyph.TransformToAncestor($element).TransformBounds([System.Windows.Rect]::new(0, 0, $glyph.ActualWidth, $glyph.ActualHeight))
                $rowRect = $row.TransformToAncestor($element).TransformBounds([System.Windows.Rect]::new(0, 0, $row.ActualWidth, $row.ActualHeight))
                $elementRect = [System.Windows.Rect]::new(0, 0, $element.ActualWidth, $element.ActualHeight)
                Assert-Equal ($glyphRect.Right -le $rowRect.Right + 0.5) $true "$label`: symbol inside its row ($glyphRect in $rowRect)"
                Assert-Equal ($elementRect.Contains($glyphRect)) $true "$label`: symbol inside the element ($glyphRect in $elementRect)"
            }
        }
        $Form.ActualWidth = 1100
        # B35 review: the counter of the device status appears (or gets a second digit) after the layout was made. The width made without it is
        # too narrow for it in some languages (measured: Italian, Portuguese, Indonesian and Bengali at 225 %), so the word next to it breaks; the status view therefore lays out again when the counter changes (checked below).
        [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'it')
        Set-SelfXTypeResources -Dictionary $dictionary -TextScale 225
        $Global:SelfX_TextScale = 225
        $Form.ActualWidth = 1100
        foreach ($pair in $navTexts.GetEnumerator()) { (Get-Variable -Name $pair.Key -ValueOnly).Text = Get-SelfXString $pair.Value }
        $NavBadge.Visibility = 'Collapsed'
        Update-SelfXLayout
        $widthWithoutCounter = $NavColumn.Width.Value
        $NavBadge.Visibility = 'Visible'; $NavBadgeText.Text = '12'
        $counterWidths = @{}
        foreach ($mode in 'WithoutLayout', 'WithLayout') {
            if ($mode -eq 'WithLayout') { Update-SelfXLayout }
            $invalid = $NavText2
            while ($invalid) { if ($invalid -is [System.Windows.UIElement]) { $invalid.InvalidateMeasure() }; $invalid = [System.Windows.Media.VisualTreeHelper]::GetParent($invalid) }
            $win.Content.Measure([System.Windows.Size]::new(1100, 680))
            $win.Content.Arrange([System.Windows.Rect]::new(0, 0, 1100, 680))
            $widestCounter = (@(Get-TestUnits $NavText2.Text) | ForEach-Object { Get-TestWordWidth $NavText2 $_ } | Measure-Object -Maximum).Maximum
            $counterWidths[$mode] = $NavText2.ActualWidth -ge $widestCounter - 0.5
        }
        Assert-Equal $counterWidths['WithoutLayout'] $false "Counter (it, 225 %): the width made without the counter ($widthWithoutCounter) is too narrow for the word next to it, so the layout has to be made again"
        Assert-Equal $counterWidths['WithLayout'] $true 'Counter (it, 225 %): after a new layout the word next to the counter is whole'
        # The status view lays the navigation out again when the counter appears, goes away or changes its number of digits, and only then.
        $statusViewText = Get-FunctionText $gui 'Update-SelfXStatusView'
        Assert-Equal ([regex]::Matches($statusViewText, '\{ Update-SelfXLayout \}').Count) 1 'Counter: the status view calls Update-SelfXLayout once'
        Assert-Equal ($statusViewText -match '(?s)\$BadgeDigitsBefore\s*=.*\$NavBadgeText\.Text\s*=.*-ne\s+\$BadgeDigitsBefore.*Update-SelfXLayout') $true 'Counter: the layout is made again only when the visibility or the number of digits changed (no call for each query)'
        $NavBadge.Visibility = 'Collapsed'
        [void](Initialize-SelfXLanguage -LanguageFolder "$sources\Languages" -Language 'en')
        Set-SelfXTypeResources -Dictionary $dictionary -TextScale 100
        $Global:SelfX_TextScale = 100
        $Form.ActualWidth = 1100
        foreach ($button in $buttons) { $button.Visibility = 'Collapsed' }
        # B36: the symbols of the navigation, the search and the information follow the text size (16 pixels and a box of 20 at 100 %).
        foreach ($scale in 100, 150, 200) {
            Set-SelfXTypeResources -Dictionary $dictionary -TextScale $scale
            $Global:SelfX_TextScale = $scale
            $navGlyph = $win.FindName('Nav_Actions').Content.Children[0]
            Assert-Equal "$($navGlyph.FontSize)/$($navGlyph.Width)" "$([Math]::Round(16 * $scale / 100, 1))/$([Math]::Round(20 * $scale / 100, 1))" "Symbol of the navigation at $scale %: size and box"
            $searchGlyph = $win.FindName('SearchBox').Child.Children[0]
            Assert-Equal "$($searchGlyph.FontSize)" "$([Math]::Round(13 * $scale / 100, 1))" "Symbol of the search at $scale %"
        }
        Assert-Equal ($main -match 'Text="&#xE946;" FontSize="14" Foreground="\{DynamicResource InfoIcon\}"') $false 'Symbol of the information button has no fixed size'
        # B69: the symbols of the status head, the hint bar and the button "Help and support" (no results) grow with the text as well.
        Assert-Equal "$($Script:SelfXTypeRamp['IconStatusHead'])/$($Script:SelfXTypeRamp['IconBar'])" '18/15' 'B69: the type ramp has IconStatusHead 18 and IconBar 15'
        foreach ($scale in 100, 150, 200, 225) {
            Set-SelfXTypeResources -Dictionary $dictionary -TextScale $scale
            $headGlyph = $win.FindName('StatusHead_Glyph')
            Assert-Equal "$($headGlyph.FontSize)" "$([Math]::Round(18 * $scale / 100, 1))" "B69: symbol of the status head at $scale %"
            $barGlyph = $win.FindName('InfoBar_Glyph')
            Assert-Equal "$($barGlyph.FontSize)" "$([Math]::Round(15 * $scale / 100, 1))" "B69: symbol of the hint bar at $scale %"
            $helpGlyph = $win.FindName('Btn_SearchHelp').Content.Children[0]
            Assert-Equal "$($helpGlyph.FontSize)" "$([Math]::Round(14 * $scale / 100, 1))" "B69: symbol of the button Help and support at $scale %"
        }
        Set-SelfXTypeResources -Dictionary $dictionary -TextScale 100
        $Global:SelfX_TextScale = 100
        $win.Close()

        # Settings: the information button follows Show_About_Button; after a new language that restarts SelfX it is greyed out and
        # no information opens.
        $script:aboutShown = 0; $script:formClosed = 0
        function Show-SelfXAboutDialog { $script:aboutShown++ }
        function Set-SelfXTrayEnabled { param($On) }
        $Form = [pscustomobject]@{ IsLoaded = $false; FlowDirection = 'LeftToRight'; Language = [System.Windows.Markup.XmlLanguage]::GetLanguage('en') }
        $Form | Add-Member ScriptMethod Close { $script:formClosed++ }
        $Show_Notify_Setting = $true
        $settingsText = (Get-FunctionText $gui 'Show-SelfXSettingsDialog').Replace('[void]$Dialog.ShowDialog()', '& $script:onShow $Dialog')
        Assert-Equal ($settingsText.Contains('& $script:onShow $Dialog')) $true 'Settings test: the dialog is never shown'
        . ([scriptblock]::Create($settingsText))
        # R1: the helpers of the switch "Detailed logging (24 hours)" (they read the switch of the user, nothing is written here).
        . ([scriptblock]::Create((Get-FunctionText $gui 'Update-SelfXVerboseHint')))
        . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXUserVerbose')))
        $clickAbout = { param($d) $d.FindName('SettingsAbout').RaiseEvent((New-Object System.Windows.RoutedEventArgs ([System.Windows.Controls.Button]::ClickEvent))) }
        $Global:SelfX_RestartPage = ''
        $Global:SelfX_Show_About = $false
        $script:onShow = { param($d) $script:aboutState = "$($d.FindName('SettingsAbout').Visibility)" }
        Show-SelfXSettingsDialog
        Assert-Equal $script:aboutState 'Collapsed' 'Settings: Show_About_Button False hides the information'
        $script:onShow = { param($d) $script:verboseState = "$($null -ne $d.FindName('VerboseSwitch'))/$($d.FindName('VerbosePanel').Visibility)/$(-not [string]::IsNullOrEmpty($d.FindName('VerboseLabel').Text))/$(-not [string]::IsNullOrEmpty($d.FindName('VerboseHint').Text))" }
        Show-SelfXSettingsDialog
        Assert-Equal $script:verboseState 'True/Visible/True/True' 'R1: the settings show the switch for detailed logging with its label and hint'
        $Global:SelfX_Show_About = $true
        $script:onShow = { param($d) $script:aboutState = "$($d.FindName('SettingsAbout').Visibility)/$($d.FindName('SettingsAbout').IsEnabled)"; & $clickAbout $d }
        Show-SelfXSettingsDialog
        Assert-Equal "$script:aboutState/$script:aboutShown/$script:formClosed" 'Visible/True/1/0' 'Settings: the information opens after the settings close'
        $script:onShow = {
            param($d)
            $languages = $d.FindName('LanguageList')
            $languages.SelectedItem = @($languages.ItemsSource | Where-Object { $_.Culture -notin 'Auto', 'en', $languages.SelectedItem.Culture })[0]
            $script:aboutState = "$($d.FindName('SettingsAbout').IsEnabled)"
            $Global:SelfX_OpenAbout = $true
        }
        Show-SelfXSettingsDialog
        Assert-Equal "$script:aboutState/$script:aboutShown/$script:formClosed/$Global:SelfX_RestartPage" 'False/1/1/Status' 'Settings: after a new language the information is greyed out, does not open, SelfX restarts'
        $Global:SelfX_RestartPage = ''
        $Global:SelfX_OpenAbout = $false
    }

    # --- Repairs are not blocked by the cached status read every minute ------------------------------
    . ([scriptblock]::Create((Get-FunctionText $gui 'Test-SelfXCheckRunning')))
    $Global:Health_Busy = $true; $Global:Health_Job = 'Cached'
    Assert-Equal (Test-SelfXCheckRunning) $false 'Reading the cached status does not block Fix, Fix all or Check all'
    $Global:Health_Job = 'Full'
    Assert-Equal (Test-SelfXCheckRunning) $true 'A running check blocks a repair (the service would answer BUSY)'
    $Global:Health_Busy = $false
    Assert-Equal (Test-SelfXCheckRunning) $false 'No check running'
    Assert-Equal ($guiText.Contains('If($Global:SvcAction_Running -or $Global:Health_Busy)') -or $guiText.Contains('If($Global:SvcAction_Running -or $Global:Health_Busy -or $Global:FixAll_Active)')) $false 'Status card and Fix all buttons use Test-SelfXCheckRunning'
    Assert-Equal ($guiText.Contains("`$Btn_CheckAll.Add_Click({ Start-SysInfoHealthCheck -Id '' -Name '' })")) $true 'Check all during a cached read is queued instead of ignored'

    $trayText = [IO.File]::ReadAllText("$sources\SelfX_Tray.ps1")
    Assert-Equal ($trayText.Contains('-Language $Global:Tray_Language_Setting')) $true 'Status icon uses the language of the user'
    Assert-Equal ($trayText -match '\(Get-TrayLanguageSetting\) -ne \$Global:Tray_Language_Setting') $true 'Status icon restarts after a change of the language'

    # --- Running actions: start button animated only while the action runs ------------------------
    # Taskbar: own AppUserModelID before the first window, so Windows shows the SelfX icon (not PowerShell).
    $guiSource = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal ($guiSource.IndexOf('[SelfX.SelfXNative]::SetProcessAppId($Global:SelfX_AppId)') -gt 0 -and
        $guiSource.IndexOf('[SelfX.SelfXNative]::SetProcessAppId($Global:SelfX_AppId)') -lt $guiSource.IndexOf('[Windows.Markup.XamlReader]::Load')) $true 'Own taskbar identity before the window is created'
    Assert-Equal ($guiSource.Contains('[SelfX.SelfXNative]::SetWindowIdentity($Handle, $Global:SelfX_AppId, $Command, $Tool_Name, "$Global:SelfX_Icon_Path,0")')) $true 'Pinned SelfX starts SelfX.exe (relaunch properties)'
    # The calls come from the built SelfXNative.dll (Test-NativeLoad.ps1); the window compiles nothing.
    Assert-Equal ($guiSource -match '(?im)^[^#\r\n]*-MemberDefinition') $false 'Taskbar identity without Add-Type'
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('<DataTrigger Binding="{Binding Running}" Value="True">')) $true 'Templates react on Running'
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('Name="RunSpin"') -and $Global:SelfX_TemplatesXaml.Contains('Name="FixSpin"')) $true 'Start and Fix buttons have a rotating icon'

    # --- B17, B21: names for screen readers of the buttons in the templates and of the items of the lists --------------------------
    # A button in a template is drawn once per row or card: without a name of its own, a screen reader reads "Start" or "Info" for every
    # row. A list item without a name is read as the text of its data object ("@{Property=...}"). Static check of the XAML and a check of
    # the loaded window; UI Automation itself reads the names in the UI Automation test below.
    $templateButtons = @($mainXml.SelectNodes("//*[local-name()='DataTemplate']//*[local-name()='Button']"))
    Assert-Equal ($templateButtons.Count -ge 10) $true "B17: the check finds the buttons of the templates ($($templateButtons.Count))"
    foreach ($button in $templateButtons) {
        $buttonName = "$($button.GetAttribute('Name'))"
        $buttonAutomation = "$($button.GetAttribute('AutomationProperties.Name'))"
        Assert-Equal ($buttonAutomation.Length -gt 0) $true "B17: the templated button '$buttonName' has AutomationProperties.Name"
        # Every button that stands once per solution or per card names its solution or card (a binding), never one text for all rows.
        if ($buttonName -in 'RunButton', 'InfoButton', 'Fix', 'CheckButton') {
            Assert-Equal ($buttonAutomation -cmatch '^\{Binding \w+\}$') $true "B17: the templated button '$buttonName' takes its name from the row or card (got '$buttonAutomation')"
        }
    }
    $infoNameSetters = @($mainXml.SelectNodes("//*[local-name()='Setter'][@TargetName='InfoButton'][@Property='AutomationProperties.Name']"))
    Assert-Equal $infoNameSetters.Count 1 'B17: one trigger changes the name of the info button (explanation open)'
    Assert-Equal "$($infoNameSetters[0].GetAttribute('Value'))" '{Binding InfoHideName}' 'B17: with the explanation open the name of the info button names the solution again'
    Assert-Equal ($Global:SelfX_TemplatesXaml.Contains('AutomationProperties.Name="{DynamicResource Str_Info_Show}"')) $false 'B17: the info button has no name that is the same for every row'
    Assert-Equal ($Global:SelfX_TemplatesXaml -match 'Name="RunButton"[^>]*AutomationProperties\.Name="\{DynamicResource') $false 'B17: the start button has no name that is the same for every row (the tooltip is its help text)'
    foreach ($list in @($mainXml.SelectNodes("//*[local-name()='ItemsControl']"))) {
        $hasTemplate = [bool]($list.HasAttribute('ItemTemplate') -or $list.SelectSingleNode("*[local-name()='ItemsControl.ItemTemplate']"))
        if (-not $hasTemplate) { continue }
        $listName = $(if ($list.HasAttribute('Name')) { $list.GetAttribute('Name') } else { 'inner list of a template' })
        Assert-Equal ("$($list.GetAttribute('ItemContainerStyle'))" -cmatch '^\{StaticResource \w+ItemContainer\}$') $true "B21: the list '$listName' gives its items a name (ItemContainerStyle with AutomationProperties.Name)"
    }
    foreach ($pair in @(@('ActionsList', 'ActionItemContainer'), @('StatusCards', 'CardItemContainer'), @('InfoCards', 'InfoCardItemContainer'))) {
        $itemStyle = $window.FindName($pair[0]).ItemContainerStyle
        Assert-Equal ($itemStyle -ne $null -and $itemStyle -eq $window.TryFindResource($pair[1])) $true "B21: $($pair[0]) uses the style $($pair[1])"
        $nameSetter = @($itemStyle.Setters | Where-Object { $_.Property -eq [System.Windows.Automation.AutomationProperties]::NameProperty })
        Assert-Equal $nameSetter.Count 1 "B21: the style $($pair[1]) sets the name for screen readers of the item"
    }
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXActionRunning')))
    $script:refreshes = 0
    $ActionsList = [pscustomobject]@{ Items = (New-Object PSObject) }
    # The rows are drawn again through Update-SelfXActionRows (B41); here only counted.
    function Update-SelfXActionRows { param([object[]]$Items, [switch]$Keep) if ($Keep) { $script:refreshes++ } }
    $script:alerts = New-Object System.Collections.Generic.List[string]
    $msgbar = New-Object PSObject
    foreach ($method in 'Clear', 'SetSuccessAlert', 'SetDangerAlert', 'SetInformationAlert', 'SetWarningAlert') {
        $msgbar | Add-Member ScriptMethod $method ([scriptblock]::Create("param(`$t) if ('$method' -ne 'Clear') { `$script:alerts.Add('$method') }"))
    }
    $script:timerStopped = $false
    # Guided run (26c-3): the result of a user action goes into its row (Complete-SelfXFlow), not into the message bar.
    $script:completed = New-Object System.Collections.Generic.List[string]
    function Complete-SelfXFlow { param($Key, $Status, $ExitCode, $Text = '', $Report = '') $script:completed.Add("$Key/$Status/$ExitCode"); $script:completedText = $Text }
    # The exit code of the missing folder of the session report (SupportReport.ps1).
    $supportAst = Get-ScriptAst "$sources\SupportReport.ps1"
    foreach ($fn in 'Get-SelfXSessionNoFolderExitCode', 'Get-SelfXSessionReportExitTextKey') { . ([scriptblock]::Create((Get-FunctionText $supportAst $fn))) }
    . "$sources\SelfXFlow.ps1"
    $Global:SelfX_Flows = @{ 'A:D_Citrix_Test' = [pscustomobject]@{ Plain = @{ NotNeeded = 'Not installed.' } }; 'A:D_Other_Test' = [pscustomobject]@{ Plain = @{} } }
    $UserRun_Timer = New-Object PSObject
    $UserRun_Timer | Add-Member ScriptMethod Stop { $script:timerStopped = $true }
    $tick = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -eq '$UserRun_Timer' -and $n.Member.Value -eq 'Add_Tick' }, $true)
    $userTick = $tick.Arguments[0].ScriptBlock.GetScriptBlock()
    function New-FakeProcess([bool]$Exited, [int]$Code) { $p = [pscustomobject]@{ HasExited = $Exited; ExitCode = $Code; Id = 1 }; $p | Add-Member ScriptMethod Dispose { }; $p }
    $rowA = [pscustomobject]@{ Name = 'Teams'; Running = $false; Id = 'D_Teams_Test' }
    $rowB = [pscustomobject]@{ Name = 'OneDrive'; Running = $false; Id = 'D_OneDrive_Test' }
    $Global:SelfX_UserRuns = New-Object System.Collections.Generic.List[object]
    $runA = [pscustomobject]@{ Row = $rowA; Process = (New-FakeProcess $false 0); Name = 'Teams'; Script = 'a.ps1'; FlowKey = 'A:D_Teams_Test' }
    $runB = [pscustomobject]@{ Row = $rowB; Process = (New-FakeProcess $false 1); Name = 'OneDrive'; Script = 'b.ps1'; FlowKey = 'A:D_OneDrive_Test' }
    $Global:SelfX_UserRuns.Add($runA); $Global:SelfX_UserRuns.Add($runB)
    Set-SelfXActionRunning $rowA $true; Set-SelfXActionRunning $rowB $true
    Assert-Equal "$($rowA.Running)/$($rowB.Running)/$script:refreshes" 'True/True/2' 'Started actions are shown as running'
    & $userTick
    Assert-Equal "$($rowA.Running)/$($rowB.Running)/$($script:alerts.Count)/$($script:completed.Count)" 'True/True/0/0' 'Actions stay running while their scripts run'
    $runA.Process.HasExited = $true
    & $userTick
    Assert-Equal "$($rowA.Running)/$($rowB.Running)/$($script:completed -join ',')/$($script:alerts.Count)/$script:timerStopped" 'False/True/A:D_Teams_Test/Success/0/0/False' 'Finished action (exit 0): button normal, result Success in its row'
    $runB.Process.HasExited = $true
    & $userTick
    Assert-Equal "$($rowB.Running)/$($script:completed[-1])/$script:timerStopped/$($Global:SelfX_UserRuns.Count)" 'False/A:D_OneDrive_Test/Failed/1/True/0' 'Failed action (exit 1): button normal, result Failed with the exit code, watching stops'
    # Exit code 3: "not needed" only for an action whose text group has a NotNeeded text (Citrix Workspace not installed).
    $rowC = [pscustomobject]@{ Name = 'Citrix'; Running = $false; Id = 'D_Citrix_Test' }
    $rowD = [pscustomobject]@{ Name = 'Other'; Running = $false; Id = 'D_Other_Test' }
    $Global:SelfX_UserRuns.Add([pscustomobject]@{ Row = $rowC; Process = (New-FakeProcess $true 3); Name = 'Citrix'; Script = 'c.ps1'; FlowKey = 'A:D_Citrix_Test' })
    $Global:SelfX_UserRuns.Add([pscustomobject]@{ Row = $rowD; Process = (New-FakeProcess $true 3); Name = 'Other'; Script = 'd.ps1'; FlowKey = 'A:D_Other_Test' })
    & $userTick
    Assert-Equal "$($script:completed[-2])|$($script:completed[-1])" 'A:D_Citrix_Test/NotNeeded/3|A:D_Other_Test/Failed/3' 'Exit code 3: not needed with a NotNeeded text, otherwise a failure'
    # R8b-R: the session report with the exit code of the missing folder shows Report_Folder_Failed_Text and stays a failure; exit 1 of the
    # same action and exit 4 of another user action keep the texts of their group.
    $folderText = [string](Get-SelfXString 'Report_Folder_Failed_Text')
    foreach ($case in @(@('D_Session4_Test', 'MailSessionReport', 4, $folderText), @('D_Session1_Test', 'MailSessionReport', 1, ''), @('D_Plain4_Test', '', 4, ''))) {
        $Global:SelfX_Flows["A:$($case[0])"] = [pscustomobject]@{ Plain = @{} }
        $script:completedText = '<none>'
        $Global:SelfX_UserRuns.Add([pscustomobject]@{ Row = [pscustomobject]@{ Name = $case[0]; Running = $true; Id = $case[0] }; Process = (New-FakeProcess $true $case[2]); Name = $case[0]; Script = 'x.ps1'; FlowKey = "A:$($case[0])"; PostAction = $case[1]; Started = [datetime]::Now })
        & $userTick
        Assert-Equal "$($script:completed[-1])|$script:completedText" "A:$($case[0])/Failed/$($case[2])|$($case[3])" "R8b-R: $($case[0]) (Post_Action '$($case[1])', exit $($case[2])) gives the expected text"
    }

    # --- Window: no empty catch, IsDefault only on the allowed buttons (step 26c-3) ---------------
    $emptyCatch = @($gui.FindAll({ param($n) $n -is [System.Management.Automation.Language.CatchClauseAst] -and $n.Body.Statements.Count -eq 0 }, $true))
    Assert-Equal $emptyCatch.Count 0 "Window: no empty catch block (lines $(($emptyCatch | ForEach-Object { $_.Extent.StartLineNumber }) -join ', '))"
    Assert-Equal ($guiSource -match '(?i)catch\s*\{\s*\}') $false 'Window: no empty catch block in a text for a background runspace either'
    foreach ($match in [regex]::Matches($guiSource, '<Button\b[^>]*\bIsDefault="True"[^>]*>')) {
        $buttonName = [regex]::Match($match.Value, 'Name="([^"]+)"').Groups[1].Value
        Assert-Equal ($buttonName -cin @('TicketOpen', 'CopilotNext', 'HelpClose', 'SettingsClose', 'AboutClose')) $true "IsDefault only on the allowed buttons: $buttonName"
    }

    # --- Every text used by the GUI and the tray icon exists in en.xml ----------------------------
    $en = New-Object System.Xml.XmlDocument
    $en.Load("$sources\Languages\en.xml")
    $keys = New-Object System.Collections.Generic.HashSet[string]
    foreach ($file in 'Self_X.ps1', 'SelfX_Tray.ps1') {
        $text = [IO.File]::ReadAllText("$sources\$file")
        foreach ($m in [regex]::Matches($text, "Get-SelfXString '([A-Za-z_]+)'")) { [void]$keys.Add($m.Groups[1].Value) }
        foreach ($m in [regex]::Matches($text, "@\('Str_[A-Za-z_]+', '([A-Za-z_]+)'\)")) { [void]$keys.Add($m.Groups[1].Value) }
    }
    foreach ($tool in 'SyncApps', 'SyncCompliance', 'CompanyPortal', 'QuickAssist', 'MdmDiagnostics', 'SendLogs') { [void]$keys.Add("SystemInfo_$($tool)_Text"); [void]$keys.Add("Tooltip_$tool") }
    Assert-Equal ($keys.Count -gt 60) $true 'Texts found in the scripts'
    foreach ($key in $keys) { Assert-Equal ($en.SelectSingleNode("/SelfX_Language/UI/$key") -ne $null) $true "en.xml contains $key" }

    # --- Per-user cache of the system information -------------------------------------------------
    $cachePath = Join-Path $temp 'SystemInfo.json'
    $items = @(
        New-SelfXInfoItem 'Device' 'Computer name' 'PC1'
        New-SelfXInfoItem 'Network' 'IPv4' @('10.0.0.1', '10.0.0.2')
        New-SelfXInfoItem 'Health status' 'Disk' 'Error - full' 'Error'
    )
    Save-SelfXSystemInfoCache -Items $items -Culture 'de' -Path $cachePath
    Assert-Equal (Test-Path "$cachePath.tmp") $false 'Cache written through a temporary file'
    $read = Read-SelfXSystemInfoCache -Culture 'de' -Path $cachePath
    Assert-Equal @($read.Items).Count 2 'Status rows are not cached'
    Assert-Equal $read.Items[1].Value '10.0.0.1, 10.0.0.2' 'Cached values'
    Assert-Equal (([datetime]::UtcNow - $read.CollectedAt.ToUniversalTime()).TotalMinutes -lt 5) $true 'Cache time'
    Assert-Equal $read.CollectedAt.Kind ([DateTimeKind]::Utc) 'Cache time is stored as UTC'
    Assert-Equal (Read-SelfXSystemInfoCache -Culture 'fr' -Path $cachePath) $null 'Cache of another language is ignored'
    [IO.File]::WriteAllText($cachePath, 'not json')
    Assert-Equal (Read-SelfXSystemInfoCache -Culture 'de' -Path $cachePath) $null 'Broken cache is ignored'

    # --- CIM adapters (SelfXNetwork.ps1): raw values as read on Windows 11 build 26300, converted to the Get-NetAdapter shape ---
    function New-RawAdapter($Name, $Description, $Index, $Operational, $Admin, $Disconnected, $Ndis, $NdisMedium, $Hardware, $Virtual, $VlanId = $null) {
        [pscustomobject]@{ Name = $Name; InterfaceDescription = $Description; InterfaceIndex = $Index; InterfaceOperationalStatus = $Operational; InterfaceAdminStatus = $Admin
            OperationalStatusDownMediaDisconnected = $Disconnected; NdisPhysicalMedium = $Ndis; NdisMedium = $NdisMedium; HardwareInterface = $Hardware; ConnectorPresent = $Hardware; Virtual = $Virtual; Hidden = $false; VlanID = $VlanId }
    }
    $rawBluetooth = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Bluetooth-Netzwerkverbindung' 'Bluetooth Device (Personal Area Network)' 16 2 1 $true 10 0 $false $true)
    $rawTunnel = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Mullvad' 'Mullvad Tunnel' 35 1 1 $false 0 19 $false $true)
    $rawEthernet = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet' 'Intel(R) Ethernet Controller X550' 13 1 1 $false 14 0 $true $false)
    $rawWifi = ConvertTo-SelfXNetAdapter (New-RawAdapter 'WLAN' 'Intel(R) Wi-Fi 6 AX200 160MHz' 5 2 1 $true 9 16 $true $false)
    $rawDisabled = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 2' 'Disabled NIC' 12 2 2 $false 14 0 $true $false)
    Assert-Equal "$($rawBluetooth.Status)|$($rawBluetooth.PhysicalMediaType)|$($rawBluetooth.MediaType)|$($rawBluetooth.ifIndex)" 'Disconnected|BlueTooth|802.3|16' 'CIM adapter: Bluetooth like Get-NetAdapter'
    Assert-Equal "$($rawTunnel.Status)|$($rawTunnel.PhysicalMediaType)|$($rawTunnel.MediaType)" 'Up|Unspecified|IP' 'CIM adapter: VPN tunnel like Get-NetAdapter'
    Assert-Equal "$($rawEthernet.Status)|$($rawEthernet.PhysicalMediaType)|$($rawEthernet.MediaType)|$($rawEthernet.HardwareInterface)" 'Up|802.3|802.3|True' 'CIM adapter: cable like Get-NetAdapter'
    Assert-Equal "$($rawWifi.Status)|$($rawWifi.PhysicalMediaType)|$($rawWifi.MediaType)" 'Disconnected|Native 802.11|Native 802.11' 'CIM adapter: Wi-Fi like Get-NetAdapter'
    Assert-Equal $rawDisabled.Status 'Disabled' 'CIM adapter: administratively disabled'
    # V1: VlanID of the CIM adapter (uint16): 1 to 4094 is a tag; 0, empty and out of range values are no tag (never guessed).
    Assert-Equal ($null -eq $rawEthernet.VlanID) $true 'CIM adapter: no VlanID field value gives no tag'
    foreach ($case in @(@(10, 10), @([uint16]4094, 4094), @([uint16]1, 1), @('12', 12), @(0, $null), @([uint16]0, $null), @(4095, $null), @(65535, $null), @(-5, $null), @('', $null), @('abc', $null), @('1e2', $null), @(' 7', $null), @('٣', $null), @($null, $null))) {
        $tag = ConvertTo-SelfXVlanId $case[0]
        Assert-Equal "$tag" "$($case[1])" "VLAN: value '$($case[0])' becomes '$($case[1])'"
        Assert-Equal ($null -eq $tag) ($null -eq $case[1]) "VLAN: value '$($case[0])' is a number or null"
    }
    $vlanTagged = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet' 'Intel(R) Ethernet Controller X550' 13 1 1 $false 14 0 $true $false ([uint16]20))
    Assert-Equal $vlanTagged.VlanID 20 'CIM adapter: VlanID is passed on as a number'
    $vlanOther = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 3' 'Second NIC' 14 1 1 $false 14 0 $true $false ([uint16]10))
    $vlanDown = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 4' 'Unplugged NIC' 15 2 1 $true 14 0 $true $false ([uint16]30))
    $vlanOff = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 5' 'Disabled NIC' 16 2 2 $false 14 0 $true $false ([uint16]40))
    $vlanDup = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 6' 'Third NIC' 17 1 1 $false 14 0 $true $false ([uint16]20))
    $vlanBad = ConvertTo-SelfXNetAdapter (New-RawAdapter 'Ethernet 7' 'Broken NIC' 18 1 1 $false 14 0 $true $false ([uint16]4095))
    Assert-Equal ((Get-SelfXVlanIds -Adapters @($vlanTagged, $vlanOther, $vlanDown, $vlanOff, $vlanDup, $vlanBad, $rawEthernet, $rawTunnel)) -join ',') '10,20' 'VLAN IDs: only adapters that are up, sorted, without duplicates and without unusable values'
    Assert-Equal @(Get-SelfXVlanIds -Adapters @($rawEthernet, $rawWifi, $rawTunnel)).Count 0 'VLAN IDs: adapters without a tag give an empty list'
    Assert-Equal @(Get-SelfXVlanIds -Adapters @($vlanDown, $vlanOff)).Count 0 'VLAN IDs: a tag on an adapter that is down or disabled is not shown'
    Assert-Equal @(Get-SelfXVlanIds -Adapters @()).Count 0 'VLAN IDs: empty adapter list'
    Assert-Equal @(Get-SelfXVlanIds -Adapters @($null, $null)).Count 0 'VLAN IDs: null entries are skipped'
    Assert-Equal @(Get-SelfXVlanIds).Count 0 'VLAN IDs: without a parameter'
    Assert-Equal @(Get-SelfXVlanIds -Adapters @([pscustomobject]@{ Status = 'Up'; VlanID = 'x' }, [pscustomobject]@{ Status = 'Up' })).Count 0 'VLAN IDs: an unreadable value or a missing property gives no tag'
    $c = Get-SelfXConnectionTypes -Adapters @($rawBluetooth, $rawTunnel, $rawEthernet, $rawWifi) -GatewayIndexes @(35, 13)
    Assert-Equal "$($c.Lan)|$($c.WiFi)|$($c.Wwan)" 'True|False|False' 'CIM adapters: cable is LAN, tunnel and disconnected Wi-Fi are not'
    function Get-CimInstance {
        param($Namespace, $ClassName, $ErrorAction)
        if ($ClassName -eq 'MSFT_NetAdapter') { return @((New-RawAdapter 'Ethernet' 'NIC' 13 1 1 $false 14 0 $true $false ([uint16]15)), ([pscustomobject]@{ Name = 'Old'; InterfaceDescription = 'Removed'; InterfaceIndex = 99; Hidden = $true })) }
        if ($ClassName -eq 'MSFT_NetRoute') { return @(
            [pscustomobject]@{ DestinationPrefix = '0.0.0.0/0'; InterfaceIndex = 13; NextHop = '10.0.0.1' }
            [pscustomobject]@{ DestinationPrefix = '::/0'; InterfaceIndex = 13; NextHop = 'fe80::1' }
            [pscustomobject]@{ DestinationPrefix = '0.0.0.0/0'; InterfaceIndex = 35; NextHop = '0.0.0.0' }
            [pscustomobject]@{ DestinationPrefix = '10.0.0.0/24'; InterfaceIndex = 5; NextHop = '10.0.0.1' }) }
        throw "unexpected class $ClassName"
    }
    Assert-Equal (@(Get-SelfXNetAdapters).Count) 1 'CIM adapters: hidden adapters (removed hardware) are left out'
    Assert-Equal (@(Get-SelfXNetAdapters)[0].VlanID) 15 'CIM adapters: VlanID comes from the class MSFT_NetAdapter'
    Assert-Equal ((Get-SelfXVlanIds -Adapters @(Get-SelfXNetAdapters)) -join ',') '15' 'CIM adapters: the VLAN ID of an adapter that is up is found'
    Assert-Equal ((Get-SelfXDefaultRouteInterfaceIndexes) -join ',') '13' 'CIM routes: only default routes with a real next hop'
    Assert-Equal ((Get-SelfXGatewayInterfaceIndexes) -join ',') '13' 'Gateway interface indexes come from CIM'
    Remove-Item Function:\Get-CimInstance

    # --- Connection types of the network section (adapters simulated, nothing is queried) --------
    function New-TestAdapter($Index, $Description, $Status, $Media, $Physical, $Ndis, [bool]$Hardware) {
        [pscustomobject]@{ ifIndex = $Index; InterfaceDescription = $Description; Status = $Status; MediaType = $Media; PhysicalMediaType = $Physical
            NdisPhysicalMedium = $Ndis; HardwareInterface = $Hardware; ConnectorPresent = $Hardware }
    }
    $vmNic = New-TestAdapter 4 'Microsoft Hyper-V Network Adapter' 'Up' '802.3' 'Unspecified' 0 $false
    $c = Get-SelfXConnectionTypes -Adapters @($vmNic) -GatewayIndexes @(4)
    Assert-Equal "$($c.Lan)/$($c.WiFi)/$($c.Wwan)" 'True/False/False' 'Virtual machine network adapter with default route is LAN'
    $c = Get-SelfXConnectionTypes -Adapters @($vmNic) -GatewayIndexes @()
    Assert-Equal $c.Lan $false 'Virtual adapter without default route is no LAN'
    $hostSwitch = New-TestAdapter 7 'Hyper-V Virtual Ethernet Adapter #2' 'Up' '802.3' 'Unspecified' 0 $false
    $wifi = New-TestAdapter 5 'Intel(R) Wi-Fi 6E AX211 160MHz' 'Up' 'Native 802.11' 'Native 802.11' 9 $true
    $c = Get-SelfXConnectionTypes -Adapters @($hostSwitch, $wifi) -GatewayIndexes @(7, 5)
    Assert-Equal "$($c.Lan)/$($c.WiFi)" 'False/True' 'Hyper-V host switch over Wi-Fi is no LAN'
    $cable = New-TestAdapter 11 'Realtek USB GbE Family Controller' 'Up' '802.3' '802.3' 14 $true
    Assert-Equal (Get-SelfXConnectionTypes -Adapters @($cable) -GatewayIndexes @()).Lan $true 'Network cable without default route is LAN'
    $cable.Status = 'Disconnected'
    Assert-Equal (Get-SelfXConnectionTypes -Adapters @($cable) -GatewayIndexes @(11)).Lan $false 'Disconnected cable is no LAN'
    $vpnNic = New-TestAdapter 20 'Cisco AnyConnect Secure Mobility Client Virtual Miniport Adapter' 'Up' '802.3' 'Unspecified' 0 $false
    $bluetooth = New-TestAdapter 10 'Bluetooth Device (Personal Area Network)' 'Up' '802.3' 'BlueTooth' 10 $false
    $c = Get-SelfXConnectionTypes -Adapters @($vpnNic, $bluetooth) -GatewayIndexes @(20, 10)
    Assert-Equal "$($c.Lan)/$($c.WiFi)/$($c.Wwan)" 'False/False/False' 'VPN tunnel and Bluetooth are no LAN'
    $wifiDirect = New-TestAdapter 30 'Microsoft Wi-Fi Direct Virtual Adapter' 'Up' 'Native 802.11' 'Native 802.11' 9 $false
    Assert-Equal (Get-SelfXConnectionTypes -Adapters @($wifiDirect) -GatewayIndexes @()).WiFi $false 'Wi-Fi Direct adapter is no Wi-Fi connection'
    $cellular = New-TestAdapter 42 'Fibocom L860-GL' 'Up' 'Wireless WAN' 'Wireless WAN' 8 $true
    Assert-Equal (Get-SelfXConnectionTypes -Adapters @($cellular) -GatewayIndexes @(42)).Wwan $true 'Mobile broadband'
    Assert-Equal (Get-SelfXConnectionTypes -Adapters @() -GatewayIndexes @()).Lan $false 'No adapters'

    # --- Last Intune sync: the OMA-DM time is local time despite its "Z" ---------------------------
    $sync = ConvertFrom-SelfXOmaDmTime '20261106T123322Z'
    Assert-Equal $sync.ToString('yyyy-MM-dd HH:mm:ss') '2026-11-06 12:33:22' 'OMA-DM time is not shifted by the UTC offset'
    Assert-Equal $sync.Kind ([DateTimeKind]::Local) 'OMA-DM time is local time'
    Assert-Equal (ConvertFrom-SelfXOmaDmTime 'garbage') $null 'Invalid OMA-DM time'
    Assert-Equal (ConvertFrom-SelfXOmaDmTime '') $null 'Empty OMA-DM time'

    # --- Tray icon: status, tooltip and notifications (no icon is shown, nothing is started) -------
    $tray = Get-ScriptAst "$sources\SelfX_Tray.ps1"
    # Stand-in for the built SelfXNative.dll (the test loads no library): counts the released icon handles. Test files are not installed.
    if (-not ('SelfX.SelfXNative' -as [type])) {
        Add-Type -TypeDefinition 'namespace SelfX { public static class SelfXNative { public static int Destroyed; public static bool DestroyIcon(System.IntPtr handle) { if (handle == System.IntPtr.Zero) return false; Destroyed++; return true; } } }'
    }
    $Global:Tray_Native = $true
    foreach ($name in 'Get-TrayAccentName', 'New-TrayIcon', 'Set-TrayText', 'Show-TrayIcon', 'Update-TrayStatus', 'Test-TrayNotificationsOn', 'Set-TrayIconImage', 'Show-TrayBalloon') { . ([scriptblock]::Create((Get-FunctionText $tray $name))) }
    # B32: no host here (no SelfX.exe /tray): the former icon of PowerShell ($Global:Tray) is used.
    $Global:Tray_Shell = $null
    $Global:Tray_Text = ''
    $Global:Tray_Show_Theme = $true
    $Global:Tray_Config_Accent = 'Pink'
    $script:settings = @{}
    function Get-TrayUserSetting { param($Name, $Default) if ($script:settings.ContainsKey($Name)) { $script:settings[$Name] } else { $Default } }
    function Set-TrayUserSetting { param($Name, $Value) $script:settings[$Name] = $Value }
    $script:balloons = New-Object System.Collections.Generic.List[string]
    $Global:Tray = New-Object PSObject -Property @{ Icon = $null; Text = '' }
    $Global:Tray | Add-Member ScriptMethod ShowBalloonTip { param($Timeout, $Title, $Text, $Kind) $script:balloons.Add("$Kind|$Title") }
    $Global:Tray_Status_Item = New-Object PSObject -Property @{ Text = '' }
    $Global:Tray_Base_Icon = $null
    $Global:Tray_Icon_Handle = [IntPtr]::Zero
    $Global:Tray_Tool_Name = 'SelfX'
    $Global:Tray_Notify = $true
    $Global:Tray_Show_Result = $false
    function New-TestData([string]$DiskStatus) {
        [pscustomobject]@{ Ok = $true; Items = @(
            [pscustomobject]@{ Property = 'Disk capacity (C:)'; Status = $DiskStatus; HealthId = 'Disk'; HealthName = 'C:'; Detail = 'C: 8 GB free' }
            [pscustomobject]@{ Property = 'Updates'; Status = 'Pending'; HealthId = 'Updates'; HealthName = ''; Detail = '2 updates' }) }
    }
    Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @() })
    Assert-Equal $Global:Tray.Text (Get-SelfXString 'Tray_Tooltip_Unknown') 'Unknown status without service'
    Assert-Equal $script:balloons.Count 0 'No notification without status'
    $firstHandle = $Global:Tray_Icon_Handle
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $Global:Tray.Text (Get-SelfXString 'Tray_Tooltip_Issues' 1 1) 'Tooltip counts problems and warnings'
    Assert-Equal ($Global:Tray.Text.Length -le 63) $true 'Tooltip within the NotifyIcon limit'
    Assert-Equal $script:balloons[0] 'Warning|Disk capacity (C:)' 'New error is notified'
    Assert-Equal $script:settings['TrayNotified'] 'Disk|C:' 'Notified error is remembered'
    Assert-Equal ($Global:Tray_Icon_Handle -ne $firstHandle) $true 'Icon is replaced on a status change'
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $script:balloons.Count 1 'The same error is not notified again'
    Update-TrayStatus (New-TestData OK)
    Assert-Equal "$($script:balloons.Count)/$($script:settings['TrayNotified'])" '1/' 'Resolved error is forgotten'
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $script:balloons.Count 2 'An error that comes back is notified again'
    # The user switches the notifications off (SelfX > Settings or the menu of the icon).
    $script:settings['TrayNotifications'] = 0
    Update-TrayStatus (New-TestData OK)
    Update-TrayStatus (New-TestData Error)
    Assert-Equal "$($script:balloons.Count)/$($script:settings['TrayNotified'])" '2/Disk|C:' 'Notifications off for the user: no message, error still remembered'
    Assert-Equal $Global:Tray.Text (Get-SelfXString 'Tray_Tooltip_Issues' 1 1) 'Notifications off: the icon still shows the problem'
    $script:settings['TrayNotifications'] = 1
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $script:balloons.Count 2 'Notifications on again: a problem known before is not announced afterwards'
    Update-TrayStatus (New-TestData OK)
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $script:balloons.Count 3 'Notifications on again: a new problem is announced'
    # Only warnings: the ring is open at the top and the tooltip says "to do soon".
    $script:settings['TrayNotifications'] = 0
    $onlySoon = [pscustomobject]@{ Ok = $true; Items = @([pscustomobject]@{ Property = 'Updates'; Status = 'Pending'; HealthId = 'Updates'; HealthName = ''; Detail = '2 updates' }) }
    Update-TrayStatus $onlySoon
    Assert-Equal "$($Global:Tray.Text)/$Global:Tray_State" "$(Get-SelfXString 'Tray_Tooltip_Soon' 1)/Warning" 'Only warnings: tooltip to do soon, ring open at the top'
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $Global:Tray_State 'Error' 'Error: ring with a dot'
    $script:settings['TrayNotifications'] = 1
    $Global:Tray_Notify = $false
    Assert-Equal (Test-TrayNotificationsOn) $false 'Tray_Notifications False switches the notifications off for all users'
    $script:settings['TrayNotified'] = ''
    Update-TrayStatus (New-TestData Error)
    Assert-Equal $script:balloons.Count 3 'Tray_Notifications False shows no notification'
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal ($guiText.Contains("Set-SelfXUserSetting 'TrayNotifications'") -and $trayText.Contains("Set-TrayUserSetting 'TrayNotifications'")) $true 'Notifications switch in SelfX > Settings and in the menu of the icon'
    $Global:Tray_Show_Result = $true
    Update-TrayStatus (New-TestData OK)
    Assert-Equal $script:balloons[-1] 'Info|SelfX' '"Check status now" shows the result'
    Assert-Equal $Global:Tray_Show_Result $false 'Result notification is shown once'
    Set-TrayText ('x' * 100)
    Assert-Equal $Global:Tray.Text.Length 63 'Long tooltip is shortened'
    # B31 (measured on Windows 11 26H2, build 26300): the name of a status icon for screen readers is the tooltip it was shown with,
    # followed by the current one ("old new"). Hiding and showing the icon for each new text gave the right name but moved the keyboard
    # focus to the next icon. The icon is shown once with an empty tooltip (Show-TrayIcon); later texts are only set, never hidden.
    $savedTray = $Global:Tray
    $script:trayOps = New-Object System.Collections.Generic.List[string]
    $trayStub = New-Object PSObject -Property @{ Icon = $null; TextValue = ''; VisibleValue = $false }
    $trayStub | Add-Member ScriptProperty Text { $this.TextValue } { param($Value) $script:trayOps.Add("Text=$Value"); $this.TextValue = $Value }
    $trayStub | Add-Member ScriptProperty Visible { $this.VisibleValue } { param($Value) $script:trayOps.Add("Visible=$Value"); $this.VisibleValue = $Value }
    $trayStub | Add-Member ScriptMethod ShowBalloonTip { param($Timeout, $Title, $Text, $Kind) }
    $Global:Tray = $trayStub
    Set-TrayText 'SelfX: state one'
    Assert-Equal ($script:trayOps -join '|') 'Text=SelfX: state one' 'B31: before the icon is shown the text is only set'
    $script:trayOps.Clear()
    Show-TrayIcon
    Assert-Equal ($script:trayOps -join '|') 'Text=|Visible=True|Text=SelfX: state one' 'B31: the icon is shown with an empty tooltip, then gets its text (the name is only the current text)'
    $script:trayOps.Clear()
    Set-TrayText 'SelfX: state two'
    Assert-Equal ($script:trayOps -join '|') 'Text=SelfX: state two' 'B31: a new text on a shown icon is only set: the icon is not hidden, the keyboard focus stays on it'
    $script:trayOps.Clear()
    Set-TrayText 'SelfX: state two'
    Assert-Equal $script:trayOps.Count 0 'B31: the same tooltip again changes nothing'
    Set-TrayText ('y' * 100)
    Assert-Equal "$($trayStub.Text.Length)|$($script:trayOps -join '|' -replace 'y+', 'y')" '63|Text=y...' 'B31: a long text is shortened first, then compared and set'
    $script:trayOps.Clear()
    Set-TrayText ('y' * 100)
    Assert-Equal $script:trayOps.Count 0 'B31: the same long text again changes nothing (compared after shortening)'
    Assert-Equal ([regex]::Matches($trayText, '(?m)^\s*\$Global:Tray\.Visible\s*=\s*\$true').Count) 1 'B31: the icon is shown in one place only'
    # A fresh syntax tree: $Global:Tray holds the stub here, and $tray resolves to it in this scope.
    $showText = Get-FunctionText (Get-ScriptAst "$sources\SelfX_Tray.ps1") 'Show-TrayIcon'
    Assert-Equal ($showText -match '(?s)\$Global:Tray\.Text = ''''\s*\$Global:Tray\.Visible\s*=\s*\$true\s*\$Global:Tray\.Text = \$Global:Tray_Text') $true 'B31: that place is Show-TrayIcon (never with the text already set)'
    # B32: the icon on the window of SelfX.exe is added with an empty tooltip too, and the text follows (SelfXTrayIcon.Add, also after a
    # restart of the taskbar).
    $nativeSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXNative.cs'))
    Assert-Equal ($nativeSource -match '(?s)private bool Add\(\)\s*\{.*?data\.Tip = "";\s*(//[^\n]*\s*)*if \(!ShellNotifyIcon\(NimAdd') $true 'B31/B32: SelfXTrayIcon adds the icon with an empty tooltip'
    Assert-Equal ($nativeSource -match '(?s)if \(tip\.Length > 0\) Modify\(NifTip \| NifShowTip\);') $true 'B31/B32: SelfXTrayIcon sets the text after adding the icon'
    Assert-Equal ($showText -match '\$Global:Tray_Shell\.Show\(\$Global:Tray_Icon_Image\.Handle, \$Global:Tray_Text\)') $true 'B32: Show-TrayIcon shows the icon on the window of SelfX.exe when there is a host'
    Assert-Equal ([regex]::Matches($trayText, '(?m)^Show-TrayIcon\s*$').Count) 1 'B31: the tray script shows the icon once through Show-TrayIcon'
    # Two status changes through Update-TrayStatus: the tooltip is the text of the last state only, the icon stays shown.
    $Global:Tray_Show_Result = $false
    $Global:Tray_Notify = $false
    $Global:Tray_LastState = ''
    $Global:Tray_Status_Item = New-Object PSObject -Property @{ Text = '' }
    $script:trayOps.Clear()
    Update-TrayStatus (New-TestData Error)
    Update-TrayStatus (New-TestData OK)   # one pending item is left: state Warning
    Assert-Equal "$($trayStub.Text)|$($trayStub.Visible)" "$(Get-SelfXString 'Tray_Tooltip_Soon' 1)|True" 'B31: after two status changes the tooltip is the text of the last state and the icon is shown'
    Assert-Equal @($script:trayOps | Where-Object { $_ -like 'Text=*' }).Count 2 'B31: each of the two status changes set the text once'
    Assert-Equal @($script:trayOps | Where-Object { $_ -like 'Visible=*' }).Count 0 'B31: the icon was not hidden for a status change'
    $Global:Tray = $savedTray
    Assert-Equal ([SelfX.SelfXNative]::Destroyed -gt 0) $true 'Tray icon: the previous icon handle is released through SelfXNative.dll'
    $destroyedBefore = [SelfX.SelfXNative]::Destroyed
    $Global:Tray_Native = $false
    [void](New-TrayIcon OK)
    Assert-Equal ([SelfX.SelfXNative]::Destroyed) $destroyedBefore 'Tray icon: without SelfXNative.dll no handle is released (no error)'
    $Global:Tray_Native = $true

    # --- Environment_Mode (Tool_Config.xml): with TerminalServer only actions classified Show are shown ------------------------
    . "$sources\SelfXEnvironment.ps1"
    . ([scriptblock]::Create((Get-FunctionText $gui 'Select-SelfXEnvironmentActions')))
    $envActions = @(
        [pscustomobject]@{ Id = 'A_Show'; TerminalServer = 'Show' },
        [pscustomobject]@{ Id = 'A_Hide'; TerminalServer = 'Hide' },
        [pscustomobject]@{ Id = 'A_None'; TerminalServer = '' },
        [pscustomobject]@{ Id = 'A_Lower'; TerminalServer = 'show' })
    Assert-Equal ((@(Select-SelfXEnvironmentActions $envActions 'TerminalServer') | ForEach-Object { $_.Id }) -join ',') 'A_Show' 'Environment_Mode TerminalServer: only actions classified exactly Show are shown'
    Assert-Equal ((@(Select-SelfXEnvironmentActions $envActions 'Client') | ForEach-Object { $_.Id }) -join ',') 'A_Show,A_Hide,A_None,A_Lower' 'Environment_Mode Client: every action is shown'
    $catalogXml = [xml][IO.File]::ReadAllText("$sources\Issues_List.xml")
    $delivered = @(Get-SelfXLocalizedActions -Catalog $catalogXml -Section 'Quick_Solution') + @(Get-SelfXLocalizedActions -Catalog $catalogXml -Section 'Detailed_Solution')
    $tsDelivered = @(Select-SelfXEnvironmentActions $delivered 'TerminalServer')
    Assert-Equal @($delivered | Where-Object { $_.TerminalServer -cnotin @('Show', 'Hide') }).Count 0 'Environment_Mode: the catalogue field TerminalServer travels with every delivered action'
    Assert-Equal @($tsDelivered | Where-Object { $_.Context -eq 'System' }).Count 0 'Environment_Mode TerminalServer: no delivered System action is shown'
    Assert-Equal ($tsDelivered.Count -gt 0 -and $tsDelivered.Count -lt $delivered.Count) $true "Environment_Mode TerminalServer: actions of the own session stay ($($tsDelivered.Count) of $($delivered.Count))"
    Assert-Equal ($guiText.Contains('$Global:SelfX_Quick_Actions = @(Select-SelfXEnvironmentActions $Global:SelfX_Quick_Actions $Global:SelfX_Environment.Mode)') -and $guiText.Contains('$Global:SelfX_Detailed_Actions = @(Select-SelfXEnvironmentActions $Global:SelfX_Detailed_Actions $Global:SelfX_Environment.Mode)')) $true 'Environment_Mode: both lists of actions are filtered'
    Assert-Equal ($guiText.IndexOf('Select-SelfXEnvironmentActions $Global:SelfX_Detailed_Actions') -lt $guiText.IndexOf('$Global:SysInfo_SendLogs_Action = ')) $true 'Environment_Mode: "Send logs" is chosen from the filtered actions'
    Assert-Equal ($guiText.Contains('$Offered = (Test-SelfXRemediationOffered') -and $guiText.Contains('Remediation = $Remediation; UserRemediation = $UserRemediation; SettingsPage = $SettingsPage; HasFix = [bool]($Remediation -or $SettingsPage);')) $true 'Environment_Mode: status cards offer only repairs that are offered in the mode (also no part of the user)'
    # R4-R: a repair whose script or part of the user the policy blocks is not offered; the blocked scripts are taken before the catalog
    # entries are removed (afterwards no entry names them); the note of the policy follows every applied value and keeps its name.
    Assert-Equal ($guiText.Contains('-not (Test-SelfXPolicyRepairBlocked -BlockedScripts $Global:SelfX_PolicyBlockedScripts -Script "$($_.Remediation)" -UserScript "$($_.UserRemediation)")')) $true 'R4-R: status cards offer no repair of a blocked script (script and part of the user)'
    $blockedAt = $guiText.IndexOf('$Global:SelfX_PolicyBlockedScripts = Get-SelfXPolicyBlockedScripts -Policy $Global:SelfX_Policy -Catalog $List_Issues_XML')
    Assert-Equal ($blockedAt -gt 0 -and $blockedAt -lt $guiText.IndexOf('$Blocked_Count = Remove-SelfXPolicyBlockedActions')) $true 'R4-R: the blocked scripts are taken before the blocked catalog entries are removed'
    Assert-Equal ($guiText.Contains('If(Test-SelfXPolicyNoteShown $Global:SelfX_Policy)') -and $guiText.Contains('AutomationProperties.Name="{Binding Text, ElementName=PolicyNoteText}"')) $true 'R4-R: the note of the policy shows for every applied value and keeps its name for screen readers'
    # SettingsPage: the page of the Settings app is checked against the fixed list (also the terminal server rule) and opened as the user.
    Assert-Equal ($guiText.Contains('$Settings_Uri = Get-SelfXSettingsUri "$($_.SettingsPage)"') -and $guiText.Contains('Test-SelfXRemediationOffered -Mode "$($Global:SelfX_Environment.Mode)" -Script $Settings_Uri')) $true 'SettingsPage: the card offers only a page of the fixed list, with the terminal server rule'
    $openSettings = $guiText.Substring($guiText.IndexOf('Function Open-SelfXSettingsPage'))
    $openSettings = $openSettings.Substring(0, $openSettings.IndexOf("`n`t}") + 3)
    Assert-Equal ($openSettings.Contains('$Uri = Get-SelfXSettingsUri $Page') -and $openSettings.Contains('Start-Process -FilePath $Uri -ErrorAction Stop') -and $openSettings.IndexOf('If(-not $Uri)') -lt $openSettings.IndexOf('Start-Process')) $true 'SettingsPage: the window checks the page again before it opens it'
    Assert-Equal ($openSettings -match '(?i)Invoke-SelfXService|Start-SelfXSystemAction|-ArgumentList|-Verb') $false 'SettingsPage: nothing goes to the service, no arguments and no elevation'
    Assert-Equal ([IO.File]::ReadAllText("$sources\SelfXFlow.ps1").Contains('$_.HasFix -and -not $_.SettingsPage -and')) $true 'SettingsPage: never part of "Fix all problems"'
    Assert-Equal ($guiText.Substring($guiText.IndexOf('#>')) -match 'SelfX_Updates_Install|SelfX_UpdatesScript') $false 'Updates: no script installs updates through the service any more'
    # FixBlocked: a repair that is assigned but blocked keeps its button, shows the reason as plain text and is never started.
    Assert-Equal ($guiText.Contains('IsEnabled="{Binding FixEnabled}"') -and $guiText.Contains('<DockPanel Name="FixBlockedNote"') -and $guiText.Contains('<TextBlock Text="{Binding FixBlockedText}" TextWrapping="Wrap"')) $true 'FixBlocked: the button follows FixEnabled and the reason is a TextBlock (plain text, no markup) next to a lock'
    Assert-Equal ($guiText.Contains('FixBlocked = $Blocked; FixBlockedText = $Blocked_Text; HasBlock = [bool]$Blocked; FixEnabled = (-not $Blocked) -and (-not ($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm) -or [bool]$SettingsPage) -and -not $Flow_Busy')) $true 'FixBlocked: the card carries the reason, its text and FixEnabled (also locked while a confirmation is open or its run is not finished)'
    Assert-Equal ($guiText.Contains('Get-SelfXString "Health_FixBlocked_$Blocked" $Blocked_Until')) $true 'FixBlocked: the text comes from the language files by the reason'
    Assert-Equal ($guiText.Contains('If($Remediation -and "$($_.FixBlocked)")')) $true 'FixBlocked: only a card with an assigned repair can be blocked'
    Assert-Equal ($guiText.Contains('If($Blocked -cnotin @(''IndexBusy'', ''OnBattery'', ''Cooldown'', ''LowDisk'', ''Unavailable'')) { $Blocked = ''Unavailable'' }')) $true 'FixBlocked: an unknown reason counts as Unavailable'
    $flowText = [IO.File]::ReadAllText("$sources\SelfXFlow.ps1")
    Assert-Equal ($flowText.Contains("`$_.HealthId -ne 'SearchIndex' -and `$_.Remediation -ne `$SearchIndexScript") -and $flowText.Contains('Where-Object { -not $_.FixBlocked }') -and $guiText.Contains('-SearchIndexScript $Global:SelfX_SearchIndexScript')) $true 'FixBlocked: a blocked repair and the repair of the Windows search (by row and by script) are never part of Fix all'
    # Rebuild of the Windows search (SelfX_Search_ResetIndex.ps1): own button, own confirmation without a default button, texts per exit code.
    Assert-Equal ($guiText.Contains("`$Global:SelfX_SearchIndexScript = 'SelfX_Search_ResetIndex.ps1'")) $true 'Search rebuild: the script name is a fixed value of the window'
    Assert-Equal ($guiText.Contains("ElseIf(`"`$(`$_.Remediation)`" -and (`"`$(`$_.Remediation)`" -eq `$Global:SelfX_SearchIndexScript)) { `$Fix_Text = Get-SelfXString 'Health_SearchIndex_Button'")) $true 'Search rebuild: the button has its own text'
    Assert-Equal (Get-SelfXString 'Health_SearchIndex_Button') 'Rebuild search' 'Search rebuild: button text in en.xml'
    # Guided run (26c-3): the confirmation stands in the card (Open-SelfXRepairFlow), with the button text of the search and its own text as fallback.
    $repairFlow = Get-FunctionText $gui 'Open-SelfXRepairFlow'
    Assert-Equal ($repairFlow.Contains("`$Global:SelfX_SearchIndexScript { `$Flow.Special = 'SearchIndex'; `$Fallback = [string](Get-SelfXString 'Health_SearchIndex_Confirm'); `$Yes = [string](Get-SelfXString 'Health_SearchIndex_Button') }")) $true 'Search rebuild: own confirmation in the card (button text and fallback text)'
    Assert-Equal ($repairFlow -match 'Show-SelfXDialog|Start-SelfXSystemAction|Invoke-SelfXService') $false 'Search rebuild: opening the confirmation shows no dialog and starts nothing'
    $dialogText = Get-FunctionText $gui 'Show-SelfXDialog'
    Assert-Equal ((-not $dialogText.Contains('IsDefault')) -and $dialogText.Contains('IsCancel="True"') -and $dialogText.Contains("`$Global:SelfX_DialogResult = 'Negative'")) $true 'Search rebuild: without a default button Enter does not confirm; Escape and Cancel answer Negative'
    $confirm = Get-SelfXString 'Health_SearchIndex_Confirm'
    Assert-Equal ($confirm.Contains('Your files and mails stay as they are') -and $confirm.Contains('Start menu, Explorer and Outlook') -and $confirm.Contains('a few hours')) $true 'Search rebuild: the confirmation says what stays, what is incomplete and how long it can take'
    $cardClick = $guiText.Substring($guiText.IndexOf('$StatusCards.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent'))
    $cardClick = $cardClick.Substring(0, $cardClick.IndexOf("`n})") + 3)
    Assert-Equal ($cardClick.IndexOf('If($Card.FixBlocked)') -gt 0 -and $cardClick.IndexOf('If($Card.FixBlocked)') -lt $cardClick.IndexOf('Open-SelfXRepairFlow -Card $Card')) $true 'Search rebuild: a blocked card returns before the confirmation'
    Assert-Equal ($cardClick -match 'Start-SelfXSystemAction|Invoke-SelfXService|Show-SelfXDialog') $false 'Card buttons: no dialog and no start in the click handler (only after "Yes" in the card)'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXSearchIndexResult')))
    foreach ($case in @(
        @(12, 'Warning', 'Health_FixBlocked_OnBattery', $false), @(13, 'Warning', 'Health_SearchIndex_Cooldown', $false), @(14, 'Information', 'Health_SearchIndex_NotNeeded', $false),
        @(15, 'Information', 'Health_FixBlocked_IndexBusy', $false), @(16, 'Warning', 'Health_FixBlocked_LowDisk', $false), @(21, 'Warning', 'Health_FixBlocked_Unavailable', $false),
        @(22, 'Danger', 'Health_SearchIndex_RestartFailed', $true))) {
        $result = Get-SelfXSearchIndexResult -ExitCode $case[0] -ActionName 'Windows search'
        Assert-Equal "$($result.Kind)|$($result.Text)|$($result.Ticket)" "$($case[1])|$(Get-SelfXString $case[2])|$($case[3])" "Search rebuild: exit $($case[0]) shows $($case[2])"
        Assert-Equal ([bool]$result.Text) $true "Search rebuild: the text of exit $($case[0]) exists in en.xml"
    }
    foreach ($code in 10, 11, 20, 1, 99, $null) {
        $result = Get-SelfXSearchIndexResult -ExitCode $code -ActionName 'Windows search'
        Assert-Equal "$($result.Kind)|$($result.Ticket)|$($result.Text)" "Danger|True|$(Get-SelfXString 'Action_Failed_ExitCode_Text' 'Windows search' "$code")" "Search rebuild: exit '$code' gets the general text with the way to a ticket"
    }
    Assert-Equal ($guiText.Contains("ElseIf(`$Global:SvcAction_Script -and (`$Global:SvcAction_Script -eq `$Global:SelfX_SearchIndexScript)) { `$msgbar.SetSuccessAlert((Get-SelfXString 'Health_SearchIndex_Done')) }")) $true 'Search rebuild: success has its own text'
    Assert-Equal ((Get-SelfXString 'Health_SearchIndex_Done') -match 'background') $true 'Search rebuild: the success text says that the index is built in the background'
    # No cancel during the run, no invented progress: the running card only shows "Running ..." like every repair.
    $searchTexts = @('Button', 'Title', 'Confirm', 'Done', 'NotNeeded', 'Cooldown', 'RestartFailed') | ForEach-Object { Get-SelfXString "Health_SearchIndex_$_" }
    Assert-Equal (@($searchTexts | Where-Object { $_ -match '%|\d+\s*(percent|minutes)' }).Count) 0 'Search rebuild: no texts with a percentage or a promised duration in minutes'
    Assert-Equal ($guiText -match '(?i)SearchIndex\w*(Cancel|Abort|Stop)|Stop-SelfXSearch|Cancel_SearchIndex') $false 'Search rebuild: the window has no cancel for the rebuild'
    # Guided run (26c-3): the handler of the cards returns for a blocked card before any confirmation is opened (nothing starts).
    $blockedAt = $cardClick.IndexOf('If($Card.FixBlocked)')
    Assert-Equal ($blockedAt -gt 0 -and $cardClick.IndexOf('return', $blockedAt) -gt $blockedAt -and $cardClick.IndexOf('return', $blockedAt) -lt $blockedAt + 250 -and $blockedAt -lt $cardClick.IndexOf('Open-SelfXRepairFlow')) $true 'FixBlocked: the click handler returns before anything is started for a blocked card'
    Assert-Equal ($guiText.Contains('"$($_.FixBlockedUntil)" -cmatch ''^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$''')) $true 'FixBlocked: the end of the cooldown is checked as an ISO 8601 UTC time before it is shown'
    Assert-Equal ($guiText.Contains('$Blocked = ''''') -and $guiText.Contains('HasBlock = [bool]$Blocked')) $true 'FixBlocked: a card without a block has no note and an enabled button'
    Assert-Equal ($trayText.Contains('Test-SelfXShownInEnvironment $Tray_Mode')) $true 'Environment_Mode: the tray offers "Send logs" only when the action is shown'
    $clientText = [IO.File]::ReadAllText("$sources\SelfXServiceClient.ps1")
    Assert-Equal ($clientText.Contains("'^ERROR TerminalServer`$' { return [pscustomobject]@{ Status = 'TerminalServer'") -and $guiText.Contains("'TerminalServer' { `$msgbar.SetWarningAlert((Get-SelfXString 'Service_TerminalServer_Text')) }")) $true 'Environment_Mode: the refusal of the service has its own message'
    Assert-Equal ([bool](Get-SelfXString 'Service_TerminalServer_Text')) $true 'Environment_Mode: the message exists in en.xml'
    Assert-Equal ($clientText.Contains("'^ERROR NotNeeded`$' { return [pscustomobject]@{ Status = 'NotNeeded'") -and $guiText.Contains("'NotNeeded'   { `$msgbar.SetInformationAlert((Get-SelfXString 'Service_NotNeeded_Text')) }")) $true 'When: the answer NotNeeded of the service has its own message'
    Assert-Equal ([bool](Get-SelfXString 'Service_NotNeeded_Text')) $true 'When: the message NotNeeded exists in en.xml'
    # The mode comes from Windows (19d): the window and the status icon do not read Environment_Mode of Tool_Config.xml.
    Assert-Equal ($guiText.Contains('$Global:SelfX_Environment = Get-SelfXEnvironmentMode') -and $trayText.Contains('$Tray_Environment = (Get-SelfXEnvironmentMode).Mode') -and $trayText.Contains('$Tray_Mode = $Tray_Environment')) $true 'Mode: the window and the status icon take the mode from Windows'
    Assert-Equal ($guiText -notmatch "Get-SelfXText 'Environment_Mode'" -and $trayText -notmatch "Get-TrayConfig 'Environment_Mode'") $true 'Mode: no setting Environment_Mode is read'
    # Terminal server (19e): TerminalServer_Support_Mail replaces Support_Mail and Ticket_Mail, and the ticket routing is not used.
    Assert-Equal ($guiText.Contains('$Global:SelfX_Support = Get-SelfXSupportContact -Mode $Global:SelfX_Environment.Mode') -and $guiText.Contains('$Support_Mail = $Global:SelfX_Support.SupportMail') -and $guiText.Contains('$Ticket_Mail = $Global:SelfX_Support.TicketMail')) $true 'Terminal server: support e-mail and ticket recipient come from Get-SelfXSupportContact'
    $updateHelpText = Get-FunctionText $gui 'Update-SelfXHelpContact'
    Assert-Equal ($guiText -notmatch 'Get-SelfXTicketTarget -DefaultMail' -and (Get-FunctionText $gui 'Show-SelfXTicketDialog').Contains('$Target = (Update-SelfXHelpContact).Target') -and $updateHelpText.Contains('$Contact = Get-SelfXHelpContact -Contact $Global:SelfX_Support -TicketAvailable $Ticket_Available -Routing $Ticket_Routing')) $true 'Terminal server: the ticket recipient comes from Update-SelfXHelpContact (Get-SelfXResponsibleTarget; no routing there, tested in Test-Ticket.ps1)'
    Assert-Equal ([regex]::Matches($guiText, 'Get-SelfXText "(Support_Mail|Ticket_Mail)"').Count) 2 'Terminal server: Support_Mail and Ticket_Mail are read only once, for Get-SelfXSupportContact'
    # --- Help window (step 27): ticket first and highlighted, address of the own unit, publisher, no Copilot on a terminal server --------
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXRemoteHelpName')))
    . ([scriptblock]::Create((Get-FunctionText $gui 'Get-SelfXHelpEntries')))
    $order = { param($list) (@($list) | ForEach-Object { $e = $_; switch ("$($e.Uri)") { 'selfx:ticket' { 'Ticket' } 'selfx:copilot' { 'Copilot' } default { [string][char]$e.Glyph } } }) -join ',' }
    $all = @{ Mail = 'it1@example.com'; MailUri = 'mailto:it1@example.com'; Phone = '+1 555 0101'; Hours = 'Mon-Fri 08-17'; AgentAvailable = $true; Website = 'https://support.example.com'; WebsiteUri = 'https://support.example.com/' }
    $withTicket = @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true @all)
    Assert-Equal (& $order $withTicket) ('Ticket,Copilot,' + ([string][char]0xE823) + ',' + ([string][char]0xE717) + ',' + ([string][char]0xE8BD) + ',' + ([string][char]0xE774)) 'Help: ticket first, then Copilot, hours, phone, support agent, website; with the ticket no own e-mail row'
    Assert-Equal "$($withTicket[0].Primary)|$(@($withTicket | Where-Object Primary).Count)" 'True|1' 'Help: only the ticket row is highlighted'
    Assert-Equal $withTicket[0].Note (Get-SelfXString 'Support_Responsible_Text' 'it1@example.com') 'Help: the responsible address is the note below the ticket'
    $withoutTicket = @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $false @all)
    Assert-Equal (& $order $withoutTicket) (@(0xE823, 0xE717, 0xE715, 0xE8BD, 0xE774 | ForEach-Object { [string][char]$_ }) -join ',') 'Help without ticket: hours, phone, e-mail, support agent, website'
    Assert-Equal "$(@($withoutTicket | Where-Object Primary).Count)|$(@($withoutTicket | Where-Object Note).Count)" '0|0' 'Help without ticket: nothing highlighted, no note'
    $sparse = $all.Clone(); $sparse.Phone = ''; $sparse.Hours = '   '
    Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $false @sparse | Where-Object { $_.Glyph -in 0xE717, 0xE823 }).Count 0 'Help: an empty phone and empty hours are not shown'
    $sparse.Phone = $null; $sparse.Hours = $null
    Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $false @sparse | Where-Object { $_.Glyph -in 0xE717, 0xE823 }).Count 0 'Help: a missing phone and missing hours are not shown'
    $noMail = $all.Clone(); $noMail.Mail = ''; $noMail.MailUri = ''
    Assert-Equal "$((@(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $false @noMail))[0].Note)" '' 'Help: no note without an address'
    $badWeb = $all.Clone(); $badWeb.WebsiteUri = ''
    Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $false @badWeb | Where-Object { $_.Glyph -eq 0xE774 }).Count 0 'Help: a website without a checked link is not shown'
    Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $false).Count 0 'Help: nothing configured = no rows (the text Support_None_Text is shown)'
    # F3: support agent: a fixed address, a label and a sentence of the language file; no row without it.
    $agentRow = @($withTicket | Where-Object { $_.Uri -ceq 'selfx:agent' })
    Assert-Equal "$($agentRow.Count)|$($agentRow[0].Kind)|$($agentRow[0].Primary)|$($agentRow[0].Label)|$($agentRow[0].Value)|$($agentRow[0].Button)" "1|Contact|False|$(Get-SelfXString 'Support_Agent_Label')|$(Get-SelfXString 'Support_Agent_Text')|$(Get-SelfXString 'Support_Agent_Button')" 'Help: the row of the support agent has label, sentence and button from the language file'
    $noAgent = $all.Clone(); $noAgent.AgentAvailable = $false
    Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true @noAgent | Where-Object { $_.Uri -ceq 'selfx:agent' -or $_.Glyph -eq 0xE8BD }).Count 0 'Help: without an available agent there is no row and no button'
    foreach ($agentFile in @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')) {
        $agentXml = New-Object System.Xml.XmlDocument; $agentXml.XmlResolver = $null; $agentXml.Load($agentFile.FullName)
        $agentTexts = @('Label', 'Text', 'Button', 'Failed' | ForEach-Object { "$($agentXml.SelectSingleNode("/SelfX_Language/UI/Support_Agent_$_").InnerText)".Trim() })
        Assert-Equal "$(@($agentTexts | Where-Object { $_ }).Count)|$(($agentTexts -join ' ') -match 'Teams')|$($agentXml.SelectNodes('/SelfX_Language/UI/*[starts-with(local-name(), "Support_Teams")]').Count)" '4|False|0' "Help: $($agentFile.BaseName) has the four texts of the support agent without the word Teams"
    }
    # --- Help window (26c-4): remote help as a quiet line below the ticket, contacts as quiet rows, kinds of the rows --------------
    $kinds = { param($list) (@($list) | ForEach-Object { $_.Kind }) -join ',' }
    Assert-Equal (& $kinds $withTicket) 'Ticket,Copilot,Contact,Contact,Contact,Contact' 'Help: kinds of the rows with the ticket (no remote help without a tool)'
    $remoteHelpRows = @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true -RemoteTool 'RemoteHelp' @all)
    Assert-Equal (& $kinds $remoteHelpRows) 'Ticket,Remote,Copilot,Contact,Contact,Contact,Contact' 'Help: remote help right below the ticket, before Copilot Chat and the contacts'
    $remoteRow = $remoteHelpRows[1]
    Assert-Equal "$($remoteRow.Glyph)|$($remoteRow.Uri)|$($remoteRow.Primary)|$($remoteRow.Label)|$($remoteRow.Note)" "$(0xE8A7)|selfx:remotehelp|False||" 'Help: remote help has the glyph E8A7, the fixed address selfx:remotehelp, no highlight, no label, no note'
    Assert-Equal $remoteRow.Value (Get-SelfXString 'Support_Remote_Text') 'Help: the sentence of remote help'
    Assert-Equal $remoteRow.Button (Get-SelfXString 'Support_Remote_Button' (Get-SelfXString 'SystemInfo_RemoteHelp_Text')) 'Help: Remote Help installed = button "Open Remote Help"'
    $quickAssistRow = @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $false -RemoteTool 'QuickAssist' @all | Where-Object { $_.Kind -ceq 'Remote' })
    Assert-Equal "$($quickAssistRow.Count)|$($quickAssistRow[0].Button)" "1|$(Get-SelfXString 'Support_Remote_Button' (Get-SelfXString 'SystemInfo_QuickAssist_Text'))" 'Help: Quick Assist = one row with button "Open Quick Assist"'
    foreach ($tool in '', 'remotehelp', 'QUICKASSIST', 'C:\Program Files\Remote Help\RemoteHelp.exe', 'ms-quick-assist:', 'RemoteHelp ') {
        Assert-Equal @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true -RemoteTool $tool @all | Where-Object { $_.Kind -ceq 'Remote' -or $_.Uri -ceq 'selfx:remotehelp' }).Count 0 "Help: no remote help row for the tool '$tool' (only the two names of the offer, exact)"
    }
    Assert-Equal (& $kinds @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $false -RemoteTool 'QuickAssist' @all)) 'Remote,Contact,Contact,Contact,Contact,Contact' 'Help without ticket: remote help first, then the contacts (e-mail with its button)'
    Assert-Equal "$(@(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true -RemoteTool 'RemoteHelp' @all | Where-Object Primary).Count)" '1' 'Help: still only the ticket is highlighted'
    $helpDialogText = Get-FunctionText $gui 'Show-SelfXHelpDialog'
    Assert-Equal ($helpDialogText.Contains('-RemoteTool $Global:SelfX_RemoteHelp.Tool') -and $helpDialogText.Contains("'selfx:remotehelp' { Invoke-SelfXHelpRemoteHelp -Note `$this.Parent.FindName('Note') }")) $true 'Help: the row comes from the offer of the tile and starts through Invoke-SelfXHelpRemoteHelp (Start-SelfXRemoteHelp)'
    # Review 26c-4: failure in the row (S2), button below the sentence (S1), sentence no tab stop (H4), names and heading (S5).
    $remoteBranch = [regex]::Match($helpDialogText, "'selfx:remotehelp' \{[^\r\n]*").Value
    Assert-Equal ($remoteBranch -notmatch '\$msgbar' -and $remoteBranch -notmatch 'Exception\.Message') $true 'Help: the branch selfx:remotehelp uses neither the message bar of the main window nor the message of Windows'
    $invokeText = Get-FunctionText $gui 'Invoke-SelfXHelpRemoteHelp'
    Assert-Equal ($invokeText.Contains("Get-SelfXString 'Support_Remote_Failed'") -and $invokeText -notmatch '\$msgbar' -and $invokeText -notmatch 'Exception\.Message' -and $invokeText.Contains('Exception.GetType().Name') -and $invokeText.Contains('Start-SelfXRemoteHelp')) $true 'Help: a failed start sets Support_Remote_Failed in the row and logs only the type of the error'
    Assert-Equal ($invokeText.Contains("SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ErrFg')") -and $invokeText.Contains('AutomationLiveSetting]::Polite') -and $invokeText.Contains('Send-SelfXLiveRegion $Note')) $true 'Help: the failure sentence is in the error color and a live region'
    Assert-Equal ($helpDialogText.Contains('[System.Windows.Automation.AutomationProperties]::SetName($Go, "$($Entry.Button)")') -and $helpDialogText.Contains('[System.Windows.Automation.AutomationProperties]::SetHelpText($Go, "$($Entry.Value)")')) $true 'Help: every button of a row gets a name and a help text for screen readers'
    Assert-Equal ($helpDialogText.Contains('[System.Windows.Automation.AutomationProperties]::SetHeadingLevel($Heading, [System.Windows.Automation.AutomationHeadingLevel]::Level2)')) $true 'Help: "Other ways to reach the support" is a heading of level 2'
    Assert-Equal ($helpDialogText.Contains("If(`$Entry.Kind -ceq 'Remote') { Set-SelfXHelpRemoteRow -Row `$Row -ButtonText") -and @([regex]::Matches($helpDialogText, 'Set-SelfXHelpRemoteRow')).Count -eq 1) $true 'Help: only the remote help row gets the layout below the sentence'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXHelpRemoteRow')))
    . ([scriptblock]::Create($invokeText))
    $helpRowXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="Note"') -and $n.Value.Contains('<Border') }, $true).Value
    $remoteLayout = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
    Set-SelfXHelpRemoteRow -Row $remoteLayout -ButtonText 'Remotehilfe (Quick Assist) öffnen' -Name 'Remotehilfe (Quick Assist)'
    # Device test of A7 (03.12.2026): the remote help row has no label, so its sentence was read as "Contact detail". It is named by the tool.
    Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetName($remoteLayout.FindName('Value')))" 'Remotehilfe (Quick Assist)' 'Help: the sentence of remote help is named by the remote help tool, not "Contact detail"'
    Assert-Equal ($helpDialogText.Contains("Set-SelfXHelpRemoteRow -Row `$Row -ButtonText `"`$(`$Entry.Button)`" -Name (Get-SelfXRemoteHelpName `$Global:SelfX_RemoteHelp.Tool)")) $true 'Help: the remote help row gets the name of the same tool as its button'
    Assert-Equal ($helpDialogText.IndexOf('Set-SelfXHelpRowNames -Row $Row') -lt $helpDialogText.IndexOf('Set-SelfXHelpRemoteRow -Row $Row')) $true 'Help: the remote help name is set after the general names (it replaces "Contact detail")'
    $layoutGo = $remoteLayout.FindName('Go')
    Assert-Equal "$([System.Windows.Controls.DockPanel]::GetDock($layoutGo))|$($layoutGo.HorizontalAlignment)|$($layoutGo.Margin.Left)|$($layoutGo.Margin.Top)" 'Bottom|Left|28|8' 'Help: the remote help button is docked below the sentence, left, indented by the symbol, 8 above'
    Assert-Equal "$($layoutGo.Content.GetType().Name)|$($layoutGo.Content.TextWrapping)|$($layoutGo.Content.Text)" 'TextBlock|Wrap|Remotehilfe (Quick Assist) öffnen' 'Help: the text of the remote help button wraps (TextBlock.Text)'
    Assert-Equal "$($remoteLayout.FindName('Value').Focusable)|$($remoteLayout.FindName('Value').IsTabStop)" 'False|False' 'Help: the sentence of remote help is no tab stop'
    $contactLayout = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
    Assert-Equal "$([System.Windows.Controls.DockPanel]::GetDock($contactLayout.FindName('Go')))|$($contactLayout.FindName('Value').Focusable)" 'Right|True' 'Help: other rows keep the button on the right and a focusable value'
    # B25: the two read-only boxes of a row (the value, the note) are edit fields for UI Automation; without a name a screen reader says only "edit".
    # The value takes the label of its row, the note says "Note"; a row without a label gets the general name of a contact detail.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXHelpRowNames')))
    $namedRow = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
    Set-SelfXHelpRowNames -Row $namedRow -Label 'Email'
    Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetName($namedRow.FindName('Value')))|$([System.Windows.Automation.AutomationProperties]::GetName($namedRow.FindName('Note')))" "Email|$(Get-SelfXString 'Help_Note_Name')" 'B25: the value of a row has the name of its label, the note is named "Note"'
    $unlabeledRow = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
    Set-SelfXHelpRowNames -Row $unlabeledRow -Label ''
    Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetName($unlabeledRow.FindName('Value')))" "$(Get-SelfXString 'Help_Value_Name')" 'B25: a row without a label gets the general name of a contact detail'
    Assert-Equal ($helpDialogText.Contains('Set-SelfXHelpRowNames -Row $Row -Label $Label')) $true 'B25: the help window names the boxes of every row'
    foreach ($key in 'Help_Note_Name', 'Help_Value_Name') { Assert-Equal ((Get-SelfXString $key).Length -gt 0 -and (Get-SelfXString $key) -ne $key) $true "B25: $key is a text of en.xml" }
    # Behaviour: Start-SelfXRemoteHelp throws (mock) -> the sentence in the row; a later start that works hides it again.
    & {
        $script:remoteLog = New-Object System.Collections.Generic.List[string]
        function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $script:remoteLog.Add("$Level|$Message") }
        $script:remoteThrows = $true
        function Start-SelfXRemoteHelp { if ($script:remoteThrows) { throw [System.ComponentModel.Win32Exception]::new(2, 'C:\secret\path not found') } }
        $failRow = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
        $failNote = $failRow.FindName('Note')
        Invoke-SelfXHelpRemoteHelp -Note $failNote -Tool 'QuickAssist'
        Assert-Equal "$($failNote.Visibility)|$($failNote.Text)" "Visible|$(Get-SelfXString 'Support_Remote_Failed' (Get-SelfXString 'SystemInfo_QuickAssist_Text'))" 'Help: a failed start shows Support_Remote_Failed with the name of the tool in the row'
        Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetLiveSetting($failNote))" 'Polite' 'Help: the failure sentence is a live region'
        Assert-Equal ((@($script:remoteLog) -join ' ').Contains('Win32Exception') -and -not (@($script:remoteLog) -join ' ').Contains('secret')) $true 'Help: the log has the type of the error, not its message'
        Assert-Equal ($failNote.Text.Contains('secret')) $false 'Help: the message of Windows is not shown'
        $script:remoteThrows = $false
        Invoke-SelfXHelpRemoteHelp -Note $failNote -Tool 'QuickAssist'
        Assert-Equal "$($failNote.Visibility)" 'Collapsed' 'Help: a later start that works hides the sentence again'
    }
    # F3: the support agent is opened only through Invoke-SelfXHelpAgent with the link that SelfX built (Start-Process is a mock). The ID and
    # the link are in no log line and no text, also when Windows names the link in its error; another link starts nothing.
    Assert-Equal ($helpDialogText.Contains("'selfx:agent' { Invoke-SelfXHelpAgent -Uri `$Support_Agent.Uri -Note `$this.Parent.FindName('Note') }") -and $helpDialogText.Contains("-AgentAvailable (`$Support_Agent.State -ceq 'Ok')")) $true 'Help: the row and the button use only the checked support agent'
    $agentInvokeText = Get-FunctionText $gui 'Invoke-SelfXHelpAgent'
    Assert-Equal ($agentInvokeText -match 'Clipboard|Invoke-RestMethod|Invoke-WebRequest|HttpClient|Exception\.Message|\$msgbar') $false 'Help: the support agent gets no text: no clipboard, no web request'
    . (Join-Path $sources 'SupportLinks.ps1')
    . ([scriptblock]::Create($agentInvokeText))
    & {
        $script:agentLog = New-Object System.Collections.Generic.List[string]
        $script:agentStarts = New-Object System.Collections.Generic.List[string]
        function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $script:agentLog.Add("$Level|$Message") }
        function Start-Process { param([string]$FilePath) $script:agentStarts.Add($FilePath); if ($script:agentThrows) { throw [System.InvalidOperationException]::new("An error occurred trying to start process '$FilePath'.") } }
        # The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
        function Open-SelfXUriUnelevated { return $false }
        function Test-SelfXElevatedOverDesktop { return $false }
        $agentNote = [Windows.Markup.XamlReader]::Parse($helpRowXaml).FindName('Note')
        $agentLink = (Get-SelfXSupportAgent -Mode 'Client' -Value 'P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-00000000abCD').Uri
        $script:agentThrows = $true
        Invoke-SelfXHelpAgent -Uri $agentLink -Note $agentNote
        Assert-Equal "$(@($script:agentStarts) -join ',')|$($agentNote.Visibility)|$($agentNote.Text)" "$agentLink|Visible|$(Get-SelfXString 'Support_Agent_Failed')" 'Support agent: a failed start shows its sentence in the row'
        Assert-Equal "$([System.Windows.Automation.AutomationProperties]::GetLiveSetting($agentNote))" 'Polite' 'Support agent: the failure sentence is a live region'
        $agentLines = @($script:agentLog) -join ' '
        Assert-Equal "$($script:agentLog.Count)|$($agentLines -match 'P_1111|m365|chat/agent')|$($agentLines.Contains('InvalidOperationException'))" '2|False|True' 'Support agent: click and failure are logged with the type of the error, without the ID and the link'
        $script:agentLog.Clear(); $script:agentStarts.Clear(); $script:agentThrows = $false
        Invoke-SelfXHelpAgent -Uri $agentLink -Note $agentNote
        Assert-Equal "$($script:agentStarts.Count)|$($agentNote.Visibility)|$(@($script:agentLog) -join ' ')" '1|Collapsed|Info|Help window: the user opens the support agent.' 'Support agent: a start that works hides the sentence; one log line'
        $script:agentStarts.Clear()
        foreach ($link in '', 'https://support.example.com/', "$agentLink`?q=x", 'msteams:/l/chat/0/0?users=a@example.com', 'C:\Windows\System32\cmd.exe') { Invoke-SelfXHelpAgent -Uri $link -Note $agentNote }
        Assert-Equal $script:agentStarts.Count 0 'Support agent: any other link starts nothing'
    }
    Assert-Equal ($helpDialogText.Contains("Get-SelfXString 'Support_Intro_Ticket_Text'") -and $helpDialogText.Contains("Get-SelfXString 'Support_Intro_Text'") -and $helpDialogText.Contains("Get-SelfXString 'Support_Contacts_Title'")) $true 'Help: intro that points to the ticket, the old intro without it, heading above the contacts'
    Assert-Equal ($helpDialogText.Contains("If(`$Entry.Kind -cin @('Remote', 'Contact'))") -and $helpDialogText.Contains('[System.Windows.Media.Brushes]::Transparent')) $true 'Help: remote help and the contacts are quiet rows without a card'
    Assert-Equal ($helpDialogText.Contains("If(-not @(`$Entries | Where-Object { `$_.Kind -cne 'Remote' }).Count)")) $true 'Help: remote help alone still shows "no contact details"'
    foreach ($key in 'Support_Intro_Ticket_Text', 'Support_Remote_Text', 'Support_Remote_Button', 'Support_Contacts_Title', 'Support_Remote_Failed') {
        Assert-Equal ((Get-SelfXString $key) -cne $key) $true "Help: the text $key exists in en.xml"
    }
    Assert-Equal ((Get-SelfXString 'Support_Remote_Button' 'X').Contains('X')) $true 'Help: Support_Remote_Button has the place for the name of the tool'
    Assert-Equal ((Get-SelfXString 'Support_Remote_Failed' 'X').Contains('X')) $true 'Help: Support_Remote_Failed has the place for the name of the tool'
    $helpText = Get-FunctionText $gui 'Show-SelfXHelpDialog'
    Assert-Equal ($helpText.Contains('$Contact = Update-SelfXHelpContact') -and $helpText.Contains("Get-SelfXString 'Support_SelfX_Label' `$Tool_Name") -and $helpText.Contains('.Text = $Contact.SelfXMail')) $true 'Help: the contact comes from Get-SelfXHelpContact, Support_Mail of SelfX only as text'
    Assert-Equal ($helpText -match '\.Replace\(|ExpandString|XamlReader\]::(Parse|Load)\(\s*"') $false 'Help: no value of the configuration is put into the XAML (only literal XAML, values through .Text)'
    Assert-Equal (@([regex]::Matches($helpText, "XamlReader\]::Parse\(@'")).Count -eq 1 -and $helpText.Contains("-ContentXaml @'")) $true 'Help: the dialog and its rows are literal here-strings'
    Assert-Equal ($updateHelpText.Contains('$Script:Report_Mail = $Contact.ReportMail') -and $guiText.Contains('$null = Update-SelfXHelpContact') -and $guiText -notmatch '\$Contact = \$Global:SelfX_HelpContact') $true 'Help: the same routing as the ticket; the device logs e-mail goes to its address; nothing reads an old contact'
    Assert-Equal ($guiText -match "If\(\`$PostAction -eq 'MailReport'\)\s*\{[^{}]*?\`$null = Update-SelfXHelpContact") $true 'Help: the device logs e-mail determines its recipient again before it opens'
    # Follow-up to B24: Update-SelfXHelpContact determines the contact again each time (a group tag set later applies) and, when the values
    # of the device cannot be read, uses the default recipient of the ticket (not the ticket off).
    $savedHelpContact = $Global:SelfX_HelpContact
    $savedSupport = $Global:SelfX_Support
    $savedReportMail = $script:Report_Mail
    try {
        & {
            $Ticket_Available = $true
            $Ticket_Routing = 'ROUTING'
            $Support_Phone_number = ''
            $Global:SelfX_Support = [pscustomobject]@{ SupportMail = 'support@example.com'; TicketMail = 'desk@example.com'; UseRouting = $true }
            $Global:SelfX_HelpContact = $null
            $script:helpUpdateLog = [System.Collections.Generic.List[string]]::new()
            $script:helpUpdateCalls = [System.Collections.Generic.List[string]]::new()
            $script:helpUpdateAnswer = 'Default'
            function Get-SelfXText { param($Name, $Default) return $Default }
            function Write-SelfXLog { param($Message, $Level = 'Info') $script:helpUpdateLog.Add("$Level|$Message") }
            function ConvertTo-SelfXTicketAssignmentText { param($Unit, $Source) return "$Unit ($Source)" }
            function Get-SelfXHelpContact {
                param($Contact, [bool]$TicketAvailable, $Routing, $DeviceValues, $Phone, $Hours)
                $script:helpUpdateCalls.Add("$TicketAvailable|$Routing|$($null -eq $DeviceValues)")
                if ($null -eq $DeviceValues -and $script:helpUpdateAnswer -ceq 'Throw') { throw 'values of the device not readable' }
                if ($null -eq $DeviceValues -and $script:helpUpdateAnswer -ceq 'Unit') {
                    return [pscustomobject]@{ Organization = $true; Unit = 'IT1'; Source = 'Rule 1 (GroupTag)'; Mail = 'it1@example.com'; ReportMail = 'it1@example.com'; Target = [pscustomobject]@{ To = 'it1@example.com' } }
                }
                return [pscustomobject]@{ Organization = $false; Unit = ''; Source = 'Default'; Mail = 'desk@example.com'; ReportMail = 'desk@example.com'; Target = [pscustomobject]@{ To = 'desk@example.com' } }
            }
            . ([scriptblock]::Create($updateHelpText))
            $first = Update-SelfXHelpContact
            Assert-Equal "$($first.Mail)|$($first.Target.To)|$($script:Report_Mail)|$($Global:SelfX_HelpContact.Mail)" 'desk@example.com|desk@example.com|desk@example.com|desk@example.com' 'Help update: default recipient for help, ticket and logs e-mail'
            $script:helpUpdateAnswer = 'Unit'
            $second = Update-SelfXHelpContact
            Assert-Equal "$($second.Mail)|$($second.Target.To)|$($script:Report_Mail)|$($Global:SelfX_HelpContact.Mail)" 'it1@example.com|it1@example.com|it1@example.com|it1@example.com' 'Help update: an assignment that appears later applies without a restart'
            Assert-Equal (@($script:helpUpdateLog | Where-Object { $_ -like '*assignment of the device: IT1*' }).Count) 1 'Help update: the new assignment is logged once'
            $null = Update-SelfXHelpContact
            Assert-Equal (@($script:helpUpdateLog | Where-Object { $_ -like '*assignment of the device: IT1*' }).Count) 1 'Help update: the same assignment is not logged again'
            $script:helpUpdateAnswer = 'Throw'
            $third = Update-SelfXHelpContact
            Assert-Equal "$($third.Mail)|$($script:Report_Mail)|$($script:helpUpdateCalls[-1])" 'desk@example.com|desk@example.com|True||False' 'Help update: values of the device not readable = default recipient of the ticket (ticket stays on, no routing, no device values)'
            Assert-Equal (@($script:helpUpdateLog | Where-Object { $_ -like 'Warning|The assignment of the device could not be determined*' }).Count) 1 'Help update: the failure is logged as a warning'
        }
    } finally {
        $Global:SelfX_HelpContact = $savedHelpContact
        $Global:SelfX_Support = $savedSupport
        $script:Report_Mail = $savedReportMail
    }
    Assert-Equal ($guiText.Contains('Get-SelfXCopilotAvailability -Mode $Global:SelfX_Environment.Mode') -and ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\CopilotPrompt.ps1')).Contains('if ($Mode -cne ''Client'') { $reason = ''TerminalServer'' }'))) $true 'Copilot: only in the mode Client (never on a terminal server, also not with an unknown mode; decided in CopilotPrompt.ps1)'
    $helpXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="HelpRows"') }, $true).Value
    $rowXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="Note"') -and $n.Value.Contains('<Border') }, $true).Value
    Assert-Equal ($helpXaml -match '<TextBox Name="HelpSelfXValue"[^>]*AutomationProperties\.LabeledBy="\{Binding ElementName=HelpSelfXLabel\}"') $true 'B25: the address for problems with SelfX itself is named by its label'
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXProviderView')))
    foreach ($providerCase in @(
            @{ P = [pscustomobject]@{ Available = $false; Name = ''; Uri = $null }; Panel = 'Collapsed'; Link = 'Collapsed'; Text = '' },
            @{ P = [pscustomobject]@{ Available = $true; Name = '<Contoso> {0} & IT'; Uri = $null }; Panel = 'Visible'; Link = 'Collapsed'; Text = (Get-SelfXString 'Provider_Text' '<Contoso> {0} & IT') },
            @{ P = [pscustomobject]@{ Available = $true; Name = 'Contoso IT'; Uri = 'https://it.example.com/' }; Panel = 'Visible'; Link = 'Visible'; Text = (Get-SelfXString 'Provider_Text' 'Contoso IT') })) {
        $Provider = $providerCase.P
        $dialog = New-SelfXDialog -Title 'Help' -ContentXaml $helpXaml
        Set-SelfXProviderView -Dialog $dialog -TextName 'HelpProviderText' -LinkName 'HelpProviderLink' -PanelName 'HelpProvider'
        Assert-Equal "$($dialog.FindName('HelpProvider').Visibility)|$($dialog.FindName('HelpProviderLink').Visibility)|$($dialog.FindName('HelpProviderText').Text)" "$($providerCase.Panel)|$($providerCase.Link)|$($providerCase.Text)" "Help: publisher '$($providerCase.P.Name)' (only as text, link only with a checked address)"
        Assert-Equal ($dialog.FindName('HelpSelfX').Visibility) 'Collapsed' 'Help: "Problems with SelfX itself" is hidden by default'
        $dialog.Close()
    }
    $Provider = $null
    $row = [Windows.Markup.XamlReader]::Parse($rowXaml)
    Assert-Equal (($row.FindName('Note') -ne $null) -and ($row.FindName('Note').Visibility -eq 'Collapsed') -and ($row.FindName('Go') -ne $null)) $true 'Help: the row has a hidden note and a button'
    $aboutXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="AboutProvider"') }, $true).Value
    $dialog = New-SelfXDialog -Title 'About' -ContentXaml $aboutXaml
    Assert-Equal (($dialog.FindName('AboutProviderText') -ne $null) -and ($dialog.FindName('AboutProvider').Visibility -eq 'Collapsed')) $true 'About: the publisher line exists and is hidden by default'
    $dialog.Close()
    # --- Copilot Chat in three steps (step 27a) ----------------------------------------------------------------------------------
    . ([scriptblock]::Create((Get-FunctionText $gui 'Test-SelfXCopilotOffer')))
    Assert-Equal (Test-SelfXCopilotOffer -Available $true -Entry 'ActionFailed') $true 'Copilot: offered after a failed action'
    Assert-Equal (Test-SelfXCopilotOffer -Available $false -Entry 'ActionFailed') $false 'Copilot: not offered after a failed action when Copilot is off, has no valid address or the mode is a terminal server'
    Assert-Equal (Test-SelfXCopilotOffer -Available $true -Entry 'Status' -Issues 0) $false 'Copilot: not offered on the status page without an error or a warning'
    Assert-Equal (Test-SelfXCopilotOffer -Available $true -Entry 'Status' -Issues 2) $true 'Copilot: offered on the status page with an error or a warning'
    Assert-Equal (Test-SelfXCopilotOffer -Available $false -Entry 'Status' -Issues 2) $false 'Copilot: not offered on the status page when Copilot is not available'
    $hintOn = @(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true | Where-Object { $_.Uri -eq 'selfx:copilot' })[0]
    Assert-Equal "$($hintOn.Note)" (Get-SelfXString 'Copilot_Guide_Row_Hint') 'Copilot: with the ticket the row says "quick help before you create a ticket"'
    $hintOff = @(Get-SelfXHelpEntries -TicketAvailable $false -CopilotAvailable $true | Where-Object { $_.Uri -eq 'selfx:copilot' })[0]
    Assert-Equal "$($hintOff.Note)" '' 'Copilot: without the ticket the row has no such hint'
    Assert-Equal (@(Get-SelfXHelpEntries -TicketAvailable $true -CopilotAvailable $true)[0].Uri) 'selfx:ticket' 'Copilot: in the help window the ticket stays first'
    # The three steps (dialog loaded, never shown). Nothing here starts a process or touches the clipboard.
    . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXCopilotStep')))
    $copilotXaml = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('Name="CopilotPage1"') }, $true).Value
    $dialog = New-SelfXDialog -Title 'Copilot' -Width 640 -ContentXaml $copilotXaml
    foreach ($name in 'CopilotStep', 'CopilotPage1', 'CopilotPage2', 'CopilotPage3', 'CopilotText', 'CopilotPreview', 'CopilotBack', 'CopilotNext', 'CopilotClose', 'CopilotCopyAgain', 'CopilotReopen', 'CopilotYes', 'CopilotNo', 'CopilotSupport', 'CopilotTrouble', 'CopilotWhat', 'CopilotResult') {
        Assert-Equal ($dialog.FindName($name) -ne $null) $true "Copilot dialog control $name"
    }
    $state = { param($d) (@('CopilotPage1', 'CopilotPage2', 'CopilotPage3', 'CopilotBack', 'CopilotNext') | ForEach-Object { "$($d.FindName($_).Visibility)".Substring(0, 1) }) -join '' }
    Set-SelfXCopilotStep $dialog 1
    Assert-Equal (& $state $dialog) 'VCCCV' 'Copilot step 1: description, no Back, Next'
    Assert-Equal $dialog.FindName('CopilotStep').Text (Get-SelfXString 'Copilot_Guide_Step_Text' 1) 'Copilot step 1: the step is shown'
    Assert-Equal $dialog.FindName('CopilotNext').Content (Get-SelfXString 'Copilot_Guide_Next_Button') 'Copilot step 1: the button continues'
    Set-SelfXCopilotStep $dialog 2
    Assert-Equal (& $state $dialog) 'CVCVV' 'Copilot step 2: check, Back and the button "copy and open"'
    Assert-Equal $dialog.FindName('CopilotNext').Content (Get-SelfXString 'Copilot_Open_Button') 'Copilot step 2: the button copies and opens Copilot'
    Set-SelfXCopilotStep $dialog 3
    Assert-Equal (& $state $dialog) 'CCVCC' 'Copilot step 3: instructions stay open, no Back, no Next'
    Assert-Equal $dialog.FindName('CopilotNext').IsEnabled $true 'Copilot step 3: nothing closes the dialog by itself'
    Assert-Equal "$($dialog.FindName('CopilotSupport').Visibility)/$($dialog.FindName('CopilotTrouble').Visibility)/$($dialog.FindName('CopilotWhat').Visibility)" 'Collapsed/Collapsed/Collapsed' 'Copilot: support text and explanations are hidden at first'
    $dialog.FindName('CopilotText').Text = 'Teams <b>{0}</b> & more'
    Set-SelfXCopilotStep $dialog 1
    Assert-Equal $dialog.FindName('CopilotText').Text 'Teams <b>{0}</b> & more' 'Copilot: Back keeps the description'
    $dialog.Close()
    $copilotText = Get-FunctionText $gui 'Show-SelfXCopilotDialog'
    Assert-Equal ($copilotText -match '\.Replace\(|ExpandString|XamlReader\]::(Parse|Load)\(\s*"') $false 'Copilot dialog: no value is put into the XAML (only literal XAML, values through .Text and .Content)'
    Assert-Equal ($copilotText.Contains('If(-not $Copilot_Available) { return }')) $true 'Copilot dialog: never opens when Copilot is not available (terminal server, switched off, invalid address)'
    Assert-Equal ($copilotText -match 'Start-Process|Get-Clipboard|GetText|GetDataObject|ContainsText') $false 'Copilot dialog: no process start and no clipboard reading in the dialog itself'
    Assert-Equal ($copilotText.Contains('If($Description)') -and $copilotText.Contains('Set-SelfXCopilotStep $Dialog 2')) $true 'Copilot dialog: a given description starts at step 2'
    Assert-Equal ($copilotText.Contains('Show-SelfXTicketDialog -FromCopilot -Description $Text_Box.Text')) $true 'Copilot dialog: "No" opens the ticket with the description offered'
    $openText = Get-FunctionText $gui 'Open-SelfXCopilot'
    Assert-Equal ($openText.IndexOf('Test-SelfXCopilotUrl $Copilot_Url') -ge 0 -and $openText.IndexOf('Test-SelfXCopilotUrl $Copilot_Url') -lt $openText.IndexOf('Start-Process $Copilot_Url')) $true 'Copilot: "open again" uses the same address check before the browser starts'
    Assert-Equal ([regex]::Matches($guiText, 'Start-Process \$Copilot_Url').Count) 1 'Copilot: one place starts the browser, with the checked address only'
    Assert-Equal ((Get-FunctionText $gui 'Copy-SelfXCopilotText') -match 'Get-Clipboard|GetText|GetDataObject|ContainsText') $false 'Copilot: the text is written to the clipboard, never read from it'
    $ticketText = Get-FunctionText $gui 'Show-SelfXTicketDialog'
    Assert-Equal ($ticketText.Contains('-CopilotTried:(') -and $ticketText.Contains("'TicketCopilotTried'")) $true 'Ticket: the note "Copilot Chat was tried" can be switched off'
    Assert-Equal ($ticketText.Contains('Name="TicketAttempts"') -and $ticketText.Contains('-Attempts') -and $ticketText.Contains("FindName('TicketAttemptsList').Text")) $true 'Ticket: what was tried is shown in the dialog and can be switched off'
    Assert-Equal ($ticketText -match '\.Replace\(|XamlReader\]::(Parse|Load)\(\s*"') $false 'Ticket: the description is put in through .Text only'
    Assert-Equal ($guiText.Contains("`$InfoBar_Copilot.Add_Click({ Show-SelfXCopilotDialog })") -and $guiText.Contains("`$Btn_StatusCopilot.Add_Click({ Show-SelfXCopilotDialog })")) $true 'Copilot: the two new entry points open the dialog'
    $failedCalls = [regex]::Matches($guiText, "SetDangerAlert\(\(Get-SelfXString '(Action_Failed_ExitCode_Text|Action_Failed_Text|Action_Timeout_Text)'[^\r\n]*, \`$True\)")
    # Guided run (26c-3): a failure of a solution or repair shows its result in the row with "Ask Copilot Chat" (where offered); the message bar
    # keeps it for "Fix all problems" (a link that could not be opened shows its result in the row since the review of 26c-3).
    Assert-Equal ($failedCalls.Count -ge 3) $true 'Copilot: every failed action outside the guided run offers Copilot in the message bar'
    Assert-Equal ((Get-FunctionText $gui 'Set-SelfXRowFlowView').Contains("`$Values.NextCopilot = [bool]`$Result.Copilot -and (Test-SelfXCopilotOffer -Available `$Copilot_Available -Entry 'ActionFailed')")) $true 'Copilot: the result of a failed guided run offers Copilot Chat beside the ticket'
    Assert-Equal (@([regex]::Matches($guiText, "SetDangerAlert\(\(Get-SelfXString '(Script_Not_Found_Text|Report_Not_Found_Text)'[^\r\n]*, \`$True\)")).Count) 0 'Copilot: a missing script or report is no failed action'
    # Texts of the steps exist in every language file with the same placeholders as English.
    $enXml = [xml][IO.File]::ReadAllText("$sources\Languages\en.xml")
    $guideIds = @($enXml.DocumentElement.UI.ChildNodes | Where-Object { $_.LocalName -like 'Copilot_Guide_*' } | ForEach-Object { $_.LocalName })
    Assert-Equal ($guideIds.Count -ge 28) $true 'Copilot: the new texts exist in en.xml'
    foreach ($file in Get-ChildItem "$sources\Languages" -Filter '*.xml') {
        $langXml = [xml][IO.File]::ReadAllText($file.FullName)
        foreach ($id in $guideIds) {
            $node = $langXml.DocumentElement.UI.SelectSingleNode($id)
            Assert-Equal ($node -ne $null -and $node.InnerText.Trim().Length -gt 0) $true "Copilot: $id exists in $($file.Name)"
            if ($node) { Assert-Equal (@([regex]::Matches($node.InnerText, '\{\d+\}') | ForEach-Object { $_.Value } | Sort-Object) -join ',') (@([regex]::Matches($enXml.DocumentElement.UI.SelectSingleNode($id).InnerText, '\{\d+\}') | ForEach-Object { $_.Value } | Sort-Object) -join ',') "Copilot: placeholders of $id in $($file.Name)" }
        }
    }

    # --- TerminalServer_Health and the view of the user (19c) ------------------------------------------------------------------
    Assert-Equal ($guiText.Contains('If(-not $Global:SelfX_View.Health) { return $False }') -and $guiText.IndexOf('If(-not $Global:SelfX_View.Health) { return $False }') -lt $guiText.IndexOf('$Global:Health_PS = [PowerShell]::Create()')) $true 'View: the window asks the service for no device status the user may not see'
    Assert-Equal ($guiText.Contains("If(-not (Test-SelfXStatusPageShown -View `$Global:SelfX_View -ShowStatusPage (Get-SelfXText `"Show_Status_Page`" `"True`"))) { `$Nav_Status.Visibility = 'Collapsed' }")) $true 'View: the page Device status is hidden'
    Assert-Equal ($guiText.Contains('-TerminalServer:$TerminalServer -ServerRows $ServerRows') -and $trayText.Contains('-TerminalServer:$TerminalServer -ServerRows $ServerRows')) $true 'View: window and status icon collect the system information for the view of the user'
    Assert-Equal ($guiText.Contains('.AddArgument([bool]$Global:SelfX_View.TerminalServer).AddArgument([bool]$Global:SelfX_View.ServerRows)') -and $trayText.Contains('.AddArgument([bool]$Global:Tray_View.TerminalServer).AddArgument([bool]$Global:Tray_View.ServerRows)')) $true 'View: the values of the view reach the background collection'
    Assert-Equal ($guiText.Contains('-WindowsBuild $(If($Global:SelfX_View.ServerRows)')) $true 'View: the ticket names the Windows build only with server rows'
    Assert-Equal ($trayText.Contains('If($Global:Tray_Job -or -not $Global:Tray_StatusShown) { return }') -and $trayText.Contains('$Tray_Status_Open, $Tray_Status_Check)) { $Item.Visible = $false }')) $true 'View: the status icon asks for no status and hides the status entries'

    # --- Greeting: always neutral (Greeting_Neutral); no name of the user is read ---------------------------------------------
    Assert-Equal (Test-Path -LiteralPath "$sources\UserName.ps1") $false 'Greeting: UserName.ps1 (first name lookup) is removed'
    Assert-Equal ($mainXml.SelectSingleNode("//*[@Name='Greeting']") -ne $null -and -not $mainXml.SelectSingleNode("//*[@Name='Greeting']").HasAttribute('Text')) $true 'Greeting: one TextBlock without text in the XAML'
    Assert-Equal ($main -match 'Greeting_(Morning|Day|Evening|Neutral)') $false 'Greeting: no greeting text in the XAML'
    Assert-Equal ([regex]::Matches($guiText, '\$Greeting\.Text\s*=').Count) 1 'Greeting: the window sets the text once'
    Assert-Equal ($guiText.Contains("`$Greeting.Text = [string](Get-SelfXString 'Greeting_Neutral')")) $true 'Greeting: the text is Greeting_Neutral'
    $guiTokens = $null; [void][System.Management.Automation.Language.Parser]::ParseFile("$sources\Self_X.ps1", [ref]$guiTokens, [ref]$null)
    $guiCode = (@($guiTokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text }) -join ' ')
    Assert-Equal ($guiCode -match 'SelfXWinRT|Windows\.System\.User|KnownUserProperties|UserName\.ps1|PrintFirstName|FirstNameLookup|GetUserNameEx|Greeting_(Morning|Day|Evening)') $false 'Greeting: the window reads no name (no WinRT, no lookup process, no texts with a name)'
    # Greeting_Name is no setting: the window does not read it.
    Assert-Equal ($guiCode.Contains('Greeting_Name')) $false 'Greeting_Name: the window reads no such setting'
    $toolConfigGreeting = [xml][IO.File]::ReadAllText("$sources\Tool_Config.xml")
    Assert-Equal ($null -eq $toolConfigGreeting.GUI_Config.SelectSingleNode('Greeting_Name')) $true 'Greeting_Name: not in the delivered Tool_Config.xml'
    foreach ($file in Get-ChildItem -LiteralPath "$sources\Languages" -Filter '*.xml') {
        $lang = [xml][IO.File]::ReadAllText($file.FullName)
        foreach ($key in 'Greeting_Morning', 'Greeting_Day', 'Greeting_Evening') {
            Assert-Equal ($null -eq $lang.SelfX_Language.UI.SelectSingleNode($key)) $true "$($file.Name): $key (text with a name) is removed"
        }
        $neutralText = "$($lang.SelfX_Language.UI.Greeting_Neutral)"
        Assert-Equal ($neutralText.Length -gt 0 -and $neutralText -notmatch '[{}<>&]') $true "$($file.Name): Greeting_Neutral has no placeholder"
    }

    # Run ID of the service (protocol 1.3.0): logged, passed to the ticket and, since step 26c-3 (audit U1), shown with a failure and a timeout.
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    Assert-Equal ($guiText.Contains('-RunId $Global:SelfX_TicketRun.RunId -RunActionName $Global:SelfX_TicketRun.Name')) $true 'Run ID: the ticket gets the run ID and the action name of the result it was opened from (B46)'
    Assert-Equal ($guiText.Contains('SelfX_LastRunId')) $false 'Run ID: no run ID that lives on for the whole session (B46)'
    Assert-Equal ($guiText.Contains('$Run_Id = "$($Result.RunId)"') -and $guiText.Contains('$Flow.RunId = Get-SelfXFlowRunIdText $RunId')) $true 'Run ID: only the run ID checked by the client is kept, in the flow of its result; an answer without one leaves it empty'
    Assert-Equal ($guiText -match "Service action '\{0\}' \(\{1\}\): \{2\}, exit code \{3\}, run \{4\}\. \{5\}") $true 'Run ID: the log line of the window names the run ID'
    # Shown only through the fixed text Flow_RunId_Text, and only a run ID that ConvertFrom-SelfXActionResponse checked (message bar of
    # "Fix all") or that Get-SelfXFlowRunIdText checked again (result in the row).
    foreach ($match in [regex]::Matches($guiText, 'Set\w+Alert[^\r\n]*(RunId|Run_Id)[^\r\n]*')) {
        Assert-Equal ($match.Value.Contains("Get-SelfXString 'Flow_RunId_Text' `$Run_Id")) $true "Run ID: a message shows it only with the fixed text ($($match.Value.Trim().Substring(0, [Math]::Min(60, $match.Value.Trim().Length))))"
    }
    Assert-Equal ((Get-FunctionText $gui 'Complete-SelfXFlow').Contains('Get-SelfXFlowRunIdText $RunId')) $true 'Run ID: the result in the row checks the run ID again'
    # Since step 26c-3 the run ID has exactly one text with one placeholder ({0}) in every language file.
    foreach ($file in Get-ChildItem -LiteralPath "$sources\Languages" -Filter '*.xml') {
        $runIdText = ([xml][IO.File]::ReadAllText($file.FullName)).SelfX_Language.UI.Flow_RunId_Text
        Assert-Equal ([regex]::Matches("$runIdText", '\{\d\}').Count -le 1 -and ((-not "$runIdText") -or "$runIdText".Contains('{0}'))) $true "$($file.Name): the text of the run ID has the placeholder {0} only"
    }
    # The window takes the run ID only from ConvertFrom-SelfXActionResponse; a result without RunId (older service) keeps the field empty.
    . "$sources\SelfXServiceClient.ps1"
    Assert-Equal "$((ConvertFrom-SelfXActionResponse -Response 'DONE 0').RunId)" '' 'Run ID: an answer of an older service has no run ID'
    Assert-Equal "$((ConvertFrom-SelfXActionResponse -Response 'DONE 0 K7M2QX4P').RunId)" 'K7M2QX4P' 'Run ID: an answer of protocol 1.3.0 has the run ID'
    Assert-Equal "$((ConvertFrom-SelfXActionResponse -Response 'DONE 0 K7M2QX4P').Status)/$((ConvertFrom-SelfXActionResponse -Response 'DONE 0 k7m2qx4p').Status)" 'Success/Error' 'Run ID: a wrong run ID makes the answer an error'

    # --- B41: UI Automation of the list of solutions and of the dialogs ---------------------------------
    # The rows are drawn again after every change (PowerShell objects do not notify WPF). WPF hands the same peer to the same row object
    # again, and UI Automation then saw no children of any row: no confirmation, no phases, no result, no start button, and a client could
    # press the button of another row. Update-SelfXActionRows fills the list with an empty pass in between. This part shows one small window
    # out of view (no taskbar button, never activated) with the row template of the window, changes the rows as the window does and reads
    # the tree with a UI Automation client on a second thread of this process (a client must not run on the thread of the window).
    $guiText = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    $rowsFn = Get-FunctionText $gui 'Update-SelfXActionRows'
    # Code of the window without its comments (positions of the comment tokens), so a comment never counts as a call.
    $guiCodeOnly = $guiText
    foreach ($comment in @($guiTokens | Where-Object { $_.Kind -eq 'Comment' } | Sort-Object { $_.Extent.StartOffset } -Descending)) {
        $guiCodeOnly = $guiCodeOnly.Remove($comment.Extent.StartOffset, $comment.Extent.EndOffset - $comment.Extent.StartOffset)
    }
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $probeXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SelfX UI Automation test" Width="700" Height="900" Left="-20000" Top="-20000" ShowActivated="False" ShowInTaskbar="False">
  <Window.Resources>
$Global:SelfX_StylesXaml
$Global:SelfX_TemplatesXaml
  </Window.Resources>
  <ScrollViewer><StackPanel>
    <ItemsControl Name="ActionsList" ItemTemplate="{StaticResource ActionTemplate}" ItemContainerStyle="{StaticResource ActionItemContainer}" Focusable="False"/>
    <ItemsControl Name="StatusCards" ItemTemplate="{StaticResource StatusTemplate}" ItemContainerStyle="{StaticResource CardItemContainer}"/>
  </StackPanel></ScrollViewer>
</Window>
"@
    $probeWindow = [Windows.Markup.XamlReader]::Parse($probeXaml)
    $probeWindow.Resources.MergedDictionaries.Add($dictionary)
    $ActionsList = $probeWindow.FindName('ActionsList')
    $statusCards = $probeWindow.FindName('StatusCards')
    . ([scriptblock]::Create($rowsFn))
    # B17, B21: the names for screen readers of a row and of a card come from these two functions of the window (the test uses the real ones).
    foreach ($name in 'Get-SelfXActionAutomationNames', 'Get-SelfXCardAutomationNames') { . ([scriptblock]::Create((Get-FunctionText $gui $name))) }
    function New-UiaTestRow([string]$Name) {
        $automation = Get-SelfXActionAutomationNames -Name $Name
        [pscustomobject]@{ Id = $Name; Name = $Name; RunName = $automation.Run; InfoShowName = $automation.InfoShow; InfoHideName = $automation.InfoHide
            Glyph = 'x'; ShortExplanation = "Short $Name"; Category = 'Test'; Context = 'User'; StartLocked = $false; ServiceDown = $false
            ServiceDownText = ''; InfoOpen = $false; InfoWhat = ''; InfoWhy = ''; InfoMore = ''; AlsoFor = ''; SearchMatch = ''; RowHelp = "Short $Name"; Running = $false; FlowPhase = ''; ConfirmYes = "Yes, $Name"
            ConfirmText = 'Shall I do this now?'; ConfirmKeeps = ''; ConfirmLoses = ''; ConfirmDuration = ''; ConfirmWarning = ''; ConfirmSystem = $false
            RunText = "Running $Name"; ResultTitle = "Done $Name"; ResultSpeech = "Done $Name"; ResultKind = 'Success'; ResultExitCode = ''; ResultRunId = ''
            P1Mark = 'Done'; P2Mark = 'Active'; P3Mark = 'Hidden'; P4Mark = 'Hidden'; ExpectedText = ''; RunNote = '' }
    }
    $uiaRows = @('Alpha', 'Bravo', 'Charlie', 'Delta' | ForEach-Object { New-UiaTestRow $_ })
    Update-SelfXActionRows -Items $uiaRows
    $uiaClicks = [System.Collections.Generic.List[string]]::new()
    $uiaClickHandler = [System.Windows.RoutedEventHandler]{
        param($ClickSender, $ClickArgs)
        $uiaClicks.Add("$($ClickArgs.OriginalSource.Tag):$($ClickArgs.OriginalSource.DataContext.Name)")
    }.GetNewClosure()
    $ActionsList.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $uiaClickHandler)
    $statusCards.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $uiaClickHandler)
    # Client: one entry per row of the list (name of the data item, AutomationIds below it); presses one button of one row when asked.
    $uiaClient = {
        param([IntPtr]$Handle, [string]$PressRow, [string]$PressId, [string]$ListId = 'ActionsList')
        $element = [System.Windows.Automation.AutomationElement]
        $byId = { param($Id) [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, $Id) }
        $list = $element::FromHandle($Handle).FindFirst('Descendants', (& $byId $ListId))
        foreach ($item in $list.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition)) {
            # B21: the item has a readable name ("Alpha", "Card CardA: Error"), no longer the text of the data object ("@{Id=Alpha; ...}").
            $row = if ($item.Current.Name -match '^(?:Card )?(\w+)(?::|$)') { $Matches[1] } else { '' }
            $ids = @($item.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.AutomationId } | Where-Object { $_ } | Sort-Object -Unique)
            $names = @{}
            foreach ($id in 'RunButton', 'InfoButton', 'Fix', 'CheckButton') { $found = $item.FindFirst('Descendants', (& $byId $id)); if ($found) { $names[$id] = $found.Current.Name } }
            if ($PressRow -and $row -eq $PressRow) { $item.FindFirst('Descendants', (& $byId $PressId)).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
            [pscustomobject]@{ Row = $row; Type = $item.Current.ControlType.ProgrammaticName; Ids = $ids; ItemName = $item.Current.Name; ItemHelp = $item.Current.HelpText; Names = $names }
        }
    }
    function Wait-UiaDispatcher([scriptblock]$Done, [int]$Seconds) {
        $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
        $frame = New-Object System.Windows.Threading.DispatcherFrame
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(30)
        $timer.Add_Tick({ if ((& $Done) -or [DateTime]::UtcNow -gt $deadline) { $frame.Continue = $false } }.GetNewClosure())
        $timer.Start(); [System.Windows.Threading.Dispatcher]::PushFrame($frame); $timer.Stop()
    }
    function Get-UiaRows([string]$PressRow = '', [string]$PressId = '', [string]$ListId = 'ActionsList') {
        $probeWindow.UpdateLayout()
        $handle = (New-Object System.Windows.Interop.WindowInteropHelper $probeWindow).Handle
        $client = [powershell]::Create()
        [void]$client.AddScript($uiaClient).AddArgument($handle).AddArgument($PressRow).AddArgument($PressId).AddArgument($ListId)
        $async = $client.BeginInvoke()
        # The window thread keeps working while the client asks (UI Automation calls arrive as window messages).
        Wait-UiaDispatcher -Done { $async.IsCompleted }.GetNewClosure() -Seconds 30
        if (-not $async.IsCompleted) { $client.Stop(); throw 'B41: the UI Automation client did not answer within 30 seconds' }
        $result = @($client.EndInvoke($async)); $client.Dispose()
        # A press of the client arrives in the window a moment later.
        if ($PressRow) { $clicks = $uiaClicks; Wait-UiaDispatcher -Done { $clicks.Count -gt 0 }.GetNewClosure() -Seconds 5 }
        return $result
    }
    function Assert-UiaRow($Rows, [string]$Row, [string[]]$Ids, [string]$Message) {
        $entry = @($Rows | Where-Object { $_.Row -eq $Row })
        Assert-Equal $entry.Count 1 "$Message`: row $Row is one data item"
        foreach ($id in $Ids) { Assert-Equal ($entry[0].Ids -contains $id) $true "$Message`: row $Row has $id for UI Automation" }
    }
    try {
        $probeWindow.Show()
        $tree = Get-UiaRows
        Assert-Equal (@($tree).Count) 4 'B41: four rows for UI Automation'
        foreach ($name in 'Alpha', 'Bravo', 'Charlie', 'Delta') { Assert-UiaRow $tree $name @('RunButton', 'InfoButton') 'B41, first drawing' }
        # B21: every row is an item with the name of the solution (the short sentence as help text), not "@{Property=...}".
        foreach ($name in 'Alpha', 'Bravo', 'Charlie', 'Delta') {
            $entry = @($tree | Where-Object { $_.Row -eq $name })[0]
            Assert-Equal "$($entry.ItemName)|$($entry.ItemHelp)" "$name|Short $name" "B21: the item of the row $name has the name of the solution and the short sentence as help text"
            Assert-Equal ($entry.ItemName.Contains('@{') -or $entry.ItemName.Contains('Property=')) $false "B21: the item of the row $name shows no object text to a screen reader"
        }
        # B17: the start and the info button name their solution; no two rows have the same name for the same button.
        foreach ($name in 'Alpha', 'Bravo', 'Charlie', 'Delta') {
            $entry = @($tree | Where-Object { $_.Row -eq $name })[0]
            Assert-Equal "$($entry.Names['RunButton'])|$($entry.Names['InfoButton'])" "$(Get-SelfXString 'Action_Run_Named' $name)|$(Get-SelfXString 'Action_Info_Show_Named' $name)" "B17: start and info button of the row $name name the solution"
        }
        foreach ($id in 'RunButton', 'InfoButton') {
            Assert-Equal (@($tree | ForEach-Object { $_.Names[$id] } | Sort-Object -Unique).Count) 4 "B17: the four $id names are different"
        }
        # The info button says "hide" with the explanation open, again with the name of the solution (the same row object, drawn again).
        $uiaRows[2].InfoOpen = $true
        Update-SelfXActionRows -Keep
        $tree = Get-UiaRows
        Assert-Equal "$((@($tree | Where-Object { $_.Row -eq 'Charlie' })[0]).Names['InfoButton'])" "$(Get-SelfXString 'Action_Info_Hide_Named' 'Charlie')" 'B17: with the explanation open the info button of the row says "hide" and names the solution'
        Assert-Equal "$((@($tree | Where-Object { $_.Row -eq 'Alpha' })[0]).Names['InfoButton'])" "$(Get-SelfXString 'Action_Info_Show_Named' 'Alpha')" 'B17: the other rows keep "what does this solution do"'
        $uiaRows[2].InfoOpen = $false
        Update-SelfXActionRows -Keep
        # Confirmation (all start buttons locked), then cancel through UI Automation.
        $uiaRows[1].FlowPhase = 'Confirm'; foreach ($r in $uiaRows) { $r.StartLocked = $true }
        Update-SelfXActionRows -Keep
        $uiaClicks.Clear()
        $tree = Get-UiaRows -PressRow 'Bravo' -PressId 'ConfirmNo'
        Assert-UiaRow $tree 'Bravo' @('ConfirmText', 'ConfirmYes', 'ConfirmNo', 'RunButton', 'InfoButton') 'B41, confirmation open'
        foreach ($name in 'Alpha', 'Charlie', 'Delta') { Assert-UiaRow $tree $name @('RunButton', 'InfoButton') 'B41, confirmation open in another row' }
        Assert-Equal ($uiaClicks -join '|') 'FlowNo:Bravo' 'B41: "Cancel" pressed through UI Automation reaches the row of the confirmation'
        # Running: the phases.
        $uiaRows[1].FlowPhase = 'Running'; foreach ($r in $uiaRows) { $r.StartLocked = $false }; $uiaRows[1].Running = $true
        Update-SelfXActionRows -Keep
        $tree = Get-UiaRows
        Assert-UiaRow $tree 'Bravo' @('RunText', 'Phase1Text', 'Phase2Text', 'RunButton') 'B41, running'
        # Result: title and close button; the start button of another row hits that row.
        $uiaRows[1].FlowPhase = 'Result'; $uiaRows[1].Running = $false
        Update-SelfXActionRows -Keep
        $uiaClicks.Clear()
        $tree = Get-UiaRows -PressRow 'Delta' -PressId 'RunButton'
        Assert-UiaRow $tree 'Bravo' @('ResultTitle', 'FlowClose', 'RunButton', 'InfoButton') 'B41, result'
        Assert-Equal ($uiaClicks -join '|') 'Run:Delta' 'B41: the start button pressed through UI Automation is the one of its own row (after a result)'
        # Search: other rows in another order, the same row objects.
        Update-SelfXActionRows -Items @($uiaRows[2], $uiaRows[1])
        $uiaClicks.Clear()
        $tree = Get-UiaRows -PressRow 'Charlie' -PressId 'RunButton'
        Assert-Equal ((@($tree) | ForEach-Object { $_.Row }) -join ',') 'Charlie,Bravo' 'B41, search: the rows of the search in their order'
        Assert-UiaRow $tree 'Charlie' @('RunButton', 'InfoButton') 'B41, search'
        Assert-UiaRow $tree 'Bravo' @('ResultTitle', 'RunButton') 'B41, search'
        Assert-Equal ($uiaClicks -join '|') 'Run:Charlie' 'B41: the start button pressed through UI Automation is the one of its own row (after a search)'
        Update-SelfXActionRows -Items @()
        Assert-Equal (@($ActionsList.ItemsSource).Count) 0 'B41: no rows (search without a hit)'

        # A client that keeps what it found (a screen reader on "Start"): WPF gives the peer of a row back from its store of weak
        # references while a client holds it, with its state reset (ItemsControlAutomationPeer.ReusePeerForItem). The same client then
        # reads the tree again: every row has its parts, a press hits its own row, and the old held button never presses another row.
        $heldRows = @('Alpha', 'Bravo', 'Charlie', 'Delta' | ForEach-Object { New-UiaTestRow $_ })
        Update-SelfXActionRows -Items $heldRows
        $heldRunspace = [runspacefactory]::CreateRunspace()
        $heldRunspace.Open()
        function Invoke-UiaHeld([scriptblock]$Script, [object[]]$Arguments, [switch]$WaitForClick) {
            $probeWindow.UpdateLayout()
            $client = [powershell]::Create()
            $client.Runspace = $heldRunspace
            [void]$client.AddScript($Script)
            foreach ($argument in $Arguments) { [void]$client.AddArgument($argument) }
            $async = $client.BeginInvoke()
            Wait-UiaDispatcher -Done { $async.IsCompleted }.GetNewClosure() -Seconds 30
            if (-not $async.IsCompleted) { $client.Stop(); throw 'B41: the UI Automation client that holds a row did not answer within 30 seconds' }
            $result = @($client.EndInvoke($async)); $client.Dispose()
            if ($WaitForClick) { $clicks = $uiaClicks; Wait-UiaDispatcher -Done { $clicks.Count -gt 0 }.GetNewClosure() -Seconds 2 }
            return $result
        }
        $heldHandle = (New-Object System.Windows.Interop.WindowInteropHelper $probeWindow).Handle
        # The client takes the row Bravo and its start button and keeps both (global scope of its own runspace).
        $holdNames = Invoke-UiaHeld -Arguments @($heldHandle) -Script {
            param([IntPtr]$Handle)
            $element = [System.Windows.Automation.AutomationElement]
            $list = $element::FromHandle($Handle).FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, 'ActionsList'))
            $global:HeldRow = @($list.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -eq 'Bravo' })[0]
            $global:HeldRun = $global:HeldRow.FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, 'RunButton'))
            "$([bool]$global:HeldRow)|$([bool]$global:HeldRun)"
        }
        Assert-Equal ($holdNames -join '') 'True|True' 'B41, held client: row Bravo and its start button found and kept'
        # The held row comes back as the same element (same runtime ID): the test covers the peer that WPF gives back from its weak store.
        $sameRow = {
            param([IntPtr]$Handle)
            $element = [System.Windows.Automation.AutomationElement]
            $list = $element::FromHandle($Handle).FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, 'ActionsList'))
            $bravo = @($list.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -eq 'Bravo' })[0]
            [System.Windows.Automation.Automation]::Compare($global:HeldRow, $bravo)
        }
        $pressHeld = {
            try { $global:HeldRun.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); 'invoked' } catch { $_.Exception.GetType().Name }
        }
        # Confirmation in the held row.
        $heldRows[1].FlowPhase = 'Confirm'; foreach ($r in $heldRows) { $r.StartLocked = $true }
        Update-SelfXActionRows -Keep
        $uiaClicks.Clear()
        $tree = Invoke-UiaHeld -Script $uiaClient -Arguments @($heldHandle, 'Bravo', 'ConfirmNo') -WaitForClick
        Assert-UiaRow $tree 'Bravo' @('ConfirmText', 'ConfirmYes', 'ConfirmNo', 'RunButton', 'InfoButton') 'B41, held client, confirmation open'
        foreach ($name in 'Alpha', 'Charlie', 'Delta') { Assert-UiaRow $tree $name @('RunButton', 'InfoButton') 'B41, held client, confirmation open in another row' }
        Assert-Equal ($uiaClicks -join '|') 'FlowNo:Bravo' 'B41, held client: "Cancel" reaches the row of the confirmation'
        Assert-Equal "$(Invoke-UiaHeld -Script $sameRow -Arguments @($heldHandle))" 'True' 'B41, held client: the held row is given back as the same element after the drawing (weak store of WPF)'
        # Running and result in the held row.
        $heldRows[1].FlowPhase = 'Running'; $heldRows[1].Running = $true; foreach ($r in $heldRows) { $r.StartLocked = $false }
        Update-SelfXActionRows -Keep
        $tree = Invoke-UiaHeld -Script $uiaClient -Arguments @($heldHandle, '', '')
        Assert-UiaRow $tree 'Bravo' @('RunText', 'Phase1Text', 'Phase2Text', 'RunButton') 'B41, held client, running'
        foreach ($name in 'Alpha', 'Charlie', 'Delta') { Assert-UiaRow $tree $name @('RunButton', 'InfoButton') 'B41, held client, running in another row' }
        $heldRows[1].FlowPhase = 'Result'; $heldRows[1].Running = $false
        Update-SelfXActionRows -Keep
        $uiaClicks.Clear()
        $tree = Invoke-UiaHeld -Script $uiaClient -Arguments @($heldHandle, 'Delta', 'RunButton') -WaitForClick
        Assert-UiaRow $tree 'Bravo' @('ResultTitle', 'FlowClose', 'RunButton', 'InfoButton') 'B41, held client, result'
        Assert-Equal ($uiaClicks -join '|') 'Run:Delta' 'B41, held client: the start button of another row hits that row'
        # The old held start button: no press of another row (nothing, or its own row).
        $uiaClicks.Clear()
        $pressed = Invoke-UiaHeld -Script $pressHeld -WaitForClick
        Assert-Equal (@($uiaClicks | Where-Object { $_ -ne 'Run:Bravo' }).Count) 0 "B41, held client: the old start button presses no other row ($($pressed -join ''); $($uiaClicks -join '|'))"
        # Search with the same row objects.
        Update-SelfXActionRows -Items @($heldRows[2], $heldRows[1])
        $uiaClicks.Clear()
        $tree = Invoke-UiaHeld -Script $uiaClient -Arguments @($heldHandle, 'Charlie', 'RunButton') -WaitForClick
        Assert-Equal ((@($tree) | ForEach-Object { $_.Row }) -join ',') 'Charlie,Bravo' 'B41, held client, search: the rows of the search in their order'
        Assert-UiaRow $tree 'Charlie' @('RunButton', 'InfoButton') 'B41, held client, search'
        Assert-UiaRow $tree 'Bravo' @('ResultTitle', 'RunButton', 'InfoButton') 'B41, held client, search'
        Assert-Equal ($uiaClicks -join '|') 'Run:Charlie' 'B41, held client: a press after the search hits its own row'
        Assert-Equal "$(Invoke-UiaHeld -Script $sameRow -Arguments @($heldHandle))" 'True' 'B41, held client: the held row is the same element after the search'
        $uiaClicks.Clear()
        $pressed = Invoke-UiaHeld -Script $pressHeld -WaitForClick
        Assert-Equal (@($uiaClicks | Where-Object { $_ -ne 'Run:Bravo' }).Count) 0 "B41, held client: the old start button presses no other row after the search ($($pressed -join ''); $($uiaClicks -join '|'))"
        $heldRunspace.Dispose()

        # Status cards (B41): Update-SelfXStatusView builds new card objects each time, so every card gets a new peer. Two cards with the
        # real StatusTemplate, built twice with new objects of the same content, one with an open confirmation.
        function New-UiaTestCard([string]$Name, [string]$Phase) {
            $automation = Get-SelfXCardAutomationNames -Property "Card $Name" -Status 'Error' -Detail "Detail $Name" -FixText "Fix $Name"
            [pscustomobject]@{ Name = $Name; Property = "Card $Name"; Detail = "Detail $Name"; Glyph = 'x'; Status = 'Error'; HasFix = $true; FixText = "Fix $Name"; FixGlyph = 'x'
                ItemName = $automation.ItemName; ItemHelp = $automation.ItemHelp; FixName = $automation.FixName; CheckName = $automation.CheckName
                FixEnabled = $true; FixHelp = ''; FixBlocked = $false; FixBlockedText = ''; HasBlock = $false; FixLocked = $false; IsSettings = $false; Running = $false
                FlowPhase = $Phase; ConfirmYes = "Yes, $Name"; ConfirmText = 'Shall I do this now?'; ConfirmKeeps = ''; ConfirmLoses = ''; ConfirmDuration = ''; ConfirmWarning = ''
                ConfirmSystem = $true; RunText = ''; ResultTitle = ''; ResultSpeech = ''; ResultKind = 'Success'; ResultExitCode = ''; ResultRunId = ''
                P1Mark = 'Hidden'; P2Mark = 'Hidden'; P3Mark = 'Hidden'; P4Mark = 'Hidden'; ExpectedText = ''; RunNote = '' }
        }
        $statusCards.ItemsSource = @((New-UiaTestCard 'CardA' ''), (New-UiaTestCard 'CardB' ''))
        $tree = Get-UiaRows -ListId 'StatusCards'
        foreach ($name in 'CardA', 'CardB') { Assert-UiaRow $tree $name @('Fix', 'CheckButton') 'B41, status cards' }
        # B21: a card is an item with the title and the state in words ("Card CardA: Error") and the detail as help text, not "@{Property=...}".
        # B17 for the cards: the repair and the check button name their card.
        foreach ($name in 'CardA', 'CardB') {
            $entry = @($tree | Where-Object { $_.Row -eq $name })[0]
            Assert-Equal "$($entry.ItemName)|$($entry.ItemHelp)" "$(Get-SelfXString 'Card_Item_Named' "Card $name" (Get-SelfXInfoText 'Health_Error'))|Detail $name" "B21: the item of the card $name has title and state in words and the detail as help text"
            Assert-Equal "$($entry.Names['Fix'])|$($entry.Names['CheckButton'])" "$(Get-SelfXString 'Card_Fix_Named' "Card $name" "Fix $name")|$(Get-SelfXString 'Card_Check_Named' "Card $name")" "B17: the repair and the check button of the card $name name the card"
        }
        foreach ($round in 1, 2) {
            $statusCards.ItemsSource = @((New-UiaTestCard 'CardA' ''), (New-UiaTestCard 'CardB' 'Confirm'))
            $uiaClicks.Clear()
            $tree = Get-UiaRows -ListId 'StatusCards' -PressRow 'CardB' -PressId 'ConfirmNo'
            Assert-UiaRow $tree 'CardB' @('ConfirmText', 'ConfirmYes', 'ConfirmNo', 'Fix') "B41, status cards (new cards $round): confirmation open"
            Assert-UiaRow $tree 'CardA' @('Fix', 'CheckButton') "B41, status cards (new cards $round): the other card"
            Assert-Equal ($uiaClicks -join '|') 'FlowNo:CardB' "B41, status cards (new cards $round): ""Cancel"" reaches its own card"
        }

        # B21 (A7 review): the system information (cards and their rows) and the connection chain through UI Automation, with the
        # real InfoTemplate and the stage template of the window. A card is named by its title, a row by its property with the value as
        # help text, a stage by its label with its state as help text; no name is the text of a data object.
        $infoCardsXaml = [regex]::Match($guiText, '<ItemsControl Name="InfoCards"[^>]*/>').Value
        $stagesXaml = [regex]::Match($guiText, '(?s)<ItemsControl Name="Chain_Stages".*?</ItemsControl>').Value
        Assert-Equal ($infoCardsXaml.Contains('InfoTemplate') -and $stagesXaml.Contains('<DataTemplate>')) $true 'B21: the system information list and the stages are taken from the window'
        $infoWindow = [Windows.Markup.XamlReader]::Parse(@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SelfX UI Automation info test" Width="900" Height="900" Left="-20000" Top="-20000" ShowActivated="False" ShowInTaskbar="False">
  <Window.Resources>
$Global:SelfX_StylesXaml
$Global:SelfX_TemplatesXaml
  </Window.Resources>
  <StackPanel>
    $infoCardsXaml
    $stagesXaml
  </StackPanel>
</Window>
"@)
        $infoWindow.Resources.MergedDictionaries.Add($dictionary)
        $infoWindow.FindName('InfoCards').ItemsSource = @(foreach ($card in 'One', 'Two') {
            [pscustomobject]@{ Title = "Info $card"; Glyph = 'x'; Rows = @(foreach ($row in 1, 2) { [pscustomobject]@{ Property = "Row $card$row"; Value = "Value $card$row"; Status = 'OK' } }) } })
        $infoWindow.FindName('Chain_Stages').ItemsSource = @(foreach ($stage in 1, 2) {
            [pscustomobject]@{ Glyph = 'x'; State = 'OK'; Label = "Stage $stage"; StateText = "State $stage"; Explain = "Explain $stage"; Value = "Value $stage"; Last = ($stage -eq 2) } })
        $infoProbe = {
            param([IntPtr]$Handle, [string]$ListId)
            $element = [System.Windows.Automation.AutomationElement]
            $list = $element::FromHandle($Handle).FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, $ListId))
            foreach ($item in $list.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition)) {
                $type = [System.Windows.Automation.PropertyCondition]::new($element::ControlTypeProperty, $item.Current.ControlType)
                $inner = @($item.FindAll('Descendants', $type) | ForEach-Object { "$($_.Current.Name)/$($_.Current.HelpText)" })
                "$($item.Current.Name)/$($item.Current.HelpText)" + $(if ($inner.Count) { ' > ' + ($inner -join ', ') } else { '' })
            }
        }
        function Get-UiaInfo([string]$ListId) {
            $infoWindow.UpdateLayout()
            $client = [powershell]::Create()
            [void]$client.AddScript($infoProbe).AddArgument((New-Object System.Windows.Interop.WindowInteropHelper $infoWindow).Handle).AddArgument($ListId)
            $async = $client.BeginInvoke()
            Wait-UiaDispatcher -Done { $async.IsCompleted }.GetNewClosure() -Seconds 30
            if (-not $async.IsCompleted) { $client.Stop(); throw "B21: the UI Automation client did not answer within 30 seconds ($ListId)" }
            $result = @($client.EndInvoke($async)); $client.Dispose()
            return $result
        }
        try {
            $infoWindow.Show()
            $infoTree = @(Get-UiaInfo 'InfoCards')
            Assert-Equal ($infoTree -join ' | ') 'Info One/ > Row One1/Value One1, Row One2/Value One2 | Info Two/ > Row Two1/Value Two1, Row Two2/Value Two2' 'B21: system information cards are named by their title, their rows by property with the value as help text'
            $stageTree = @(Get-UiaInfo 'Chain_Stages')
            Assert-Equal ($stageTree -join ' | ') 'Stage 1/State 1 | Stage 2/State 2' 'B21: the stages of the connection chain are named by their label with the state as help text'
            Assert-Equal ((@($infoTree) + @($stageTree) | Where-Object { $_.Contains('@{') -or $_.Contains('Property=') }).Count) 0 'B21: no system information or stage name is the text of a data object'
        } finally {
            $infoWindow.Close()
        }

        # Dialogs of New-SelfXDialog: below the window they belong to, a dialog for UI Automation, the text boxes named by their labels and
        # with the introduction as help text. Copilot Chat is shown without opening Copilot, without the clipboard and without a process.
        $Form = $probeWindow
        $Global:SelfX_Theme = $dictionary
        $Global:SelfX_DialogOpeners = New-Object 'System.Collections.Generic.Dictionary[System.Windows.Window,object]'
        function Restore-SelfXFocus { param($Element) }
        foreach ($name in 'New-SelfXDialog', 'Set-SelfXFieldHelp', 'Set-SelfXCopilotStep', 'Get-SelfXCopilotStepFocus', 'Set-SelfXCopilotStepFocus') { . ([scriptblock]::Create((Get-FunctionText $gui $name))) }
        function Get-UiaDialogXaml([string]$Function, [string]$Marker) {
            $fn = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Function }.GetNewClosure(), $true)
            $fn.Find({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains($Marker) }.GetNewClosure(), $true).Value
        }
        function Show-UiaDialog($Dialog) {
            $Dialog.Left = -20000; $Dialog.Top = -20000; $Dialog.WindowStartupLocation = 'Manual'; $Dialog.ShowActivated = $false
            $Dialog.Show()
        }
        # Client: the dialog with this title below the window; its type, IsDialog, and name and help text of one text box.
        $dialogProbe = {
            param([IntPtr]$Handle, [string]$Title, [string]$BoxId)
            $element = [System.Windows.Automation.AutomationElement]
            $dialog = $element::FromHandle($Handle).FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::NameProperty, $Title))
            if (-not $dialog) { return 'not found' }
            $isDialog = [System.Windows.Automation.AutomationProperty]::LookupById(30174)
            $box = $dialog.FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::AutomationIdProperty, $BoxId))
            "$($dialog.Current.ControlType.ProgrammaticName)|$($dialog.GetCurrentPropertyValue($isDialog))|$($box.Current.Name)|$($box.Current.HelpText)"
        }
        function Get-UiaDialog([string]$Title, [string]$BoxId) {
            $client = [powershell]::Create()
            [void]$client.AddScript($dialogProbe).AddArgument((New-Object System.Windows.Interop.WindowInteropHelper $probeWindow).Handle).AddArgument($Title).AddArgument($BoxId)
            $async = $client.BeginInvoke()
            Wait-UiaDispatcher -Done { $async.IsCompleted }.GetNewClosure() -Seconds 30
            if (-not $async.IsCompleted) { $client.Stop(); throw "B41: the UI Automation client did not answer within 30 seconds ($Title)" }
            $result = "$(@($client.EndInvoke($async)) -join ';')"; $client.Dispose()
            return $result
        }
        $ticketDialog = New-SelfXDialog -Title 'UIA ticket test' -ContentXaml (Get-UiaDialogXaml 'Show-SelfXTicketDialog' 'Name="TicketText"')
        $ticketDialog.FindName('TicketLabel').Text = 'Describe the problem'
        Set-SelfXFieldHelp $ticketDialog.FindName('TicketText') 'Ticket_Intro_Text'
        Show-UiaDialog $ticketDialog
        Assert-Equal (Get-UiaDialog 'UIA ticket test' 'TicketText') "ControlType.Window|True|Describe the problem|$(Get-SelfXString 'Ticket_Intro_Text')" 'B41: the ticket dialog is a dialog below its window, the description box has the name of its label and the introduction as help text'
        $ticketDialog.Close()
        $copilotDialog = New-SelfXDialog -Title 'UIA Copilot test' -ContentXaml (Get-UiaDialogXaml 'Show-SelfXCopilotDialog' 'Name="CopilotText"')
        $copilotDialog.FindName('CopilotLabel').Text = 'Describe it for Copilot'
        $copilotDialog.FindName('CopilotPreviewLabel').Text = 'Check the text'
        Set-SelfXFieldHelp $copilotDialog.FindName('CopilotText') 'Copilot_Intro_Text'
        Set-SelfXCopilotStep $copilotDialog 1
        Show-UiaDialog $copilotDialog
        Assert-Equal (Get-UiaDialog 'UIA Copilot test' 'CopilotText') "ControlType.Window|True|Describe it for Copilot|$(Get-SelfXString 'Copilot_Intro_Text')" 'B41: Copilot Chat is a dialog below its window, the description box has the name of its label and the introduction as help text'
        # Focus of each step (logical focus of the dialog: the dialog is never activated in the test).
        foreach ($step in 1, 2, 3) {
            Set-SelfXCopilotStep $copilotDialog $step
            Set-SelfXCopilotStepFocus $copilotDialog
            Assert-Equal "$([System.Windows.Input.FocusManager]::GetFocusedElement($copilotDialog).Name)" (@('CopilotText', 'CopilotPreview', 'CopilotDoIntro')[$step - 1]) "B41: Copilot Chat, step $step`: the focus is on the first element of the step"
            if ($step -eq 2) { Assert-Equal ((Get-UiaDialog 'UIA Copilot test' 'CopilotPreview').Split('|')[2]) 'Check the text' 'B41: Copilot Chat, step 2: the box of the text has the name of its label' }
        }
        $copilotDialog.Close()
        # B25 (A7 review): the boxes of the help window in the UI Automation tree. A row with a label and one without (the general name),
        # the note box of each row, and the box of the SelfX version named by its label.
        . ([scriptblock]::Create((Get-FunctionText $gui 'Set-SelfXHelpRowNames')))
        $helpDialog = New-SelfXDialog -Title 'UIA help test' -ContentXaml (Get-UiaDialogXaml 'Show-SelfXHelpDialog' 'Name="HelpSelfXValue"')
        $helpRowXaml = Get-UiaDialogXaml 'Show-SelfXHelpDialog' 'Name="Note"'
        foreach ($entry in @(@('Support address', 'help@example.com', 'Weekdays'), @('', '+1 555 0100', 'Office hours'))) {
            $helpRow = [Windows.Markup.XamlReader]::Parse($helpRowXaml)
            $helpRow.FindName('Label').Text = $entry[0]
            if (-not $entry[0]) { $helpRow.FindName('Label').Visibility = 'Collapsed' }
            $helpRow.FindName('Value').Text = $entry[1]
            Set-SelfXHelpRowNames -Row $helpRow -Label $entry[0]
            $helpRow.FindName('Note').Text = $entry[2]; $helpRow.FindName('Note').Visibility = 'Visible'
            [void]$helpDialog.FindName('HelpRows').Children.Add($helpRow)
        }
        $helpDialog.FindName('HelpSelfXLabel').Text = 'SelfX version'
        $helpDialog.FindName('HelpSelfXValue').Text = '3.1.1'
        $helpDialog.FindName('HelpSelfX').Visibility = 'Visible'
        Show-UiaDialog $helpDialog
        $helpProbe = {
            param([IntPtr]$Handle, [string]$Title)
            $element = [System.Windows.Automation.AutomationElement]
            $dialog = $element::FromHandle($Handle).FindFirst('Descendants', [System.Windows.Automation.PropertyCondition]::new($element::NameProperty, $Title))
            if (-not $dialog) { return 'not found' }
            $edit = [System.Windows.Automation.PropertyCondition]::new($element::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)
            @($dialog.FindAll('Descendants', $edit) | ForEach-Object { "$($_.Current.AutomationId)=$($_.Current.Name)" }) -join ';'
        }
        $client = [powershell]::Create()
        [void]$client.AddScript($helpProbe).AddArgument((New-Object System.Windows.Interop.WindowInteropHelper $probeWindow).Handle).AddArgument('UIA help test')
        $async = $client.BeginInvoke()
        Wait-UiaDispatcher -Done { $async.IsCompleted }.GetNewClosure() -Seconds 30
        if (-not $async.IsCompleted) { $client.Stop(); throw 'B25: the UI Automation client did not answer within 30 seconds (help window)' }
        $helpTree = "$(@($client.EndInvoke($async)) -join ';')"; $client.Dispose()
        $noteName = Get-SelfXString 'Help_Note_Name'
        Assert-Equal $helpTree "Value=Support address;Note=$noteName;Value=$(Get-SelfXString 'Help_Value_Name');Note=$noteName;HelpSelfXValue=SelfX version" 'B25: the boxes of the help window have names in the UI Automation tree (label, general name, note, SelfX version)'
        $helpDialog.Close()
    } finally {
        $probeWindow.Close()
    }
    # The rows are set in one place, never with Items.Refresh.
    Assert-Equal ($guiCodeOnly -match '\.Items\.Refresh\(\)') $false 'B41: the window never calls Items.Refresh (it keeps the old row peers)'
    Assert-Equal ([regex]::Matches($guiCodeOnly, '\$ActionsList\.ItemsSource\s*=').Count) 2 'B41: the rows are set only by Update-SelfXActionRows (empty pass, then the rows)'
    Assert-Equal ([regex]::Matches($rowsFn, '\$ActionsList\.ItemsSource\s*=').Count) 2 'B41: both settings of the rows are in Update-SelfXActionRows'
    Assert-Equal ($rowsFn.Contains('[System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ActionsList)') -and $rowsFn.Contains('.ResetChildrenCache()')) $true 'B41: the peer of the list drops its row peers only when a UI Automation client made one'
    Assert-Equal ($guiText.IndexOf('Function Update-SelfXActionRows') -lt $guiText.IndexOf('Function Update-SelfXActionList')) $true 'B41: Update-SelfXActionRows is defined before the first list of solutions is shown'
    # Focus when the dialog opens, names of the boxes, Escape: Ticket and Copilot Chat.
    $ticketFnText = Get-FunctionText $gui 'Show-SelfXTicketDialog'
    $copilotFnText = Get-FunctionText $gui 'Show-SelfXCopilotDialog'
    # Handlers found through the syntax tree (survives a new formatting): the handler of a dialog button or of ContentRendered and its text.
    function Get-HandlerText([string]$Function, [string]$Member, [string]$Target = '') {
        $fn = $gui.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Function }.GetNewClosure(), $true)
        @($fn.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Member.Extent.Text -eq $Member -and
            ((-not $Target) -or $n.Expression.Extent.Text -match [regex]::Escape("FindName('$Target')")) }.GetNewClosure(), $true) | ForEach-Object { $_.Arguments[0].Extent.Text })
    }
    $ticketRendered = @(Get-HandlerText 'Show-SelfXTicketDialog' 'Add_ContentRendered')
    Assert-Equal ($ticketRendered.Count -eq 1 -and $ticketRendered[0] -match "FindName\(\s*'TicketText'\s*\)\.Focus\(\)") $true 'B41: the ticket dialog opens with the keyboard focus in the description (ContentRendered)'
    $copilotRendered = @(Get-HandlerText 'Show-SelfXCopilotDialog' 'Add_ContentRendered')
    Assert-Equal ($copilotRendered.Count -eq 1 -and $copilotRendered[0] -match 'Set-SelfXCopilotStepFocus\s+\$this') $true 'B41: Copilot Chat opens with the keyboard focus on the first element of its step (ContentRendered)'
    foreach ($button in 'CopilotNext', 'CopilotBack') {
        $handler = @(Get-HandlerText 'Show-SelfXCopilotDialog' 'Add_Click' $button)
        Assert-Equal ($handler.Count -eq 1 -and ([regex]::Matches($handler[0], 'Set-SelfXCopilotStep\s+\$Dlg\s+\d').Count -eq [regex]::Matches($handler[0], 'Set-SelfXCopilotStepFocus\s+\$Dlg').Count) -and $handler[0].Contains('Set-SelfXCopilotStepFocus')) $true "B41: $button puts the focus on the first element of every step it shows"
    }
    Assert-Equal ((@(Get-HandlerText 'Show-SelfXCopilotDialog' 'Add_Click' 'CopilotNext'))[0] -match 'If\(Update-SelfXCopilotPreview \$Dlg\) \{ Set-SelfXCopilotStep \$Dlg 2; Set-SelfXCopilotStepFocus \$Dlg \}') $true 'B41: a text that could not be built keeps step 1 and the focus'
    Assert-Equal ((@(1, 2, 3, 0, 4) | ForEach-Object { Get-SelfXCopilotStepFocus $_ }) -join ',') 'CopilotText,CopilotPreview,CopilotDoIntro,,' 'B41: first element of each step of Copilot Chat'
    Assert-Equal ($copilotFnText -match '<TextBlock Name="CopilotDoIntro"[^>]*Focusable="True"[^>]*FocusVisualStyle="\{StaticResource SelfXFocus\}"') $true 'B41: the text of step 3 can take the focus and shows the focus ring (no button: Enter starts nothing)'
    Assert-Equal ($ticketFnText -match "Set-SelfXFieldHelp\s+\`$Dialog\.FindName\('TicketText'\)\s+'Ticket_Intro_Text'" -and $copilotFnText -match "Set-SelfXFieldHelp\s+\`$Dialog\.FindName\('CopilotText'\)\s+'Copilot_Intro_Text'") $true 'B41: the description boxes get the introduction of their dialog as help text (no new text)'
    # Status cards: built new each time and set in one place.
    $statusFn = Get-FunctionText $gui 'Update-SelfXStatusView'
    Assert-Equal ([regex]::Matches($guiCodeOnly, '\$StatusCards\.ItemsSource\s*=').Count) 1 'B41: the status cards are set in one place'
    $cardsBuilt = $statusFn.IndexOf('$Cards = @($Global:Health_Items | ForEach-Object {')
    $cardsSet = $statusFn.IndexOf('$StatusCards.ItemsSource = $Cards')
    Assert-Equal ($cardsBuilt -gt 0 -and $cardsSet -gt $cardsBuilt -and $statusFn.Substring($cardsBuilt, $cardsSet - $cardsBuilt).Contains('[pscustomobject]@{')) $true 'B41: Update-SelfXStatusView builds new card objects ([pscustomobject]) before it sets them'
    foreach ($pair in @(@($ticketFnText, 'TicketText', 'TicketLabel'), @($copilotFnText, 'CopilotText', 'CopilotLabel'), @($copilotFnText, 'CopilotPreview', 'CopilotPreviewLabel'))) {
        Assert-Equal ($pair[0] -match "<TextBox Name=`"$($pair[1])`" AutomationProperties\.LabeledBy=`"\{Binding ElementName=$($pair[2])\}`"") $true "B41: $($pair[1]) is named by $($pair[2])"
    }
    Assert-Equal ($ticketFnText -match '<Button Name="TicketClose"[^>]*IsCancel="True"' -and $copilotFnText -match '<Button Name="CopilotClose"[^>]*IsCancel="True"') $true 'B41: Escape closes the ticket dialog and Copilot Chat'
    Assert-Equal ((Get-FunctionText $gui 'New-SelfXDialog').Contains('AutomationProperties.IsDialog="True"')) $true 'B41: every dialog of New-SelfXDialog is a dialog for UI Automation'
    # B34: after a change of the display scaling the window plans one re-sync of its size (WPF lays the content out with the old pixel size
    # otherwise); the re-sync never sets Width or Height of the window (WPF converts them with an old DPI ratio after a change).
    $b34Text = [IO.File]::ReadAllText("$sources\Self_X.ps1")
    $b34Handler = [regex]::Match($b34Text, '(?s)\$Form\.Add_DpiChanged\(\{.*?\r?\n\}\)').Value
    Assert-Equal ($b34Handler.Contains('Request-SelfXDpiResync')) $true 'B34: the DpiChanged handler plans a re-sync of the window size'
    foreach ($b34Name in 'Request-SelfXDpiResync', 'Invoke-SelfXDpiResyncStep') {
        $b34Fn = $(try { Get-FunctionText $gui $b34Name } catch { '' })
        Assert-Equal ([bool]$b34Fn) $true "B34: $b34Name exists"
        Assert-Equal ($b34Fn -match '\$Form\.(Width|Height)\s*=') $false "B34: $b34Name sets no Width or Height of the window"
    }
    $b34Step = $(try { Get-FunctionText $gui 'Invoke-SelfXDpiResyncStep' } catch { '' })
    Assert-Equal ($b34Step.Contains('Invoke-SelfXWindowResync') -and $b34Step.Contains('Test-SelfXLayoutFit') -and $b34Step.Contains('$Script:SelfXDpiResyncMaxTries')) $true 'B34: the step re-syncs, checks the layout and stops after a fixed number of tries'
    Assert-Equal ($b34Step.Contains("WindowState -eq 'Minimized'")) $true 'B34: a minimized window is not re-synced'
    Assert-Equal ($b34Step.Contains("WindowState -eq 'Maximized'")) $true 'B34: a maximized window is checked before it is re-synced'
    Assert-Equal ($b34Step -match "(?s)If\(\`$Form\.WindowState -eq 'Maximized'\) \{ \`$Resynced = Invoke-SelfXMaximizedResync") $true 'B67: a maximized window that does not fit gets its own WM_SIZE (Invoke-SelfXMaximizedResync), not the step of one pixel'
    $b34Closing = $(try { Get-FunctionText $gui 'Get-SelfXClosingBounds' } catch { '' })
    Assert-Equal ($b34Closing.Contains('$Global:SelfX_DpiChangedWhileOpen') -and $b34Closing.Contains('Get-SelfXWindowBoundsDip') -and $b34Closing.Contains('[System.Windows.Rect]::Empty')) $true 'B34: after a change of the scaling the size saved on closing comes from the pixels, a maximized size is not saved'
    Assert-Equal ([regex]::Match($b34Text, '(?s)\$Form\.Add_Closing\(\{.*?\r?\n\}\)').Value.Contains('$Bounds = Get-SelfXClosingBounds')) $true 'B34: closing saves the bounds of Get-SelfXClosingBounds'
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output "PASS: $script:assertions assertions. One small test window out of view (UI Automation); no process started."
