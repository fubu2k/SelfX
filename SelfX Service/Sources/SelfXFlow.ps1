<#
.SYNOPSIS
    Guided run of a solution in the window: confirmation in the row, honest phases, result with the next step.

.DESCRIPTION
    Dot-sourced by Self_X.ps1 (user context). Pure functions only: nothing is read from or changed on the device, nothing is
    sent to the service, no window is touched. The window keeps one state per row and asks these functions what comes next;
    the tests (Test-GuidedRun.ps1) check them with tables.

    Step-SelfXFlow             state and event in, new state out (Idle, Confirm, Running, Checking, Result), with the element
                               that gets the keyboard focus. An event that does not fit the state changes nothing.
    Get-SelfXFlowResult        answer of the service (or exit code of a user action) in, kind of the result out: Success,
                               Partial, Failed, Timeout, Busy, NotPossible, NotNeeded, Attention or Opened, with the text key, the next
                               steps and whether nothing was changed. Busy, OtherSessions, "not needed" and a start that the
                               window could not make (NotStarted) changed nothing - unless the part of the user of "Free up
                               space" ran already: then the result is Partial.
    Get-SelfXFlowPhases        the four phases (confirmed, running, checking the result, result) of a state: done, active, open
                               or hidden. There is no percentage and no step that the window does not really know.
    Format-SelfXFlowElapsed    time since the start as seconds or minutes (text key and number).
    Get-SelfXRunBar            the line above every page: "Running: {0}" or "Done: {0}" (with the kind of the result) while the
                               row of that solution is not visible and its result was not seen.
    Get-SelfXConfirmModel      texts of the confirmation of one solution, only from the language file (plain texts) or the
                               catalogue; never from a request.
    Get-SelfXFixAllConfirm     which repairs "Fix all problems" runs and the texts of its inline confirmation (list, consequences only where a
                               repair has them, blocked repairs with their reason, one or several).
    Get-SelfXFreeSpaceView     free space before and now of "Free up space" as two bars with numbers.
    Get-SelfXConnectionChain   the connection check of the system information as a chain Local, Internet, Microsoft, Company
                               with the verdict.
    Get-SelfXFlowRunIdText     the run ID of the service for the error text, only when it has the format of protocol 1.3.0.
    Get-SelfXUserActionStatus  status of a finished user action from its exit code: 0 = Success; 3 = NotNeeded, but only when the
                               text group of the action has a NotNeeded text; everything else = Failed.
    Get-SelfXFreedBytes        the freed space of "Your device is running slow" from the output of its script (one strict line).
    Format-SelfXFreedSize      that size as text with unit (GB or MB), or an empty text when it is below 1 MB or not valid.
    Get-SelfXRevealOffset      offset of a scroll area that shows an open confirmation whole (with the head of its row when it fits).
    Get-SelfXFlowFocusStep     focus of a row that is not drawn yet: set, try again after the next render, give up (log line), or
                               skip an element that need not be there.
    Get-SelfXFollowUp          "Did that help?" after a solution of the list: which part of the question a result shows.
    Get-SelfXNextSolution      the next solution after a "No", from a fixed list of the code (text groups), else nothing.
    Add-SelfXAttempt, Set-SelfXAttemptAnswer, Get-SelfXAttemptLines
                               what the user tried in this window (memory only), the answer and the lines for the ticket.
    Get-SelfXPageRequestAction request of a second start (shortcut, status icon) as a decision; an open confirmation stays open.

    There is no way to stop a running system action: the service has no request for it, and the window never shows one.
    The service stays the only check of what may run; these functions only decide what the window shows.

.NOTES
    Name    : SelfXFlow.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1; also loaded by Test-GuidedRun.ps1)
    Version : 3.2.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-30  fubu2k               Initial version (guided run of a solution).
    3.1.0    2026-11-30  fubu2k               Review 26c-3: status NotStarted; Partial after the part of the user of "Free up space";
                                              result of the report e-mail from its status; kind of the result in the line above the
                                              pages, first flow whose row is not in view; run ID with \A and \z; no Announce field.
    3.1.1    2026-12-01  fubu2k               Get-SelfXUserActionStatus: exit code 3 of a user action is NotNeeded when its text group
                                              has a NotNeeded text (for example Citrix Workspace not installed), not a failure.
    3.1.1    2026-12-02  fubu2k               B33: Get-SelfXRevealOffset (whole confirmation in view), Get-SelfXFlowFocusStep (row not drawn
                                              yet), Get-SelfXPageRequestAction (second request keeps the open confirmation).
    3.1.1    2026-12-02  fubu2k               B42: Get-SelfXFlowResult: exit code 3 of a System action with a NotNeeded text is NotNeeded (IME restart without the service).
    3.1.1    2026-12-02  fubu2k               B33, review: Get-SelfXFlowFocusStep gives Skip for an element that need not be there (no
                                              retry and no log line for a card without its repair button).
    3.1.1    2026-12-02  fubu2k               B41: comment of Get-SelfXFlowFocusStep names Update-SelfXActionRows (no Items.Refresh)
    3.1.1    2026-12-02  fubu2k               B45: Get-SelfXFreedBytes and Format-SelfXFreedSize (freed space in the result of "Your device is running slow").
    3.1.1    2026-12-03  fubu2k               B44: Get-SelfXFixAllConfirm (list and texts of the inline confirmation of "Fix all problems")
    3.1.2    2026-12-03  fubu2k               B43: Get-SelfXFlowResult shows the run ID in the result of "Send logs" for every outcome of the e-mail
    3.1.3    2026-12-07  fubu2k               F5: Get-SelfXConnectionChain: optional fifth stage Drives (file servers of the network drives)
    3.1.4    2026-12-08  fubu2k               F9: special repair PrinterQueue (print service switched off or missing = not possible, other spool folder = partly,
                                              service not running or time limit = own text);
                                              Get-SelfXFixAllConfirm: the print queue is never part of "Fix all problems" (PrinterQueueScript)
    3.1.5    2026-12-09  fubu2k               Settings pages: status Opened and kind Opened (a page of the Settings app is open): nothing changed, no status check,
                                              no next step, never "solved"; its text key Plain:Opened (the text of the group or none, no fallback)
    3.1.6    2026-12-10  fubu2k               F12: special action KeyboardLayout (user action "The keyboard types wrong characters"): exit code 10 = set by the IT,
                                              11 = no layout that can be set, both not possible and nothing changed (own texts);
                                              Get-SelfXKeyboardLanguageName (name of the display language in the language of the window); Get-SelfXKeyboardSessionTextKey (success that the session did not take at once)
    3.2.0    2026-12-28  fubu2k               "Did that help?" after a solution: Get-SelfXFollowUp, Get-SelfXNextSolution, Add-SelfXAttempt, Set-SelfXAttemptAnswer,
                                              Get-SelfXAttemptLines
    3.2.1    2026-12-28  fubu2k               Special action SignInRepair (user action "keep asking you to sign in"): exit code 10 = lock and unlock the PC
                                              first, nothing changed (own text), 11 = package repaired without a fresh token (Partial, with ticket)
#>

# Phases and kinds are fixed lists of the code; a value from outside is never used as a text key.
$Script:SelfXFlowPhases = @('Idle', 'Confirm', 'Running', 'Checking', 'Result')
$Script:SelfXFlowKinds = @('Success', 'Partial', 'Failed', 'Timeout', 'Busy', 'NotPossible', 'NotNeeded', 'Attention', 'Opened')
# Run ID of the service (protocol 1.3.0): the same alphabet as $Script:SelfXRunIdPattern of SelfXServiceClient.ps1.
# \A and \z: '$' would also take a run ID with a line feed at its end.
$Script:SelfXFlowRunIdPattern = '\A[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}\z'
# Exit code of a user action for "nothing to do here, I changed nothing" (for example the app is not installed).
$Script:SelfXUserNotNeededExitCode = 3

# New state of a flow. The state is a plain object: Phase, Checks (a status check follows the run), Kind, NoChange (the result
# changed nothing) and Viewed (the result was seen). Focus names the element of the row that gets the keyboard focus (ConfirmText,
# Start, Phases, Result or ''). What screen readers hear is decided by the window (Set-SelfXFlowFocus): the element of the row.
function New-SelfXFlowState {
	param(
		[ValidateSet('Idle', 'Confirm', 'Running', 'Checking', 'Result')][string]$Phase = 'Idle',
		[bool]$Checks = $false,
		[string]$Kind = '',
		[bool]$NoChange = $false,
		[bool]$Viewed = $false,
		[string]$Focus = ''
	)
	[pscustomobject]@{ Phase = $Phase; Checks = $Checks; Kind = $Kind; NoChange = $NoChange; Viewed = $Viewed; Focus = $Focus }
}

# One step of a flow.
#   Open      Idle or Result -> Confirm (focus on the text of the confirmation). Also "Try again": a new run always needs a new "Yes".
#   Cancel    Confirm -> Idle, focus back on the start button (Escape or "Cancel").
#   Lose      Confirm -> Idle without focus (typing in the search, a chip, "Show more solutions", another page).
#   Confirm   Confirm -> Running (phase 1 done, phase 2 active).
#   Answer    Running -> Result, or Checking when a status check follows and the run changed something. Needs -Result
#             (Get-SelfXFlowResult). A result that changed nothing (Busy, OtherSessions, not needed) has no phases.
#   Checked   Checking -> Result (the status check after the repair has ended).
#   Viewed    Result: the result was seen (the row was visible); the line above the pages goes away.
#   Dismiss   Result -> Idle ("Close"), focus back on the start button.
# Any other pair of state and trigger returns the state unchanged (Focus empty).
function Step-SelfXFlow {
	param(
		$State,
		[ValidateSet('Open', 'Cancel', 'Lose', 'Confirm', 'Answer', 'Checked', 'Viewed', 'Dismiss')][string]$Trigger,
		[bool]$Checks = $false,
		$Result = $null
	)
	if ($null -eq $State -or "$($State.Phase)" -cnotin $Script:SelfXFlowPhases) { $State = New-SelfXFlowState }
	$phase = "$($State.Phase)"
	$same = New-SelfXFlowState -Phase $phase -Checks ([bool]$State.Checks) -Kind "$($State.Kind)" -NoChange ([bool]$State.NoChange) -Viewed ([bool]$State.Viewed)
	switch ($Trigger) {
		'Open' {
			if ($phase -cin @('Idle', 'Result')) { return (New-SelfXFlowState -Phase 'Confirm' -Checks $Checks -Focus 'ConfirmText') }
		}
		'Cancel' {
			if ($phase -ceq 'Confirm') { return (New-SelfXFlowState -Phase 'Idle' -Focus 'Start') }
		}
		'Lose' {
			if ($phase -ceq 'Confirm') { return (New-SelfXFlowState -Phase 'Idle') }
		}
		'Confirm' {
			if ($phase -ceq 'Confirm') { return (New-SelfXFlowState -Phase 'Running' -Checks ([bool]$State.Checks) -Focus 'Phases') }
		}
		'Answer' {
			if ($phase -ceq 'Running' -and $null -ne $Result -and "$($Result.Kind)" -cin $Script:SelfXFlowKinds) {
				$noChange = [bool]$Result.NoChange
				if ([bool]$State.Checks -and -not $noChange -and -not [bool]$Result.SkipCheck) {
					return (New-SelfXFlowState -Phase 'Checking' -Checks $true -Kind "$($Result.Kind)")
				}
				return (New-SelfXFlowState -Phase 'Result' -Checks ([bool]$State.Checks) -Kind "$($Result.Kind)" -NoChange $noChange -Focus 'Result')
			}
		}
		'Checked' {
			if ($phase -ceq 'Checking') { return (New-SelfXFlowState -Phase 'Result' -Checks $true -Kind "$($State.Kind)" -Focus 'Result') }
		}
		'Viewed' {
			if ($phase -ceq 'Result') { return (New-SelfXFlowState -Phase 'Result' -Checks ([bool]$State.Checks) -Kind "$($State.Kind)" -NoChange ([bool]$State.NoChange) -Viewed $true) }
		}
		'Dismiss' {
			if ($phase -ceq 'Result') { return (New-SelfXFlowState -Phase 'Idle' -Focus 'Start') }
		}
	}
	return $same
}

# Result of a run.
#   Status    Success, Failed, Timeout, Busy, OtherSessions, TerminalServer, NotNeeded, AppGone, Unavailable or Error (the status of
#             ConvertFrom-SelfXActionResponse; a user action gives Success or Failed from its exit code), or NotStarted: the window
#             could not start the action (script not found, process or runspace not created, link or page not opened) - nothing ran.
#             Opened: a page of the Settings app was opened (Context Settings); the user does the rest there. Anything else is Error.
#   Special   the repair that has its own words: FreeSpace, SearchIndex, Scan, AppRetry, Apps, Restart, MailReport, PrinterQueue, KeyboardLayout or ''.
#   PlainNotNeeded  the text group has a NotNeeded text (the result uses it instead of Service_NotNeeded_Text).
#   UserPartRan     "Free up space": its part of the user has run (it deleted files). Every status but Success is Partial then: never
#             "I changed nothing". The window shows the free space before and now.
#   Report    MailReport: the status of Send-SelfXSupportReport (Outlook, OutlookCommandLine, Manual; anything else = the e-mail was
#             not prepared). Only read for MailReport with Status Success.
# Returns Kind, NoChange (nothing was changed: "I changed nothing."), SkipCheck (no status check after it), TextKey (a UI key;
# 'Plain:Success', 'Plain:Failure' and 'Plain:NotNeeded' mean the text of the group when it has one, else Action_Success_Text,
# Action_Failed_Text or Service_NotNeeded_Text; 'Plain:Opened' means the text Success of the group, else no text, never
# Action_Success_Text and never the freed space), Ticket, Copilot, Retry (next steps), ShowRunId (a failure, a timeout and every result of
# MailReport) and ShowExitCode (only for a failure
# or a timeout). The window fills the placeholders of the text (name of the solution, drive, app).
function Get-SelfXFlowResult {
	param(
		[string]$Status,
		$ExitCode = $null,
		[ValidateSet('', 'FreeSpace', 'SearchIndex', 'Scan', 'AppRetry', 'Apps', 'Restart', 'MailReport', 'PrinterQueue', 'KeyboardLayout', 'SignInRepair')][string]$Special = '',
		[bool]$PlainNotNeeded = $false,
		[bool]$UserPartRan = $false,
		[string]$Report = ''
	)
	$known = @('Success', 'Failed', 'Timeout', 'Busy', 'OtherSessions', 'TerminalServer', 'NotNeeded', 'AppGone', 'Unavailable', 'Error', 'NotStarted', 'Opened')
	if ($Status -cnotin $known) { $Status = 'Error' }
	$result = [pscustomobject]@{
		Kind = 'Failed'; NoChange = $false; SkipCheck = $false; TextKey = 'Plain:Failure'
		Ticket = $true; Copilot = $true; Retry = $true; ShowRunId = $true; ShowExitCode = $false
	}
	$code = $null
	if ($null -ne $ExitCode -and "$ExitCode" -match '^-?\d{1,10}$') { $code = [long]"$ExitCode" }
	switch ($Status) {
		'Success' {
			$result.Kind = 'Success'; $result.Ticket = $false; $result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false
			$result.TextKey = 'Plain:Success'
			switch ($Special) {
				'FreeSpace'   { $result.TextKey = 'Health_FreeSpace_Done' }
				'SearchIndex' { $result.TextKey = 'Health_SearchIndex_Done' }
				'Scan'        { $result.TextKey = 'Defender_Scan_Clean_Text' }
				'AppRetry'    { $result.TextKey = 'Health_Apps_One_Started' }
				'Apps'        { $result.TextKey = 'Health_Apps_Started' }
				# Windows restarts in about 30 seconds: no status check any more.
				'Restart'     { $result.TextKey = 'Health_Restart_Started'; $result.SkipCheck = $true }
				'MailReport' {
					# The report was collected; what counts for the user is whether the e-mail could be prepared. The run ID is shown for
					# every outcome: the support finds the report of this run with it (B43).
					$result.ShowRunId = $true
					switch -CaseSensitive ($Report) {
						'Outlook'            { $result.TextKey = 'Report_Mail_Opened_Text' }
						'OutlookCommandLine' { $result.TextKey = 'Report_Mail_Recipient_Text' }
						'Manual' {
							# The user attaches the saved file: only "Close".
							$result.Kind = 'Attention'; $result.TextKey = 'Report_Mail_Manual_Text'
						}
						default {
							$result.Kind = 'Failed'; $result.TextKey = 'Report_Mail_Failed_Text'; $result.Ticket = $true; $result.Retry = $true
						}
					}
				}
			}
		}
		'Failed' {
			$result.ShowExitCode = ($null -ne $code)
			if ($Special -ceq 'FreeSpace') {
				# The SYSTEM part of "Free up space" did not end with 0, but the part of the user freed space.
				$result.Kind = 'Partial'; $result.TextKey = 'Health_FreeSpace_Partial'; $result.Ticket = $false; $result.Copilot = $false
				$result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'SearchIndex' -and $null -ne $code -and $code -in @(12, 13, 14, 15, 16, 21)) {
				# The rebuild of the Windows search changed nothing because a requirement was not met (SelfX_Search_ResetIndex.ps1).
				$keys = @{ 12 = 'Health_FixBlocked_OnBattery'; 13 = 'Health_SearchIndex_Cooldown'; 14 = 'Health_SearchIndex_NotNeeded'; 15 = 'Health_FixBlocked_IndexBusy'; 16 = 'Health_FixBlocked_LowDisk'; 21 = 'Health_FixBlocked_Unavailable' }
				$result.Kind = $(if ($code -eq 14) { 'NotNeeded' } else { 'NotPossible' })
				$result.NoChange = $true; $result.TextKey = $keys[[int]$code]; $result.Ticket = $false; $result.Copilot = $false
				$result.ShowRunId = $false; $result.ShowExitCode = $false; $result.Retry = ($code -ne 14)
			}
			elseif ($Special -ceq 'SearchIndex' -and $code -eq 22) {
				$result.TextKey = 'Health_SearchIndex_RestartFailed'; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'Scan' -and $code -eq 2) {
				# The quick scan ran and Defender found threats: the details are in Windows Security.
				$result.Kind = 'Attention'; $result.TextKey = 'Defender_Scan_Threats_Text'; $result.Copilot = $false; $result.Retry = $false
				$result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'AppRetry' -and $code -eq 4) {
				$result.Kind = 'NotNeeded'; $result.NoChange = $true; $result.TextKey = 'Health_Apps_Gone'; $result.Ticket = $false
				$result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'PrinterQueue' -and $null -ne $code -and $code -in @(10, 11)) {
				# The print service is disabled (10) or missing (11), nothing was changed (SelfX_Printer_ClearQueue.ps1). Not "not needed": the
				# user still cannot print, and only the support can help. Another try gives the same result.
				$result.Kind = 'NotPossible'; $result.NoChange = $true; $result.TextKey = 'Printer_Queue_Off'; $result.Copilot = $false
				$result.Retry = $false; $result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'PrinterQueue' -and $code -eq 12) {
				# Another spool folder: the service was restarted, the waiting jobs are still there.
				$result.Kind = 'Partial'; $result.TextKey = 'Printer_Queue_Restarted'; $result.Copilot = $false; $result.Retry = $false
				$result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'PrinterQueue' -and $code -eq 22) {
				# The jobs may be gone, but the print service does not run: the text must say that, not "could not clear the queue".
				$result.TextKey = 'Printer_Queue_NotRunning'; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'KeyboardLayout' -and $null -ne $code -and $code -in @(10, 11)) {
				# The keyboard of the user was not changed (SelfX_Keyboard_ResetLayout.ps1): the IT set the language settings (10), or there is no
				# display language or no layout that can be set (11). Another try gives the same result; help comes from the support.
				$result.Kind = 'NotPossible'; $result.NoChange = $true
				$result.TextKey = $(if ($code -eq 10) { 'Keyboard_Layout_Managed' } else { 'Keyboard_Layout_Unknown' })
				$result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'SignInRepair' -and $code -eq 10) {
				# The sign-in token of Windows is old or missing (SelfX_Account_RepairSignIn.ps1): the user locks and unlocks the PC first. Nothing
				# was changed. No "try again" here: the user locks the PC first and starts the solution again only when that does not help.
				$result.Kind = 'Attention'; $result.NoChange = $true; $result.TextKey = 'SignIn_Lock_Text'; $result.Ticket = $false
				$result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif ($Special -ceq 'SignInRepair' -and $code -eq 11) {
				# The sign-in package is registered again, but Windows had no fresh token: never "solved"; the ticket stays one click away.
				$result.Kind = 'Partial'; $result.TextKey = 'Plain:Success'; $result.Copilot = $false; $result.Retry = $false
				$result.ShowRunId = $false; $result.ShowExitCode = $false
			}
			elseif (-not $Special -and $PlainNotNeeded -and $code -eq $Script:SelfXUserNotNeededExitCode) {
				# A System action whose script says "nothing to do" (exit code 3, for example the IME restart without the service) and whose
				# text group says why: not a failure. Without the text, or with a special repair, a 3 stays a failure.
				$result.Kind = 'NotNeeded'; $result.NoChange = $true; $result.TextKey = 'Plain:NotNeeded'; $result.Ticket = $false
				$result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false; $result.ShowExitCode = $false
			}
		}
		'Timeout' {
			$result.Kind = 'Timeout'; $result.TextKey = 'Action_Timeout_Text'; $result.Copilot = $false; $result.Retry = $false
			if ($Special -ceq 'PrinterQueue') {
				# The script was ended and may have stopped the print service before: the text must say what helps, and another run starts it.
				$result.TextKey = 'Printer_Queue_NotRunning'; $result.Retry = $true
			}
		}
		'Busy' {
			$result.Kind = 'Busy'; $result.NoChange = $true; $result.TextKey = 'Service_Busy_Text'; $result.Ticket = $false; $result.Copilot = $false
			$result.ShowRunId = $false
		}
		'OtherSessions' {
			$result.Kind = 'NotPossible'; $result.NoChange = $true; $result.TextKey = 'Service_OtherSessions_Text'; $result.Copilot = $false
			$result.ShowRunId = $false
		}
		'TerminalServer' {
			$result.Kind = 'NotPossible'; $result.NoChange = $true; $result.TextKey = 'Service_TerminalServer_Text'; $result.Copilot = $false
			$result.Retry = $false; $result.ShowRunId = $false
		}
		'NotNeeded' {
			$result.Kind = 'NotNeeded'; $result.NoChange = $true; $result.TextKey = $(if ($PlainNotNeeded) { 'Plain:NotNeeded' } else { 'Service_NotNeeded_Text' })
			$result.Ticket = $false; $result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false
		}
		'AppGone' {
			$result.Kind = 'NotNeeded'; $result.NoChange = $true; $result.TextKey = 'Health_Apps_Gone'; $result.Ticket = $false; $result.Copilot = $false
			$result.Retry = $false; $result.ShowRunId = $false
		}
		'Unavailable' {
			# The window did not reach the service: the request was not taken, so nothing ran.
			$result.Kind = 'NotPossible'; $result.NoChange = $true; $result.TextKey = 'Service_Unavailable_Text'; $result.Copilot = $false
			$result.ShowRunId = $false
		}
		'Error' {
			# The service refused the request or the answer was not valid: a fixed text, never the text of the answer.
			$result.TextKey = 'Plain:Failure'
		}
		'NotStarted' {
			# The window could not start the action: nothing ran, there is no run ID and no exit code.
			$result.NoChange = $true; $result.SkipCheck = $true; $result.Copilot = $false; $result.ShowRunId = $false
		}
		'Opened' {
			# A page of the Settings app is open (Context Settings). SelfX changed nothing and cannot know whether the problem is solved:
			# the kind is never Success, there is no status check and no next step; the text says what to do on the page.
			$result.Kind = 'Opened'; $result.NoChange = $true; $result.SkipCheck = $true; $result.TextKey = 'Plain:Opened'
			$result.Ticket = $false; $result.Copilot = $false; $result.Retry = $false; $result.ShowRunId = $false
		}
	}
	if ($Special -ceq 'FreeSpace' -and $UserPartRan -and $Status -cne 'Success') {
		# The part of the user of "Free up space" deleted files already; only the SYSTEM part did not run or did not end well. The disk is
		# checked again after an answer of the service; NotStarted and Busy may come from the window itself, where no check follows.
		$result.Kind = 'Partial'; $result.NoChange = $false; $result.TextKey = 'Health_FreeSpace_Partial'; $result.Copilot = $false
		$result.SkipCheck = ($Status -cin @('NotStarted', 'Busy'))
		$result.Retry = $true; $result.Ticket = ($Status -cin @('Failed', 'Timeout', 'Error'))
		$result.ShowRunId = ($Status -cin @('Timeout', 'Error')); $result.ShowExitCode = $false
	}
	return $result
}

# The four phases of a state: Confirmed, Running, Checking (only when a status check follows), Result. Each has a mark: Done, Active,
# Open or Hidden. Idle and Confirm show no phases; a result that changed nothing shows none either.
function Get-SelfXFlowPhases {
	param($State)
	$phase = "$($State.Phase)"
	$checks = [bool]$State.Checks
	$marks = [ordered]@{ Confirmed = 'Hidden'; Running = 'Hidden'; Checking = 'Hidden'; Result = 'Hidden' }
	switch ($phase) {
		'Running'  { $marks.Confirmed = 'Done'; $marks.Running = 'Active'; $marks.Checking = $(if ($checks) { 'Open' } else { 'Hidden' }); $marks.Result = 'Open' }
		'Checking' { $marks.Confirmed = 'Done'; $marks.Running = 'Done'; $marks.Checking = 'Active'; $marks.Result = 'Open' }
		'Result' {
			if (-not [bool]$State.NoChange) {
				$marks.Confirmed = 'Done'; $marks.Running = 'Done'; $marks.Checking = $(if ($checks) { 'Done' } else { 'Hidden' }); $marks.Result = 'Done'
			}
		}
	}
	return @(foreach ($name in $marks.Keys) { [pscustomobject]@{ Id = $name; Mark = $marks[$name]; TextKey = "Flow_Phase_$name" } })
}

# Time since the start: up to 59 seconds in seconds, then in whole minutes. A negative or invalid time counts as 0.
function Format-SelfXFlowElapsed {
	param([double]$Seconds)
	if (-not ($Seconds -ge 0) -or [double]::IsInfinity($Seconds)) { $Seconds = 0 }
	$whole = [long][Math]::Floor($Seconds)
	if ($whole -lt 60) { return [pscustomobject]@{ Key = $(if ($whole -eq 1) { 'Flow_Elapsed_Second' } else { 'Flow_Elapsed_Seconds' }); Value = $whole } }
	$minutes = [long][Math]::Floor($whole / 60)
	return [pscustomobject]@{ Key = $(if ($minutes -eq 1) { 'Flow_Elapsed_Minute' } else { 'Flow_Elapsed_Minutes' }); Value = $minutes }
}

# The line above every page. Flows: Key, Name, Phase, Viewed, RowVisible (the row is on the page that is shown and in view), Kind (of
# the result). The first running flow (Running or Checking) whose row is not in view comes first; else the first result that was not
# seen and whose row is not in view. Kind: the kind of that result ('' while it runs; an unknown kind counts as ''), for the symbol and
# the color of "Done: {0}".
function Get-SelfXRunBar {
	param([object[]]$Flows)
	$flows = @($Flows | Where-Object { $null -ne $_ -and -not [bool]$_.RowVisible })
	$running = @($flows | Where-Object { "$($_.Phase)" -cin @('Running', 'Checking') } | Select-Object -First 1)
	$candidate = $null
	$textKey = ''
	if ($running.Count) { $candidate = $running[0]; $textKey = 'Flow_RunBar_Running' }
	else {
		$done = @($flows | Where-Object { "$($_.Phase)" -ceq 'Result' -and -not [bool]$_.Viewed } | Select-Object -First 1)
		if ($done.Count) { $candidate = $done[0]; $textKey = 'Flow_RunBar_Done' }
	}
	if ($null -eq $candidate) { return [pscustomobject]@{ Visible = $false; TextKey = ''; Name = ''; Key = ''; Kind = '' } }
	$kind = $(if ($textKey -ceq 'Flow_RunBar_Done' -and "$($candidate.Kind)" -cin $Script:SelfXFlowKinds) { "$($candidate.Kind)" } else { '' })
	return [pscustomobject]@{ Visible = $true; TextKey = $textKey; Name = "$($candidate.Name)"; Key = "$($candidate.Key)"; Kind = $kind }
}

# Texts of the confirmation. Plain: hashtable with What, Keeps, Loses (empty = nothing can be lost; $null = no text), Duration and Yes
# of the text group; Fallback: the text of the catalogue (Alerte_MSG or the confirmation of a repair) when the group has no What.
# System: the action runs as SYSTEM through the service (shield line: it runs to the end and cannot be stopped). Disturb: the hint of
# SelfXDisturb.ps1, a line of its own. YesDefault: the button text when the group has no Yes.
function Get-SelfXConfirmModel {
	param(
		[hashtable]$Plain = @{},
		[string]$Fallback = '',
		[bool]$System = $false,
		[string]$Disturb = '',
		[string]$YesDefault = ''
	)
	if ($null -eq $Plain) { $Plain = @{} }
	$what = "$($Plain['What'])".Trim()
	$model = [pscustomobject]@{
		What = $what; Keeps = "$($Plain['Keeps'])".Trim(); Loses = ''; LosesNothing = $false; Duration = "$($Plain['Duration'])".Trim()
		Yes = "$($Plain['Yes'])".Trim(); System = $System; Warning = "$Disturb".Trim(); HasPlain = [bool]$what
	}
	if ($Plain.ContainsKey('Loses') -and $null -ne $Plain['Loses']) {
		$model.Loses = "$($Plain['Loses'])".Trim()
		$model.LosesNothing = -not [bool]$model.Loses
	}
	if (-not $model.HasPlain) {
		# Without a text group only the text of the catalogue: no Keeps, Loses or Duration that the group does not give.
		$model.What = "$Fallback".Trim(); $model.Keeps = ''; $model.Loses = ''; $model.LosesNothing = $false; $model.Duration = ''
	}
	if (-not $model.Yes) { $model.Yes = "$YesDefault".Trim() }
	return $model
}

# "Fix all problems" (device status): which repairs run and what the inline confirmation says, from the cards of the device status.
#   Cards              the cards of the device status (Property, HealthId, HealthName, Status, Remediation, UserRemediation, SettingsPage,
#                      HasFix, FixBlocked, FixBlockedText).
#   Plain              texts of the repairs by card key ("H:<HealthId>|<HealthName>"): What (what the repair does) and Loses (what can be
#                      lost; '' = nothing), only from the language file. A card without an entry gets no claim about what it does.
#   RestartScript, SearchIndexScript, PrinterQueueScript   repairs with their own button and confirmation: never part of it.
# A card that is part of it: it has a repair that runs through the service, no page of the Settings app, no part of the user, a status
# Error or Pending, not the restart and not the rebuild of the Windows search, not blocked; one repair per script (several rows can share
# one). A repair that is blocked right now stays out and is named with its reason (Blocked). A settings row is not named.
# Returns Open (there is something to confirm), Count, Cards (what runs, in the order of the cards), Repairs (Name, What), Consequences
# (Name, Text; only repairs that have a consequence: no general warning), Blocked (Name, Reason), and the text keys IntroKey and YesKey
# for one or several ("Yes, 3 problems: fix them"). The names are one line each.
function Get-SelfXFixAllConfirm {
	param(
		[object[]]$Cards = @(),
		[hashtable]$Plain = @{},
		[string]$RestartScript = '',
		[string]$SearchIndexScript = '',
		[string]$PrinterQueueScript = ''
	)
	if ($null -eq $Plain) { $Plain = @{} }
	$oneLine = { param($text, $max = 120) $t = ("$text" -replace '[\x00-\x1f\x7f\u0085\u2028\u2029]+', ' ').Trim(); if ($t.Length -gt $max) { $t = $t.Substring(0, $max).TrimEnd() }; $t }
	$eligible = @($Cards | Where-Object {
			$null -ne $_ -and $_.HasFix -and -not $_.SettingsPage -and $_.Status -in @('Error', 'Pending') -and
			$_.Remediation -ne $RestartScript -and -not $_.UserRemediation -and $_.HealthId -ne 'SearchIndex' -and $_.Remediation -ne $SearchIndexScript -and
			$_.Remediation -ne $PrinterQueueScript
		})
	$seen = @{}
	$run = @($eligible | Where-Object { -not $_.FixBlocked } | Where-Object {
			$key = "$($_.Remediation)".ToLowerInvariant()
			if ($seen.ContainsKey($key)) { $false } else { $seen[$key] = $true; $true }
		})
	$blocked = @($eligible | Where-Object { $_.FixBlocked } | Where-Object {
			$key = "$($_.Remediation)".ToLowerInvariant()
			if ($seen.ContainsKey($key)) { $false } else { $seen[$key] = $true; $true }
		})
	$repairs = @(); $consequences = @()
	foreach ($card in $run) {
		$name = & $oneLine $card.Property
		$texts = $Plain["H:$($card.HealthId)|$($card.HealthName)"]
		$what = ''
		if ($texts -is [hashtable]) {
			$what = & $oneLine $texts['What'] 400
			$loses = & $oneLine $texts['Loses'] 400
			if ($loses) { $consequences += [pscustomobject]@{ Name = $name; Text = $loses } }
		}
		$repairs += [pscustomobject]@{ Name = $name; What = $what }
	}
	$blockedLines = @($blocked | ForEach-Object { [pscustomobject]@{ Name = (& $oneLine $_.Property); Reason = (& $oneLine $_.FixBlockedText 200) } })
	$single = ($run.Count -eq 1)
	[pscustomobject]@{
		Open = [bool]$run.Count; Count = $run.Count; Cards = $run; Repairs = $repairs
		Consequences = $consequences; HasConsequences = [bool]$consequences.Count
		Blocked = $blockedLines; HasBlocked = [bool]$blockedLines.Count
		IntroKey = $(if ($single) { 'Flow_FixAll_Intro_One' } else { 'Flow_FixAll_Intro_Other' })
		YesKey = $(if ($single) { 'Flow_FixAll_Yes_One' } else { 'Flow_FixAll_Yes_Other' })
	}
}

# Free space of "Free up space" before and now (GB) as two bars. Total: size of the drive in GB ($null = unknown; the larger value is
# the full bar then). Without both values there are no bars (Show = $false) and the window shows the sentence only.
function Get-SelfXFreeSpaceView {
	param($Before = $null, $After = $null, $Total = $null)
	# Only numbers count (no text: "4,5" would be read differently in each language); negative, infinite and NaN do not.
	$valid = { param($v) ($v -is [double] -or $v -is [single] -or $v -is [int] -or $v -is [long] -or $v -is [decimal]) -and -not [double]::IsNaN([double]$v) -and -not [double]::IsInfinity([double]$v) -and ([double]$v -ge 0) }
	if (-not (& $valid $Before) -or -not (& $valid $After)) {
		return [pscustomobject]@{ Show = $false; BeforeRatio = 0; AfterRatio = 0; Before = ''; After = ''; Gained = ''; ShowGained = $false }
	}
	$b = [double]$Before; $a = [double]$After
	$full = [Math]::Max($b, $a)
	if ((& $valid $Total) -and [double]$Total -ge $full -and [double]$Total -gt 0) { $full = [double]$Total }
	# Ratio of each bar (0 to 1). Double literals: with an integer 0 or 1 PowerShell would take the integer overload of Min/Max.
	$beforeRatio = 0.0; $afterRatio = 0.0
	if ($full -gt 0) {
		$beforeRatio = [Math]::Min(1.0, [Math]::Max(0.0, [double]($b / $full)))
		$afterRatio = [Math]::Min(1.0, [Math]::Max(0.0, [double]($a / $full)))
	}
	$gained = $a - $b
	return [pscustomobject]@{
		Show = $true; BeforeRatio = $beforeRatio; AfterRatio = $afterRatio
		Before = ('{0:N1}' -f $b); After = ('{0:N1}' -f $a); Gained = ('{0:N1}' -f [Math]::Max(0.0, [double]$gained)); ShowGained = ($gained -ge 0.05)
	}
}

# The connection check of the system information (Get-SelfXNetworkMeasureItems of SystemInfo.ps1) as a chain. Items: the rows of the
# system information; Labels: the label of each row (Local, Internet, Microsoft, Company, Result) in the language of the window. The rows
# are found by their label only. Returns $null when the check did not run (no result row), else the four stages (Group, State OK, Pending,
# Error or None, the value of the row) and the verdict (Text, State). The optional stage Drives (network drives) is there only with its row.
function Get-SelfXConnectionChain {
	param([object[]]$Items, [hashtable]$Labels)
	if ($null -eq $Labels) { return $null }
	$rows = @($Items | Where-Object { $null -ne $_ })
	$find = { param($label) if (-not "$label") { return $null }; @($rows | Where-Object { "$($_.Property)" -ceq "$label" } | Select-Object -First 1) }
	$verdict = & $find $Labels['Result']
	if (-not $verdict -or -not @($verdict).Count) { return $null }
	$stages = foreach ($group in 'Local', 'Internet', 'Microsoft', 'Company', 'Drives') {
		$row = & $find $Labels[$group]
		if ($group -eq 'Drives' -and -not ($row -and @($row).Count)) { continue }
		$state = 'None'; $value = ''
		if ($row -and @($row).Count) {
			$value = "$($row[0].Value)"
			$state = $(switch ("$($row[0].Status)") { 'OK' { 'OK' } 'Pending' { 'Pending' } 'Error' { 'Error' } default { 'None' } })
		}
		[pscustomobject]@{ Group = $group; State = $state; Value = $value }
	}
	$verdictState = $(switch ("$($verdict[0].Status)") { 'OK' { 'OK' } 'Pending' { 'Pending' } 'Error' { 'Error' } default { 'None' } })
	return [pscustomobject]@{ Stages = @($stages); Verdict = "$($verdict[0].Value)"; State = $verdictState }
}

# Status of a finished user action (Get-SelfXFlowResult takes it). 0 = Success. $Script:SelfXUserNotNeededExitCode (3) = NotNeeded, but
# only when the text group of the action has a NotNeeded text: the script said it had nothing to do, and the group says why. A 3 of a
# script without such a text, every other code and a missing or invalid code are Failed, so a failure is never shown as "not needed".
function Get-SelfXUserActionStatus {
	param($ExitCode = $null, [bool]$PlainNotNeeded = $false)
	if ($null -eq $ExitCode -or "$ExitCode" -notmatch '^-?\d{1,10}$') { return 'Failed' }
	$code = [long]"$ExitCode"
	if ($code -eq 0) { return 'Success' }
	if ($code -eq $Script:SelfXUserNotNeededExitCode -and $PlainNotNeeded) { return 'NotNeeded' }
	return 'Failed'
}

# F12: name of the display language of Windows for the confirmation of "The keyboard types wrong characters", in the language of the
# window: the native name of the language file (NativeName, for example "Deutsch") when the file is of the same language as the display
# language, else '' (the text of the group without a name stands then). Nothing is read from the device here.
function Get-SelfXKeyboardLanguageName {
	param([AllowNull()][AllowEmptyString()][string]$WindowCulture, [AllowNull()][AllowEmptyString()][string]$WindowName, [AllowNull()][Globalization.CultureInfo]$DisplayCulture)
	if (-not $WindowCulture -or -not $DisplayCulture -or -not "$($DisplayCulture.Name)") { return '' }
	if (-not $WindowName -or $WindowName.Length -gt 40 -or $WindowName -match '[\p{C}<>{}]') { return '' }
	try { $window = [Globalization.CultureInfo]::GetCultureInfo($WindowCulture) } catch { return '' }
	if ($window.TwoLetterISOLanguageName -cne $DisplayCulture.TwoLetterISOLanguageName) { return '' }
	return $WindowName
}

# F12: text key of the success of "The keyboard types wrong characters" when the window could not make the layout the active one of the
# session (Invoke-SelfXKeyboardSessionLayout gave anything but Activated or AlreadyActive): the settings are changed, the keyboard may
# change only after Windows+Space or the next sign-in. '' = the text of the group (the session took the layout) or no success at all.
function Get-SelfXKeyboardSessionTextKey {
	param($ExitCode = $null, [AllowNull()][AllowEmptyString()][string]$SessionLayout)
	if ($null -eq $ExitCode -or "$ExitCode" -cne '0') { return '' }
	if ($SessionLayout -cin @('Activated', 'AlreadyActive')) { return '' }
	return 'Keyboard_Layout_Saved'
}

# Run ID for the error text: only the 8 characters of protocol 1.3.0; anything else (missing, other text) gives ''.
function Get-SelfXFlowRunIdText {
	param([AllowNull()][AllowEmptyString()][string]$RunId)
	if ("$RunId" -cmatch $Script:SelfXFlowRunIdPattern) { return "$RunId" }
	return ''
}

# Vertical offset of a scroll area that shows an open confirmation whole (B33). Top and Bottom are the edges of the panel of the
# confirmation, RowTop the top of its row, all relative to the top of the visible part (Viewport high) at the offset Offset. When the
# head of the row fits together with the panel, both come into view (the user sees which solution asks); otherwise only the panel,
# with its question at the top when the panel is higher than the view. Margin stays free above and below. The scroll area is moved
# only as far as needed and never above its start; the scroll area itself limits the end. An invalid measure keeps the offset.
function Get-SelfXRevealOffset {
	param([double]$Offset, [double]$Viewport, [double]$RowTop, [double]$Top, [double]$Bottom, [double]$Margin = 12)
	foreach ($value in $Offset, $Viewport, $RowTop, $Top, $Bottom, $Margin) {
		if ([double]::IsNaN($value) -or [double]::IsInfinity($value)) { return $Offset }
	}
	if ($Viewport -le 0 -or $Bottom -lt $Top -or $Margin -lt 0) { return $Offset }
	$start = [Math]::Min($RowTop, $Top)
	$want = $(if (($Bottom - $start + 2 * $Margin) -le $Viewport) { $start } else { $Top })
	$new = $Offset
	if (($want - $Margin) -lt 0) { $new = $Offset + $want - $Margin }
	elseif (($Bottom + $Margin) -gt $Viewport) { $new = $Offset + [Math]::Min($Bottom + $Margin - $Viewport, $want - $Margin) }
	return [Math]::Max([double]0, $new)
}

# Focus of a flow whose row may not be drawn yet (after Update-SelfXActionRows the containers are made during the next layout): Set when the
# row is ready, Retry (after the next render) up to $Script:SelfXFlowFocusTries tries, then Fail (the window writes one log line).
# Expected = the element must be there (the question of an open confirmation, the start button of a row of the list). A card of the
# device status can lose its repair button or leave the page after a repair: not expected, so Skip (no retry, no log line).
$Script:SelfXFlowFocusTries = 5
function Get-SelfXFlowFocusStep {
	param([int]$Attempt, [bool]$Ready, [bool]$Expected = $true)
	if ($Ready) { return 'Set' }
	if (-not $Expected) { return 'Skip' }
	if ($Attempt -lt ($Script:SelfXFlowFocusTries - 1)) { return 'Retry' }
	return 'Fail'
}

# Request of a second start (shortcut, status icon; value ShowPage of the user) as a decision. Only the fixed page names count; any
# other value does nothing but bring the window to the front. SendLogs opens the confirmation of "Send logs" in its row (the list of
# solutions, so the confirmation is where the user sees it); a confirmation of it that is open already stays open and is shown again,
# a run of it that is going on is shown, nothing starts twice. Without the action only the system information is shown.
# Returns Action (None, Page, OpenSendLogs, RevealConfirm, ShowRow) and Page.
function Get-SelfXPageRequestAction {
	param([string]$Name, [string]$SendLogsKey = '', [string]$ConfirmKey = '', [string]$SendLogsPhase = '')
	$pages = @('Troubleshooting', 'Status', 'SystemInfo')
	$page = @($pages | Where-Object { $_ -eq $Name })
	if ($page.Count) { return [pscustomobject]@{ Action = 'Page'; Page = $page[0] } }
	if ($Name -ne 'SendLogs') { return [pscustomobject]@{ Action = 'None'; Page = '' } }
	if (-not $SendLogsKey) { return [pscustomobject]@{ Action = 'Page'; Page = 'SystemInfo' } }
	if ($ConfirmKey -and ($ConfirmKey -ceq $SendLogsKey)) { return [pscustomobject]@{ Action = 'RevealConfirm'; Page = '' } }
	if ($SendLogsPhase -cin @('Running', 'Checking')) { return [pscustomobject]@{ Action = 'ShowRow'; Page = '' } }
	return [pscustomobject]@{ Action = 'OpenSendLogs'; Page = '' }
}

# Freed space of "Your device is running slow": the script writes one line SELFX_FREED_BYTES=<digits> to its output. Only that exact line
# counts (digits only, up to 15, no sign, no unit); any other text, a second value that does not fit, or a missing line = $null. The last
# valid line wins. Nothing else of the output is ever shown or used. Returns [long] or $null.
function Get-SelfXFreedBytes {
	param($Output = $null)
	$found = $null
	foreach ($line in @("$($Output -join "`n")" -split "\r?\n")) {
		if ($line -cmatch '\A\s*SELFX_FREED_BYTES=(\d{1,15})\s*\z') { $found = [long]$Matches[1] }
	}
	return $found
}

# The size as text: GB with one decimal from 1 GB (and 0.95 GB, which would round to 1.0), whole MB from 1 MB. Below 1 MB, no number or an invalid
# one (null, negative, text): an empty text, so the window uses the plain result without a size. Culture of the window (decimal comma or point).
function Format-SelfXFreedSize {
	param($Bytes = $null)
	if ($null -eq $Bytes -or "$Bytes" -notmatch '\A\d{1,15}\z') { return '' }
	$value = [double][long]"$Bytes"
	if ($value -ge (0.95 * 1GB)) { return ('{0:N1} GB' -f ($value / 1GB)) }
	if ($value -ge 1MB) { return ('{0:N0} MB' -f ($value / 1MB)) }
	return ''
}

# --- "Did that help?" ---------------------------------------------------------------------------------------------------------------
# A script that ended without an error does not mean that the problem is gone: only the user knows. The answer stays in the memory of the
# window; it leaves the device only as lines of a ticket that the user sends.

# Next solutions after a "No", by the text group (<Plain>) of the first solution, in this order. A group stands for one script, so the same
# repair is never offered twice. Only solutions that fit the same kind of problem; a group without an entry leads to the support.
$Script:SelfXNextSolutions = @{
	Teams_ResetCache   = @('Device_ClearCache', 'Network_Restart')
	Outlook_Reboot     = @('Device_ClearCache', 'Network_Restart')
	Outlook_TeamsAddIn = @('Teams_ResetCache')
	Word_Reboot        = @('Device_Slow')
	Excel_Reboot       = @('Device_Slow')
	Office_ResetLicence = @('Device_SyncTime')
	Account_SignInRepair = @('Device_SyncTime')
	OneDrive_Start     = @('OneDrive_Restart', 'OneDrive_Reset')
	OneDrive_Restart   = @('OneDrive_Reset')
	Store_Reset        = @('Device_ClearCache', 'Network_Restart')
	Device_ClearCache  = @('Network_Restart', 'Edge_Cache')
	Network_Restart    = @('Device_ClearCache')
	Edge_Cache         = @('Device_ClearCache', 'Network_Restart')
	Chrome_Cache       = @('Device_ClearCache', 'Network_Restart')
	Firefox_Cache      = @('Device_ClearCache', 'Network_Restart')
	Citrix_Restart     = @('Device_ClearCache', 'Network_Restart')
	Device_NoSound     = @('Device_Bluetooth')
	Device_Microphone  = @('Device_Bluetooth')
}
# Solutions without the question, because the user cannot know the answer yet: the disk check runs at the next restart, some company
# settings apply only after a new sign-in, and new apps of Intune arrive minutes later.
$Script:SelfXNoFollowUpGroups = @('OneDrive_Chkdsk', 'Device_GpUpdate', 'Intune_Restart')
# The newest attempts that a ticket names.
$Script:SelfXMaxAttempts = 8

# Which part of the question a result shows: None, Ask, Solved (after "Yes"), Next (after "No", with a next solution) or Support (after
# "No", without one). Asked only for a solution of the list (Page Troubleshooting) that did something: Success, Partial, Opened. A repair
# of the device status is checked by its own status check. Reports, the quick scan and the restart solve no problem that the user could rate.
function Get-SelfXFollowUp {
	param([string]$Page, [string]$Kind, [string]$Special = '', [string]$Group = '', [string]$Answer = '', [bool]$HasNext = $false)
	if ($Page -cne 'Troubleshooting' -or $Kind -cnotin @('Success', 'Partial', 'Opened')) { return 'None' }
	if ($Special -cin @('MailReport', 'Scan', 'Restart') -or $Group -cin $Script:SelfXNoFollowUpGroups) { return 'None' }
	switch -CaseSensitive ($Answer) {
		'Yes' { return 'Solved' }
		'No' { return $(if ($HasNext) { 'Next' } else { 'Support' }) }
	}
	return 'Ask'
}

# The next solution (a row of the catalogue that is offered on this device) or $null. Origin: text group of the solution the user started
# with; Current: text group of the solution that did not help. Tried: the attempts of this window; their groups are left out, except a run that
# was refused or never started (Ran = false): that solution may work now. Rows are
# searched in the order of the list, the simple solution of a script before the entries that belong to it (Part_Of). A group that runs and a row that needs the service while it does
# not answer is left out. It only names a row: the user still has to confirm it, and the service still checks every request.
function Get-SelfXNextSolution {
	param([object[]]$Actions = @(), [string]$Origin, [string]$Current = '', [object[]]$Tried = @(), [bool]$ServiceUp = $true)
	if (-not $Origin -or -not $Script:SelfXNextSolutions.ContainsKey($Origin)) { return $null }
	$done = @($Origin, $Current) + @($Tried | Where-Object { $null -ne $_ -and $_.Ran -ne $false } | ForEach-Object { "$($_.Group)" })
	foreach ($group in $Script:SelfXNextSolutions[$Origin]) {
		if ($group -cin $done) { continue }
		$rows = @($Actions | Where-Object { $null -ne $_ -and "$($_.Plain)".Trim() -ceq $group })
		# The rows of a group start the same script: while one runs, none of them is offered.
		if (@($rows | Where-Object { [bool]$_.Running }).Count) { continue }
		# An entry with Part_Of has no row of its own in the list: the simple solution of the group comes first.
		foreach ($row in @($rows | Where-Object { -not "$($_.Part_Of)" }) + @($rows | Where-Object { "$($_.Part_Of)" })) {
			if (-not $ServiceUp -and "$($row.Context)".Trim() -eq 'System') { continue }
			return $row
		}
	}
	return $null
}

# Adds a finished run to the attempts and returns the new list (newest last, at most $Script:SelfXMaxAttempts). A new run of the same
# solution replaces the older entry. Left out: a report (no solution) and a run that never started because something else was running.
# Origin: key of the row the user started with (not its text group: several rows, for example of Teams, share one). NoChange: the result
# changed nothing: such a run does not count as tried (except "not needed" and an opened page) and does not replace the entry of a real run.
function Add-SelfXAttempt {
	param([object[]]$Attempts = @(), [string]$Key, [string]$Name, [string]$Group = '', [string]$Origin = '', [string]$Kind, [string]$Special = '', [string]$RunId = '', [bool]$NoChange = $false, [datetime]$Time = [datetime]::Now)
	$list = @($Attempts | Where-Object { $null -ne $_ })
	if (-not $Key -or $Kind -cnotin $Script:SelfXFlowKinds -or $Kind -ceq 'Busy' -or $Special -ceq 'MailReport') { return $list }
	$ran = (-not $NoChange -or $Kind -cin @('NotNeeded', 'Opened'))
	if (-not $ran -and @($list | Where-Object { $_.Key -ceq $Key -and $_.Ran }).Count) { return $list }
	$list = @($list | Where-Object { $_.Key -cne $Key })
	$list += [pscustomobject]@{ Key = $Key; Name = $Name; Group = $Group; Origin = $Origin; Kind = $Kind; RunId = (Get-SelfXFlowRunIdText $RunId); Time = $Time; Answer = ''; Ran = $ran }
	return @($list | Select-Object -Last $Script:SelfXMaxAttempts)
}

# The answer of the user. "No" is kept with the attempt. "Yes" removes the attempt and those that led to it (same Origin): that problem is
# solved and does not belong into a later ticket.
function Set-SelfXAttemptAnswer {
	param([object[]]$Attempts = @(), [string]$Key, [ValidateSet('Yes', 'No')][string]$Answer)
	$list = @($Attempts | Where-Object { $null -ne $_ })
	$entry = @($list | Where-Object { $_.Key -ceq $Key })
	if (-not $entry.Count) { return $list }
	if ($Answer -ceq 'No') { $entry[0].Answer = 'No'; return $list }
	$origin = "$($entry[0].Origin)"
	return @($list | Where-Object { $_.Key -cne $Key -and (-not $origin -or "$($_.Origin)" -cne $origin) })
}

# The attempts as lines for the ticket: "14:05 <name>: <result>. <question> <No>. <run ID text>". Titles: text of each kind;
# RunIdText: text with {0}. All texts come from the language file, the names from the catalogue; New-SelfXTicket cleans every line.
function Get-SelfXAttemptLines {
	param([object[]]$Attempts = @(), [hashtable]$Titles = @{}, [string]$Question = '', [string]$No = '', [string]$RunIdText = '{0}', [Globalization.CultureInfo]$Culture = [Globalization.CultureInfo]::CurrentCulture)
	foreach ($attempt in $Attempts) {
		if ($null -eq $attempt) { continue }
		# A long name of a company solution must not push the result out of the line.
		$name = "$($attempt.Name)"
		if ($name.Length -gt 90) { $name = $name.Substring(0, 90).TrimEnd() }
		$line = '{0} {1}: {2}.' -f $attempt.Time.ToString('t', $Culture), $name, "$($Titles["$($attempt.Kind)"])"
		if ($attempt.Answer -ceq 'No') { $line += " $Question $No." }
		if ($attempt.RunId) { $line += ' ' + $RunIdText.Replace('{0}', $attempt.RunId) }
		$line
	}
}
