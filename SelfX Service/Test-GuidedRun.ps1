<#
.SYNOPSIS
    Checks the guided run of a solution (Sources\SelfXFlow.ps1 and its use in Sources\Self_X.ps1).
.DESCRIPTION
    Table tests of the pure functions of SelfXFlow.ps1 (nothing of the device is read or changed, no window is shown):
      - Step-SelfXFlow: every state with every trigger; triggers that do not fit change nothing; confirmation, cancel (focus back to
        "Start"), lose (typing, chip, more solutions, page), running, checking, result, viewed, dismiss, try again;
      - Get-SelfXFlowResult: the kind of result per answer of the service (DONE 0, DONE <> 0, TIMEOUT, BUSY, OtherSessions,
        TerminalServer, NotNeeded, AppGone, Unavailable, ERROR and an unknown status), the special repairs (free space, search rebuild
        with every exit code, quick scan, retry of one app, restart, report e-mail); busy, another user and "not needed" changed nothing;
        the run ID only for a failure and a timeout;
      - Get-SelfXFlowPhases, Format-SelfXFlowElapsed, Get-SelfXRunBar (each state), Get-SelfXConfirmModel, Get-SelfXFreeSpaceView (also
        with a missing value), Get-SelfXConnectionChain (results per stage, missing check), Get-SelfXFlowRunIdText (protocol 1.3.0 and
        invalid values).
    Static checks of the window: no modal confirmation of a solution any more, no stop button and no CANCEL request, the name of a System
    script goes into the runspace as a variable, no empty catch in the window, no IsDefault outside the allowed list, the step tiles are
    gone, the new texts are in en.xml and de.xml, every Flow_* key used by the window exists; every return of the three start functions
    that started nothing ends the flow first (Complete-SelfXFlow).
    Functions of the window with own mocks (no window, no service, no process): Complete-SelfXFlow (NotStarted ends at once without a
    check phase; a second answer changes nothing; "Free up space" after its part of the user is Partial), Start-SelfXSystemAction (invalid
    app ID, runspace not created: the flow ends and the next System action is not refused as busy), Get-SelfXRepairTextGroup, the
    "Try again" of a card, Update-SelfXRunBar (symbol and color of the kind), Close-SelfXStaleConfirm, Test-SelfXRunActive, a link that
    cannot be opened, Get-SelfXFlowPlain and the text of a report e-mail that was not prepared.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-GuidedRun.ps1
.NOTES
    Name    : Test-GuidedRun.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.2.2
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (guided run of a solution)
    3.1.0    2026-11-30  fubu2k               Review 26c-3: NotStarted, Partial after the part of the user, report e-mail, run bar kind,
                                              stale confirmation, start functions end their flow, window functions with mocks
    3.1.1    2026-12-01  fubu2k               Get-SelfXUserActionStatus: exit code 3 is NotNeeded only with a NotNeeded text; the window uses it
                                              WPF assemblies loaded explicitly (CI: TextBlock was not found in Update-SelfXRunBar)
    3.1.1    2026-12-02  fubu2k               B33: Get-SelfXRevealOffset with the values of the device test, Get-SelfXFlowFocusStep,
                                              Get-SelfXPageRequestAction; Receive-SelfXPageRequest removes ShowPage; a second "Send logs"
                                              keeps the open confirmation
    3.1.1    2026-12-02  fubu2k               B45: Get-SelfXFreedBytes, Format-SelfXFreedSize and the use in the window (output of one script, freed size in the result)
    3.1.1    2026-12-02  fubu2k               B33, review: Get-SelfXFlowFocusStep Skip; Remove-SelfXUserSetting against a test key below HKCU
    3.1.1    2026-12-02  fubu2k               B42: exit code 3 of a System action with a NotNeeded text is NotNeeded; without the text, with another code or
                                              with a special repair (Scan, AppRetry) it stays a failure
    3.1.1    2026-12-02  fubu2k               Fix_IME: text group of the repair SelfX_Intune_RestartService.ps1 (also without regard to case, not for
                                              another script); exit code 3 of the repair with the NotNeeded text of en.xml and de.xml is not needed
    3.1.1    2026-12-03  fubu2k               B44: Get-SelfXFixAllConfirm and the question of "Fix all problems" (window functions with mocks, static checks, language
                                              files); B44 review: start buttons free after Yes and after a stale close, focus targets and log line, text of a company repair
    3.1.1    2026-12-03  fubu2k               B46: the ticket gets the run ID and the name of the line from the result it is opened from (also through Copilot Chat from
                                              that result); none from the help window, after a user action or with another result; kept while the result is
                                              open, dropped by Close; numbers the row does not show; name of a device status line
    3.1.1    2026-12-03  fubu2k               B43: the result of "Send logs" shows the run ID for every outcome of the e-mail; the text for mailto names the file
                                              and the folder of the user, not the whole path
    3.1.1    2026-12-03  fubu2k               B-2-R: the message of a report e-mail that was not prepared is logged without its path (ConvertTo-SelfXStatusMessage)
    3.1.1    2026-12-03  fubu2k               B62: exit code 3 of the app retry with the group Fix_Applications is not needed (no ticket, no retry, no run ID)
    3.1.2    2026-12-06  fubu2k               F10: Get-SelfXFlowRunNote (the note of a running flow says when its System action or its check waits for
                                              its turn at the service); the window waits for its turn (-WaitForTurn of the action and of the check)
    3.1.3    2026-12-07  fubu2k               F5: optional stage Drives of the connection chain
    3.1.4    2026-12-08  fubu2k               F9: results of the print queue (exit codes 10, 11, 12, 20, 21, 22); never part of "Fix all problems"
    3.1.5    2026-12-09  fubu2k               Settings pages: status and kind Opened (never Success, nothing changed, no check, no next step); a Settings action of
                                              the catalogue opens its page or shows the failed start in the row; Open-SelfXCatalogSettings with mocks;
                                              text key Plain:Opened (text of the group or none, never the text of a success; speech = title alone)
    3.1.6    2026-12-10  fubu2k               F12: results of the keyboard action (10 = set by the IT, 11 = no layout: not possible, nothing changed,
                                              own texts in all 24 files); Get-SelfXKeyboardLanguageName; the window activates the layout only after
                                              0 or 3 and turns 3 into a success only when the session layout changed; Get-SelfXKeyboardSessionTextKey (own text when
                                              the session did not take the layout)
    3.1.7    2026-12-25  fubu2k               Stand-ins for the elevation check of links (Open-SelfXUriUnelevated, Test-SelfXElevatedOverDesktop);
                                              an elevated window opens a page of the Settings app only through the desktop
    3.2.0    2026-12-28  fubu2k               "Did that help?" after a solution: Get-SelfXFollowUp, Get-SelfXNextSolution (every group of the table is in the
                                              catalogue), Add-SelfXAttempt, Set-SelfXAttemptAnswer, Get-SelfXAttemptLines; the buttons of the
                                              question with mocks; the new texts in all 24 files
    3.2.1    2026-12-28  fubu2k               Special action SignInRepair (exit code 10 = lock and unlock the PC first, 11 = repaired without a fresh token)
    3.2.2    2026-12-28  fubu2k               "Did that help?" after a partial result: one ticket button at most; retries of two apps are two attempts
#>
$ErrorActionPreference = 'Stop'
# The functions of the window use WPF types (for example TextBlock.ForegroundProperty in Update-SelfXRunBar): load them explicitly,
# a fresh PowerShell 7 process does not always have them.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXFlow.ps1')

$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    $script:assertions++
    if (-not $Condition) { throw "FAIL: $Message" }
}
function Assert-Equal($Actual, $Expected, [string]$Message) {
    $script:assertions++
    if ("$Actual" -cne "$Expected") { throw "FAIL: $Message : expected '$Expected', got '$Actual'" }
}

try {
    # --- Step-SelfXFlow: every state with every trigger ---------------------------------------------------------------------------
    $ok = Get-SelfXFlowResult -Status 'Success'
    $busy = Get-SelfXFlowResult -Status 'Busy'
    $states = @{
        Idle     = (New-SelfXFlowState -Phase Idle)
        Confirm  = (New-SelfXFlowState -Phase Confirm -Checks $true)
        Running  = (New-SelfXFlowState -Phase Running -Checks $true)
        Checking = (New-SelfXFlowState -Phase Checking -Checks $true -Kind 'Success')
        Result   = (New-SelfXFlowState -Phase Result -Kind 'Failed')
    }
    # expected phase after (state, trigger); '=' means unchanged
    $table = @(
        @('Idle', 'Open', 'Confirm'), @('Idle', 'Cancel', '='), @('Idle', 'Lose', '='), @('Idle', 'Confirm', '='), @('Idle', 'Answer', '='),
        @('Idle', 'Checked', '='), @('Idle', 'Viewed', '='), @('Idle', 'Dismiss', '='),
        @('Confirm', 'Open', '='), @('Confirm', 'Cancel', 'Idle'), @('Confirm', 'Lose', 'Idle'), @('Confirm', 'Confirm', 'Running'),
        @('Confirm', 'Answer', '='), @('Confirm', 'Checked', '='), @('Confirm', 'Viewed', '='), @('Confirm', 'Dismiss', '='),
        @('Running', 'Open', '='), @('Running', 'Cancel', '='), @('Running', 'Lose', '='), @('Running', 'Confirm', '='),
        @('Running', 'Answer', 'Checking'), @('Running', 'Checked', '='), @('Running', 'Viewed', '='), @('Running', 'Dismiss', '='),
        @('Checking', 'Open', '='), @('Checking', 'Cancel', '='), @('Checking', 'Lose', '='), @('Checking', 'Confirm', '='),
        @('Checking', 'Answer', '='), @('Checking', 'Checked', 'Result'), @('Checking', 'Viewed', '='), @('Checking', 'Dismiss', '='),
        @('Result', 'Open', 'Confirm'), @('Result', 'Cancel', '='), @('Result', 'Lose', '='), @('Result', 'Confirm', '='),
        @('Result', 'Answer', '='), @('Result', 'Checked', '='), @('Result', 'Viewed', 'Result'), @('Result', 'Dismiss', 'Idle')
    )
    foreach ($case in $table) {
        $next = Step-SelfXFlow -State $states[$case[0]] -Trigger $case[1] -Checks $true -Result $ok
        $expected = $(if ($case[2] -eq '=') { $case[0] } else { $case[2] })
        Assert-Equal $next.Phase $expected "Step $($case[0]) + $($case[1])"
        if ($case[2] -eq '=') { Assert-Equal "$($next.Focus)" '' "Step $($case[0]) + $($case[1]): unchanged, no focus" }
    }
    # A run cannot be stopped: there is no trigger that leaves Running or Checking except the answer and the end of the check.
    foreach ($trigger in 'Open', 'Cancel', 'Lose', 'Dismiss', 'Viewed', 'Confirm') {
        Assert-Equal (Step-SelfXFlow -State $states.Running -Trigger $trigger).Phase 'Running' "No way out of Running with $trigger"
    }
    $open = Step-SelfXFlow -State $states.Idle -Trigger Open -Checks $false
    Assert-Equal $open.Focus 'ConfirmText' 'Confirmation: the focus goes to the question (no default button)'
    Assert-Equal (Step-SelfXFlow -State $open -Trigger Cancel).Focus 'Start' 'Escape / Cancel: the focus goes back to "Start"'
    Assert-Equal "$((Step-SelfXFlow -State $open -Trigger Lose).Focus)" '' 'Typing in the search closes the confirmation without moving the focus'
    $running = Step-SelfXFlow -State $open -Trigger Confirm
    Assert-Equal "$($running.Phase)/$($running.Focus)" 'Running/Phases' 'Running: the focus goes to the running sentence'
    $done = Step-SelfXFlow -State $running -Trigger Answer -Result $ok
    Assert-Equal "$($done.Phase)/$($done.Kind)/$($done.Focus)" 'Result/Success/Result' 'Without a status check the result follows at once'
    # H8: the state has no Announce field any more (the window decides what is read out).
    Assert-True (-not $done.PSObject.Properties['Announce']) 'No Announce field in the state'
    # B1: a start that the window could not make ends at once, also when a status check would follow.
    $notStarted = Step-SelfXFlow -State $states.Running -Trigger Answer -Result (Get-SelfXFlowResult -Status NotStarted)
    Assert-Equal "$($notStarted.Phase)/$($notStarted.NoChange)/$($notStarted.Focus)" 'Result/True/Result' 'NotStarted: result at once, no check phase'
    Assert-Equal ((@(Get-SelfXFlowPhases -State $notStarted) | ForEach-Object { $_.Mark }) -join ',') 'Hidden,Hidden,Hidden,Hidden' 'NotStarted: no phases'
    $quiet = Step-SelfXFlow -State $states.Running -Trigger Answer -Result $busy
    Assert-Equal "$($quiet.Phase)/$($quiet.NoChange)" 'Result/True' 'Busy: result at once although a status check would follow (nothing changed)'
    $restart = Step-SelfXFlow -State $states.Running -Trigger Answer -Result (Get-SelfXFlowResult -Status Success -Special Restart)
    Assert-Equal $restart.Phase 'Result' 'Restart: no status check (Windows restarts)'
    Assert-Equal (Step-SelfXFlow -State $states.Running -Trigger Answer -Result $null).Phase 'Running' 'Answer without a result changes nothing'
    Assert-Equal (Step-SelfXFlow -State $states.Running -Trigger Answer -Result ([pscustomobject]@{ Kind = 'Evil' })).Phase 'Running' 'Answer with an unknown kind changes nothing'
    Assert-Equal (Step-SelfXFlow -State ([pscustomobject]@{ Phase = 'Bogus' }) -Trigger Open).Phase 'Confirm' 'An unknown state counts as Idle'
    Assert-Equal (Step-SelfXFlow -State $null -Trigger Confirm).Phase 'Idle' 'No state: Confirm does nothing'
    $threw = $false
    try { [void](Step-SelfXFlow -State $states.Idle -Trigger 'Stop') } catch { $threw = $true }
    Assert-True $threw 'There is no trigger Stop (no stop button)'
    $viewed = Step-SelfXFlow -State $states.Result -Trigger Viewed
    Assert-Equal "$($viewed.Viewed)/$($viewed.Kind)" 'True/Failed' 'Viewed keeps the result'

    # --- Get-SelfXFlowResult -------------------------------------------------------------------------------------------------------
    # Status, ExitCode, Special -> Kind, NoChange, Ticket, Copilot, Retry, ShowRunId, TextKey
    $results = @(
        @('Success', 0, '', 'Success', $false, $false, $false, $false, $false, 'Plain:Success'),
        @('Failed', 3, '', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Timeout', $null, '', 'Timeout', $false, $true, $false, $false, $true, 'Action_Timeout_Text'),
        @('Busy', $null, '', 'Busy', $true, $false, $false, $true, $false, 'Service_Busy_Text'),
        @('OtherSessions', $null, '', 'NotPossible', $true, $true, $false, $true, $false, 'Service_OtherSessions_Text'),
        @('TerminalServer', $null, '', 'NotPossible', $true, $true, $false, $false, $false, 'Service_TerminalServer_Text'),
        @('NotNeeded', $null, '', 'NotNeeded', $true, $false, $false, $false, $false, 'Service_NotNeeded_Text'),
        @('AppGone', $null, '', 'NotNeeded', $true, $false, $false, $false, $false, 'Health_Apps_Gone'),
        @('Unavailable', $null, '', 'NotPossible', $true, $true, $false, $true, $false, 'Service_Unavailable_Text'),
        @('Error', $null, '', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('NotStarted', $null, '', 'Failed', $true, $true, $false, $true, $false, 'Plain:Failure'),
        @('Opened', $null, '', 'Opened', $true, $false, $false, $false, $false, 'Plain:Opened'),
        @('NotStarted', $null, 'FreeSpace', 'Failed', $true, $true, $false, $true, $false, 'Plain:Failure'),
        @('Whatever', $null, '', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 1, 'FreeSpace', 'Partial', $false, $false, $false, $true, $false, 'Health_FreeSpace_Partial'),
        @('Success', 0, 'FreeSpace', 'Success', $false, $false, $false, $false, $false, 'Health_FreeSpace_Done'),
        @('Failed', 12, 'SearchIndex', 'NotPossible', $true, $false, $false, $true, $false, 'Health_FixBlocked_OnBattery'),
        @('Failed', 13, 'SearchIndex', 'NotPossible', $true, $false, $false, $true, $false, 'Health_SearchIndex_Cooldown'),
        @('Failed', 14, 'SearchIndex', 'NotNeeded', $true, $false, $false, $false, $false, 'Health_SearchIndex_NotNeeded'),
        @('Failed', 15, 'SearchIndex', 'NotPossible', $true, $false, $false, $true, $false, 'Health_FixBlocked_IndexBusy'),
        @('Failed', 16, 'SearchIndex', 'NotPossible', $true, $false, $false, $true, $false, 'Health_FixBlocked_LowDisk'),
        @('Failed', 21, 'SearchIndex', 'NotPossible', $true, $false, $false, $true, $false, 'Health_FixBlocked_Unavailable'),
        @('Failed', 22, 'SearchIndex', 'Failed', $false, $true, $true, $true, $true, 'Health_SearchIndex_RestartFailed'),
        @('Failed', 20, 'SearchIndex', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Success', 0, 'SearchIndex', 'Success', $false, $false, $false, $false, $false, 'Health_SearchIndex_Done'),
        @('Failed', 2, 'Scan', 'Attention', $false, $true, $false, $false, $false, 'Defender_Scan_Threats_Text'),
        @('Failed', 1, 'Scan', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 4, 'AppRetry', 'NotNeeded', $true, $false, $false, $false, $false, 'Health_Apps_Gone'),
        @('Success', 0, 'PrinterQueue', 'Success', $false, $false, $false, $false, $false, 'Plain:Success'),
        @('Failed', 10, 'PrinterQueue', 'NotPossible', $true, $true, $false, $false, $false, 'Printer_Queue_Off'),
        @('Failed', 11, 'PrinterQueue', 'NotPossible', $true, $true, $false, $false, $false, 'Printer_Queue_Off'),
        @('Failed', 12, 'PrinterQueue', 'Partial', $false, $true, $false, $false, $true, 'Printer_Queue_Restarted'),
        @('Failed', 20, 'PrinterQueue', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 21, 'PrinterQueue', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 22, 'PrinterQueue', 'Failed', $false, $true, $true, $true, $true, 'Printer_Queue_NotRunning'),
        @('Timeout', $null, 'PrinterQueue', 'Timeout', $false, $true, $false, $true, $true, 'Printer_Queue_NotRunning'),
        @('Timeout', $null, 'SearchIndex', 'Timeout', $false, $true, $false, $false, $true, 'Action_Timeout_Text'),
        @('Failed', 10, '', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('OtherSessions', $null, 'PrinterQueue', 'NotPossible', $true, $true, $false, $true, $false, 'Service_OtherSessions_Text'),
        @('Success', 0, 'AppRetry', 'Success', $false, $false, $false, $false, $false, 'Health_Apps_One_Started'),
        @('Success', 0, 'Restart', 'Success', $false, $false, $false, $false, $false, 'Health_Restart_Started'),
        @('Success', 0, 'MailReport', 'Failed', $false, $true, $false, $true, $true, 'Report_Mail_Failed_Text'),
        @('Success', 0, 'KeyboardLayout', 'Success', $false, $false, $false, $false, $false, 'Plain:Success'),
        @('NotNeeded', 3, 'KeyboardLayout', 'NotNeeded', $true, $false, $false, $false, $false, 'Service_NotNeeded_Text'),
        @('Failed', 10, 'KeyboardLayout', 'NotPossible', $true, $true, $false, $false, $false, 'Keyboard_Layout_Managed'),
        @('Failed', 11, 'KeyboardLayout', 'NotPossible', $true, $true, $false, $false, $false, 'Keyboard_Layout_Unknown'),
        @('Failed', 1, 'KeyboardLayout', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 12, 'KeyboardLayout', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Success', 0, 'SignInRepair', 'Success', $false, $false, $false, $false, $false, 'Plain:Success'),
        @('NotNeeded', 3, 'SignInRepair', 'NotNeeded', $true, $false, $false, $false, $false, 'Service_NotNeeded_Text'),
        @('Failed', 10, 'SignInRepair', 'Attention', $true, $false, $false, $false, $false, 'SignIn_Lock_Text'),
        @('Failed', 1, 'SignInRepair', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure'),
        @('Failed', 11, 'SignInRepair', 'Partial', $false, $true, $false, $false, $false, 'Plain:Success'),
        @('Failed', 12, 'SignInRepair', 'Failed', $false, $true, $true, $true, $true, 'Plain:Failure')
    )
    foreach ($r in $results) {
        $res = Get-SelfXFlowResult -Status $r[0] -ExitCode $r[1] -Special $r[2]
        $label = "$($r[0]) $($r[1]) $($r[2])"
        Assert-Equal $res.Kind $r[3] "Result kind: $label"
        Assert-Equal $res.NoChange $r[4] "Nothing changed: $label"
        Assert-Equal $res.Ticket $r[5] "Ticket offered: $label"
        Assert-Equal $res.Copilot $r[6] "Copilot offered: $label"
        Assert-Equal $res.Retry $r[7] "Try again offered: $label"
        Assert-Equal $res.ShowRunId $r[8] "Run ID in the text: $label"
        Assert-Equal $res.TextKey $r[9] "Text: $label"
        Assert-True ($res.Kind -cin $Script:SelfXFlowKinds) "Known kind: $label"
    }
    Assert-Equal (Get-SelfXFlowResult -Status NotNeeded -PlainNotNeeded $true).TextKey 'Plain:NotNeeded' 'Not needed: the text of the group when it has one'
    # Status of a finished user action: 0 = Success; 3 = NotNeeded only when the text group has a NotNeeded text; anything else = Failed.
    foreach ($case in @(@(0, $false, 'Success'), @(0, $true, 'Success'), @(3, $true, 'NotNeeded'), @('3', $true, 'NotNeeded'), @(3, $false, 'Failed'),
        @(1, $true, 'Failed'), @(2, $true, 'Failed'), @(-3, $true, 'Failed'), @(4, $true, 'Failed'), @($null, $true, 'Failed'), @('', $true, 'Failed'),
        @('3x', $true, 'Failed'), @('NotNeeded', $true, 'Failed'), @(12345678901, $true, 'Failed'))) {
        Assert-Equal (Get-SelfXUserActionStatus -ExitCode $case[0] -PlainNotNeeded $case[1]) $case[2] "User action status: exit code '$($case[0])', NotNeeded text $($case[1])"
    }
    $userNotNeeded = Get-SelfXFlowResult -Status (Get-SelfXUserActionStatus -ExitCode 3 -PlainNotNeeded $true) -ExitCode 3 -PlainNotNeeded $true
    Assert-Equal "$($userNotNeeded.Kind)/$($userNotNeeded.NoChange)/$($userNotNeeded.TextKey)/$($userNotNeeded.Ticket)/$($userNotNeeded.Retry)" 'NotNeeded/True/Plain:NotNeeded/False/False' 'User action with exit code 3 and a NotNeeded text: not needed, nothing changed, no ticket, no retry'
    # System action (answer of the service DONE 3): not needed too, when the group has a NotNeeded text and the action is no special repair
    # (the IME restart without the Intune service). Without the text, with another code or with a special repair it stays a failure.
    $sysNotNeeded = Get-SelfXFlowResult -Status Failed -ExitCode 3 -PlainNotNeeded $true
    Assert-Equal "$($sysNotNeeded.Kind)/$($sysNotNeeded.NoChange)/$($sysNotNeeded.TextKey)/$($sysNotNeeded.Ticket)/$($sysNotNeeded.Retry)/$($sysNotNeeded.ShowRunId)" 'NotNeeded/True/Plain:NotNeeded/False/False/False' 'System action with exit code 3 and a NotNeeded text: not needed, nothing changed, no ticket, no retry, no run ID'
    foreach ($case in @(@(3, $false, '', 'Failed'), @(1, $true, '', 'Failed'), @(2, $true, '', 'Failed'), @(3, $true, 'Scan', 'Failed'), @(3, $true, 'AppRetry', 'Failed'))) {
        $res = Get-SelfXFlowResult -Status Failed -ExitCode $case[0] -Special $case[2] -PlainNotNeeded $case[1]
        Assert-Equal "$($res.Kind)/$($res.TextKey -ceq 'Plain:NotNeeded')" "$($case[3])/False" "System action: exit code $($case[0]), NotNeeded text $($case[1]), special '$($case[2])' stays a failure"
    }
    $ns = Get-SelfXFlowResult -Status NotStarted -ExitCode 5
    Assert-Equal "$($ns.SkipCheck)/$($ns.ShowExitCode)/$($ns.ShowRunId)" 'True/False/False' 'NotStarted: no check, no exit code, no run ID'
    # A page of the Settings app is open: SelfX changed nothing and does not know whether the problem is solved.
    $opened = Get-SelfXFlowResult -Status 'Opened'
    Assert-Equal "$($opened.Kind)/$($opened.NoChange)/$($opened.SkipCheck)/$($opened.ShowExitCode)" 'Opened/True/True/False' 'Opened: own kind, nothing changed, no check, no exit code'
    Assert-True ($opened.Kind -cne 'Success') 'Opened: never the kind Success (solved)'
    Assert-Equal (Get-SelfXFlowResult -Status 'opened').Kind 'Failed' 'Opened: the status is compared with its case (another case is an unknown status)'
    $openedState = Step-SelfXFlow -State (New-SelfXFlowState -Phase Running -Checks $true) -Trigger Answer -Result $opened
    Assert-Equal "$($openedState.Phase)/$($openedState.Kind)/$($openedState.NoChange)" 'Result/Opened/True' 'Opened: straight to the result, also when a check would follow'
    Assert-Equal (@(Get-SelfXFlowPhases -State $openedState | Where-Object { $_.Mark -ne 'Hidden' })).Count 0 'Opened: no phases'

    # S1: "Free up space" after its part of the user: every status but Success is Partial, never "I changed nothing".
    foreach ($case in @(@('Failed', $false, $false), @('Timeout', $true, $true), @('Busy', $false, $false), @('OtherSessions', $false, $false), @('TerminalServer', $false, $false),
        @('NotNeeded', $false, $false), @('AppGone', $false, $false), @('Unavailable', $false, $false), @('Error', $true, $true), @('NotStarted', $false, $false), @('Whatever', $true, $true))) {
        $res = Get-SelfXFlowResult -Status $case[0] -ExitCode 1 -Special FreeSpace -UserPartRan $true
        $label = "user part ran, $($case[0])"
        Assert-Equal "$($res.Kind)/$($res.NoChange)/$($res.TextKey)" 'Partial/False/Health_FreeSpace_Partial' "Free up space: $label"
        Assert-Equal "$($res.Retry)/$($res.Copilot)/$($res.ShowExitCode)" 'True/False/False' "Free up space next steps: $label"
        $ticket = ($case[0] -cin @('Failed', 'Timeout')) -or $case[1]
        Assert-Equal $res.Ticket $ticket "Free up space ticket only for Failed, Timeout and Error: $label"
        Assert-Equal $res.ShowRunId $case[2] "Free up space run ID only for Timeout and Error: $label"
        Assert-Equal (Step-SelfXFlow -State $states.Running -Trigger Answer -Result $res).Phase $(if ($case[0] -cin 'NotStarted', 'Busy') { 'Result' } else { 'Checking' }) "Free up space: the disk is checked again after an answer of the service ($label)"
    }
    $res = Get-SelfXFlowResult -Status Success -Special FreeSpace -UserPartRan $true
    Assert-Equal "$($res.Kind)/$($res.TextKey)" 'Success/Health_FreeSpace_Done' 'Free up space: success stays success'
    Assert-Equal (Get-SelfXFlowResult -Status Busy -Special FreeSpace -UserPartRan $false).NoChange $true 'Free up space: busy before the part of the user ran changed nothing'
    Assert-Equal (Get-SelfXFlowResult -Status Busy -UserPartRan $true).Kind 'Busy' 'UserPartRan counts only for "Free up space"'

    # S3: the report e-mail decides kind and next steps by its status.
    $mails = @(@('Outlook', 'Success', 'Report_Mail_Opened_Text', $false, $false), @('OutlookCommandLine', 'Success', 'Report_Mail_Recipient_Text', $false, $false),
        @('Manual', 'Attention', 'Report_Mail_Manual_Text', $false, $false), @('Failed', 'Failed', 'Report_Mail_Failed_Text', $true, $true),
        @('', 'Failed', 'Report_Mail_Failed_Text', $true, $true), @('outlook', 'Failed', 'Report_Mail_Failed_Text', $true, $true))
    foreach ($m in $mails) {
        $res = Get-SelfXFlowResult -Status Success -Special MailReport -Report $m[0]
        Assert-Equal "$($res.Kind)/$($res.TextKey)/$($res.Ticket)/$($res.Retry)" "$($m[1])/$($m[2])/$($m[3])/$($m[4])" "Report e-mail '$($m[0])'"
        # B43: the run ID of the collection is shown for every outcome of the e-mail (the support finds the report with it).
        Assert-Equal "$($res.Copilot)/$($res.ShowRunId)/$($res.ShowExitCode)/$($res.NoChange)" 'False/True/False/False' "Report e-mail '$($m[0])': no Copilot or exit code, the run ID"
    }
    Assert-Equal (Get-SelfXFlowResult -Status Failed -Special MailReport -Report 'Outlook').Kind 'Failed' 'Report e-mail: the status of the e-mail counts only after a successful collection'
    Assert-Equal (Get-SelfXFlowResult -Status Failed -ExitCode 7).ShowExitCode $true 'Failure: the exit code as a number'
    Assert-Equal (Get-SelfXFlowResult -Status Failed -ExitCode 'abc').ShowExitCode $false 'An exit code that is no number is not shown'
    Assert-Equal (Get-SelfXFlowResult -Status Timeout).ShowExitCode $false 'Timeout has no exit code'
    foreach ($kind in $Script:SelfXFlowKinds) { Assert-True ($kind -cmatch '^[A-Za-z]{1,20}$') "Kind $kind is a plain name (text key Flow_Result_$kind)" }

    # --- Phases ------------------------------------------------------------------------------------------------------------------
    $marks = { param($s) (@(Get-SelfXFlowPhases -State $s) | ForEach-Object { $_.Mark }) -join ',' }
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Idle)) 'Hidden,Hidden,Hidden,Hidden' 'Idle: no phases'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Confirm)) 'Hidden,Hidden,Hidden,Hidden' 'Confirm: no phases'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Running -Checks $true)) 'Done,Active,Open,Open' 'Running with a check'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Running)) 'Done,Active,Hidden,Open' 'Running without a check: no phase 3'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Checking -Checks $true)) 'Done,Done,Active,Open' 'Checking'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Result -Checks $true)) 'Done,Done,Done,Done' 'Result after a check'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Result)) 'Done,Done,Hidden,Done' 'Result without a check'
    Assert-Equal (& $marks (New-SelfXFlowState -Phase Result -NoChange $true -Checks $true)) 'Hidden,Hidden,Hidden,Hidden' 'Nothing changed: no phases'
    Assert-Equal ((@(Get-SelfXFlowPhases -State (New-SelfXFlowState -Phase Running)) | ForEach-Object { $_.TextKey }) -join ',') 'Flow_Phase_Confirmed,Flow_Phase_Running,Flow_Phase_Checking,Flow_Phase_Result' 'Text keys of the phases'

    # --- Elapsed time ------------------------------------------------------------------------------------------------------------
    foreach ($e in @(0, 'Flow_Elapsed_Seconds', 0), @(1, 'Flow_Elapsed_Second', 1), @(59.9, 'Flow_Elapsed_Seconds', 59), @(60, 'Flow_Elapsed_Minute', 1),
        @(119, 'Flow_Elapsed_Minute', 1), @(120, 'Flow_Elapsed_Minutes', 2), @(7200, 'Flow_Elapsed_Minutes', 120), @(-5, 'Flow_Elapsed_Seconds', 0),
        @([double]::NaN, 'Flow_Elapsed_Seconds', 0), @([double]::PositiveInfinity, 'Flow_Elapsed_Seconds', 0)) {
        $t = Format-SelfXFlowElapsed -Seconds $e[0]
        Assert-Equal "$($t.Key)/$($t.Value)" "$($e[1])/$($e[2])" "Elapsed $($e[0])"
    }

    # --- Line above the pages ------------------------------------------------------------------------------------------------------
    $f = { param($phase, $viewed, $visible, $name) [pscustomobject]@{ Key = "A:$name"; Name = $name; Phase = $phase; Viewed = $viewed; RowVisible = $visible } }
    Assert-Equal (Get-SelfXRunBar -Flows @()).Visible $false 'No flow: no line'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Running' $false $true 'A'))).Visible $false 'Running but the row is in view: no line'
    $bar = Get-SelfXRunBar -Flows @((& $f 'Running' $false $false 'A'))
    Assert-Equal "$($bar.Visible)/$($bar.TextKey)/$($bar.Name)/$($bar.Key)" 'True/Flow_RunBar_Running/A/A:A' 'Running, row not in view'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Checking' $false $false 'A'))).TextKey 'Flow_RunBar_Running' 'Checking counts as running'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Result' $false $false 'A'))).TextKey 'Flow_RunBar_Done' 'Result not seen'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Result' $true $false 'A'))).Visible $false 'Result seen: no line'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Confirm' $false $false 'A'), (& $f 'Idle' $false $false 'B'))).Visible $false 'Confirmation or idle: no line'
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Result' $false $false 'A'), (& $f 'Running' $false $false 'B'))).Name 'B' 'A running solution comes before a result'
    Assert-Equal (Get-SelfXRunBar -Flows @($null, (& $f 'Result' $false $false 'A'))).Name 'A' 'Empty entries are skipped'
    # H2: the first flow whose row is not in view; a visible running row does not hide another one.
    Assert-Equal (Get-SelfXRunBar -Flows @((& $f 'Running' $false $true 'A'), (& $f 'Running' $false $false 'B'))).Name 'B' 'Two running, the first in view: line for the second'
    $bar = Get-SelfXRunBar -Flows @((& $f 'Running' $false $true 'A'), (& $f 'Result' $false $false 'B'))
    Assert-Equal "$($bar.Visible)/$($bar.TextKey)/$($bar.Name)" 'True/Flow_RunBar_Done/B' 'Running in view and a result not seen: line for the result'
    # S5: the kind of the result for the symbol and the color; while it runs there is none.
    $k = { param($kind) $e = & $f 'Result' $false $false 'A'; $e | Add-Member Kind $kind; (Get-SelfXRunBar -Flows @($e)).Kind }
    foreach ($kind in $Script:SelfXFlowKinds) { Assert-Equal (& $k $kind) $kind "Run bar kind $kind" }
    Assert-Equal (& $k 'Evil') '' 'Run bar: unknown kind counts as none'
    $e = & $f 'Running' $false $false 'A'; $e | Add-Member Kind 'Failed'
    Assert-Equal (Get-SelfXRunBar -Flows @($e)).Kind '' 'Run bar: no kind while it runs'

    # --- Confirmation model --------------------------------------------------------------------------------------------------------
    $plain = @{ What = 'W'; Keeps = 'K'; Loses = 'L'; Duration = 'D'; Yes = 'Yes, do it' }
    $m = Get-SelfXConfirmModel -Plain $plain -Fallback 'Catalog text' -System $true -Disturb 'In a meeting' -YesDefault 'Yes, start'
    Assert-Equal "$($m.What)|$($m.Keeps)|$($m.Loses)|$($m.LosesNothing)|$($m.Duration)|$($m.Yes)|$($m.System)|$($m.Warning)" 'W|K|L|False|D|Yes, do it|True|In a meeting' 'Confirmation from the text group'
    $m = Get-SelfXConfirmModel -Plain @{ What = 'W'; Loses = '' } -YesDefault 'Yes, start'
    Assert-Equal "$($m.LosesNothing)/$($m.Yes)/$($m.System)/$($m.Warning)" 'True/Yes, start/False/' 'Nothing can be lost; default button text; user context'
    $m = Get-SelfXConfirmModel -Plain @{ Keeps = 'K'; Loses = 'L' } -Fallback ' Catalog text ' -YesDefault 'Yes, start'
    Assert-Equal "$($m.What)|$($m.Keeps)|$($m.Loses)|$($m.Duration)|$($m.HasPlain)" 'Catalog text||||False' 'Without What only the text of the catalogue'
    Assert-Equal (Get-SelfXConfirmModel -Plain $null -Fallback 'x').What 'x' 'No group at all'

    # --- Free space before and now ------------------------------------------------------------------------------------------------
    $v = Get-SelfXFreeSpaceView -Before ([double]4) -After ([double]23) -Total ([double]100)
    Assert-Equal "$($v.Show)/$($v.BeforeRatio)/$($v.AfterRatio)/$($v.ShowGained)" 'True/0.04/0.23/True' 'Bars against the size of the drive'
    Assert-Equal $v.Gained ('{0:N1}' -f 19) 'Gained space'
    $v = Get-SelfXFreeSpaceView -Before ([double]4) -After ([double]8)
    Assert-Equal "$($v.BeforeRatio)/$($v.AfterRatio)" '0.5/1' 'Without the size the larger value is the full bar'
    foreach ($bad in @($null, ([double]5)), @(([double]5), $null), @('4', ([double]5)), @(([double]-1), ([double]5)), @(([double]::NaN), ([double]5)), @(([double]5), ([double]::PositiveInfinity))) {
        Assert-Equal (Get-SelfXFreeSpaceView -Before $bad[0] -After $bad[1]).Show $false "Missing or invalid value ($($bad[0]), $($bad[1])): no bars"
    }
    $v = Get-SelfXFreeSpaceView -Before ([double]10) -After ([double]9) -Total ([double]100)
    Assert-Equal "$($v.ShowGained)/$($v.Gained)" "False/$('{0:N1}' -f 0)" 'Less free space afterwards: no "+ GB"'
    Assert-Equal (Get-SelfXFreeSpaceView -Before 0 -After 0).AfterRatio 0 'Zero and zero: empty bars'
    $v = Get-SelfXFreeSpaceView -Before ([double]4) -After ([double]8) -Total ([double]0)
    Assert-Equal "$($v.Show)/$($v.BeforeRatio)/$($v.AfterRatio)" 'True/0.5/1' 'Size 0: the larger value is the full bar'
    $v = Get-SelfXFreeSpaceView -Before ([double]4) -After ([double]8) -Total ([double]6)
    Assert-Equal "$($v.BeforeRatio)/$($v.AfterRatio)" '0.5/1' 'Size smaller than the values: the larger value is the full bar'
    $v = Get-SelfXFreeSpaceView -Before ([double]4) -After ([double]8) -Total 'abc'
    Assert-Equal "$($v.BeforeRatio)/$($v.AfterRatio)" '0.5/1' 'Size that is no number: the larger value is the full bar'

    # --- Connection chain ----------------------------------------------------------------------------------------------------------
    $labels = @{ Local = 'L'; Internet = 'I'; Microsoft = 'M'; Company = 'C'; Result = 'R' }
    $row = { param($p, $v, $s) [pscustomobject]@{ Category = 'Network'; Property = $p; Value = $v; Status = $s } }
    $items = @((& $row 'L' '1 of 1' 'OK'), (& $row 'I' '0 of 1' 'Error'), (& $row 'M' '1 of 2' 'Pending'), (& $row 'R' 'No internet.' 'Error'), (& $row 'Other' 'x' ''))
    $chain = Get-SelfXConnectionChain -Items $items -Labels $labels
    Assert-Equal (($chain.Stages | ForEach-Object { "$($_.Group)=$($_.State)" }) -join ',') 'Local=OK,Internet=Error,Microsoft=Pending,Company=None' 'Stages in the fixed order with their state'
    Assert-Equal "$($chain.Verdict)/$($chain.State)" 'No internet./Error' 'Verdict as a sentence'
    Assert-Equal $chain.Stages[0].Value '1 of 1' 'Value of a stage'
    Assert-True ($null -eq (Get-SelfXConnectionChain -Items @((& $row 'L' 'x' 'OK')) -Labels $labels)) 'Without the result row there is no chain (check did not run)'
    Assert-True ($null -eq (Get-SelfXConnectionChain -Items $items -Labels $null)) 'Without labels there is no chain'
    $odd = Get-SelfXConnectionChain -Items @((& $row 'R' 'v' 'Weird'), (& $row 'L' 'x' 'Bad')) -Labels $labels
    Assert-Equal "$($odd.State)/$($odd.Stages[0].State)" 'None/None' 'Unknown status counts as not measured'
    # F5: the optional stage Drives is there only with its row, always last.
    $labels['Drives'] = 'D'
    Assert-Equal @((Get-SelfXConnectionChain -Items $items -Labels $labels).Stages).Count 4 'Network drives: no row, no stage'
    $withDrives = Get-SelfXConnectionChain -Items (@((& $row 'D' '0 of 2' 'Error')) + $items) -Labels $labels
    Assert-Equal "$(@($withDrives.Stages).Count)/$($withDrives.Stages[-1].Group)/$($withDrives.Stages[-1].State)/$($withDrives.Stages[-1].Value)" '5/Drives/Error/0 of 2' 'Network drives: the last stage with its state and value'

    # --- Run ID --------------------------------------------------------------------------------------------------------------------
    Assert-Equal (Get-SelfXFlowRunIdText 'K7M2Q9XP') 'K7M2Q9XP' 'Run ID of protocol 1.3.0'
    foreach ($bad in '', $null, 'k7m2q9xp', 'K7M2Q9X', 'K7M2Q9XPA', 'K7M2Q9X0', 'K7M2Q9XI', 'K7M2 Q9X', 'C:\Pfad', "K7M2Q9XP`n", "K7M2Q9XP`r`n", ' K7M2Q9XP', "`nK7M2Q9XP") {
        Assert-Equal (Get-SelfXFlowRunIdText $bad) '' "Invalid run ID '$("$bad" -replace "`r", '<CR>' -replace "`n", '<LF>')' is not shown"
    }

    # --- B33: an open confirmation is brought into view whole (Get-SelfXRevealOffset) ----------------------------------------------
    # Values of the device test (third solution, small window): the question stood on the lower edge, the buttons below it.
    $reveal = { param($o, $v, $r, $t, $b) Get-SelfXRevealOffset -Offset $o -Viewport $v -RowTop $r -Top $t -Bottom $b }
    $device = & $reveal 144 566 382 527 875
    Assert-Equal $device 465 'Device test: scrolled so far that the whole confirmation and the head of its row are in view'
    Assert-True ((382 - ($device - 144)) -ge 12 -and (875 - ($device - 144)) -le (566 - 12)) 'Device test: head of the row and end of the confirmation inside the margins'
    Assert-Equal (& $reveal 100 600 50 150 400) 100 'Confirmation in view already: nothing moves'
    Assert-Equal (& $reveal 1000 300 400 545 1045) 1533 'Confirmation higher than the view: the question stands at the top'
    Assert-Equal (& $reveal 1000 600 -200 -55 300) 788 'Row above the view: scrolled up to the head of the row'
    Assert-Equal (& $reveal 50 600 -200 -55 300) 0 'Never below 0'
    Assert-Equal (& $reveal 0 600 0 145 650) 62 'Head of the row and confirmation do not fit together: scrolled only as far as the end of the confirmation needs'
    foreach ($case in @(@(10, 0, 0, 10, 20), @(10, 500, 0, 30, 20), @(10, [double]::NaN, 0, 10, 20), @(10, 500, 0, [double]::PositiveInfinity, 20), @(10, -1, 0, 10, 20))) {
        Assert-Equal (& $reveal $case[0] $case[1] $case[2] $case[3] $case[4]) 10 "Invalid measure ($($case -join ', ')): the offset stays"
    }
    # --- B33: focus of a confirmation that is not drawn yet: try again a few times, then one log line (Get-SelfXFlowFocusStep) --------
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 0 -Ready $true) 'Set' 'Drawn at once: set'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 0 -Ready $false) 'Retry' 'Not drawn yet: try again after the next render'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 4 -Ready $true) 'Set' 'Drawn at the last try: set'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 4 -Ready $false) 'Fail' 'Not drawn after the last try: give up (log line)'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 99 -Ready $false) 'Fail' 'Never more tries than the limit'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 0 -Ready $false -Expected $false) 'Skip' 'Element that need not be there (card without its repair button): no retry'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 4 -Ready $false -Expected $false) 'Skip' 'Element that need not be there: no log line at the last try either'
    Assert-Equal (Get-SelfXFlowFocusStep -Attempt 0 -Ready $true -Expected $false) 'Set' 'Element that need not be there but is: set'

    # --- B33: request of a second start (shortcut, status icon) as a pure decision (Get-SelfXPageRequestAction) --------------------
    $pageCases = @(
        @('', '', '', '', 'None/'), @('Activate', '', '', '', 'None/'), @('Bogus', '', '', '', 'None/'), @('SendLogs;x', 'A:Logs', '', '', 'None/'),
        @('Troubleshooting', '', '', '', 'Page/Troubleshooting'), @('Status', '', '', '', 'Page/Status'), @('SystemInfo', '', '', '', 'Page/SystemInfo'),
        @('SendLogs', '', '', '', 'Page/SystemInfo'),
        @('SendLogs', 'A:Logs', '', 'Idle', 'OpenSendLogs/'),
        @('SendLogs', 'A:Logs', 'A:Teams', 'Idle', 'OpenSendLogs/'),
        @('SendLogs', 'A:Logs', 'A:Logs', 'Confirm', 'RevealConfirm/'),
        @('SendLogs', 'A:Logs', '', 'Running', 'ShowRow/'),
        @('SendLogs', 'A:Logs', '', 'Checking', 'ShowRow/'),
        @('SendLogs', 'A:Logs', '', 'Result', 'OpenSendLogs/')
    )
    foreach ($case in $pageCases) {
        $plan = Get-SelfXPageRequestAction -Name $case[0] -SendLogsKey $case[1] -ConfirmKey $case[2] -SendLogsPhase $case[3]
        Assert-Equal "$($plan.Action)/$($plan.Page)" $case[4] "Page request '$($case[0])' (send logs '$($case[1])', open '$($case[2])', phase '$($case[3])')"
    }

    # Freed space of "Your device is running slow" (B45): one strict output line, size as text from 1 MB.
    foreach ($case in @(
        @('SELFX_FREED_BYTES=6700', 6700), @("SELFX_FREED_BYTES=27598254080`r`n", 27598254080), @(@('noise', 'SELFX_FREED_BYTES=12', 'more'), 12), @(@('SELFX_FREED_BYTES=1', 'SELFX_FREED_BYTES=2'), 2),
        @('SELFX_FREED_BYTES=0', 0), @('SELFX_FREED_BYTES=999999999999999', 999999999999999),
        @('', $null), @($null, $null), @('SELFX_FREED_BYTES=', $null), @('SELFX_FREED_BYTES=-5', $null), @('SELFX_FREED_BYTES=1.5', $null), @('SELFX_FREED_BYTES=12 GB', $null),
        @('SELFX_FREED_BYTES=1000000000000000', $null), @('xSELFX_FREED_BYTES=5', $null), @('selfx_freed_bytes=5', $null), @('SELFX_FREED_BYTES=0x10', $null)
    )) {
        Assert-Equal (Get-SelfXFreedBytes -Output $case[0]) $case[1] "Freed bytes: output '$($case[0] -join '|')'"
    }
    $savedCulture = [Threading.Thread]::CurrentThread.CurrentCulture
    try {
        [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
        foreach ($case in @(
            @(27598254080, '25.7 GB'), @(1073741824, '1.0 GB'), @(1020054733, '1.0 GB'), @(536870912, '512 MB'), @(1048576, '1 MB'), @(6700, ''), @(0, ''), @(1048575, ''),
            @($null, ''), @(-1, ''), @('abc', ''), @('12.5', ''), @(1000000000000000, '')
        )) {
            Assert-Equal (Format-SelfXFreedSize -Bytes $case[0]) $case[1] "Freed size text: $($case[0])"
        }
        [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::GetCultureInfo('de-DE')
        Assert-Equal (Format-SelfXFreedSize -Bytes 27598254080) '25,7 GB' 'Freed size text: decimal comma with the culture of the window'
    } finally { [Threading.Thread]::CurrentThread.CurrentCulture = $savedCulture }
    # --- Get-SelfXFixAllConfirm: B44, inline confirmation of "Fix all problems" ----------------------------------------------------
    $fixCard = {
        param($name, $script, $status = 'Error', $blocked = '', $settings = '', $user = '', $healthId = 'Defender')
        [pscustomobject]@{
            Property = $name; HealthId = $healthId; HealthName = ''; Status = $status; Remediation = $script; UserRemediation = $user
            SettingsPage = $settings; HasFix = [bool]($script -or $settings); FixBlocked = $blocked
            FixBlockedText = $(if ($blocked) { "Not possible right now: $blocked" } else { '' })
        }
    }
    $fixPlain = @{
        'H:Defender|' = @{ What = 'I load the newest virus signatures.'; Loses = '' }
        'H:Disk|C:'   = @{ What = 'I free up space on drive C:.'; Loses = 'Files in the recycle bin are gone for good.' }
        'H:Apps|'     = @{ What = 'I try the company apps again.' }
    }
    $fixArgs = @{ RestartScript = 'SelfX_Device_Restart.ps1'; SearchIndexScript = 'SelfX_Search_ResetIndex.ps1'; PrinterQueueScript = 'SelfX_Printer_ClearQueue.ps1' }
    $none = Get-SelfXFixAllConfirm -Cards @() -Plain @{} @fixArgs
    Assert-Equal "$($none.Open)/$($none.Count)/$(@($none.Repairs).Count)/$(@($none.Blocked).Count)" 'False/0/0/0' 'Fix all: no problems, nothing to confirm'
    $one = Get-SelfXFixAllConfirm -Cards @((& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1')) -Plain $fixPlain @fixArgs
    Assert-Equal "$($one.Open)/$($one.Count)/$($one.IntroKey)/$($one.YesKey)" 'True/1/Flow_FixAll_Intro_One/Flow_FixAll_Yes_One' 'Fix all with one problem: singular texts'
    Assert-Equal "$(@($one.Repairs).Count)/$($one.Repairs[0].Name)/$($one.Repairs[0].What)" '1/Defender/I load the newest virus signatures.' 'Fix all with one problem: the repair with what it does'
    Assert-Equal "$($one.HasConsequences)/$(@($one.Consequences).Count)" 'False/0' 'Fix all: a repair that loses nothing gives no consequence line (no general warning)'
    $many = Get-SelfXFixAllConfirm -Cards @(
        (& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1'),
        (& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace_Alt.ps1' 'Pending' '' '' '' 'Disk'),
        (& $fixCard 'Compliance' 'selfx_defender_updatesignature.ps1' 'Pending' '' '' '' 'Compliance')) `
        -Plain @{ 'H:Defender|' = $fixPlain['H:Defender|']; 'H:Disk|' = @{ What = 'I free up space on drive C:.'; Loses = 'Files in the recycle bin are gone for good.' } } @fixArgs
    Assert-Equal "$($many.Count)/$($many.IntroKey)/$($many.YesKey)" '2/Flow_FixAll_Intro_Other/Flow_FixAll_Yes_Other' 'Fix all with several problems: plural texts; one repair per script (also with another case)'
    Assert-Equal ((@($many.Repairs) | ForEach-Object { $_.Name }) -join ',') 'Defender,Disk C:' 'Fix all: order of the cards stays'
    Assert-Equal "$($many.HasConsequences)/$(@($many.Consequences).Count)/$($many.Consequences[0].Name)/$($many.Consequences[0].Text)" 'True/1/Disk C:/Files in the recycle bin are gone for good.' 'Fix all: only the repair that has a consequence names it'
    $mixed = Get-SelfXFixAllConfirm -Cards @(
        (& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1'),
        (& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace.ps1' 'Error' 'LowDisk' '' '' 'Disk'),
        (& $fixCard 'Updates' '' 'Pending' '' 'windowsupdate' '' 'Updates'),
        (& $fixCard 'Restart' 'SelfX_Device_Restart.ps1' 'Pending' '' '' '' 'PendingReboot'),
        (& $fixCard 'Search' 'SelfX_Search_ResetIndex.ps1' 'Pending' '' '' '' 'SearchIndex'),
        (& $fixCard 'Print service' 'selfx_printer_clearqueue.ps1' 'Error' '' '' '' 'Service'),
        (& $fixCard 'Free up' 'SelfX_Device_FreeSpace2.ps1' 'Error' '' '' 'UserPart.ps1' 'Disk2'),
        (& $fixCard 'Network' 'SelfX_Net.ps1' 'OK')) -Plain $fixPlain @fixArgs
    Assert-Equal ((@($mixed.Repairs) | ForEach-Object { $_.Name }) -join ',') 'Defender' 'Fix all: no settings row, no restart, no search rebuild, no print queue, no repair with a part of the user, no card without a problem, no blocked repair'
    Assert-Equal "$(@($mixed.Blocked).Count)/$($mixed.Blocked[0].Name)/$($mixed.Blocked[0].Reason)/$($mixed.HasBlocked)" '1/Disk C:/Not possible right now: LowDisk/True' 'Fix all: a blocked repair stays out and is named with its reason; a settings row is not named'
    $onlyBlocked = Get-SelfXFixAllConfirm -Cards @((& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace.ps1' 'Error' 'OnBattery' '' '' 'Disk')) -Plain $fixPlain @fixArgs
    Assert-Equal "$($onlyBlocked.Open)/$($onlyBlocked.Count)" 'False/0' 'Fix all: only blocked repairs, nothing to confirm'
    $noText = Get-SelfXFixAllConfirm -Cards @((& $fixCard 'Own check' 'Company_Repair.ps1' 'Error' '' '' '' 'Own')) -Plain @{} @fixArgs
    Assert-Equal "$($noText.Count)/$($noText.Repairs[0].What)/$($noText.HasConsequences)" '1//False' 'Fix all: a repair of the company without a text group is named without a claim about what it does'
    $company = Get-SelfXFixAllConfirm -Cards @((& $fixCard 'Own check' 'Company_Repair.ps1' 'Error' '' '' '' 'Own')) -Plain @{ 'H:Own|' = @{ What = 'I run the repair of your IT.' } } @fixArgs
    Assert-Equal "$($company.Count)/$($company.Repairs[0].What)/$($company.HasConsequences)/$(@($company.Consequences).Count)" '1/I run the repair of your IT./False/0' 'Fix all: a repair of the company gets the neutral text and no consequence line'
    $odd = Get-SelfXFixAllConfirm -Cards @((& $fixCard "Disk`r`n[x]" 'A.ps1' 'Error' '' '' '' 'Disk')) -Plain @{} @fixArgs
    Assert-True ($odd.Repairs[0].Name -notmatch "[\r\n]") 'Fix all: the name of a card is one line'

    # --- "Did that help?": which part of the question a result shows (Get-SelfXFollowUp) ----------------------------------------------
    foreach ($case in @(
            @('Success', '', '', '', $false, 'Ask'), @('Partial', '', '', '', $false, 'Ask'), @('Opened', '', '', '', $true, 'Ask'),
            @('Success', '', '', 'Yes', $true, 'Solved'), @('Success', '', '', 'No', $true, 'Next'), @('Success', '', '', 'No', $false, 'Support'),
            @('Success', '', '', 'yes', $true, 'Ask'), @('Failed', '', '', '', $true, 'None'), @('Timeout', '', '', 'No', $true, 'None'), @('Busy', '', '', '', $true, 'None'),
            @('NotPossible', '', '', '', $true, 'None'), @('NotNeeded', '', '', '', $true, 'None'), @('Attention', '', '', '', $true, 'None'), @('', '', '', '', $true, 'None'),
            @('Success', 'MailReport', '', '', $true, 'None'), @('Success', 'Scan', '', '', $true, 'None'), @('Success', 'Restart', '', '', $true, 'None'),
            @('Success', 'PrinterQueue', '', '', $true, 'Ask'), @('Success', '', 'OneDrive_Chkdsk', '', $true, 'None'),
            @('Success', '', 'Device_GpUpdate', '', $true, 'None'), @('Success', '', 'Intune_Restart', '', $true, 'None'))) {
        Assert-Equal (Get-SelfXFollowUp -Page 'Troubleshooting' -Kind $case[0] -Special $case[1] -Group $case[2] -Answer $case[3] -HasNext $case[4]) $case[5] "Follow-up: $($case[0..4] -join '/')"
    }
    Assert-Equal (Get-SelfXFollowUp -Page 'Status' -Kind 'Success') 'None' 'Follow-up: no question for a repair of the device status (its status check answers it)'

    # --- The table of next solutions fits the catalogue; the next solution (Get-SelfXNextSolution) ------------------------------------
    $catalog = New-Object System.Xml.XmlDocument
    $catalog.XmlResolver = $null
    $catalog.Load((Join-Path $sources 'Issues_List.xml'))
    $catalogRows = @($catalog.SelectNodes('//Action[Plain]') | ForEach-Object {
        [pscustomobject]@{ Id = $_.GetAttribute('Id'); Name = "$($_.SelectSingleNode('Name').InnerText)"; Plain = $_.SelectSingleNode('Plain').InnerText.Trim(); Script = "$($_.SelectSingleNode('Script').InnerText)".Trim(); Part_Of = "$($_.Part_Of)".Trim(); Context = "$($_.SelectSingleNode('Context').InnerText)".Trim(); Running = $false }
    })
    Assert-True ($catalogRows.Count -ge 60) "Rows of the catalogue with a text group ($($catalogRows.Count))"
    $catalogGroups = @($catalogRows | ForEach-Object { $_.Plain } | Sort-Object -Unique)
    foreach ($entry in $Script:SelfXNextSolutions.GetEnumerator()) {
        Assert-True ($entry.Key -cin $catalogGroups) "Next solutions: $($entry.Key) is in the catalogue"
        Assert-Equal (@($entry.Value | Sort-Object -Unique).Count) (@($entry.Value).Count) "Next solutions of $($entry.Key): none twice"
        $ownScripts = @($catalogRows | Where-Object { $_.Plain -ceq $entry.Key } | ForEach-Object { $_.Script })
        foreach ($group in $entry.Value) {
            Assert-True ($group -cin $catalogGroups -and $group -cne $entry.Key) "Next solutions of $($entry.Key): $group is another group of the catalogue"
            $nextRow = @($catalogRows | Where-Object { $_.Plain -ceq $group })[0]
            Assert-True (-not $nextRow.Script -or $nextRow.Script -notin $ownScripts) "Next solutions of $($entry.Key): $group runs another script"
            Assert-Equal (Get-SelfXFollowUp -Page 'Troubleshooting' -Kind 'Success' -Group $group) 'Ask' "Next solutions of $($entry.Key): $group asks the question again"
        }
    }
    foreach ($group in $Script:SelfXNoFollowUpGroups) { Assert-True ($group -cin $catalogGroups) "Group without the question: $group is in the catalogue" }
    $rows = @(
        [pscustomobject]@{ Name = 'Teams'; Plain = 'Teams_ResetCache'; Context = 'User'; Running = $false },
        [pscustomobject]@{ Name = 'Cache'; Plain = ' Device_ClearCache '; Context = 'User'; Running = $false },
        [pscustomobject]@{ Name = 'Cache 2'; Plain = 'Device_ClearCache'; Context = 'User'; Running = $false },
        $null,
        [pscustomobject]@{ Name = 'Network'; Plain = 'Network_Restart'; Context = 'System'; Running = $false })
    $nextName = { param($origin, $current, $tried = @(), $serviceUp = $true, $from = $rows) "$((Get-SelfXNextSolution -Actions $from -Origin $origin -Current $current -Tried $tried -ServiceUp $serviceUp).Name)" }
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Teams_ResetCache') 'Cache' 'Next solution: the first group of the table, its first row'
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache') 'Network' 'Next solution: the second group after the first'
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Network_Restart' @([pscustomobject]@{ Group = 'Device_ClearCache' })) '' 'Next solution: none after the last one (support)'
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Teams_ResetCache' @([pscustomobject]@{ Group = 'Device_ClearCache' })) 'Network' 'Next solution: a group that was tried is left out'
    $refused = @(Add-SelfXAttempt -Key 'A:N' -Name 'Network' -Group 'Network_Restart' -Kind 'NotPossible' -NoChange $true)
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache' $refused) 'Network' 'Next solution: a run that was refused does not count as tried'
    $notNeeded = @(Add-SelfXAttempt -Key 'A:N' -Name 'Network' -Group 'Network_Restart' -Kind 'NotNeeded' -NoChange $true)
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache' $notNeeded) '' 'Next solution: "not needed" counts as tried'
    $opened = @(Add-SelfXAttempt -Key 'A:N' -Name 'Page' -Group 'Network_Restart' -Kind 'Opened' -NoChange $true)
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache' $opened) '' 'Next solution: an opened page counts as tried'
    $kept = @(Add-SelfXAttempt -Key 'A:N' -Name 'Network' -Kind 'Success' -RunId 'K7M2QX4P')
    $kept = @(Set-SelfXAttemptAnswer -Attempts $kept -Key 'A:N' -Answer No)
    $kept = @(Add-SelfXAttempt -Attempts $kept -Key 'A:N' -Name 'Network' -Kind 'NotPossible' -NoChange $true)
    Assert-Equal "$($kept.Count)/$($kept[0].Kind)/$($kept[0].RunId)/$($kept[0].Answer)" '1/Success/K7M2QX4P/No' 'Attempt: a refused start does not replace the real run'
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache' @() $false) '' 'Next solution: no System action while the service does not answer'
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Teams_ResetCache' @() $true @()) '' 'Next solution: only rows that this device offers'
    foreach ($origin in '', 'Company_Group', 'Device_SendLogs') { Assert-Equal (& $nextName $origin $origin) '' "Next solution: none for the group '$origin'" }
    $partRow = [pscustomobject]@{ Name = 'Part'; Plain = 'Network_Restart'; Part_Of = 'Q_Network'; Context = 'System'; Running = $false }
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Device_ClearCache' @() $true (@($partRow) + $rows)) 'Network' 'Next solution: the simple solution before an entry that belongs to it (Part_Of)'
    $rows[1].Running = $true
    Assert-Equal (& $nextName 'Teams_ResetCache' 'Teams_ResetCache') 'Network' 'Next solution: a group with a running row is left out (its other rows start the same script)'
    # From every solution the chain ends (each group at most once), whatever the user answers.
    foreach ($origin in $Script:SelfXNextSolutions.Keys) {
        $chain = @([pscustomobject]@{ Group = $origin }); $current = $origin
        for ($i = 0; $i -lt 10; $i++) {
            $step = Get-SelfXNextSolution -Actions $catalogRows -Origin $origin -Current $current -Tried $chain
            if (-not $step) { break }
            Assert-Equal $step.Part_Of '' "Chain of $origin`: $($step.Id) has a row of its own"
            Assert-True ($step.Plain -cnotin @($chain | ForEach-Object { $_.Group })) "Chain of $origin`: $($step.Plain) only once"
            $current = $step.Plain; $chain += [pscustomobject]@{ Group = $current }
        }
        Assert-Equal $chain.Count (1 + @($Script:SelfXNextSolutions[$origin]).Count) "Chain of $origin ends after its solutions"
    }

    # --- The attempts of the window: list, answer, lines for the ticket ----------------------------------------------------------------
    $at = [datetime]::new(2026, 12, 28, 14, 5, 0)
    $tries = @(Add-SelfXAttempt -Attempts @() -Key 'A:1' -Name 'Teams' -Group 'Teams_ResetCache' -Origin 'A:1' -Kind 'Success' -RunId '' -Time $at)
    Assert-Equal "$($tries.Count)/$($tries[0].Name)/$($tries[0].Kind)/$($tries[0].Answer)" '1/Teams/Success/' 'Attempt: added without an answer'
    foreach ($case in @(@('A:2', 'Busy', ''), @('A:2', 'Success', 'MailReport'), @('A:2', 'Bogus', ''), @('', 'Success', ''))) {
        Assert-Equal @(Add-SelfXAttempt -Attempts $tries -Key $case[0] -Name 'x' -Kind $case[1] -Special $case[2]).Count 1 "Attempt: not added ($($case -join '/'))"
    }
    $tries = @(Set-SelfXAttemptAnswer -Attempts $tries -Key 'A:1' -Answer No)
    Assert-Equal $tries[0].Answer 'No' 'Attempt: "No" is kept'
    $tries = @(Add-SelfXAttempt -Attempts $tries -Key 'A:3' -Name 'Network' -Group 'Network_Restart' -Origin 'A:1' -Kind 'Failed' -RunId 'K7M2QX4P' -Time $at.AddMinutes(1))
    $tries = @(Add-SelfXAttempt -Attempts $tries -Key 'A:4' -Name 'Teams camera' -Group 'Teams_ResetCache' -Origin 'A:4' -Kind 'Success' -RunId "K7M2QX4P`r`nx" -Time $at.AddMinutes(2))
    Assert-Equal $tries[2].RunId '' 'Attempt: a run ID without the fixed form is not kept'
    $lines = @(Get-SelfXAttemptLines -Attempts $tries -Titles @{ Success = 'That worked'; Failed = 'That did not work' } -Question 'Did that help?' -No 'No' -RunIdText 'Run ID {0}.' -Culture ([Globalization.CultureInfo]::GetCultureInfo('de-DE')))
    Assert-Equal ($lines -join '|') '14:05 Teams: That worked. Did that help? No.|14:06 Network: That did not work. Run ID K7M2QX4P.|14:07 Teams camera: That worked.' 'Attempts: lines for the ticket'
    Assert-Equal @(Get-SelfXAttemptLines -Attempts @()).Count 0 'Attempts: no line without an attempt'
    $longLine = @(Get-SelfXAttemptLines -Attempts @(Add-SelfXAttempt -Key 'A:9' -Name ('n' * 300) -Kind 'Success' -Time $at) -Titles @{ Success = 'That worked' })[0]
    Assert-True ($longLine.Length -lt 130 -and $longLine.EndsWith(': That worked.')) 'Attempts: a long name does not push the result out of the line'
    Assert-Equal ((@(Set-SelfXAttemptAnswer -Attempts $tries -Key 'A:3' -Answer Yes) | ForEach-Object { $_.Key }) -join ',') 'A:4' 'Attempts: "Yes" removes the attempts of the same problem only, not those of another row with the same text group'
    Assert-Equal @(Set-SelfXAttemptAnswer -Attempts $tries -Key 'A:none' -Answer Yes).Count 3 'Attempts: an answer without its attempt changes nothing'
    $tries = @(Add-SelfXAttempt -Attempts $tries -Key 'A:1' -Name 'Teams' -Group 'Teams_ResetCache' -Origin 'A:1' -Kind 'Failed' -Time $at.AddMinutes(3))
    Assert-Equal "$($tries.Count)/$($tries[-1].Key)/$($tries[-1].Answer)" '3/A:1/' 'Attempts: a new run of the same solution replaces the older one'
    foreach ($i in 10..25) { $tries = @(Add-SelfXAttempt -Attempts $tries -Key "A:$i" -Name "S$i" -Kind 'Success' -Time $at) }
    Assert-Equal "$($tries.Count)/$($tries[-1].Key)" "$Script:SelfXMaxAttempts/A:25" 'Attempts: only the newest are kept'

    # --- Static checks of the window -----------------------------------------------------------------------------------------------
    $guiPath = Join-Path $sources 'Self_X.ps1'
    $gui = [System.Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$null, [ref]$null)
    $guiText = [IO.File]::ReadAllText($guiPath)
    $fn = { param($name) $n = $gui.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $name }, $true); if (-not $n) { throw "Function $name not found" }; $n.Extent.Text }
    Assert-True ($guiText.Contains('. "$Current_Folder\SelfXFlow.ps1"')) 'The window loads SelfXFlow.ps1'
    Assert-True ($guiText.Contains('Complete-SelfXFlow -Key $Run.FlowKey -Status (Get-SelfXUserActionStatus -ExitCode $Code -PlainNotNeeded $HasNotNeeded) -ExitCode $Code')) 'A finished user action takes its status from Get-SelfXUserActionStatus'
    Assert-True (-not $guiText.Contains('-Status $(If($Code -eq 0) { ''Success'' } Else { ''Failed'' })')) 'No second mapping of the exit code of a user action'
    # B45: only the script of "Your device is running slow" is started with captured output; its size is read before the process is disposed.
    Assert-True ($guiText.Contains("`$Global:SelfX_DeviceSlowScript = 'SelfX_Device_DeviceSlow.ps1'")) 'The script whose output is read is fixed in the code'
    Assert-True ($guiText.Contains('$Capture = ($Script_Name -ceq $Global:SelfX_DeviceSlowScript)')) 'Output is captured for that script only (case-sensitive name)'
    Assert-True ($guiText.IndexOf('StandardOutput.ReadToEnd()') -gt 0 -and $guiText.IndexOf('StandardOutput.ReadToEnd()') -lt $guiText.IndexOf('$Run.Process.Dispose()')) 'The output is read before the process is disposed'
    Assert-True ($guiText.Contains('Get-SelfXFreedBytes -Output')) 'The freed size is parsed by Get-SelfXFreedBytes (strict line)'
    $slowText = (& $fn 'Get-SelfXFlowText')
    Assert-True ($slowText.Contains("Format-SelfXFreedSize `$Flow.FreedBytes") -and $slowText.Contains("Get-SelfXString 'Device_Slow_Freed' `$Size")) 'The success text names the freed size with Device_Slow_Freed'
    Assert-True (-not ((& $fn 'Run_Remediation') -match 'Show-SelfXDialog')) 'Start of a solution: no modal dialog'
    Assert-True ((& $fn 'Run_Remediation').Contains('Open-SelfXFlow')) 'Start of a solution opens the confirmation in the row'
    Assert-True (-not ((& $fn 'Open-SelfXRepairFlow') -match 'Show-SelfXDialog')) 'Repair: no modal dialog'
    # B44: "Fix all problems" asks inline (block under the banner), not with a modal dialog; open, cancel and start are in the user log.
    Assert-True ($guiText -notmatch "Show-SelfXDialog -Title \(Get-SelfXString 'Status_FixAll'\)") 'Fix all: no modal dialog'
    Assert-True ($guiText -notmatch "Health_FixAll_Confirm") 'Fix all: the text of the modal dialog is gone'
    foreach ($name in 'Open-SelfXFixAllConfirm', 'Close-SelfXFixAllConfirm', 'Confirm-SelfXFixAll') {
        Assert-True ((& $fn $name).Contains('Write-SelfXLog')) "$name writes a log line"
    }
    Assert-True ($guiText.Contains('Name="FixAllConfirm"') -and $guiText.Contains('Name="FixAll_Yes"') -and $guiText.Contains('Name="FixAll_No"')) 'Fix all: the confirmation block has Yes and Cancel'
    Assert-True ($guiText -notmatch 'Name="(FixAll_Yes|FixAll_No)"[^>]*IsDefault') 'Fix all: no default button'
    Assert-True ((& $fn 'Get-SelfXKeyAction').Contains('CancelConfirm') -and $guiText.Contains('Close-SelfXFixAllConfirm -Reason Cancel')) 'Fix all: Escape cancels the confirmation'
    # B44-R: closing inside the status view draws the rows afterwards (no Update-SelfXFlowView inside Update-SelfXStatusView: it calls it); the card list is drawn again at once.
    Assert-True ((& $fn 'Close-SelfXStaleFixAllConfirm').Contains('Close-SelfXFixAllConfirm -Reason Lose -Deferred')) 'Fix all: the stale close of the status view is deferred'
    Assert-True ((& $fn 'Close-SelfXFixAllConfirm').Contains('$Form.Dispatcher.BeginInvoke([Action]{ Update-SelfXFlowView }, [System.Windows.Threading.DispatcherPriority]::Loaded)')) 'Fix all: the rows are drawn again through the queue of the window, not inside the status view'
    Assert-True ((& $fn 'Update-SelfXStatusView') -match '(?s)If\(Close-SelfXStaleFixAllConfirm[^\n]*\n\s*\{\s*Update-SelfXStatusView\s*return') 'Fix all: after the stale close the status view draws its cards again (repair buttons of the cards free)'
    Assert-True ($guiText -match 'Name="Status_Title"[^>]*Focusable="True"[^>]*KeyboardNavigation.IsTabStop="False"') 'Fix all: the title of the status page can take the focus (not a tab stop)'
    $focusFn = & $fn 'Set-SelfXFixAllFocus'
    $focusAction = $focusFn.Substring($focusFn.IndexOf('[Action]{'), $focusFn.IndexOf('}, $Priority)') - $focusFn.IndexOf('[Action]{'))
    Assert-True ($focusAction.Contains('$Global:SelfX_FixAllFocus') -and ($focusAction -notmatch '\$(Target|Attempt)\b')) 'Fix all: the queued focus action reads its request from a global variable (it does not see the locals of the function)'
    Assert-True ($guiText -notmatch '(?i)\bCANCEL\b[^\r\n]*Invoke-SelfXService|Cancellable') 'No CANCEL request and no Cancellable'
    Assert-True ($guiText -notmatch 'Name="(FlowStop|FlowCancelRun|StopButton)"') 'No stop button'
    Assert-True ((& $fn 'Start-SelfXSystemAction').Contains("SetVariable('SelfXRunScript', `$Script)") -and (& $fn 'Start-SelfXSystemAction').Contains('Invoke-SelfXSystemAction -Script $SelfXRunScript')) 'The name of a System script goes into the runspace as a variable'
    Assert-True (-not (& $fn 'Start-SelfXSystemAction').Contains("-replace `"'`"")) 'The script name is not quoted into the command text'
    Assert-True ($guiText -notmatch 'StepText[123]|Step[123]_Text') 'The step tiles are removed'
    # B46: no number of the session; the ticket dialog gets the number only from the result of a System run: directly (FlowTicket) or through the
    # Copilot Chat dialog that was opened from that result (FlowCopilot, "No, create a ticket"). Never from the help dialog, the navigation button
    # or another way into Copilot Chat; the ticket takes it from the dialog, not from a global that lives on; the dialog drops it after it is closed.
    Assert-True ($guiText -notmatch 'SelfX_LastRunId') 'B46: no run ID that lives on for the whole session'
    $ticketCalls = @([regex]::Matches($guiText, 'Show-SelfXTicketDialog[^\r\n}]*') | Where-Object { $_.Value -notmatch '^Show-SelfXTicketDialog\s*$' })
    Assert-True (@($ticketCalls | Where-Object { $_.Value -match '-RunId' }).Count -eq 2) 'B46: exactly two calls hand a run ID to the ticket dialog (FlowTicket and the follow-up of Copilot Chat)'
    $copilotCalls = @([regex]::Matches($guiText, 'Show-SelfXCopilotDialog[^\r\n}]*') | Where-Object { $_.Value -notmatch '^Show-SelfXCopilotDialog\s*$' })
    Assert-True (@($copilotCalls | Where-Object { $_.Value -match '-RunId' }).Count -eq 1) 'B46: exactly one call hands a run ID to Copilot Chat (FlowCopilot)'
    Assert-True ((& $fn 'Invoke-SelfXFlowButton') -match "'FlowTicket'[^\r\n]*Show-SelfXTicketDialog -RunId") 'B46: the run ID comes from the result of the flow (FlowTicket)'
    Assert-True ((& $fn 'Invoke-SelfXFlowButton') -match "'FlowCopilot'[^\r\n]*Show-SelfXCopilotDialog -RunId") 'B46: Copilot Chat gets the run ID from the result of the flow (FlowCopilot)'
    Assert-True ((& $fn 'Show-SelfXCopilotDialog') -match 'Show-SelfXTicketDialog -FromCopilot -Description \$Text_Box\.Text -RunId \$RunId -RunActionName \$RunActionName') 'B46: the follow-up of Copilot Chat hands the number on to the ticket'
    Assert-True ((& $fn 'Show-SelfXTicketDialog') -match '-RunId \$Global:SelfX_TicketRun\.RunId' -and (& $fn 'Show-SelfXTicketDialog') -match '-RunActionName') 'B46: the ticket takes the number and the name from the dialog'
    Assert-True ((& $fn 'Show-SelfXTicketDialog') -match '(?s)\[void\]\$Dialog\.ShowDialog\(\)\s*\$Global:SelfX_TicketRun = \$null') 'B46: the dialog drops the number when it is closed'
    Assert-True ($guiText -cnotmatch 'Prepared') 'B46: no "prepared" state: the number stays with the result until it is closed'
    # The number is only passed on by Copilot Chat: not in the text for Copilot, not in a log line of the dialog.
    $copilotDialog = & $fn 'Show-SelfXCopilotDialog'
    Assert-True (([regex]::Matches($copilotDialog, '\$RunId')).Count -eq 2 -and ([regex]::Matches($copilotDialog, '\$RunActionName')).Count -eq 2 -and ((& $fn 'Update-SelfXCopilotPreview') -notmatch 'Run(Id|ActionName)')) 'B46: Copilot Chat only passes the number on (parameter and ticket follow-up): not in its text, not in a log line'
    # The answer of the service is never shown: the default branch of the message bar logs it only.
    Assert-True (-not ((& $fn 'Complete-SelfXFlow') -match '\.Message')) 'The result text never contains the text of the answer'
    # No empty catch in the window (also not in the text of a background runspace).
    $empty = @($gui.FindAll({ param($x) $x -is [System.Management.Automation.Language.CatchClauseAst] -and -not $x.Body.Statements.Count }, $true))
    Assert-Equal $empty.Count 0 "No empty catch in the window ($(($empty | ForEach-Object { $_.Extent.StartLineNumber }) -join ', '))"
    Assert-True ($guiText -notmatch '(?i)catch\s*\{\s*\}') 'No empty catch in a text of the window either'
    # IsDefault only on buttons that close a window or hand over to an own dialog, never on a confirmation of an action.
    $allowed = @('TicketOpen', 'CopilotNext', 'HelpClose', 'SettingsClose', 'AboutClose')
    foreach ($match in [regex]::Matches($guiText, '<Button\b[^>]*IsDefault="True"[^>]*>')) {
        $name = [regex]::Match($match.Value, 'Name="([^"]+)"').Groups[1].Value
        Assert-True ($name -cin $allowed) "IsDefault only on the allowed buttons ($name)"
    }
    Assert-True ($guiText -notmatch 'Name="(ConfirmYes|ConfirmNo|DialogYes)"[^>]*IsDefault') 'The confirmation has no default button'

    # F12: the keyboard action. The confirmation names the display language only in the language of the window (native name of the
    # language file); a user action that ends with 3 is NotNeeded only with the text of its group.
    $deCh = [Globalization.CultureInfo]::GetCultureInfo('de-CH')
    foreach ($case in @(@('de', 'Deutsch', 'de-DE', 'Deutsch'), @('de', 'Deutsch', 'de-CH', 'Deutsch'), @('en', 'English', 'de-DE', ''), @('pt', "Portugu$([char]0xEA)s", 'pt-BR', "Portugu$([char]0xEA)s"),
            @('zh-Hans', 'Chinese (Simplified)', 'zh-CN', 'Chinese (Simplified)'), @('', 'Deutsch', 'de-DE', ''), @('de', '', 'de-DE', ''), @('xx-invalid-culture', 'X', 'de-DE', ''),
            @('de', 'Deutsch {0}', 'de-DE', ''), @('de', "Deutsch`n", 'de-DE', ''), @('de', ('D' * 41), 'de-DE', ''))) {
        Assert-Equal (Get-SelfXKeyboardLanguageName -WindowCulture $case[0] -WindowName $case[1] -DisplayCulture ([Globalization.CultureInfo]::GetCultureInfo($case[2]))) $case[3] "F12: name of the display language $($case[2]) in the window language '$($case[0])'"
    }
    Assert-Equal (Get-SelfXKeyboardLanguageName -WindowCulture 'de' -WindowName 'Deutsch' -DisplayCulture $null) '' 'F12: no name without a display language'
    Assert-Equal (Get-SelfXKeyboardLanguageName -WindowCulture 'de' -WindowName 'Deutsch' -DisplayCulture $deCh) 'Deutsch' 'F12: German (Switzerland) is German'
    Assert-Equal (Get-SelfXUserActionStatus -ExitCode 3 -PlainNotNeeded $true) 'NotNeeded' 'F12: exit 3 of the keyboard action with its text is NotNeeded'
    Assert-Equal (Get-SelfXUserActionStatus -ExitCode 10 -PlainNotNeeded $true) 'Failed' 'F12: exit 10 goes to the special result (Failed first)'
    $keyboardGui = [IO.File]::ReadAllText($guiPath)
    Assert-True ($keyboardGui.Contains("`$Global:SelfX_KeyboardLayoutScript = 'SelfX_Keyboard_ResetLayout.ps1'")) 'F12: the window knows the keyboard script by its fixed name'
    Assert-True ($keyboardGui -match "\(\`$Run\.Script -ceq \`$Global:SelfX_KeyboardLayoutScript\) -and \(\`$Code -eq 0 -or \`$Code -eq 3\)") 'F12: the session layout is set only after exit code 0 or 3 of the keyboard script'
    Assert-True ($keyboardGui.Contains("If((`$Code -eq 3) -and (`$Session_Layout -ceq 'Activated')) { `$Code = 0 }")) 'F12: "already set" becomes a success only when the session layout changed'
    # A success that the session did not take at once gets its own text (Keyboard_Layout_Saved); every other result keeps its text.
    foreach ($case in @(@(0, 'Activated', ''), @(0, 'AlreadyActive', ''), @(0, 'NotForeground', 'Keyboard_Layout_Saved'), @(0, 'PerWindow', 'Keyboard_Layout_Saved'),
            @(0, 'Invalid', 'Keyboard_Layout_Saved'), @(0, 'NotConfirmed', 'Keyboard_Layout_Saved'), @(0, 'Other', 'Keyboard_Layout_Saved'), @(0, 'NoLibrary', 'Keyboard_Layout_Saved'),
            @(0, 'Failed', 'Keyboard_Layout_Saved'), @(0, '', 'Keyboard_Layout_Saved'), @(0, 'activated', 'Keyboard_Layout_Saved'), @(3, 'NotForeground', ''), @(3, 'Other', ''),
            @(1, 'NotForeground', ''), @(10, 'Other', ''), @(11, '', ''), @($null, 'Other', ''))) {
        Assert-Equal (Get-SelfXKeyboardSessionTextKey -ExitCode $case[0] -SessionLayout $case[1]) $case[2] "F12: text key after exit code '$($case[0])' and session '$($case[1])'"
    }
    Assert-True ($keyboardGui.Contains('$Session_Layout = ' + "''")) 'F12: the session result is reset for every finished run'
    Assert-True ($keyboardGui.Contains('$Keyboard_Text_Key = Get-SelfXKeyboardSessionTextKey -ExitCode $Code -SessionLayout $Session_Layout')) 'F12: the window takes the text of a success that the session did not take'
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml') {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load([Xml.XmlReader]::Create($file.FullName, (New-Object Xml.XmlReaderSettings -Property @{ DtdProcessing = [Xml.DtdProcessing]::Prohibit })))
        foreach ($key in 'Keyboard_Layout_Managed', 'Keyboard_Layout_Unknown', 'Keyboard_Layout_Saved', 'Keyboard_Layout_What_Named', 'Keyboard_Layout_NotNeeded_Named') {
            $node = $doc.SelectSingleNode("/SelfX_Language/UI/$key")
            Assert-True ($null -ne $node -and $node.InnerText.Trim()) "$($file.Name): $key exists"
            if ($key -like '*_Named') { Assert-True ($null -ne $node -and $node.InnerText.Contains('{0}')) "$($file.Name): $key names the language" }
        }
    }

    # Texts: every Flow_* key of the window exists in en.xml and de.xml; the removed step texts are gone in all 24 files.
    $keys = @([regex]::Matches(([IO.File]::ReadAllText($guiPath) + [IO.File]::ReadAllText((Join-Path $sources 'SelfXFlow.ps1'))), "'(Flow_[A-Za-z_]+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    $keys += @($Script:SelfXFlowKinds | Where-Object { $_ -notin 'Success', 'Failed' } | ForEach-Object { "Flow_Result_$_" })
    $keys += @('Flow_Phase_Confirmed', 'Flow_Phase_Running', 'Flow_Phase_Checking', 'Flow_Phase_Result', 'Flow_Elapsed_Second', 'Flow_Elapsed_Seconds', 'Flow_Elapsed_Minute', 'Flow_Elapsed_Minutes')
    foreach ($group in 'Local', 'Internet', 'Microsoft', 'Company', 'Drives') { $keys += "Flow_Chain_$group", "Flow_Chain_$($group)_Text" }
    foreach ($state in 'OK', 'Pending', 'Error', 'None') { $keys += "Flow_Chain_State_$state" }
    $keys = @($keys | Where-Object { $_ -notin 'Flow_Result_' } | Sort-Object -Unique)
    Assert-True ($keys.Count -ge 40) "Flow keys found ($($keys.Count))"
    foreach ($culture in 'en', 'de') {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load((Join-Path $sources "Languages\$culture.xml"))
        foreach ($key in $keys) {
            $node = $doc.SelectSingleNode("/SelfX_Language/UI/$key")
            Assert-True ($null -ne $node -and $node.InnerText.Trim()) "$culture.xml has $key"
        }
    }
    foreach ($file in Get-ChildItem (Join-Path $sources 'Languages') -Filter '*.xml') {
        $text = [IO.File]::ReadAllText($file.FullName)
        Assert-True ($text -notmatch '<Step[123]_Text>') "$($file.Name): step texts removed"
    }
    # S8: in languages with several plural forms the number stands at the end ("...: {0}."), so the sentence fits every number.
    foreach ($culture in 'ru', 'uk', 'pl', 'ar') {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load((Join-Path $sources "Languages\$culture.xml"))
        foreach ($key in 'Flow_Elapsed_Second', 'Flow_Elapsed_Seconds', 'Flow_Elapsed_Minute', 'Flow_Elapsed_Minutes') {
            $value = "$($doc.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)".Trim()
            Assert-True ($value -match '\{0\}\)?[.\u06D4]?$' -and ([regex]::Matches($value, '\{0\}').Count -eq 1)) "$culture.xml $key`: the number at the end ($value)"
        }
    }
    # The new texts of the review are in all 24 language files.
    foreach ($file in Get-ChildItem (Join-Path $sources 'Languages') -Filter '*.xml') {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load($file.FullName)
        foreach ($key in 'Flow_Locked_Hint', 'Report_Mail_Failed_Text', 'Flow_Helped_No', 'Flow_Helped_Solved', 'Flow_Next_Text', 'Flow_Next_Button', 'Flow_Next_None', 'Ticket_Attempts_Switch', 'Copilot_Guide_Helped_Label', 'Copilot_Guide_Yes_Button') {
            Assert-True ([bool]"$($doc.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)".Trim()) "$($file.Name) has $key"
        }
        Assert-True ($doc.SelectSingleNode('/SelfX_Language/UI/Flow_Next_Text').InnerText.Contains('{0}')) "$($file.Name): Flow_Next_Text names the next solution"
    }
    foreach ($culture in 'en', 'de') {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load((Join-Path $sources "Languages\$culture.xml"))
        $mailText = "$($doc.SelectSingleNode('/SelfX_Language/UI/Report_Mail_Failed_Text').InnerText)".Trim()
        Assert-True ($mailText -and $mailText -notmatch '[:{]') "$culture.xml: Report_Mail_Failed_Text is a sentence of its own (no placeholder, no colon)"
    }

    # --- Every return of a start function that started nothing ends the flow first (B1, B2) ---------------------------------------
    foreach ($check in @(@('Start-SelfXSystemAction', 3), @('Start-SelfXTwoPartRepair', 3), @('Start-SelfXFlowRun', 5))) {
        $def = $gui.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $check[0] }.GetNewClosure(), $true)
        $returns = @($def.Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.ReturnStatementAst] }, $true))
        Assert-True ($returns.Count -ge $check[1]) "$($check[0]): returns found ($($returns.Count))"
        foreach ($ret in $returns) {
            $before = @()
            foreach ($statement in @($ret.Parent.Statements)) { if ([object]::ReferenceEquals($statement, $ret)) { break }; $before += $statement.Extent.Text }
            Assert-True (($before -join "`n") -match 'Complete-SelfXFlow') "$($check[0]): the return in line $($ret.Extent.StartLineNumber) ends the flow first"
        }
        foreach ($catch in @($def.Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.CatchClauseAst] }, $true))) {
            Assert-True ($catch.Body.Extent.Text -match 'Complete-SelfXFlow') "$($check[0]): the catch in line $($catch.Extent.StartLineNumber) ends the flow"
        }
    }
    # The runspace of a System action is made in its own function (the tests replace it).
    Assert-True ((& $fn 'Start-SelfXSystemAction').Contains('$Global:SvcAction_Runspace = New-SelfXActionRunspace')) 'Runspace of a System action from New-SelfXActionRunspace'
    # H6: a status that could not be read asks the service again (no extra timer).
    Assert-True ($guiText -match '\$Global:Health_Message = "\$\(\$Data\.Message\)"\s*\r?\n\s*#[^\r\n]*\r?\n\s*Update-SelfXServiceStatus') 'Status not read: the state of the service is read again'
    # H7: the ID of an app is checked before it goes into the log.
    $cardClick = $guiText.Substring($guiText.IndexOf('$StatusCards.AddHandler('))
    Assert-True ($cardClick.IndexOf("cnotmatch '^[0-9a-f]{8}") -lt $cardClick.IndexOf('retry of app $($App.Id) chosen')) 'App ID checked before it is logged'
    # H9: a locked start button names its reason.
    Assert-True ($guiText -match '<DataTrigger Binding="\{Binding StartLocked\}" Value="True">[\s\S]{0,400}?Property="ToolTip" Value="\{DynamicResource Str_Flow_Locked_Hint\}"[\s\S]{0,200}?Property="AutomationProperties.HelpText" Value="\{DynamicResource Str_Flow_Locked_Hint\}"') 'Start button locked by a question: reason as tooltip and help text'
    Assert-True ($guiText -match '<DataTrigger Binding="\{Binding FixLocked\}" Value="True"><Setter TargetName="Fix" Property="ToolTip" Value="\{DynamicResource Str_Flow_Locked_Hint\}"/>') 'Fix button locked by a question: reason as tooltip'
    Assert-True ($guiText -match '<Button Name="Fix" [^>]*ToolTipService.ShowOnDisabled="True"') 'Fix button: tooltip also when locked'
    Assert-True ($guiText.Contains("ElseIf((`$Global:SelfX_ConfirmKey -or `$Global:SelfX_FixAllConfirm) -and -not `$Flow_Busy) { [string](Get-SelfXString 'Flow_Locked_Hint') }")) 'Fix button locked by a question: reason for screen readers (FixHelp)'
    # S6: the line above the pages is shown before its text changes (the live region announces only a visible text).
    $runBarFn = & $fn 'Update-SelfXRunBar'
    Assert-True ($runBarFn.IndexOf("`$RunBar.Visibility = 'Visible'") -lt $runBarFn.IndexOf('$RunBar_Text.Text = $Text') -and $runBarFn.IndexOf("`$RunBar.Visibility = 'Visible'") -gt 0) 'Run bar visible before its text is set'

    # --- Functions of the window with own mocks ------------------------------------------------------------------------------------
    & {
        foreach ($name in 'Complete-SelfXFlow', 'Get-SelfXFlowText', 'New-SelfXFlowRecord', 'Start-SelfXSystemAction', 'Get-SelfXRepairTextGroup', 'Test-SelfXCardCanStart',
            'Set-SelfXRowFlowView', 'Get-SelfXFlowRunNote', 'Get-SelfXFlowElapsedText', 'Close-SelfXStaleConfirm', 'Test-SelfXCardKeyPresent', 'Close-SelfXConfirm', 'Test-SelfXRunActive',
            'Confirm-SelfXFlow', 'Get-SelfXFlowPlain', 'Get-SelfXReportMailText', 'Get-SelfXReportFolderText', 'Update-SelfXRunBar', 'Invoke-SelfXFlowButton', 'Get-SelfXCardKey', 'Get-SelfXActionKey',
            'Open-SelfXFixAllConfirm', 'Close-SelfXFixAllConfirm', 'Close-SelfXStaleFixAllConfirm', 'Confirm-SelfXFixAll') {
            . ([scriptblock]::Create((& $fn $name)))
        }
        foreach ($variable in '$Global:SelfX_RestartScript', '$Global:SelfX_AppsScript', '$Global:SelfX_FreeSpaceScript', '$Global:SelfX_SearchIndexScript', '$Global:SelfX_PrinterQueueScript', '$Global:SelfX_RepairTextGroups',
            '$Global:SelfX_PhaseGlyphs', '$Global:SelfX_ResultGlyphs', '$Global:SelfX_ResultColors', '$Global:SelfX_ResultTitleKeys') {
            $node = $gui.Find({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Left.Extent.Text -eq $variable }.GetNewClosure(), $true)
            if (-not $node) { throw "Assignment $variable not found" }
            . ([scriptblock]::Create($node.Extent.Text))
        }
        $script:log = New-Object System.Collections.Generic.List[string]
        $script:views = New-Object System.Collections.Generic.List[string]
        function Write-SelfXLog { param($Message, $Level) $script:log.Add("$Level|$Message") }
        function Get-SelfXString { param($Key) "$Key|$($args -join '|')" }
        # ConvertTo-SelfXStatusMessage of SystemInfo.ps1 (paths of a message become <path>), as the window has it.
        $statusDef = ([System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Sources\SystemInfo.ps1'), [ref]$null, [ref]$null)).Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-SelfXStatusMessage' }, $true)
        . ([scriptblock]::Create($statusDef.Extent.Text))
        function Update-SelfXFlowView { param($Key, $Focus, [switch]$Announce) $script:views.Add("$Key/$Focus/$Announce") }
        function Get-SelfXDriveFreeGB { param($Drive) [double]30 }
        function Get-SelfXFreeSpaceResultText { param($Key) "$Key|numbers" }
        function Test-SelfXCopilotOffer { param($Available, $Entry) $false }
        $Flow_Timer = New-Object PSObject
        $Flow_Timer | Add-Member ScriptMethod Start {}
        $Ticket_Available = $true
        $Btn_Help = [pscustomobject]@{ Visibility = 'Collapsed' }
        $Copilot_Available = $false
        $Global:SelfX_ConfirmKey = ''
        $Global:SelfX_ServiceUp = $true
        $newFlow = { param($key, $special = '', $checks = $true)
            $flow = New-SelfXFlowRecord -Key $key -Page 'Status' -Name 'Repair' -Group '' -Start 'Repair' -Card ([pscustomobject]@{ HealthName = 'C:' })
            $flow.Special = $special
            $flow.State = New-SelfXFlowState -Phase Running -Checks $checks
            $Global:SelfX_Flows[$key] = $flow
            $flow
        }

        # B1: NotStarted ends the flow at once with the real Complete-SelfXFlow (no check phase, nothing changed).
        $Global:SelfX_Flows = @{}
        $flow = & $newFlow 'H:Disk|C:' 'FreeSpace'
        Complete-SelfXFlow -Key 'H:Disk|C:' -Status 'NotStarted'
        Assert-Equal "$($flow.State.Phase)/$($flow.State.NoChange)/$($null -eq $flow.CheckStarted)/$($flow.Result.Kind)" 'Result/True/True/Failed' 'NotStarted: result at once, nothing changed, no check started'
        Assert-Equal "$($flow.RunIdText)/$($flow.ExitCodeText)/$($null -eq $flow.FreeAfter)" '//True' 'NotStarted: no run ID, no exit code, no free space measured (the part of the user did not run)'
        Assert-Equal $flow.ResultText 'Action_Failed_Text|Repair' 'NotStarted: the failure text of the action'
        # H4: a second answer changes nothing that is shown.
        $text = $flow.ResultText
        Complete-SelfXFlow -Key 'H:Disk|C:' -Status 'Success' -RunId 'K7M2Q9XP' -Text 'other'
        Assert-Equal "$($flow.State.Phase)/$($flow.Result.Kind)/$($flow.ResultText)/$($flow.RunIdText)" "Result/Failed/$text/" 'A second answer changes nothing'

        # B46: the ticket of a result carries the run ID of the System run of that result, with the name of the line; a ticket from the
        # help dialog, the navigation or another way into Copilot Chat, or after a user action, carries none. The number stays with the result
        # (also after a ticket was prepared) and is dropped when the result is closed.
        $script:ticketCalls = New-Object System.Collections.Generic.List[string]
        $script:copilotCalls = New-Object System.Collections.Generic.List[string]
        function Show-SelfXTicketDialog {
            param([string]$RunId = '', [string]$RunActionName = '', [switch]$FromCopilot, [string]$Description = '')
            $script:ticketCalls.Add("$RunId|$RunActionName")
            # The old dialog marked a prepared ticket here; the caller must not read it any more.
            $Global:SelfX_TicketRun = [pscustomobject]@{ RunId = $RunId; Name = $RunActionName; Prepared = $true }
        }
        function Show-SelfXCopilotDialog {
            param([string]$Description = '', [string]$RunId = '', [string]$RunActionName = '')
            $script:copilotCalls.Add("$RunId|$RunActionName")
        }
        $ticketFrom = { param($key) $script:ticketCalls.Clear(); [void](Invoke-SelfXFlowButton -Tag 'FlowTicket' -Key $key); ($script:ticketCalls -join ',') }
        $copilotFrom = { param($key) $script:copilotCalls.Clear(); [void](Invoke-SelfXFlowButton -Tag 'FlowCopilot' -Key $key); ($script:copilotCalls -join ',') }
        $makeResult = { param($key, $name, $status, $runId)
            $f = & $newFlow $key '' $false
            $f.Name = $name
            Complete-SelfXFlow -Key $key -Status $status -ExitCode 1 -RunId $runId
            $f
        }
        $Global:SelfX_Flows = @{}
        # a) System run: the number and the name.
        $net = & $makeResult 'Q:Network' 'Restart the network connection' 'Failed' 'K7M2QX4P'
        Assert-Equal (& $ticketFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: ticket from the result of a System run: run ID with the name'
        Assert-Equal (& $ticketFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: a second ticket from the same result carries the same number (also after a prepared ticket)'
        # b) user action after it: no number of another run.
        $one = & $makeResult 'Q:OneDrive' 'Restart OneDrive' 'Failed' ''
        Assert-Equal (& $ticketFrom 'Q:OneDrive') '|' 'B46: ticket after a user action carries no run ID (not the one of the System run before)'
        Assert-Equal (& $ticketFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: the System run keeps its own number'
        # c) two runs: each ticket has the number of its own run.
        $intune = & $makeResult 'Q:Intune' 'Restart the Intune service' 'Failed' 'P4T9WC2H'
        Assert-Equal (& $ticketFrom 'Q:Intune') 'P4T9WC2H|Restart the Intune service' 'B46: second run: its own number and name'
        Assert-Equal (& $ticketFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: two runs: the first result still has the first number'
        Assert-Equal (& $ticketFrom 'Q:OneDrive') '|' 'B46: two runs: the user action still has none'
        # an answer that is not a run ID (protocol 1.3.0) is not kept.
        $bad = & $makeResult 'Q:Bad' 'Bad run ID' 'Failed' "K7M2QX4P`r`nBcc: a@b.de"
        Assert-Equal (& $ticketFrom 'Q:Bad') '|' 'B46: a run ID that does not have the format is not kept'
        # d) Copilot Chat from the result: the number and the name are passed on (the dialog hands them to its ticket follow-up); not after a user action.
        Assert-Equal (& $copilotFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: Copilot Chat from the result of a System run gets the run ID and the name'
        Assert-Equal (& $copilotFrom 'Q:Intune') 'P4T9WC2H|Restart the Intune service' 'B46: Copilot Chat: each result has its own number'
        Assert-Equal (& $copilotFrom 'Q:OneDrive') '|' 'B46: Copilot Chat from a user action gets no run ID'
        Assert-Equal (& $copilotFrom 'Q:Bad') '|' 'B46: Copilot Chat: a run ID that does not have the format is not passed on'
        # e) closing the result drops the number, for the ticket and for Copilot Chat.
        [void](Invoke-SelfXFlowButton -Tag 'FlowClose' -Key 'Q:Intune')
        Assert-Equal (& $ticketFrom 'Q:Intune') '|' 'B46: closing the result drops the number'
        Assert-Equal (& $copilotFrom 'Q:Intune') '|' 'B46: closing the result drops the number for Copilot Chat as well'
        Assert-Equal (& $ticketFrom 'Q:Network') 'K7M2QX4P|Restart the network connection' 'B46: closing another result keeps this number'
        # f) a new run of the same solution does not take over the number of the one before.
        $again = New-SelfXFlowRecord -Key 'Q:Network' -Page 'Troubleshooting' -Name 'Restart the network connection' -Group '' -Start 'System'
        Assert-Equal "$($again.RunId)" '' 'B46: a new flow record starts without a number'
        # g) the ticket carries the number although the row does not show it: quick scan with a finding, "Send logs" without a prepared e-mail.
        $scan = & $newFlow 'Q:Scan' 'Scan' $false
        $scan.Name = 'Quick scan'
        Complete-SelfXFlow -Key 'Q:Scan' -Status 'Failed' -ExitCode 2 -RunId 'K7M2QX4P'
        Assert-Equal "$($scan.RunIdText)|$($scan.Result.Ticket)" '|True' 'B46: quick scan with a finding: the row shows no run ID, the ticket is offered'
        Assert-Equal (& $ticketFrom 'Q:Scan') 'K7M2QX4P|Quick scan' 'B46: the ticket after a quick scan with a finding carries the number the row does not show'
        $mail = & $newFlow 'Q:Mail' 'MailReport' $false
        $mail.Name = 'Send logs'
        Complete-SelfXFlow -Key 'Q:Mail' -Status 'Success' -ExitCode 0 -RunId 'P4T9WC2H' -Report ''
        # B43: since the row of "Send logs" shows the run ID for every outcome of the e-mail, it shows it here too.
        Assert-Equal "$($mail.RunIdText)|$($mail.Result.Ticket)" 'Flow_RunId_Text|P4T9WC2H|True' 'B43: logs collected, e-mail not prepared: the row shows the run ID, the ticket is offered'
        Assert-Equal (& $ticketFrom 'Q:Mail') 'P4T9WC2H|Send logs' 'B46: the ticket after "Send logs" carries the number of the row'
        # h) device status: the name in brackets is the line of the card (Card.Property), not the name of the repair.
        $card = [pscustomobject]@{ HealthName = 'C:'; Property = 'Company rules'; HealthId = ''; Remediation = ''; UserRemediation = $false }
        $statusFlow = New-SelfXFlowRecord -Key 'Q:Card' -Page 'Status' -Name "$($card.Property)" -Group '' -Start 'Repair' -Card $card
        $statusFlow.State = New-SelfXFlowState -Phase Running -Checks $false
        $Global:SelfX_Flows['Q:Card'] = $statusFlow
        Complete-SelfXFlow -Key 'Q:Card' -Status 'Failed' -ExitCode 1 -RunId 'K7M2QX4P'
        Assert-Equal (& $ticketFrom 'Q:Card') 'K7M2QX4P|Company rules' 'B46: device status: the ticket names the line of the card'
        Remove-Item Function:\Show-SelfXTicketDialog
        Remove-Item Function:\Show-SelfXCopilotDialog
        $Global:SelfX_TicketRun = $null
        # S1: after the part of the user, BUSY and "not needed" are Partial with the numbers; the disk is checked again.
        foreach ($status in 'Busy', 'NotNeeded', 'NotStarted') {
            $flow = & $newFlow 'H:Disk|C:' 'FreeSpace'
            $flow.UserPartRan = $true
            Complete-SelfXFlow -Key 'H:Disk|C:' -Status $status
            $phase = $(if ($status -eq 'NotNeeded') { 'Checking' } else { 'Result' })
            Assert-Equal "$($flow.State.Phase)/$($flow.State.Kind)/$($flow.Result.NoChange)/$($flow.FreeAfter)" "$phase/Partial/False/30" "Free up space after the part of the user, $status`: Partial, free space now measured"
            Assert-Equal $flow.ResultText 'Health_FreeSpace_Partial|numbers' "Free up space after the part of the user, $status`: sentence with the numbers"
        }

        # B2: invalid app ID and a runspace that cannot be made end the flow; the next System action is not "busy".
        $Global:SvcAction_Running = $false
        $flow = & $newFlow 'H:Applications|' '' $true
        Start-SelfXSystemAction -Script 'SelfX_Apps_RetryInstall.ps1' -ActionName 'Apps' -AppId 'not-a-guid' -FlowKey 'H:Applications|'
        Assert-Equal "$($flow.State.Phase)/$($flow.State.NoChange)/$Global:SvcAction_Running" 'Result/True/False' 'Invalid app ID: the flow ends with NotStarted, nothing runs'
        function New-SelfXActionRunspace { throw [System.InvalidOperationException]::new('no runspace') }
        $flow = & $newFlow 'H:IME|'
        Start-SelfXSystemAction -Script 'SelfX_Intune_RestartService.ps1' -ActionName 'IME' -FlowKey 'H:IME|'
        Assert-Equal "$($flow.State.Phase)/$($flow.Result.Kind)/$($flow.State.NoChange)/$Global:SvcAction_Running/$Global:SvcAction_FlowKey" 'Result/Failed/True/False/' 'Runspace not made: the flow ends, nothing runs any more'
        Assert-True (@($script:log | Where-Object { $_ -like "Warning|Service action 'IME' not started (InvalidOperationException)*" }).Count -eq 1) 'Runspace not made: a log line with the type of the error only'
        $flow2 = & $newFlow 'H:Defender|'
        Start-SelfXSystemAction -Script 'SelfX_Defender_UpdateSignature.ps1' -ActionName 'Defender' -FlowKey 'H:Defender|'
        Assert-Equal "$($flow2.Result.Kind)/$($flow2.Result.TextKey)" 'Failed/Plain:Failure' 'A second System action is not refused as busy'
        $threw = $false
        try { Start-SelfXSystemAction -Script 'X.ps1' -ActionName 'Fix all 1/2' } catch { $threw = $true }
        Assert-Equal "$threw/$Global:SvcAction_Running" 'True/False' 'Without a flow ("Fix all problems") the error goes to its own catch, nothing runs'

        # S2: the text group only for the standard script of the repair.
        foreach ($case in @(@('Defender', 'SelfX_Defender_UpdateSignature.ps1', 'Fix_Defender'), @('Compliance', 'SelfX_Defender_UpdateSignature.ps1', 'Fix_Compliance'),
            @('PendingReboot', 'SelfX_Device_Restart.ps1', 'Fix_PendingReboot'), @('Applications', 'SelfX_Apps_RetryInstall.ps1', 'Fix_Applications'),
            @('Disk', 'SelfX_Device_FreeSpace.ps1', 'Fix_Disk'), @('SearchIndex', 'SelfX_Search_ResetIndex.ps1', 'Fix_SearchIndex'),
            @('Disk', 'selfx_device_freespace.PS1', 'Fix_Disk'), @('Disk', 'Company_FreeSpace.ps1', ''), @('Defender', 'SelfX_Device_Restart.ps1', ''),
            @('IME', 'SelfX_Intune_RestartService.ps1', 'Fix_IME'), @('IME', 'selfx_intune_restartservice.PS1', 'Fix_IME'), @('IME', 'Company_RestartIme.ps1', ''), @('Updates', 'SelfX_Defender_UpdateSignature.ps1', ''), @('Unknown', 'SelfX_Device_FreeSpace.ps1', ''),
            @('disk', 'SelfX_Device_FreeSpace.ps1', ''), @('Disk', '', ''), @("Disk'x", 'SelfX_Device_FreeSpace.ps1', ''), @('', 'SelfX_Device_FreeSpace.ps1', ''))) {
            Assert-Equal (Get-SelfXRepairTextGroup -HealthId $case[0] -Remediation $case[1]) $case[2] "Text group of $($case[0]) with $($case[1])"
        }
        # The table matches the groups of the language files and the default configuration (Health_Config.xml).
        $health = [IO.File]::ReadAllText((Join-Path $sources 'Health_Config.xml'))
        $enText = [IO.File]::ReadAllText((Join-Path $sources 'Languages\en.xml'))
        foreach ($entry in $Global:SelfX_RepairTextGroups.GetEnumerator()) {
            $id = "$($entry.Key)".Substring(4)
            Assert-True ($health -match "<Remediation Id=`"$id`"[^>]*Script=`"$([regex]::Escape($entry.Value))`"") "Health_Config.xml: $id runs $($entry.Value)"
            Assert-True ($enText.Contains("Group Id=`"$($entry.Key)`"")) "en.xml has the group $($entry.Key)"
        }
        # Fix_IME (example repair of the Intune service row, commented out in Health_Config.xml): with the NotNeeded text of the group the exit
        # code 3 of SelfX_Intune_RestartService.ps1 (service not installed) is "Not needed any more", no failure and no ticket.
        foreach ($culture in 'en', 'de') {
            $languageDocument = [xml][IO.File]::ReadAllText((Join-Path $sources "Languages\$culture.xml"))
            $notNeeded = $languageDocument.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='Fix_IME']/NotNeeded")
            Assert-True (($null -ne $notNeeded) -and -not [string]::IsNullOrWhiteSpace($notNeeded.InnerText)) "$culture.xml group Fix_IME has a NotNeeded text"
            $res = Get-SelfXFlowResult -Status Failed -ExitCode 3 -Special '' -PlainNotNeeded ($null -ne $notNeeded)
            Assert-Equal "$($res.Kind)/$($res.TextKey)/$($res.Ticket)/$($res.Retry)" 'NotNeeded/Plain:NotNeeded/False/False' "$culture.xml: repair Fix_IME with exit code 3 is not needed"
        }
        # B62: exit code 3 of SelfX_Apps_RetryInstall.ps1 (Intune service not installed) with the group Fix_Applications is "Not needed
        # any more": no failure, no ticket, no retry and no run ID in the text. Exit code 4 (retry of one app) stays AppGone.
        Assert-Equal (Get-SelfXRepairTextGroup -HealthId 'Applications' -Remediation 'SelfX_Apps_RetryInstall.ps1') 'Fix_Applications' 'Text group of the app retry'
        foreach ($culture in 'en', 'de') {
            $languageDocument = [xml][IO.File]::ReadAllText((Join-Path $sources "Languages\$culture.xml"))
            $notNeeded = $languageDocument.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='Fix_Applications']/NotNeeded")
            Assert-True (($null -ne $notNeeded) -and -not [string]::IsNullOrWhiteSpace($notNeeded.InnerText)) "$culture.xml group Fix_Applications has a NotNeeded text"
            $res = Get-SelfXFlowResult -Status Failed -ExitCode 3 -Special '' -PlainNotNeeded ($null -ne $notNeeded)
            Assert-Equal "$($res.Kind)/$($res.NoChange)/$($res.TextKey)/$($res.Ticket)/$($res.Retry)/$($res.ShowRunId)" 'NotNeeded/True/Plain:NotNeeded/False/False/False' "$culture.xml: app retry with exit code 3 is not needed (no ticket, no run ID)"
        }

        # S4: "Try again" on the device status only when the card can start now.
        $card = { param($blocked, $running = $false) [pscustomobject]@{ HealthId = 'SearchIndex'; HealthName = ''; HasFix = $true; FixBlocked = $blocked; Running = $running; Apps = @() } }
        foreach ($case in @(@('Unavailable', $null, 'Service', $false), @('Failed', 13, 'Cooldown', $false), @('Unavailable', $null, '', $true), @('Failed', 1, '', $true))) {
            $flow = & $newFlow 'H:SearchIndex|' 'SearchIndex'
            Complete-SelfXFlow -Key 'H:SearchIndex|' -Status $case[0] -ExitCode $case[1]
            $flow.State = New-SelfXFlowState -Phase Result -Kind $flow.Result.Kind
            $row = & $card $case[2]
            Set-SelfXRowFlowView -Row $row -Flow $flow
            Assert-Equal $row.NextRetry $case[3] "Try again on the card: $($case[0]) $($case[1]), card blocked '$($case[2])'"
        }
        $row = & $card '' $true
        Set-SelfXRowFlowView -Row $row -Flow $flow
        Assert-Equal $row.NextRetry $false 'Try again: not while the repair of the card runs'
        $action = [pscustomobject]@{ Name = 'Teams'; Context = 'User' }
        $flowA = New-SelfXFlowRecord -Key 'A:Teams' -Page 'Troubleshooting' -Name 'Teams' -Group '' -Start 'User' -Row $action
        $flowA.State = New-SelfXFlowState -Phase Running
        $Global:SelfX_Flows['A:Teams'] = $flowA
        Complete-SelfXFlow -Key 'A:Teams' -Status 'Failed' -ExitCode 1
        Set-SelfXRowFlowView -Row $action -Flow $flowA
        Assert-Equal $action.NextRetry $true 'Try again in the list of solutions'
        # S7: title and sentence together for screen readers.
        Assert-Equal $action.ResultSpeech "$($action.ResultTitle) $($action.ResultText)" 'Result: title and sentence in one name'
        # "Did that help?": the question, the answers, the next solution with its own confirmation, the support at the end.
        $savedHelped = @{ Actions = $Global:SelfX_AllActions; Attempts = $Global:SelfX_Attempts; ServiceUp = $Global:SelfX_ServiceUp; Flows = $Global:SelfX_Flows }
        try {
            $Global:SelfX_ServiceUp = $true
            $Global:SelfX_Attempts = @()
            $teamsRow = [pscustomobject]@{ Id = 'T_Teams'; Name = 'Teams'; Plain = 'Teams_ResetCache'; Context = 'User'; Script = 'T.ps1'; Running = $false }
            $cacheRow = [pscustomobject]@{ Id = 'T_Cache'; Name = 'Cache'; Plain = 'Device_ClearCache'; Context = 'User'; Script = 'C.ps1'; Running = $false }
            $Global:SelfX_AllActions = @($teamsRow, $cacheRow)
            function Get-SelfXPlainText { param($Group, $Field) if ($Group -ceq 'Device_ClearCache' -and $Field -ceq 'What') { 'I clear the cache.' } }
            $script:confirmOpens = $true
            function Run_Remediation($rowObj) {
                $next = New-SelfXFlowRecord -Key (Get-SelfXActionKey $rowObj) -Page 'Troubleshooting' -Name $rowObj.Name -Group $rowObj.Plain -Start 'User' -Row $rowObj
                if ($script:confirmOpens) { $next.State = New-SelfXFlowState -Phase Confirm; $Global:SelfX_Flows[$next.Key] = $next }
            }
            $finish = { param($row, $status, $runId = '')
                $flow = $Global:SelfX_Flows[(Get-SelfXActionKey $row)]
                $flow.State = New-SelfXFlowState -Phase Running
                Complete-SelfXFlow -Key $flow.Key -Status $status -ExitCode 0 -RunId $runId
                Set-SelfXRowFlowView -Row $row -Flow $flow
                $flow
            }
            $Global:SelfX_Flows = @{}
            Run_Remediation $teamsRow
            $teams = & $finish $teamsRow 'Success'
            Assert-Equal "$($teamsRow.HelpedShow)/$($teamsRow.HelpedStage)/$($teamsRow.HelpedText)" 'True/Ask/Copilot_Guide_Helped_Label|' 'Helped: the question after a success'
            Assert-Equal $Global:SelfX_Attempts.Count 1 'Helped: the run is an attempt'
            Assert-True (Invoke-SelfXFlowButton -Tag 'FlowHelpedNo' -Key 'A:T_Teams') 'Helped: "No" is a button of the row'
            Set-SelfXRowFlowView -Row $teamsRow -Flow $teams
            Assert-Equal "$($teamsRow.HelpedStage)/$($teamsRow.HelpedText)/$($teamsRow.HelpedTicket)" 'Next/Flow_Next_Text|I clear the cache./True' 'Helped: "No" says what the next solution does, the ticket stands beside it'
            [void](Invoke-SelfXFlowButton -Tag 'FlowHelpedYes' -Key 'A:T_Teams')
            Assert-Equal "$($teams.Answer)/$($Global:SelfX_Attempts[0].Answer)" 'No/No' 'Helped: only the first answer counts'
            $script:confirmOpens = $false
            [void](Invoke-SelfXFlowButton -Tag 'FlowNext' -Key 'A:T_Teams')
            Assert-Equal $teams.State.Phase 'Result' 'Next solution: without its confirmation the result stays'
            $script:confirmOpens = $true
            [void](Invoke-SelfXFlowButton -Tag 'FlowNext' -Key 'A:T_Teams')
            $cache = $Global:SelfX_Flows['A:T_Cache']
            Assert-Equal "$($teams.State.Phase)/$($cache.State.Phase)/$($cache.Origin)/$($cache.Chain)" 'Idle/Confirm/Teams_ResetCache/A:T_Teams' 'Next solution: only its confirmation opens (nothing starts), the old result is closed'
            $cache = & $finish $cacheRow 'Success'
            [void](Invoke-SelfXFlowButton -Tag 'FlowHelpedNo' -Key 'A:T_Cache')
            Set-SelfXRowFlowView -Row $cacheRow -Flow $cache
            Assert-Equal "$($cacheRow.HelpedStage)/$($cacheRow.HelpedText)/$($cacheRow.HelpedTicket)/$($cacheRow.NextTicket)" 'Support/Flow_Next_None|/False/True' 'Helped: no further solution, the ticket is the next step (offered once)'
            Assert-Equal (($Global:SelfX_Attempts | ForEach-Object { "$($_.Key)=$($_.Answer)" }) -join ',') 'A:T_Teams=No,A:T_Cache=No' 'Helped: both attempts are known for the ticket'
            # The last solution helped after all (a new run): the problem is gone from the attempts.
            $cache = & $finish $cacheRow 'Success'
            $cache.Answer = ''
            [void](Invoke-SelfXFlowButton -Tag 'FlowHelpedYes' -Key 'A:T_Cache')
            Set-SelfXRowFlowView -Row $cacheRow -Flow $cache
            Assert-Equal "$($cacheRow.HelpedStage)/$($cacheRow.NextTicket)/$($Global:SelfX_Attempts.Count)" 'Solved/False/0' 'Helped: "Yes" ends the question and removes the attempts of this problem'
            # A later start of the same row is a new problem; "Try again" stays with the old one.
            Run_Remediation $cacheRow
            Assert-Equal "$($Global:SelfX_Flows['A:T_Cache'].Origin)|$($Global:SelfX_Flows['A:T_Cache'].Chain)" '|' 'Helped: a new start of the row begins a new problem'
            $cache = $Global:SelfX_Flows['A:T_Cache']
            $cache.Origin = 'Teams_ResetCache'; $cache.Chain = 'A:T_Teams'
            [void](& $finish $cacheRow 'Failed')
            [void](Invoke-SelfXFlowButton -Tag 'FlowRetry' -Key 'A:T_Cache')
            Assert-Equal "$($Global:SelfX_Flows['A:T_Cache'].Origin)|$($Global:SelfX_Flows['A:T_Cache'].Chain)" 'Teams_ResetCache|A:T_Teams' 'Helped: "Try again" keeps the problem'
            $Global:SelfX_Attempts = @()
            # A failure keeps its own next steps and gets no question; it is an attempt with its run ID.
            Run_Remediation $teamsRow
            [void](& $finish $teamsRow 'Failed' 'K7M2QX4P')
            Assert-Equal "$($teamsRow.HelpedShow)/$($teamsRow.NextTicket)/$($Global:SelfX_Attempts[0].RunId)" 'False/True/K7M2QX4P' 'Helped: no question after a failure, the run is an attempt'
            # A partial result offers the ticket itself: with the question once, after "No" only beside the next solution, after "Yes" not at all.
            foreach ($case in @(@('', 'Ask/True/False'), @('No', 'Next/False/True'), @('Yes', 'Solved/False/False'))) {
                $Global:SelfX_Attempts = @()
                Run_Remediation $teamsRow
                $partial = $Global:SelfX_Flows['A:T_Teams']
                $partial.Special = 'SignInRepair'
                $partial.State = New-SelfXFlowState -Phase Running
                Complete-SelfXFlow -Key 'A:T_Teams' -Status 'Failed' -ExitCode 11
                if ($case[0]) { [void](Invoke-SelfXFlowButton -Tag "FlowHelped$($case[0])" -Key 'A:T_Teams') }
                Set-SelfXRowFlowView -Row $teamsRow -Flow $partial
                Assert-Equal $teamsRow.ResultKind 'Partial' "Helped: partial result, answer '$($case[0])'"
                Assert-Equal "$($teamsRow.HelpedStage)/$($teamsRow.NextTicket)/$($teamsRow.HelpedTicket)" $case[1] "Helped: ticket button after a partial result, answer '$($case[0])'"
            }
            # The retries of two apps run on the same card: both stay known with their app and their run ID.
            $Global:SelfX_Attempts = @()
            foreach ($app in @(@('11111111-1111-1111-1111-111111111111', 'App One', 'K7M2QX4P'), @('22222222-2222-2222-2222-222222222222', 'App Two', 'M4QX7K2P'))) {
                $retry = New-SelfXFlowRecord -Key 'H:Applications|' -Page 'Status' -Name 'Company apps' -Group '' -Start 'AppRetry' -Card ([pscustomobject]@{ HealthName = '' })
                $retry.Special = 'AppRetry'; $retry.AppId = $app[0]; $retry.AppName = $app[1]
                $retry.State = New-SelfXFlowState -Phase Running
                $Global:SelfX_Flows[$retry.Key] = $retry
                Complete-SelfXFlow -Key $retry.Key -Status 'Failed' -ExitCode 1 -RunId $app[2]
            }
            Assert-Equal (($Global:SelfX_Attempts | ForEach-Object { "$($_.Name)=$($_.RunId)" }) -join ',') 'Company apps: App One=K7M2QX4P,Company apps: App Two=M4QX7K2P' 'Attempts: the retry of every app is an attempt of its own'
        } finally {
            $Global:SelfX_AllActions = $savedHelped.Actions
            $Global:SelfX_Attempts = $savedHelped.Attempts
            $Global:SelfX_ServiceUp = $savedHelped.ServiceUp
            $Global:SelfX_Flows = $savedHelped.Flows
            Remove-Item Function:\Run_Remediation, Function:\Get-SelfXPlainText -ErrorAction SilentlyContinue
        }
        # F10: the note below a running flow says when its System action or its check waits for its turn at the service (another user's
        # action or a check runs first); otherwise a System action says that it cannot be stopped and a user action has no note.
        function Test-SelfXServiceTurnWaiting { param($WaitState) [bool]($WaitState -and $WaitState['Waiting']) }
        $savedNote = @($Global:SvcAction_Running, $Global:SvcAction_FlowKey, $Global:SvcAction_WaitState, $Global:Health_Busy, $Global:Health_WaitState)
        $noteFlow = & $newFlow 'H:IME|'
        $noteFlow.System = $true
        $Global:SvcAction_Running = $true; $Global:SvcAction_FlowKey = 'H:IME|'; $Global:SvcAction_WaitState = @{ Waiting = $true }
        $Global:Health_Busy = $false; $Global:Health_WaitState = @{ Waiting = $false }
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Service_Waiting_Text|' 'F10: a System action that waits for its turn says so in its row'
        $noteRow = [pscustomobject]@{ HealthId = 'IME'; HealthName = '' }
        Set-SelfXRowFlowView -Row $noteRow -Flow $noteFlow
        Assert-Equal $noteRow.RunNote 'Service_Waiting_Text|' 'F10: the row shows the waiting text'
        $Global:SvcAction_FlowKey = 'H:Other|'
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Plain_NoCancel|' 'F10: the wait of another flow is not shown in this row'
        $Global:SvcAction_FlowKey = 'H:IME|'; $Global:SvcAction_WaitState = @{ Waiting = $false }
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Plain_NoCancel|' 'F10: a System action that runs cannot be stopped (as before)'
        $Global:SvcAction_WaitState = @{ Waiting = $true }; $Global:SvcAction_Running = $false
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Plain_NoCancel|' 'F10: no waiting text when no System action is in progress'
        $noteFlow.State = New-SelfXFlowState -Phase Checking -Checks $true
        $Global:Health_Busy = $true; $Global:Health_WaitState = @{ Waiting = $true }
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Service_Waiting_Text|' 'F10: the check after the action waits for its turn'
        $Global:Health_Busy = $false
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Plain_NoCancel|' 'F10: no waiting text when no check is in progress'
        $noteFlow.State = New-SelfXFlowState -Phase Result -Kind Success
        $Global:Health_Busy = $true; $Global:SvcAction_Running = $true
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Plain_NoCancel|' 'F10: a result never shows the waiting text'
        $noteFlow.System = $false
        $noteFlow.State = New-SelfXFlowState -Phase Checking -Checks $true
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) 'Service_Waiting_Text|' 'F10: the check after a user action waits for its turn as well'
        $Global:Health_WaitState = @{ Waiting = $false }
        Assert-Equal (Get-SelfXFlowRunNote $noteFlow) '' 'F10: a user action has no note (as before)'
        Assert-Equal (Get-SelfXFlowRunNote $null) '' 'F10: no flow, no note'
        $Global:SelfX_Flows.Remove('H:IME|')
        $Global:SvcAction_Running, $Global:SvcAction_FlowKey, $Global:SvcAction_WaitState, $Global:Health_Busy, $Global:Health_WaitState = $savedNote
        # The button of a blocked card opens nothing and writes a log line.
        $StatusCards = [pscustomobject]@{ ItemsSource = @((& $card 'Cooldown')) }
        $script:opened = 0
        function Open-SelfXRepairFlow { param($Card, $App) $script:opened++ }
        $script:log.Clear()
        [void](Invoke-SelfXFlowButton -Tag 'FlowRetry' -Key 'H:SearchIndex|')
        Assert-Equal "$script:opened/$(@($script:log | Where-Object { $_ -like 'Warning|Try again of*cannot start right now*' }).Count)" '0/1' 'Try again on a blocked card: nothing opened, a log line'
        $StatusCards = [pscustomobject]@{ ItemsSource = @((& $card '')) }
        [void](Invoke-SelfXFlowButton -Tag 'FlowRetry' -Key 'H:SearchIndex|')
        Assert-Equal $script:opened 1 'Try again on a free card opens the confirmation'

        # S5: "Done: ..." with the symbol and the color of the kind; a result of a card that went away counts as seen.
        $script:colors = New-Object System.Collections.Generic.List[string]
        $RunBar = [pscustomobject]@{ Visibility = 'Collapsed' }
        $RunBar_Busy = [pscustomobject]@{ Visibility = 'Collapsed' }
        $RunBar_Text = [pscustomobject]@{ Text = '' }
        $RunBar_Done = [pscustomobject]@{ Visibility = 'Collapsed'; Text = '' }
        $RunBar_Done | Add-Member ScriptMethod SetResourceReference { param($Property, $Key) $script:colors.Add("$Key") }
        function Test-SelfXFlowRowVisible { param($Flow) $false }
        $Global:Health_Items = @()
        $Global:SelfX_Flows = @{ 'A:Teams' = $flowA }
        foreach ($case in @(@('Failed', 0xEA39, 'ErrFg'), @('Timeout', 0xE916, 'ErrFg'), @('Success', 0xE73E, 'OkFg'), @('Partial', 0xE7BA, 'WarnFg'), @('NotNeeded', 0xE946, 'OkFg'))) {
            $flowA.State = New-SelfXFlowState -Phase Result -Kind $case[0]
            $script:colors.Clear()
            Update-SelfXRunBar
            Assert-Equal "$($RunBar.Visibility)/$([int][char]$RunBar_Done.Text)/$($script:colors -join ',')" "Visible/$($case[1])/$($case[2])" "Run bar after $($case[0])"
            Assert-Equal $RunBar_Text.Text 'Flow_RunBar_Done|Teams' "Run bar text after $($case[0])"
        }
        $flowS = & $newFlow 'H:Disk|C:'
        $flowS.State = New-SelfXFlowState -Phase Result -Kind 'Failed'
        $Global:SelfX_Flows = @{ 'H:Disk|C:' = $flowS }
        $Global:Health_Items = @([pscustomobject]@{ HealthId = 'Defender'; HealthName = '' })
        Update-SelfXRunBar
        Assert-Equal "$($RunBar.Visibility)/$($flowS.State.Viewed)" 'Collapsed/True' 'Result of a card that went away: counts as seen, no line'

        # H3: the confirmation of a card that went away is closed.
        $flowS.State = New-SelfXFlowState -Phase Confirm
        $Global:SelfX_ConfirmKey = 'H:Disk|C:'
        Assert-Equal (Close-SelfXStaleConfirm -Items @([pscustomobject]@{ HealthId = 'Disk'; HealthName = 'C:' })) $false 'Card still shown: the confirmation stays'
        Assert-Equal (Close-SelfXStaleConfirm -Items @([pscustomobject]@{ HealthId = 'Defender'; HealthName = '' })) $true 'Card gone: the confirmation is closed'
        Assert-Equal "$Global:SelfX_ConfirmKey/$($flowS.State.Phase)" '/Idle' 'Card gone: no question open, start buttons free'
        $Global:SelfX_ConfirmKey = 'A:Teams'
        Assert-Equal (Close-SelfXStaleConfirm -Items @()) $false 'A confirmation in the list is not touched by the device status'
        $Global:SelfX_ConfirmKey = ''
        Assert-Equal ((& $fn 'Update-SelfXStatusView').Contains('$Stale_Confirm = Close-SelfXStaleConfirm -Items @($Global:Health_Items)')) $true 'The device status closes a confirmation of a card that went away'

        # B44: the question of "Fix all problems" (inline): open, open again, locks, repairs changed, cancel, confirm, busy, nothing to confirm.
        function Get-SelfXPlainText { param($Group, $Field) if ($Field -eq 'What') { "What of $Group" } elseif ($Field -eq 'Loses' -and $Group -eq 'Fix_Applications') { 'Some downloads start again.' } else { '' } }
        $FixAllConfirm = [pscustomobject]@{ Visibility = 'Collapsed' }
        $FixAll_Items = [pscustomobject]@{ ItemsSource = $null }
        $FixAll_Cons = [pscustomobject]@{ ItemsSource = $null }
        $FixAll_Blocked = [pscustomobject]@{ ItemsSource = $null }
        $FixAll_ConsPanel = [pscustomobject]@{ Visibility = 'Collapsed' }
        $FixAll_BlockedPanel = [pscustomobject]@{ Visibility = 'Collapsed' }
        $FixAll_Intro = [pscustomobject]@{ Text = '' }
        $FixAll_Yes_Text = [pscustomobject]@{ Text = '' }
        $Btn_FixAll = [pscustomobject]@{ IsVisible = $true; IsEnabled = $true }
        $Btn_FixAll | Add-Member ScriptMethod Focus { $true }
        $script:dispatched = 0; $script:focused = 0; $script:nextFix = 0; $script:warned = 0
        $Form = [pscustomobject]@{ Dispatcher = [pscustomobject]@{} }
        $script:queue = New-Object System.Collections.Generic.List[object]
        $Form.Dispatcher | Add-Member ScriptMethod BeginInvoke { param($Action, $Priority) $script:dispatched++; $script:queue.Add($Action) }
        $runQueue = { $items = $script:queue.ToArray(); $script:queue.Clear(); foreach ($item in $items) { $item.Invoke() } }
        $msgbar = [pscustomobject]@{}
        $msgbar | Add-Member ScriptMethod SetWarningAlert { param($Text) $script:warned++ }
        $Service_Busy_Text = 'busy'
        function Test-SelfXCheckRunning { $false }
        $script:focusTargets = New-Object System.Collections.Generic.List[string]
        function Set-SelfXFixAllFocus { param($Target = 'Question', $Attempt = 0) $script:focused++; $script:focusTargets.Add("$Target/$Attempt") }
        $FixAllConfirm | Add-Member NoteProperty IsKeyboardFocusWithin $false -Force
        function Update-SelfXFixAllButton {}
        function Start-SelfXNextFixAll { $script:nextFix++; $script:views.Add('next-fix') }
        $Global:FixAll_Queue = New-Object System.Collections.Queue
        $Global:FixAll_Active = $false; $Global:SvcAction_Running = $false; $Global:FreeSpace_Active = $false
        $Global:SelfX_FixAllConfirm = $null
        $Global:Health_StatusCards = @(
            (& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1'),
            (& $fixCard 'Company apps' 'SelfX_Apps_RetryInstall.ps1' 'Pending' '' '' '' 'Applications'),
            (& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace.ps1' 'Error' 'LowDisk' '' '' 'Disk'))
        $script:log.Clear(); $script:views.Clear()
        Open-SelfXFixAllConfirm
        Assert-Equal "$($FixAllConfirm.Visibility)/$($null -ne $Global:SelfX_FixAllConfirm)/$($FixAll_Intro.Text)/$($FixAll_Yes_Text.Text)" 'Visible/True/Flow_FixAll_Intro_Other|2/Flow_FixAll_Yes_Other|2' 'Fix all: the question opens with the number of repairs'
        Assert-Equal ((@($FixAll_Items.ItemsSource) | ForEach-Object { "$($_.Name):$($_.What)" }) -join ';') 'Defender:What of Fix_Defender;Company apps:What of Fix_Applications' 'Fix all: every repair with what it does'
        # B44-R: a repair of the company without a text group: the neutral text of the language file, no consequence.
        $script:log.Clear(); [void](Close-SelfXFixAllConfirm -Reason Cancel); $script:queue.Clear()
        $Global:Health_StatusCards = @((& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1'), (& $fixCard 'Own check' 'Company_Repair.ps1' 'Error' '' '' '' 'OwnCheck'))
        Open-SelfXFixAllConfirm
        Assert-Equal ((@($FixAll_Items.ItemsSource) | ForEach-Object { "$($_.Name):$($_.What)" }) -join ';') 'Defender:What of Fix_Defender;Own check:Flow_FixAll_What_Company|' 'Fix all: a repair of the company without a text group names the neutral text of the language file'
        Assert-Equal "$($FixAll_ConsPanel.Visibility)/$(@($FixAll_Cons.ItemsSource).Count)" 'Collapsed/0' 'Fix all: no consequence is claimed for a repair of the company'
        [void](Close-SelfXFixAllConfirm -Reason Cancel); $script:queue.Clear()
        $Global:Health_StatusCards = @(
            (& $fixCard 'Defender' 'SelfX_Defender_UpdateSignature.ps1'),
            (& $fixCard 'Company apps' 'SelfX_Apps_RetryInstall.ps1' 'Pending' '' '' '' 'Applications'),
            (& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace.ps1' 'Error' 'LowDisk' '' '' 'Disk'))
        Open-SelfXFixAllConfirm
        Assert-Equal "$($FixAll_ConsPanel.Visibility)/$(@($FixAll_Cons.ItemsSource).Count)/$($FixAll_BlockedPanel.Visibility)/$(@($FixAll_Blocked.ItemsSource).Count)" 'Visible/1/Visible/1' 'Fix all: consequences only of the repair that has one, the blocked repair is named'
        Assert-Equal (@($script:log | Where-Object { $_ -like "*Confirmation of 'Fix all problems' opened (2 repair(s), 1 not possible right now).*" }).Count) 1 'Fix all: opening is in the user log'
        $locked = [pscustomobject]@{ Context = 'User' }
        Set-SelfXRowFlowView -Row $locked -Flow $null
        Assert-Equal $locked.StartLocked $true 'Fix all: the start buttons of the list are locked while the question is open'
        $script:log.Clear(); $script:focused = 0
        Open-SelfXFixAllConfirm
        Assert-Equal "$($script:log.Count)/$script:focused" '0/1' 'Fix all: a second request shows the question again (focus), nothing is logged twice'
        Assert-Equal (Close-SelfXStaleFixAllConfirm -Keys @('H:Defender|', 'H:Applications|')) $false 'Fix all: the same repairs keep the question open'
        $script:views.Clear(); $script:queue.Clear(); $script:focusTargets.Clear()
        $FixAllConfirm.IsKeyboardFocusWithin = $true
        Assert-Equal (Close-SelfXStaleFixAllConfirm -Keys @('H:Defender|')) $true 'Fix all: other repairs close the question'
        # B44-R: the focus was in the question (a button of it): after the close it goes to the button "Fix all problems", the rows are drawn afterwards.
        Assert-Equal ($script:focusTargets -join ',') 'Button/0' 'Fix all: closed because the repairs changed while the focus was in the question - focus back to the button'
        # B44-R: the status view that closes the question draws the rows only afterwards (no Update-SelfXFlowView inside Update-SelfXStatusView): the start buttons are free again.
        Assert-Equal $script:views.Count 0 'Fix all: closing inside the status view does not draw the rows inside it (no loop)'
        & $runQueue
        Assert-Equal (@($script:views | Where-Object { $_ -eq '//False' }).Count) 1 'Fix all: the rows are drawn once after the question was closed because the repairs changed (start buttons free again)'
        $locked = [pscustomobject]@{ Context = 'User' }; Set-SelfXRowFlowView -Row $locked -Flow $null
        Assert-Equal $locked.StartLocked $false 'Fix all: no question open - the start buttons of the list are not locked'
        Assert-Equal "$($FixAllConfirm.Visibility)/$($null -eq $Global:SelfX_FixAllConfirm)/$($null -eq $FixAll_Items.ItemsSource)" 'Collapsed/True/True' 'Fix all: closed, nothing kept'
        Assert-Equal (@($script:log | Where-Object { $_ -like "*Confirmation of 'Fix all problems' closed (Lose); nothing was started.*" }).Count) 1 'Fix all: closing because of other repairs is in the user log'
        $FixAllConfirm.IsKeyboardFocusWithin = $false
        Assert-Equal (Close-SelfXFixAllConfirm -Reason Cancel) $false 'Fix all: nothing open, nothing to close'
        # The focus was elsewhere (the user works on another part of the window): closing because of changed repairs takes no focus.
        Open-SelfXFixAllConfirm
        $script:focusTargets.Clear()
        Assert-Equal (Close-SelfXStaleFixAllConfirm -Keys @('H:Defender|')) $true 'Fix all: closed again because the repairs changed'
        Assert-Equal $script:focusTargets.Count 0 'Fix all: the focus was not in the question - no change of the focus'
        Open-SelfXFixAllConfirm
        $script:log.Clear(); $script:dispatched = 0; $script:focusTargets.Clear()
        Assert-Equal (Close-SelfXFixAllConfirm -Reason Cancel) $true 'Fix all: Cancel closes the question'
        Assert-Equal ($script:focusTargets -join ',') 'Button/0' 'Fix all: Cancel gives the focus to the button "Fix all problems"'
        Assert-Equal "$($FixAllConfirm.Visibility)/$($Global:FixAll_Queue.Count)/$($Global:FixAll_Active)/$script:nextFix/$script:dispatched" 'Collapsed/0/False/0/0' 'Fix all: Cancel starts nothing and gives the focus back to the button'
        Assert-Equal (@($script:log | Where-Object { $_ -like "*Confirmation of 'Fix all problems' closed (Cancel); nothing was started.*" }).Count) 1 'Fix all: Cancel is in the user log'
        Open-SelfXFixAllConfirm
        $script:log.Clear(); $script:views.Clear(); $script:queue.Clear(); $script:focusTargets.Clear()
        Confirm-SelfXFixAll
        Assert-Equal "$($FixAllConfirm.Visibility)/$($null -eq $Global:SelfX_FixAllConfirm)/$($Global:FixAll_Queue.Count)/$($Global:FixAll_Total)/$($Global:FixAll_Active)/$script:nextFix" 'Collapsed/True/2/2/True/1' 'Fix all: Yes queues the repairs of the question and starts the first'
        Assert-Equal (@($script:log | Where-Object { $_ -like '*Fix all problems: confirmed by the user, 2 repair(s) start one after another.*' }).Count) 1 'Fix all: the start is in the user log'
        # B44-R: after "Yes" the rows are drawn again before the first repair starts: the start buttons of the list are free, the lists of the question are empty.
        Assert-Equal ($script:focusTargets -join ',') 'Title/0' 'Fix all: after Yes the focus goes to the title of the page (the block is collapsed, the button is locked)'
        Assert-Equal ($script:views -join ',') '//False,next-fix' 'Fix all: Yes draws the rows again (start buttons free) before the first repair starts'
        Assert-Equal "$($null -eq $FixAll_Items.ItemsSource)/$($null -eq $FixAll_Cons.ItemsSource)/$($null -eq $FixAll_Blocked.ItemsSource)" 'True/True/True' 'Fix all: Yes empties the lists of the question'
        $Global:FixAll_Active = $false; $Global:FixAll_Queue.Clear()
        Open-SelfXFixAllConfirm
        $Global:SvcAction_Running = $true; $script:nextFix = 0
        Confirm-SelfXFixAll
        Assert-Equal "$($null -eq $Global:SelfX_FixAllConfirm)/$script:nextFix/$($Global:FixAll_Active)/$script:warned" 'True/0/False/1' 'Fix all: another action started meanwhile - the question closes, nothing starts, the user is told'
        $script:log.Clear()
        Open-SelfXFixAllConfirm
        Assert-Equal "$($null -eq $Global:SelfX_FixAllConfirm)/$script:warned" 'True/2' 'Fix all: not while another action runs'
        $Global:SvcAction_Running = $false
        $Global:Health_StatusCards = @((& $fixCard 'Disk C:' 'SelfX_Device_FreeSpace.ps1' 'Error' 'LowDisk' '' '' 'Disk'))
        Open-SelfXFixAllConfirm
        Assert-Equal "$($null -eq $Global:SelfX_FixAllConfirm)/$(@($script:log | Where-Object { $_ -like '*Fix all problems: no repair to confirm*' }).Count)" 'True/1' 'Fix all: only blocked repairs - nothing opens, a log line'
        $Global:SelfX_FixAllConfirm = $null; $Global:Health_StatusCards = @()

        # B44-R: the real Set-SelfXFixAllFocus (targets, retry after the next render, one log line, nothing on another page).
        . ([scriptblock]::Create(((& $fn 'Set-SelfXFixAllFocus') -replace 'Function Set-SelfXFixAllFocus', 'function Invoke-RealFixAllFocus')))
        $script:focusedBy = New-Object System.Collections.Generic.List[string]
        $mkElement = { param($name, $visible = $true, $enabled = $true) $e = [pscustomobject]@{ IsVisible = $visible; IsEnabled = $enabled; ActualHeight = 50 }; $list = $script:focusedBy; $focus = { $list.Add($name); $true }.GetNewClosure(); $e | Add-Member -MemberType ScriptMethod -Name Focus -Value $focus; $e }
        $FixAll_Question = & $mkElement 'Question'
        $Status_Title = & $mkElement 'Title'
        $Btn_FixAll = & $mkElement 'Button'
        $FixAllConfirm | Add-Member NoteProperty ActualHeight 80 -Force
        function Show-SelfXConfirmWhole { param($Flow, $Container, $Panel) $script:focusedBy.Add("Reveal:$($Flow.Page)") }
        $Page_Status = [pscustomobject]@{ IsVisible = $true }
        $runFocus = { param($target, $attempt = 0) $script:queue.Clear(); $script:focusedBy.Clear(); $script:focusTargets.Clear(); $script:log.Clear(); Invoke-RealFixAllFocus -Target $target -Attempt $attempt; & $runQueue }
        & $runFocus 'Title'
        Assert-Equal ($script:focusedBy -join ',') 'Title' 'Focus after Yes: the title of the page'
        & $runFocus 'Button'
        Assert-Equal ($script:focusedBy -join ',') 'Button' 'Focus after Cancel: the button when it is visible and free'
        $Btn_FixAll = & $mkElement 'Button' $true $false
        & $runFocus 'Button'
        Assert-Equal "$($script:focusedBy -join ',')|$($script:focusTargets -join ',')" '|Title/0' 'Focus: a locked button - the title instead'
        $Btn_FixAll = & $mkElement 'Button'
        $Global:SelfX_FixAllConfirm = [pscustomobject]@{ Keys = '' }
        & $runFocus 'Question'
        Assert-Equal ($script:focusedBy -join ',') 'Reveal:Status,Question' 'Focus: the whole question comes into view (scroll area of the status page) and takes the focus'
        $Global:SelfX_FixAllConfirm = $null
        & $runFocus 'Question'
        Assert-Equal $script:focusedBy.Count 0 'Focus: no open question - nothing is focused'
        $Status_Title = & $mkElement 'Title' $false
        & $runFocus 'Title'
        Assert-Equal "$($script:focusedBy.Count)|$($script:focusTargets -join ',')|$($script:log.Count)" '0|Title/1|0' 'Focus: an element not drawn yet is tried again after the next render'
        & $runFocus 'Title' 4
        Assert-Equal "$($script:focusTargets.Count)|$(@($script:log | Where-Object { $_ -like 'Warning|*Fix all problems: the focus was not set (Title not visible) after 5 tries.*' }).Count)" '0|1' 'Focus: after the last try one log line (no names), no more retries'
        $Page_Status = [pscustomobject]@{ IsVisible = $false }
        & $runFocus 'Title'
        Assert-Equal "$($script:focusedBy.Count)|$($script:focusTargets.Count)|$($script:log.Count)" '0|0|0' 'Focus: another page is shown - no retry, no log line'
        $Page_Status = [pscustomobject]@{ IsVisible = $true }
        $Status_Title = & $mkElement 'Title'
        $script:log.Clear(); $script:focusTargets.Clear(); $script:queue.Clear(); $script:views.Clear()

        # H5: no language change while something runs.
        $Global:FixAll_Active = $false; $Global:FreeSpace_Active = $false; $Global:SvcAction_Running = $false
        $Global:SelfX_UserRuns = New-Object System.Collections.Generic.List[object]
        $Global:SelfX_Flows = @{}
        Assert-Equal (Test-SelfXRunActive) $false 'Nothing runs'
        $Global:SelfX_UserRuns.Add([pscustomobject]@{ Name = 'x' })
        Assert-Equal (Test-SelfXRunActive) $true 'A user action runs'
        $Global:SelfX_UserRuns.Clear()
        foreach ($phase in 'Running', 'Checking', 'Result', 'Confirm') {
            $Global:SelfX_Flows = @{ x = [pscustomobject]@{ State = (New-SelfXFlowState -Phase $phase) } }
            Assert-Equal (Test-SelfXRunActive) ($phase -in 'Running', 'Checking') "A guided run in $phase"
        }
        $Global:SelfX_Flows = @{}
        $Global:FreeSpace_Active = $true
        Assert-Equal (Test-SelfXRunActive) $true 'The part of the user of a repair runs'
        $Global:FreeSpace_Active = $false

        # H11: a link that cannot be opened shows its result in the row.
        $link = [pscustomobject]@{ Name = 'Portal'; Id = 'Portal'; Link = 'Company_Portal'; Context = 'Link' }
        foreach ($case in @(@($false, 'Result/True/Failed'), @($true, 'Idle/False/'))) {
            $flowL = New-SelfXFlowRecord -Key 'A:Portal' -Page 'Troubleshooting' -Name 'Portal' -Group '' -Start 'Link' -Row $link
            $flowL.State = New-SelfXFlowState -Phase Confirm
            $Global:SelfX_Flows = @{ 'A:Portal' = $flowL }
            $Global:SelfX_ConfirmKey = 'A:Portal'
            $script:linkResult = $case[0]
            function Open-SelfXCatalogLink { param($Row) $script:linkResult }
            Confirm-SelfXFlow -Key 'A:Portal'
            Assert-Equal "$($flowL.State.Phase)/$($flowL.State.NoChange)/$($flowL.Result.Kind)" $case[1] "Link opened: $($case[0])"
            Assert-Equal $Global:SelfX_ConfirmKey '' "Link opened: $($case[0]); no question open"
        }
        Assert-True (-not ((& $fn 'Open-SelfXCatalogLink') -match 'msgbar')) 'Link: no message bar, the result is in the row'

        # Settings action (Context Settings): the page opens (result Opened) or the failed start stands in the row; the service is never asked.
        $settingsRow = [pscustomobject]@{ Name = 'Bluetooth'; Id = 'D_Device_Bluetooth'; Settings = 'bluetooth'; Context = 'Settings'; Script = '' }
        foreach ($case in @(@($false, 'Result/True/Failed'), @($true, 'Result/True/Opened'))) {
            $flowS = New-SelfXFlowRecord -Key 'A:D_Device_Bluetooth' -Page 'Troubleshooting' -Name 'Bluetooth' -Group '' -Start 'Settings' -Row $settingsRow
            $flowS.State = New-SelfXFlowState -Phase Confirm
            $Global:SelfX_Flows = @{ 'A:D_Device_Bluetooth' = $flowS }
            $Global:SelfX_ConfirmKey = 'A:D_Device_Bluetooth'
            $script:settingsResult = $case[0]
            $script:serviceCalls = 0
            function Open-SelfXCatalogSettings { param($Row) $script:settingsResult }
            function Start-SelfXFlowRun { param($Flow) $script:serviceCalls++ }
            $viewsBefore = $script:views.Count
            Confirm-SelfXFlow -Key 'A:D_Device_Bluetooth'
            Assert-Equal "$($flowS.State.Phase)/$($flowS.State.NoChange)/$($flowS.Result.Kind)" $case[1] "Settings page opened: $($case[0])"
            Assert-Equal $Global:SelfX_ConfirmKey '' "Settings page opened: $($case[0]); no question open"
            Assert-Equal $script:serviceCalls 0 "Settings page opened: $($case[0]); nothing is started through the service or a script"
            Assert-True ($script:views.Count -gt $viewsBefore -and $script:views[$script:views.Count - 1] -match '/True$') "Settings page opened: $($case[0]); the result is announced (live region)"
            Assert-True ($flowS.Result.Kind -cne 'Success') "Settings page opened: $($case[0]); never solved"
        }
        Assert-Equal ($Global:SelfX_ResultTitleKeys['Opened']) 'Flow_Result_Opened' 'Opened: own title (Flow_Result_Opened), not the title of a success'
        # The text of Opened: the text Success of the group, or none; never Action_Success_Text and never the freed space.
        $openedFlow = New-SelfXFlowRecord -Key 'A:Opened' -Page 'Troubleshooting' -Name 'Bluetooth' -Group '' -Start 'Settings' -Row $settingsRow
        $openedFlow.FreedBytes = [long]5GB
        $openedFlow.Plain = @{ Success = 'The page is open. Switch Bluetooth on.' }
        Assert-Equal (Get-SelfXFlowText -Flow $openedFlow -TextKey 'Plain:Opened') 'The page is open. Switch Bluetooth on.' 'Opened: the text Success of the group, without the freed space'
        $openedFlow.Plain = @{}
        Assert-Equal (Get-SelfXFlowText -Flow $openedFlow -TextKey 'Plain:Opened') '' 'Opened: a group without Success gives no text (no "done" text of a success)'
        $openedFlow.State = New-SelfXFlowState -Phase Running
        $Global:SelfX_Flows = @{ 'A:Opened' = $openedFlow }
        Complete-SelfXFlow -Key 'A:Opened' -Status 'Opened'
        Assert-Equal "$($openedFlow.ResultText)" '' 'Opened without a text: the result has no text'
        $openedRow = [pscustomobject]@{ Name = 'Bluetooth'; Id = 'D_Device_Bluetooth'; Context = 'Settings' }
        Set-SelfXRowFlowView -Row $openedRow -Flow $openedFlow
        Assert-Equal "$($openedRow.ResultTitle)" 'Flow_Result_Opened|' 'Opened without a text: the title Page opened stays'
        Assert-Equal "$($openedRow.ResultSpeech)" "$($openedRow.ResultTitle)" 'Opened without a text: screen readers hear the title alone'
        Assert-True ("$($openedRow.ResultText)" -notmatch 'Action_Success_Text|Device_Slow_Freed') 'Opened: never the text of a success or the freed space'
        Assert-Equal ($Global:SelfX_ResultColors['Opened']) 'OkFg' 'Opened: color of the symbol'
        Assert-True ($guiText.Contains('<DataTrigger Binding="{Binding ResultKind}" Value="Opened"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>')) 'Opened: the symbol of the row has the same color'
        # Open-SelfXCatalogSettings: only a page of the fixed list, the address built in the code, Start-Process as the user; a failure is
        # logged with the type of the error only.
        & {
            . ([scriptblock]::Create((& $fn 'Open-SelfXCatalogSettings')))
            . (Join-Path $sources 'SelfXEnvironment.ps1')
            # The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
            function Open-SelfXUriUnelevated { return $false }
            function Test-SelfXElevatedOverDesktop { return $false }
            $script:started = New-Object System.Collections.Generic.List[string]
            $script:startFails = $false
            function Start-Process {
                param([string]$FilePath, $ArgumentList, $ErrorAction)
                if ($null -ne $ArgumentList) { throw 'no arguments' }
                if ($script:startFails) { throw [System.ComponentModel.Win32Exception]::new(2, 'C:\secret\path') }
                $script:started.Add($FilePath)
            }
            $script:log.Clear()
            Assert-True (Open-SelfXCatalogSettings ([pscustomobject]@{ Id = 'D_Device_Bluetooth'; Settings = 'bluetooth' })) 'Settings: a page of the list opens'
            Assert-Equal ($script:started -join ',') 'ms-settings:bluetooth' 'Settings: the address is built from the fixed list (ms-settings:<page>)'
            foreach ($bad in 'ms-settings:bluetooth', 'https://example.com', 'bluetooth?x', 'bluetooth&x', '..\bluetooth', ' bluetooth', 'Bluetooth', '', 'windowsupdate-action', ('b' * 300)) {
                $script:started.Clear()
                $label = "$bad".Substring(0, [Math]::Min(30, "$bad".Length))
                Assert-Equal (Open-SelfXCatalogSettings ([pscustomobject]@{ Id = 'X'; Settings = $bad })) $false "Settings: '$label' is not opened"
                Assert-Equal $script:started.Count 0 "Settings: '$label' starts nothing"
            }
            # Elevated window: the address goes to the desktop of the user, never to Start-Process, also when that fails.
            & {
                $script:unelevated = @(); $script:shellFails = $false
                function Open-SelfXUriUnelevated { param([string]$Uri) if ($script:shellFails) { throw [InvalidOperationException]::new('no shell') }; $script:unelevated += $Uri; return $true }
                $script:started.Clear()
                Assert-True (Open-SelfXCatalogSettings ([pscustomobject]@{ Id = 'D_Device_Bluetooth'; Settings = 'bluetooth' })) 'Settings (elevated): the page opens'
                Assert-Equal "$($script:unelevated -join ',')|$($script:started.Count)" 'ms-settings:bluetooth|0' 'Settings (elevated): only the desktop of the user opens the page'
                $script:shellFails = $true
                Assert-Equal "$(Open-SelfXCatalogSettings ([pscustomobject]@{ Id = 'D_Device_Bluetooth'; Settings = 'bluetooth' }))|$($script:started.Count)" 'False|0' 'Settings (elevated): without the desktop nothing starts'
            }
            $script:log.Clear()
            $script:startFails = $true
            Assert-Equal (Open-SelfXCatalogSettings ([pscustomobject]@{ Id = 'D_Device_Bluetooth'; Settings = 'bluetooth' })) $false 'Settings: a failed start gives false'
            Assert-True (($script:log -join ' ') -match 'Win32Exception' -and ($script:log -join ' ') -notmatch 'secret') "Settings: the failed start is logged with the type of the error only ($($script:log -join ' '))"
        }
        $settingsFn = & $fn 'Open-SelfXCatalogSettings'
        Assert-True ($settingsFn.IndexOf('Get-SelfXCatalogSettingsUri') -gt 0 -and $settingsFn.IndexOf('Get-SelfXCatalogSettingsUri') -lt $settingsFn.IndexOf('Start-Process') -and $settingsFn.Contains('Start-Process -FilePath $Uri -ErrorAction Stop')) 'Settings: the page is checked again just before the start, the start has no arguments'
        Assert-True ($settingsFn -notmatch 'Invoke-SelfXService|Start-SelfXSystemAction|ArgumentList|Invoke-Expression') 'Settings: no service, no arguments, no expression'

        # Get-SelfXFlowPlain: a group that is no plain name gives no texts (and is never looked up).
        $script:plainCalls = 0
        function Get-SelfXPlainText { param($Group, $Field) $script:plainCalls++; "text of $Group" }
        foreach ($bad in '', 'Fix Disk', "x']/*", '../x', ('a' * 61)) {
            Assert-Equal (Get-SelfXFlowPlain $bad).Count 0 "Invalid text group '$bad': no texts"
        }
        Assert-Equal $script:plainCalls 0 'Invalid text groups are not looked up'
        Assert-Equal (Get-SelfXFlowPlain 'Fix_Disk')['What'] 'text of Fix_Disk' 'Valid text group'

        # S3: the text of a report e-mail that was not prepared names no internals.
        $Report_Mail = ''
        $mailText = Get-SelfXReportMailText -Report ([pscustomobject]@{ Status = 'Failed'; Message = 'C:\Users\x\secret'; Path = '' })
        Assert-Equal $mailText 'Report_Mail_Failed_Text|' 'Report e-mail not prepared: a sentence of its own'
        # B-2-R: the message is logged without its path (ConvertTo-SelfXStatusMessage).
        Assert-True (@($script:log | Where-Object { $_ -like '*Report e-mail not prepared: <path>*' }).Count -eq 1 -and @($script:log | Where-Object { $_ -like '*secret*' }).Count -eq 0) 'Report e-mail not prepared: the message only in the log, without the path'
        # B43: the name of the file and the folder of the user (without a resolved folder: the fallback text), never the whole path.
        $Global:SelfX_ReportFolder = $null
        Assert-Equal (Get-SelfXReportMailText -Report ([pscustomobject]@{ Status = 'Manual'; Path = 'C:\Users\x\Downloads\SelfX Reports\R.zip' })) 'Report_Mail_Manual_Text|R.zip|Report_Folder_Fallback_Text||Report_Support_Fallback|' 'Report e-mail manual: file name, folder and address'
        $Global:SelfX_ReportFolder = [pscustomobject]@{ Path = 'C:\Users\x\Downloads\SelfX Reports'; Display = 'Downloads > SelfX Reports'; Fallback = $false }
        Assert-Equal (Get-SelfXReportMailText -Report ([pscustomobject]@{ Status = 'Manual'; Path = 'C:\Users\x\Downloads\SelfX Reports\R.zip' })) 'Report_Mail_Manual_Text|R.zip|Downloads > SelfX Reports|Report_Support_Fallback|' 'Report e-mail manual: Downloads > name, no profile path'
        $Global:SelfX_ReportFolder = $null
        $Global:SelfX_Flows = @{}

        # B33: Remove-SelfXUserSetting against a test key of this run below HKCU (never the key of SelfX), in a scope of its own.
        & {
            foreach ($name in 'Set-SelfXUserSetting', 'Remove-SelfXUserSetting') { . ([scriptblock]::Create((& $fn $name))) }
            $keepKey = Get-Variable -Name SelfX_UserKey -Scope Global -ValueOnly -ErrorAction SilentlyContinue
            $Global:SelfX_UserKey = 'HKCU:\Software\SelfX.Test.' + [guid]::NewGuid().ToString('N')
            try {
                $script:log.Clear()
                Remove-SelfXUserSetting 'ShowPage'
                Assert-Equal "$(Test-Path -LiteralPath $Global:SelfX_UserKey)/$($script:log.Count)" 'False/0' 'Remove a setting without the key of the user: no key is made, no log line'
                Set-SelfXUserSetting 'ShowPage' 'SendLogs'
                Set-SelfXUserSetting 'WindowProcessId' 4242
                Remove-SelfXUserSetting 'ShowPage'
                $left = Get-ItemProperty -LiteralPath $Global:SelfX_UserKey
                Assert-Equal "$([bool]$left.PSObject.Properties['ShowPage'])/$($left.WindowProcessId)" 'False/4242' 'Remove a setting: only the named value is removed'
                Remove-SelfXUserSetting 'ShowPage'
                Assert-Equal $script:log.Count 0 'Remove a setting that is not there: no error and no log line'
            }
            finally {
                if (Test-Path -LiteralPath $Global:SelfX_UserKey) { Remove-Item -LiteralPath $Global:SelfX_UserKey -Force }
                if ($null -ne $keepKey) { $Global:SelfX_UserKey = $keepKey } else { Remove-Variable -Name SelfX_UserKey -Scope Global -ErrorAction SilentlyContinue }
            }
        }

        # B33: the request of a second start is read once and removed (ShowPage never stays in HKCU).
        foreach ($name in 'Receive-SelfXPageRequest', 'Invoke-SelfXPageRequest') { . ([scriptblock]::Create((& $fn $name))) }
        $script:settings = @{ ShowPage = 'SendLogs' }
        $script:removed = New-Object System.Collections.Generic.List[string]
        function Get-SelfXUserSetting { param($Name, $Default) if ($script:settings.ContainsKey($Name)) { $script:settings[$Name] } else { $Default } }
        function Remove-SelfXUserSetting { param($Name) $script:removed.Add($Name); $script:settings.Remove($Name) }
        Assert-Equal (Receive-SelfXPageRequest) 'SendLogs' 'Request read'
        Assert-Equal "$($script:removed -join ',')/$($script:settings.ContainsKey('ShowPage'))" 'ShowPage/False' 'Request removed after reading'
        Assert-Equal (Receive-SelfXPageRequest) 'Activate' 'No request left: only bring the window to the front'
        Assert-Equal $script:removed.Count 1 'Nothing to remove when there is no request'

        # B33: "Send logs" of the status icon twice: the second request keeps the open confirmation (no closing and opening again).
        $script:calls = New-Object System.Collections.Generic.List[string]
        function Show-SelfXPage { param($Name) $script:calls.Add("Page:$Name") }
        function Run_Remediation { param($rowObj) $script:calls.Add("Run:$($rowObj.Id)") }
        function Set-SelfXFlowFocus { param($Key, $Target, $Announce) $script:calls.Add("Focus:$Key/$Target") }
        function Show-SelfXFlowRow { param($Key) $script:calls.Add("Row:$Key") }
        $Global:SysInfo_SendLogs_Action = [pscustomobject]@{ Id = 'D_Device_SendLogs'; Name = 'Logs' }
        $logsKey = Get-SelfXActionKey $Global:SysInfo_SendLogs_Action
        $Global:SelfX_ConfirmKey = ''
        Invoke-SelfXPageRequest 'SendLogs'
        Assert-Equal ($script:calls -join ',') 'Run:D_Device_SendLogs' 'First request: the confirmation opens (no detour over the system information)'
        $script:calls.Clear()
        $Global:SelfX_ConfirmKey = $logsKey
        $Global:SelfX_Flows = @{ $logsKey = [pscustomobject]@{ Key = $logsKey; State = (New-SelfXFlowState -Phase Confirm) } }
        Invoke-SelfXPageRequest 'SendLogs'
        Assert-Equal ($script:calls -join ',') "Focus:$logsKey/ConfirmText" 'Second request: the open confirmation stays and is shown again'
        $script:calls.Clear()
        $Global:SelfX_ConfirmKey = ''
        $Global:SelfX_Flows[$logsKey].State = New-SelfXFlowState -Phase Running
        Invoke-SelfXPageRequest 'SendLogs'
        Assert-Equal ($script:calls -join ',') "Row:$logsKey" 'Request while the logs are collected: the row is shown, nothing starts again'
        $script:calls.Clear()
        foreach ($case in @(@('Status', 'Page:Status'), @('Activate', ''), @('C:\x', ''))) {
            Invoke-SelfXPageRequest $case[0]
            Assert-Equal ($script:calls -join ',') $case[1] "Request '$($case[0])'"
            $script:calls.Clear()
        }
        $Global:SysInfo_SendLogs_Action = $null
        Invoke-SelfXPageRequest 'SendLogs'
        Assert-Equal ($script:calls -join ',') 'Page:SystemInfo' 'Without the action "Send logs": only the system information'
        $Global:SelfX_Flows = @{}
        $Global:SelfX_ConfirmKey = ''
    }

    # B44: texts of the inline confirmation of "Fix all problems" in all 24 files (singular and plural, no modal text).
    $fixAllKeys = 'Flow_FixAll_Intro_One', 'Flow_FixAll_Intro_Other', 'Flow_FixAll_Yes_One', 'Flow_FixAll_Yes_Other', 'Flow_FixAll_Blocked_Label', 'Flow_FixAll_After', 'Flow_FixAll_What_Company'
    $langFiles = @(Get-ChildItem (Join-Path $sources 'Languages') -Filter '*.xml')
    Assert-Equal $langFiles.Count 24 'Language files'
    foreach ($file in $langFiles) {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load($file.FullName)
        Assert-True ($null -eq $doc.SelectSingleNode('/SelfX_Language/UI/Health_FixAll_Confirm')) "$($file.Name): the text of the modal dialog is removed"
        foreach ($key in $fixAllKeys) {
            $node = $doc.SelectSingleNode("/SelfX_Language/UI/$key")
            Assert-True ($null -ne $node -and $node.InnerText.Trim()) "$($file.Name) has $key"
        }
        foreach ($key in 'Flow_FixAll_Intro_Other', 'Flow_FixAll_Yes_Other') {
            Assert-True ($doc.SelectSingleNode("/SelfX_Language/UI/$key").InnerText.Contains('{0}')) "$($file.Name): $key shows the number"
        }
        Assert-True ($doc.SelectSingleNode('/SelfX_Language/UI/Flow_FixAll_Yes_One').InnerText -ne $doc.SelectSingleNode('/SelfX_Language/UI/Flow_FixAll_Yes_Other').InnerText) "$($file.Name): singular and plural differ"
    }

    Write-Host "Test-GuidedRun: $script:assertions assertions passed." -ForegroundColor Green
    exit 0
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host $_.ScriptStackTrace
    exit 1
}
