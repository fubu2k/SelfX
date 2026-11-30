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
    gone, the new texts are in en.xml and de.xml, every Flow_* key used by the window exists.
    Run in PowerShell 7: pwsh -NoProfile -ExecutionPolicy Bypass -File .\Test-GuidedRun.ps1
.NOTES
    Name    : Test-GuidedRun.ps1
    Package : SelfX Service
    Context : Test (any user; not installed)
    Version : 3.1.0
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (guided run of a solution)
#>
$ErrorActionPreference = 'Stop'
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
        if ($case[2] -eq '=') { Assert-Equal "$($next.Focus)$($next.Announce)" '' "Step $($case[0]) + $($case[1]): unchanged, no focus and no announcement" }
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
    Assert-Equal $running.Announce 'Flow_Phase_Running' 'Running is announced'
    $done = Step-SelfXFlow -State $running -Trigger Answer -Result $ok
    Assert-Equal "$($done.Phase)/$($done.Kind)/$($done.Focus)/$($done.Announce)" 'Result/Success/Result/Flow_Result_Success' 'Without a status check the result follows at once'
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
        @('Success', 0, 'AppRetry', 'Success', $false, $false, $false, $false, $false, 'Health_Apps_One_Started'),
        @('Success', 0, 'Restart', 'Success', $false, $false, $false, $false, $false, 'Health_Restart_Started'),
        @('Success', 0, 'MailReport', 'Success', $false, $false, $false, $false, $false, 'Report_Mail_Opened_Text')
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

    # --- Run ID --------------------------------------------------------------------------------------------------------------------
    Assert-Equal (Get-SelfXFlowRunIdText 'K7M2Q9XP') 'K7M2Q9XP' 'Run ID of protocol 1.3.0'
    foreach ($bad in '', $null, 'k7m2q9xp', 'K7M2Q9X', 'K7M2Q9XPA', 'K7M2Q9X0', 'K7M2Q9XI', 'K7M2 Q9X', 'C:\Pfad') {
        Assert-Equal (Get-SelfXFlowRunIdText $bad) '' "Invalid run ID '$bad' is not shown"
    }

    # --- Static checks of the window -----------------------------------------------------------------------------------------------
    $guiPath = Join-Path $sources 'Self_X.ps1'
    $gui = [System.Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$null, [ref]$null)
    $guiText = [IO.File]::ReadAllText($guiPath)
    $fn = { param($name) $n = $gui.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $name }, $true); if (-not $n) { throw "Function $name not found" }; $n.Extent.Text }
    Assert-True ($guiText.Contains('. "$Current_Folder\SelfXFlow.ps1"')) 'The window loads SelfXFlow.ps1'
    Assert-True (-not ((& $fn 'Run_Remediation') -match 'Show-SelfXDialog')) 'Start of a solution: no modal dialog'
    Assert-True ((& $fn 'Run_Remediation').Contains('Open-SelfXFlow')) 'Start of a solution opens the confirmation in the row'
    Assert-True (-not ((& $fn 'Open-SelfXRepairFlow') -match 'Show-SelfXDialog')) 'Repair: no modal dialog'
    Assert-True ($guiText -notmatch '(?i)\bCANCEL\b[^\r\n]*Invoke-SelfXService|Cancellable') 'No CANCEL request and no Cancellable'
    Assert-True ($guiText -notmatch 'Name="(FlowStop|FlowCancelRun|StopButton)"') 'No stop button'
    Assert-True ((& $fn 'Start-SelfXSystemAction').Contains("SetVariable('SelfXRunScript', `$Script)") -and (& $fn 'Start-SelfXSystemAction').Contains('Invoke-SelfXSystemAction -Script $SelfXRunScript')) 'The name of a System script goes into the runspace as a variable'
    Assert-True (-not (& $fn 'Start-SelfXSystemAction').Contains("-replace `"'`"")) 'The script name is not quoted into the command text'
    Assert-True ($guiText -notmatch 'StepText[123]|Step[123]_Text') 'The step tiles are removed'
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

    # Texts: every Flow_* key of the window exists in en.xml and de.xml; the removed step texts are gone in all 24 files.
    $keys = @([regex]::Matches(([IO.File]::ReadAllText($guiPath) + [IO.File]::ReadAllText((Join-Path $sources 'SelfXFlow.ps1'))), "'(Flow_[A-Za-z_]+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    $keys += @($Script:SelfXFlowKinds | Where-Object { $_ -notin 'Success', 'Failed' } | ForEach-Object { "Flow_Result_$_" })
    $keys += @('Flow_Phase_Confirmed', 'Flow_Phase_Running', 'Flow_Phase_Checking', 'Flow_Phase_Result', 'Flow_Elapsed_Second', 'Flow_Elapsed_Seconds', 'Flow_Elapsed_Minute', 'Flow_Elapsed_Minutes')
    foreach ($group in 'Local', 'Internet', 'Microsoft', 'Company') { $keys += "Flow_Chain_$group", "Flow_Chain_$($group)_Text" }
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

    Write-Host "Test-GuidedRun: $script:assertions assertions passed." -ForegroundColor Green
    exit 0
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host $_.ScriptStackTrace
    exit 1
}
