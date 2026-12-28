<#
.SYNOPSIS
    Tests the ticket model (Sources\TicketMail.ps1): cleaning of fields, free text block, subject, mailto.

.DESCRIPTION
    Pure functions, nothing is read from or changed on the device.

.NOTES
    Name    : Test-Ticket.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.2.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Get-SelfXSupportContact: fixed address and no routing on a terminal server
    3.1.0    2026-11-28  fubu2k               Units with Phone and Hours; Get-SelfXHelpContact (help window and device logs e-mail; terminal
                                              server unchanged)
    3.1.0    2026-11-28  fubu2k               Copilot Chat: -CopilotTried adds the fixed field "Copilot Chat: tried"; the description of the dialog is
                                              cleaned like every other description
    3.1.0    2026-11-29  fubu2k               Field "Run ID": written only for 8 characters of the fixed alphabet of the service; a wrong length,
                                              foreign or lower-case characters, line breaks and an empty value leave the field out
    3.1.1    2026-12-01  fubu2k               Assignment model: a rule with Category wins over the same rule without it, whatever the order;
                                              Match on OU compares whole components of the distinguished name (OU=Berlin, OU=Berlin-Nord);
                                              Source Category alone refused; escaped commas; help window with Phone and Hours of the assignment;
                                              the type of a component counts (CN=Berlin does not match OU=Berlin); field "Assignment" instead of
                                              "Support unit" (Id and rule, address of the device, nothing for the default, other shapes add nothing)
    3.1.1    2026-12-02  fubu2k               B24: Get-SelfXResponsibleTarget; help window and ticket name the same address (default, group tag, OU,
                                              category, address in the registry, ticket off, Ticket_Mail empty); without a match the help window
                                              names Ticket_Mail and no second address
    3.1.1    2026-12-02  fubu2k               Follow-up to B24: the device logs e-mail goes to the address of the ticket (ReportMail), Target of the help
                                              contact; a bad address of the device gives the default recipient for help window and ticket alike
    3.1.2    2026-12-03  fubu2k               B26: labels in all 24 languages, local time with offset (zones with positive, negative and half-hour offset, summer time,
                                              cultures with another calendar), subject [<tag> <type>] <device>, place for the assignment, delimiter lines with a token
                                              that the text cannot rebuild, mailto encoding
    3.1.2    2026-12-03  fubu2k               B26 review: blocks indented after an empty line (shape, forgery, Wi-Fi name, mailto), assignment text of the
                                              registry address translated, place for the assignment accepts letters of all scripts
    3.1.3    2026-12-03  fubu2k               B46: -RunActionName, run ID with the name of the line; example numbers from the alphabet of the service
    3.1.4    2026-12-03  fubu2k               B27: a cut mailto text leaves out the device block as a whole and ends with a note (no [...]); the ticket file
                                              holds the whole text; files younger than 14 days stay; -DeviceInfoText of Send-SelfXTicket removed
    3.1.4    2026-12-03  fubu2k               B-2-R: the tests never clean the real %LOCALAPPDATA%\SelfX\Reports (LegacyFolder in a temporary folder)
    3.1.5    2026-12-06  fubu2k               F2: subject names the assignment of the routing (group tag, first OU= component, rule with category);
                                              nothing without a match, for the registry or the policy; CR/LF, & %, long and Unicode values
    3.1.6    2026-12-25  fubu2k               Stand-ins for the elevation check of links (Open-SelfXUriUnelevated, Test-SelfXElevatedOverDesktop)
    3.2.0    2026-12-28  fubu2k               -Attempts: block "Already tried" (place, cleaning, limits, shortened mailto text), label in all 24 languages
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
. (Join-Path $PSScriptRoot 'Sources\TicketMail.ps1')
. (Join-Path $PSScriptRoot 'Sources\SupportReport.ps1')
. (Join-Path $PSScriptRoot 'Sources\TicketSend.ps1')

# The former folder %LOCALAPPDATA%\SelfX\Reports is cleaned by SelfX (B-2-R); the tests never touch the real one of the test machine.
$legacyTestFolder = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLegacy-' + [guid]::NewGuid().ToString('N'))
$PSDefaultParameterValues['Save-SelfXTicketAttachment:LegacyFolder'] = $legacyTestFolder
$PSDefaultParameterValues['Copy-SelfXReport:LegacyFolder'] = $legacyTestFolder
$time = [datetime]::new(2026, 11, 22, 14, 30, 0, [DateTimeKind]::Utc)

# --- single-line fields -----------------------------------------------------------------------
Assert-Equal (ConvertTo-SelfXTicketField $null) '' 'field: null gives empty text'
Assert-Equal (ConvertTo-SelfXTicketField "a`r`nb`tc") 'a b c' 'field: line breaks and tabs become one space'
Assert-Equal (ConvertTo-SelfXTicketField "x$([char]0)y$([char]27)z") 'x y z' 'field: control characters removed'
Assert-Equal (ConvertTo-SelfXTicketField ('a' * 300) 10) 'aaaaaaaaaa' 'field: length limited'
Assert-Equal (ConvertTo-SelfXTicketField '  two   spaces ') 'two spaces' 'field: spaces collapsed and trimmed'

# --- free text ----------------------------------------------------------------------------------
Assert-Equal (ConvertTo-SelfXTicketFreeText $null) '' 'free text: null gives empty text'
Assert-Equal (ConvertTo-SelfXTicketFreeText "  `r`n ") '' 'free text: only white space gives empty text'
$bar = [string][char]0x2500
$tokenOne = 'A1B2C3D4'
$plain = ConvertTo-SelfXTicketFreeText "Teams does not start`r`nsince Monday" -Token $tokenOne
$plainExpected = ($bar * 10) + " $tokenOne " + ($bar * 10)
Assert-Equal $plain ($plainExpected + "`n`n    Teams does not start`n    since Monday`n`n" + $plainExpected) 'free text: delimiter line, empty line, text lines indented by four spaces, empty line, delimiter line (LF line breaks)'
Assert-Equal ($plain -match '`{3}') $false 'free text: no Markdown fence is written'
$quick = ConvertTo-SelfXTicketFreeText "/assign @boss`n/close"
Assert-Equal ($quick -match '(?m)^/') $false 'free text: no line starts with / (quick actions)'
Assert-Equal ($quick -match '(?m)^ {4}/assign @boss$') $true 'free text: a quick action line stands indented by four spaces'
$withFence = ConvertTo-SelfXTicketFreeText ('a' + "`n" + ('`' * 3) + "`n# Heading`n" + ('`' * 3))
Assert-Equal ($withFence -match '(?m)^ {4}`{3}$') $true 'free text: backticks typed by the user stay as they are, indented (no fence to close)'
$cut = ConvertTo-SelfXTicketFreeText ('x' * 5000)
Assert-Equal ([regex]::Matches($cut, 'x+')[0].Length) 3000 'free text: limited to 3000 characters'
$bell = [string][char]7
$noBell = ConvertTo-SelfXTicketFreeText ("a" + $bell + "b")
Assert-Equal $noBell.Contains($bell) $false 'free text: control characters removed'
# The token of the delimiter is made after the text is known: a text that contains it gets another token.
$sameToken = ConvertTo-SelfXTicketFreeText "x $tokenOne y" -Token $tokenOne
Assert-Equal ($sameToken -match '(?m)^\u2500{10} ([0-9A-F]{8}) \u2500{10}$') $true 'free text: delimiter line has a token'
Assert-Equal ($Matches[1] -ne $tokenOne) $true 'free text: a token that appears in the text is not used'
Assert-Equal ((ConvertTo-SelfXTicketFreeText 'a') -ne (ConvertTo-SelfXTicketFreeText 'a')) $true 'free text: every call has its own token'
# Review B-1-R: every text line stands four spaces in, after an empty line (Markdown shows such lines as code, a reader sees every line
# of the text inside the block). Empty lines stay empty, a tab stays a tab, white space only is no text.
$shape = ConvertTo-SelfXTicketFreeText "first`nsecond" -Token $tokenOne
$shapeParts = $shape -split "`n"
Assert-Equal $shapeParts.Count 6 'free text: delimiter, empty line, two text lines, empty line, delimiter'
Assert-Equal "$($shapeParts[1])|$($shapeParts[4])" '|' 'free text: an empty line follows the opening and precedes the closing delimiter line'
Assert-Equal "$($shapeParts[2])|$($shapeParts[3])" '    first|    second' 'free text: each text line has four spaces in front'
$gap = ConvertTo-SelfXTicketFreeText "a`n`nb"
Assert-Equal (($gap -split "`n")[3]) '' 'free text: an empty line of the text stays empty (no spaces left)'
Assert-Equal (($gap -split "`n")[4]) '    b' 'free text: the line after an empty line is indented'
$tabbed = ConvertTo-SelfXTicketFreeText "a`tb`n`tc"
Assert-Equal ((($tabbed -split "`n")[2]) + '|' + (($tabbed -split "`n")[3])) "    a`tb|    `tc" 'free text: a tab of the text is kept, the four spaces come before it'
$longLine = ConvertTo-SelfXTicketFreeText ('y' * 2500)
Assert-Equal (($longLine -split "`n")[2].Length) 2504 'free text: a very long line is one line with four spaces in front'
Assert-Equal @(($plain -split "`n") | Where-Object { $_ -match '^ +$' }).Count 0 'free text: no line consists of spaces only'
Assert-Equal (ConvertTo-SelfXTicketFreeText "   `t  `n  ") '' 'free text: spaces and tabs only give empty text'
foreach ($start in '/x', '#h', '>q', '- i', '1. i', '![](http://a.bc/x)', '<img src=x>', '[a](http://a.bc)', '    code', "`t/x") {
	$inner = (ConvertTo-SelfXTicketFreeText $start) -split "`n"
	Assert-Equal @($inner[2..($inner.Count - 3)] | Where-Object { $_ -notmatch '^ {4}' }).Count 0 "free text: the line '$($start.Trim())' stands indented"
	Assert-Equal @($inner | Where-Object { $_ -match '^/' }).Count 0 "free text: no line of the block starts with / ('$($start.Trim())')"
}

# --- ticket -------------------------------------------------------------------------------------
$ticket = New-SelfXTicket -Tag 'SelfX' -KindText 'Stoerung' -Category 'Kategorie-A' -Unit 'IT1' -DeviceName 'PC-0815' -WindowsBuild '26300' -SelfXVersion '2.8.0' -ActionId 'Q_Outlook' -ActionResult 'Success' -DeviceStatus 'Network: ok' -UserText 'Outlook hangs' -Timestamp $time
Assert-Equal $ticket.Subject '[SelfX Stoerung] Kategorie-A - PC-0815' 'ticket: subject follows the fixed scheme [<tag> <type>] <category> - <device>'
$ticketZone = New-SelfXTicket -DeviceName 'PC-0815' -Timestamp $time -TimeZone ([TimeZoneInfo]::FindSystemTimeZoneById('W. Europe Standard Time'))
Assert-Equal ($ticketZone.Body -match '(?m)^Time: 2026-11-22 15:30 \(UTC\+01:00\)\r?$') $true 'ticket: the time is local time with offset, not UTC (fixed zone, so the test does not depend on the zone of the machine)'
Assert-Equal ($ticket.Body -match '(?m)^Computer: PC-0815\r?$') $true 'ticket: computer name field'
Assert-Equal ($ticket.Body -match '(?m)^Assignment: IT1\r?$') $true 'ticket: assignment field (Id only without a routing source)'
Assert-Equal ($ticket.Body -match '(?m)^Action: Q_Outlook\r?$') $true 'ticket: action field'
Assert-Equal ($ticket.Body -match '(?s)Description of the user:\r\n\u2500{10} ([0-9A-F]{8}) \u2500{10}\r\n\r\n    Outlook hangs\r\n\r\n\u2500{10} \1 \u2500{10}$') $true 'ticket: free text comes last, indented after an empty line, between two delimiter lines with the same token'
$minimal = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time
Assert-Equal $minimal.Subject '[SelfX Incident] PC-1' 'ticket: defaults and no category'
Assert-Equal ($minimal.Body -match 'Description') $false 'ticket: no free text, no description block'
Assert-Equal ($minimal.Body -match 'Assignment') $false 'ticket: empty fields are left out'
$bad = New-SelfXTicket -Tag "X]`r`nBcc: a@b.de" -KindText "Fault`r`nBcc: a@b.de" -Category "Cat`r`nBcc: a@b.de" -DeviceName "PC`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($bad.Subject -match "[\r\n]") $false 'ticket: no line break can get into the subject'
Assert-Equal $bad.Subject.StartsWith('[SelfX Fault ') $true 'ticket: invalid tag falls back to SelfX'
Assert-Equal ($bad.Subject -match 'PC.*Bcc') $false 'ticket: invalid computer name is replaced'
Assert-Equal ($bad.Subject.EndsWith(' unknown')) $true 'ticket: invalid computer name shows unknown'
$field = New-SelfXTicket -DeviceName 'PC-1' -ActionResult "ok`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($field.Body -match '(?m)^Bcc') $false 'ticket: no field can add a line to the body'

# --- run ID of the last System action (answer of the service, protocol 1.3.0) --------------------
$withRun = New-SelfXTicket -DeviceName 'PC-1' -ActionResult 'Failed' -RunId 'K7M2QX4P' -Timestamp $time
Assert-Equal ($withRun.Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'run ID: a valid run ID is a field of its own'
Assert-Equal ($withRun.Body.IndexOf('Action result:') -lt $withRun.Body.IndexOf('Run ID:')) $true 'run ID: the field follows the action result'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunId ' K7M2QX4P ' -Timestamp $time).Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'run ID: spaces around it are removed'
foreach ($badRun in @('', $null, 'K7M2QX4', 'K7M2QX4PZ', 'k7m2qx4p', 'K7M2QX40', 'K7M2QX4I', 'K7M2-X4P', "K7M2`r`nBcc: a@b.de", "K7M2QX4P`nX", 'K7M2QX4P K7M2QX4P')) {
	$t = New-SelfXTicket -DeviceName 'PC-1' -RunId $badRun -Timestamp $time
	$shown = "$badRun" -replace "`r", '\r' -replace "`n", '\n'
	Assert-Equal ($t.Body -match 'Run ID') $false "run ID: '$shown' is left out"
	Assert-Equal ($t.Body -match '(?m)^Bcc') $false "run ID: '$shown' adds no line"
}

# --- B46: the run ID with the name of the action it belongs to ------------------------------------
$named = New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -RunActionName 'Restart the network connection' -Timestamp $time
Assert-Equal ($named.Body -match '(?m)^Run ID: K7M2QX4P \(Restart the network connection\)\r?$') $true 'B46: run ID with the name of the action in brackets'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -Timestamp $time).Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'B46: without a name only the run ID'
foreach ($noName in @('', '   ', $null)) {
	Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -RunActionName $noName -Timestamp $time).Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'B46: an empty name adds no brackets'
}
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunActionName 'Restart the network connection' -Timestamp $time).Body -match 'Run ID|Restart the network') $false 'B46: a name without a valid run ID adds nothing'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunId 'k7m2qx4p' -RunActionName 'Restart' -Timestamp $time).Body -match 'Run ID|Restart') $false 'B46: an invalid run ID leaves the name out as well'
$evilName = New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -RunActionName "Restart`r`nBcc: a@b.de`tnow" -Timestamp $time
Assert-Equal ($evilName.Body -match '(?m)^Bcc') $false 'B46: the name adds no line'
Assert-Equal ($evilName.Body -match '(?m)^Run ID: K7M2QX4P \([^\r\n]*\)\r?$') $true 'B46: the name stays on the line of the run ID'
$longName = New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -RunActionName ('N' * 300) -Timestamp $time
Assert-Equal (([regex]::Match($longName.Body, '(?m)^Run ID: (.*?)\r?$').Groups[1].Value.Length) -le 80) $true 'B46: a long name is cut'

# --- what the user tried before the ticket ("Did that help?") ----------------------------------------
$triedTicket = New-SelfXTicket -DeviceName 'PC-1' -SelfXVersion '3.2.0' -UserText 'Teams hangs' -DeviceInfoText 'Info' -Timestamp $time -Attempts @('14:05 Teams: That worked. Did that help? No.', '14:07 Network: That did not work. Run ID K7M2QX4P.')
Assert-Equal ($triedTicket.Body.Contains("`r`n`r`nAlready tried:`r`n- 14:05 Teams: That worked. Did that help? No.`r`n- 14:07 Network: That did not work. Run ID K7M2QX4P.`r`n`r`nDescription of the user:")) $true 'attempts: block between the fixed fields and the description'
Assert-Equal ($triedTicket.HeadBody.Contains('Already tried')) $false 'attempts: not part of the fixed fields'
Assert-Equal ($triedTicket.HeadWithAttempts.EndsWith('Run ID K7M2QX4P.')) $true 'attempts: head with the attempts for a shortened text'
foreach ($none in @($null, @(), @('', '  '))) {
	Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -Attempts $none -Timestamp $time).Body.Contains('Already tried')) $false 'attempts: no block without a line'
}
$evilTried = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time -Attempts @("Teams`r`nBcc: a@b.de`n/close", ('x' * 600))
Assert-Equal ($evilTried.Body -match '(?m)^(Bcc|/)') $false 'attempts: a line break in a name adds no line'
Assert-Equal (([regex]::Match($evilTried.Body, '(?m)^- (x+)').Groups[1].Value.Length) -le 250) $true 'attempts: a long line is cut'
$manyTried = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time -Attempts @(1..12 | ForEach-Object { "Try $_" })
Assert-Equal "$([regex]::Matches($manyTried.Body, '(?m)^- Try ').Count)/$($manyTried.Body.Contains('- Try 12'))/$($manyTried.Body.Contains("- Try 4`r`n"))" '8/True/False' 'attempts: at most the 8 newest'
# Shortened mailto text: the attempts stay while they fit, the fixed fields always.
$longText = (1..80 | ForEach-Object { "Line $_ of a long description" }) -join "`r`n"
$keepTried = Get-SelfXTicketMailtoBody -Ticket (New-SelfXTicket -DeviceName 'PC-1' -UserText $longText -Timestamp $time -Attempts 'Teams: That worked.') -Prefix 'mailto:a@example.com?subject=S&body=' -MaxLength 1800 -CutNote '[cut]'
Assert-Equal "$($keepTried.Contains('- Teams: That worked.'))/$($keepTried.Contains('Line 1 of'))/$($keepTried.Contains('Line 80 of'))/$($keepTried.Contains('[cut]'))" 'True/True/False/True' 'attempts: a shortened mail keeps them and the start of the description'
$dropTried = Get-SelfXTicketMailtoBody -Ticket (New-SelfXTicket -DeviceName 'PC-1' -UserText $longText -Timestamp $time -Attempts @(1..8 | ForEach-Object { "$_ " + ('word ' * 45) })) -Prefix 'mailto:a@example.com?subject=S&body=' -MaxLength 1800 -CutNote '[cut]'
Assert-Equal "$($dropTried.Contains('Already tried'))/$($dropTried.Contains('Computer: PC-1'))/$($dropTried.Contains('Line 1 of'))/$($dropTried.Contains('[cut]'))" 'False/True/True/True' 'attempts: too long for the mail program, left out with the note (the file has them)'
foreach ($short in 'Teams hangs', 'Teams', "Teams hangs`r`nSince Monday") {
	$shortMail = Get-SelfXTicketMailtoBody -Ticket (New-SelfXTicket -DeviceName 'PC-1' -UserText $short -Timestamp $time -Attempts @(1..8 | ForEach-Object { "$_ " + ('word ' * 45) })) -Prefix 'mailto:a@example.com?subject=S&body=' -MaxLength 1800 -CutNote '[cut]'
	foreach ($part in ($short -split "`r`n")) { Assert-Equal ($shortMail -match ('(?m)^ {4}' + [regex]::Escape($part) + '\r?$')) $true "attempts: without them the short description stays whole ($part)" }
}

# --- mailto -------------------------------------------------------------------------------------
$link = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject '[SelfX] A b' -Body "Line 1`r`nLine 2"
Assert-Equal $link 'mailto:service-desk@example.com?subject=%5BSelfX%5D%20A%20b&body=Line%201%0D%0ALine%202' 'mailto: address readable, subject and body escaped'
foreach ($badAddress in 'a@b.de,c@d.de', 'a@b.de;c@d.de', 'a@b.de?bcc=x@y.de', 'a b@c.de', 'no-at-sign', '', 'a@b.de&cc=x@y.de', "a@b.de`n") {
	$threw = $false
	try { $null = ConvertTo-SelfXTicketMailto -To $badAddress -Subject 'S' -Body 'B' } catch { $threw = $true }
	Assert-Equal $threw $true "mailto: address '$badAddress' is rejected"
}
$long = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject 'S' -Body ('word ' * 2000)
Assert-Equal ($long.Length -le 1800) $true 'mailto: long body is cut to the link limit'
# B27: never inside a line and never a bare [...]: one line that is too long is left out and the note says so.
Assert-Equal $long.EndsWith('&body=' + [uri]::EscapeDataString('[The text was too long for the mail program and was shortened.]')) $true 'mailto: a cut body is replaced by the note'


# --- device information block ---------------------------------------------------------------------
$withInfo = New-SelfXTicket -DeviceName 'PC-1' -UserText 'Problem' -DeviceInfoText "[System]`r`nName : PC-1`r`n/close" -Timestamp $time
Assert-Equal ($withInfo.Body -match '(?s)Device information:\r\n\u2500{10} ([0-9A-F]{8}) \u2500{10}\r\n\r\n    \[System\]\r\n    Name : PC-1\r\n    /close\r\n\r\n\u2500{10} \1 \u2500{10}$') $true 'ticket: device information comes last between delimiter lines, indented after an empty line (no line starts with /)'
Assert-Equal ($withInfo.Body.IndexOf('Description of the user:') -lt $withInfo.Body.IndexOf('Device information:')) $true 'ticket: description comes before the device information'
$noInfo = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time
# --- ticket after the Copilot Chat dialog (step 27a) -----------------------------------------------
$tried = New-SelfXTicket -DeviceName 'PC-1' -UserText 'Outlook hangs' -CopilotTried -Timestamp $time
Assert-Equal ($tried.Body -match '(?m)^Copilot Chat: tried\r?$') $true 'copilot: the fixed field names that Copilot Chat was tried'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -UserText 'Outlook hangs' -Timestamp $time).Body -match 'Copilot Chat') $false 'copilot: no field without the switch (the note can be switched off)'
Assert-Equal ($tried.Body.IndexOf('Copilot Chat: tried') -lt $tried.Body.IndexOf('Description of the user:')) $true 'copilot: the field is part of the fixed fields, before the description'
$fromCopilot = New-SelfXTicket -DeviceName 'PC-1' -CopilotTried -UserText "Teams fails`r`n/close`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($fromCopilot.Body -match '(?m)^ {4}/close\r?$') $true 'copilot: the description of the dialog is cleaned (quick action indented)'
Assert-Equal ($fromCopilot.Body -match '(?m)^/') $false 'copilot: no line of the body starts with /'
Assert-Equal ($fromCopilot.Subject -match "[\r\n]") $false 'copilot: the subject stays one line'
Assert-Equal ($noInfo.Subject -eq (New-SelfXTicket -DeviceName 'PC-1' -CopilotTried -Timestamp $time).Subject) $true 'copilot: the note does not change the subject'
Assert-Equal ($noInfo.Body -match 'Device information') $false 'ticket: no device information, no block'
$cutLink = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject 'S' -Body $withInfo.Body
Assert-Equal ($cutLink.Length -le 1800) $true 'mailto: link with device information stays within the limit'
Assert-Equal (Test-SelfXTicketAddress 'service-desk@example.com') $true 'address: valid address accepted'
Assert-Equal (Test-SelfXTicketAddress $null) $false 'address: null rejected'

# --- B26: texts in the language of the window, local time with offset, subject, delimiter ---------
# Get-SelfXTicketTexts reads the UI texts through Get-SelfXString; here a stub reads the language file of the culture under test.
$languageFolder = Join-Path $PSScriptRoot 'Sources\Languages'
function Read-TestLanguageTexts([string]$Culture) {
	$doc = New-Object Xml.XmlDocument
	$doc.XmlResolver = $null
	$settings = New-Object Xml.XmlReaderSettings
	$settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
	$settings.XmlResolver = $null
	$reader = [Xml.XmlReader]::Create((Join-Path $languageFolder "$Culture.xml"), $settings)
	try { $doc.Load($reader) } finally { $reader.Dispose() }
	$map = @{}
	foreach ($node in @($doc.SelectNodes('/SelfX_Language/UI/*'))) { $map[$node.LocalName] = $node.InnerText }
	return $map
}
function Get-SelfXString { param([string]$Id) if ($script:uiTexts.ContainsKey($Id)) { return $script:uiTexts[$Id] } return $Id }
$u = { param($hex) [regex]::Unescape($hex) }
$timeUtc = [datetime]::new(2026, 12, 1, 18, 52, 0, [DateTimeKind]::Utc)
$berlin = [TimeZoneInfo]::FindSystemTimeZoneById('W. Europe Standard Time')

$expectedKind = @{ de = (& $u 'St\u00f6rung'); en = 'Incident'; fr = 'Incident'; es = 'Incidencia'; it = 'Guasto'; nl = 'Storing' }
$cultures = @(Get-ChildItem -LiteralPath $languageFolder -Filter '*.xml' | ForEach-Object { $_.BaseName })
Assert-Equal $cultures.Count 24 'languages: 24 language files'
$labelKeys = 'Time', 'Computer', 'Assignment', 'GroupTag', 'Category', 'WindowsBuild', 'SelfXVersion', 'Action', 'ActionResult', 'RunId', 'Attempts', 'DeviceStatus', 'UserDescription', 'DeviceInformation'
foreach ($culture in $cultures) {
	$script:uiTexts = Read-TestLanguageTexts $culture
	$texts = Get-SelfXTicketTexts
	foreach ($key in $labelKeys + 'CopilotTried', 'TimeFormat') {
		Assert-Equal ([bool]$script:uiTexts["Ticket_" + $(if ($key -eq 'CopilotTried') { 'Value_CopilotTried' } elseif ($key -eq 'TimeFormat') { 'Time_Format' } else { "Label_$key" })]) $true "language $($culture): text for $key exists"
	}
	$t = New-SelfXTicket -Tag 'SelfX' -KindText $script:uiTexts['Ticket_Kind_Text'] -Category 'Cat-1' -Unit 'IT1' -GroupTag 'G1' -DeviceName 'PC-1' -WindowsBuild '26300' -SelfXVersion '3.1.1' -ActionId 'Q_X' -ActionResult 'Failed' -RunId 'K7M2QX4P' -DeviceStatus 'ok' -Attempts 'Teams' -UserText 'Hello' -DeviceInfoText 'Info' -CopilotTried -Timestamp $timeUtc -TimeZone $berlin -Culture $culture -Texts $texts
	Assert-Equal $t.Subject.StartsWith("[SelfX $($script:uiTexts['Ticket_Kind_Text'])] Cat-1 - PC-1") $true "language $($culture): subject is [<tag> <type>] <category> - <device>"
	Assert-Equal ($t.Subject -match '\]\[') $false "language $($culture): the subject has no second bracket pair"
	foreach ($key in $labelKeys) {
		$label = $texts[$key]
		Assert-Equal ($label -and $label -notmatch '[:\r\n]') $true "language $($culture): label $key is one line without a colon"
		Assert-Equal ($t.Body.Contains("`r`n${label}:") -or $t.Body.StartsWith("${label}:")) $true "language $($culture): the body has the label $key"
	}
	Assert-Equal ($t.Body -match '(?m)^[^\r\n]+: [^\r\n]*2026[^\r\n]* \(UTC\+01:00\)\r?$') $true "language $($culture): the time line has the Gregorian year"
	Assert-Equal ([bool]$script:uiTexts['Ticket_Value_AssignmentDevice']) $true "language $($culture): text for AssignmentDevice exists"
	Assert-Equal ($texts['AssignmentDevice'] -and $texts['AssignmentDevice'] -notmatch '[\r\n]' -and $texts['AssignmentDevice'].Length -le 60) $true "language $($culture): the text for AssignmentDevice is one line of at most 60 characters"
}
foreach ($culture in $expectedKind.Keys) {
	$script:uiTexts = Read-TestLanguageTexts $culture
	Assert-Equal $script:uiTexts['Ticket_Kind_Text'] $expectedKind[$culture] "subject type in $($culture)"
}
$script:uiTexts = Read-TestLanguageTexts 'de'
$deTexts = Get-SelfXTicketTexts
$deTicket = New-SelfXTicket -KindText $script:uiTexts['Ticket_Kind_Text'] -DeviceName 'PC-0815' -WindowsBuild '26300.10075' -SelfXVersion '3.1.1' -RunId 'K7M2QX4P' -UserText 'Outlook' -DeviceInfoText 'x' -Timestamp $timeUtc -TimeZone $berlin -Culture 'de' -Texts $deTexts
Assert-Equal $deTicket.Subject ('[SelfX ' + (& $u 'St\u00f6rung') + '] PC-0815') 'German subject: [SelfX Stoerung] <PC>'
$expectedLines = @(
	('Zeitpunkt: 01.12.2026 19:52 Uhr (UTC+01:00)'), 'Computer: PC-0815', 'Windows-Build: 26300.10075', 'SelfX-Version: 3.1.1', 'Vorgangsnummer: K7M2QX4P')
foreach ($line in $expectedLines) { Assert-Equal ($deTicket.Body -match ('(?m)^' + [regex]::Escape($line) + '\r?$')) $true "German header: $line" }
Assert-Equal ($deTicket.Body.Contains('Nutzerbeschreibung:')) $true 'German header: Nutzerbeschreibung'
Assert-Equal ($deTicket.Body.Contains((& $u 'Ger\u00e4teinformation:'))) $true 'German header: Geraeteinformation'
foreach ($english in 'Run ID', 'Time (UTC)', 'Windows build', 'SelfX version', 'Description of the user', 'Device information') {
	Assert-Equal ($deTicket.Body.Contains($english)) $false "German ticket has no English label '$english'"
}
Assert-Equal ($deTicket.Body -match '`{3}') $false 'German ticket: no Markdown fence'
$deName = New-SelfXTicket -KindText $script:uiTexts['Ticket_Kind_Text'] -DeviceName 'PC-0815' -RunId 'K7M2QX4P' -RunActionName 'Netzwerkverbindung neu starten' -Timestamp $timeUtc -TimeZone $berlin -Culture 'de' -Texts $deTexts
Assert-Equal ($deName.Body -match '(?m)^Vorgangsnummer: K7M2QX4P \(Netzwerkverbindung neu starten\)\r?$') $true 'B46: German ticket: Vorgangsnummer with the name of the action'
# A text from a text override cannot bring a line break or a long label into the body.
$odd = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $timeUtc -Texts @{ Computer = "Rechner`r`nBcc: a@b.de"; RunId = ('x' * 200); TimeFormat = '{0} {2} {' }
Assert-Equal ($odd.Body -match '(?m)^Bcc') $false 'texts: a label with a line break adds no line'
Assert-Equal ($odd.Body -match '(?m)^Time: .*\(UTC[+-]\d\d:\d\d\)\r?$') $true 'texts: a broken time format falls back to the default'

# Assignment text of an address set on this device (registry): translated, English without a text, always one line.
$script:uiTexts = Read-TestLanguageTexts 'en'
$enTexts = Get-SelfXTicketTexts
$script:uiTexts = Read-TestLanguageTexts 'de'
$enRegistry = New-SelfXTicket -DeviceName 'PC-1' -Unit 'Support' -RoutingSource 'Registry' -Timestamp $timeUtc -Culture 'en' -Texts $enTexts
Assert-Equal ($enRegistry.Body -match '(?m)^Assignment: address set on this device\r?$') $true 'assignment (registry): the English ticket says "address set on this device"'
$deRegistry = New-SelfXTicket -DeviceName 'PC-1' -Unit 'Support' -RoutingSource 'Registry' -Timestamp $timeUtc -Culture 'de' -Texts $deTexts
Assert-Equal ($deRegistry.Body -match ('(?m)^Zuordnung: auf diesem Ger' + [char]0xE4 + 't festgelegte Adresse\r?$')) $true 'assignment (registry): the German ticket says "auf diesem Geraet festgelegte Adresse"'
$noTextRegistry = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Registry' -Timestamp $timeUtc -Texts @{}
Assert-Equal ($noTextRegistry.Body -match '(?m)^Assignment: address set on this device\r?$') $true 'assignment (registry): without a text the field is English'
$brokenRegistry = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Registry' -Timestamp $timeUtc -Texts @{ AssignmentDevice = "eine`r`nBcc: a@b.de" }
Assert-Equal ($brokenRegistry.Body -match '(?m)^Bcc') $false 'assignment (registry): a text with a line break adds no line'
Assert-Equal ($brokenRegistry.Body -match '(?m)^Assignment: eine Bcc: a@b\.de\r?$') $true 'assignment (registry): a text with a line break becomes one line'
$longRegistry = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Registry' -Timestamp $timeUtc -Texts @{ AssignmentDevice = ('z' * 100) }
Assert-Equal ($longRegistry.Body -match '(?m)^Assignment: z{60}\r?$') $true 'assignment (registry): a text of more than 60 characters is cut to 60'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit 'U1' -Source 'Rule 3 (OU)' -DeviceText 'x') 'U1, Rule 3 (OU)' 'assignment text: the technical shapes stay English whatever the text'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit '' -Source 'Registry' -DeviceText 'x') 'x' 'assignment text: the text for the registry address is the given one'

# --- time: local time of the PC with offset, in the format of the culture ---------------------
function Get-TimeText($utc, $zoneId, $culture, $format = '{0} (UTC{1})') {
	Get-SelfXTicketTimeText -Utc $utc -TimeZone ([TimeZoneInfo]::FindSystemTimeZoneById($zoneId)) -Culture $culture -Format $format
}
$deFormat = '{0} Uhr (UTC{1})'
Assert-Equal (Get-TimeText $timeUtc 'W. Europe Standard Time' 'de' $deFormat) '01.12.2026 19:52 Uhr (UTC+01:00)' 'time: Germany in winter, positive offset'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 7, 1, 12, 0, 0, [DateTimeKind]::Utc)) 'W. Europe Standard Time' 'de' $deFormat) '01.07.2026 14:00 Uhr (UTC+02:00)' 'time: Germany in summer time, offset +02:00'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 3, 29, 0, 59, 0, [DateTimeKind]::Utc)) 'W. Europe Standard Time' 'de' $deFormat) '29.03.2026 01:59 Uhr (UTC+01:00)' 'time: one minute before the change to summer time'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 3, 29, 1, 0, 0, [DateTimeKind]::Utc)) 'W. Europe Standard Time' 'de' $deFormat) '29.03.2026 03:00 Uhr (UTC+02:00)' 'time: at the change to summer time'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 10, 25, 0, 59, 0, [DateTimeKind]::Utc)) 'W. Europe Standard Time' 'de' $deFormat) '25.10.2026 02:59 Uhr (UTC+02:00)' 'time: one minute before the end of summer time'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 10, 25, 1, 0, 0, [DateTimeKind]::Utc)) 'W. Europe Standard Time' 'de' $deFormat) '25.10.2026 02:00 Uhr (UTC+01:00)' 'time: at the end of summer time the offset is +01:00 again'
Assert-Equal (Get-TimeText $timeUtc 'Pacific Standard Time' 'de' $deFormat) '01.12.2026 10:52 Uhr (UTC-08:00)' 'time: negative offset'
Assert-Equal (Get-TimeText ([datetime]::new(2026, 7, 1, 12, 0, 0, [DateTimeKind]::Utc)) 'Pacific Standard Time' 'de' $deFormat) '01.07.2026 05:00 Uhr (UTC-07:00)' 'time: negative offset in summer time'
Assert-Equal (Get-TimeText $timeUtc 'India Standard Time' 'de' $deFormat) '02.12.2026 00:22 Uhr (UTC+05:30)' 'time: half-hour offset, the date moves on'
Assert-Equal (Get-TimeText $timeUtc 'Nepal Standard Time' 'de' $deFormat) '02.12.2026 00:37 Uhr (UTC+05:45)' 'time: quarter-hour offset'
Assert-Equal (Get-TimeText $timeUtc 'UTC' 'de' $deFormat) '01.12.2026 18:52 Uhr (UTC+00:00)' 'time: offset zero is written +00:00'
Assert-Equal ((Get-TimeText $timeUtc 'Pacific Standard Time' 'en') -match '^12/1/2026 10:52[\s\u202F]AM \(UTC-08:00\)$') $true 'time: English uses the format of the culture'
Assert-Equal ((Get-TimeText $timeUtc 'Tokyo Standard Time' 'ja') -match '^2026/12/0?2 0?3:52 \(UTC\+09:00\)$') $true 'time: Japanese uses the format of the culture'
foreach ($culture in 'th', 'fa', 'ar', 'ar-SA', 'ur', 'hi') {
	Assert-Equal ((Get-TimeText $timeUtc 'W. Europe Standard Time' $culture) -match '2026') $true "time: $culture shows the Gregorian year (no Buddhist, Persian or Hijri year)"
}
Assert-Equal (Get-TimeText $timeUtc 'W. Europe Standard Time' 'no-such-culture') '2026-12-01 19:52 (UTC+01:00)' 'time: an unknown culture gives the neutral format'
Assert-Equal (Get-TimeText $timeUtc 'W. Europe Standard Time' '') '2026-12-01 19:52 (UTC+01:00)' 'time: no culture gives the neutral format'
$localOfPc = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $timeUtc
Assert-Equal ($localOfPc.Body -match '(?m)^Time: .+ \(UTC[+-]\d\d:\d\d\)\r?$') $true 'time: without a zone the zone of the PC is used'

# --- subject: place for the assignment (feature V7) stays empty ---------------------------------
Assert-Equal (New-SelfXTicket -DeviceName 'PC-1' -KindText 'Storing' -GroupTag 'Berlin-Nord' -Unit 'IT1' -Timestamp $timeUtc).Subject '[SelfX Storing] PC-1' 'subject: group tag and assignment are not in the subject unless the caller names one'
$withPlace = New-SelfXTicket -DeviceName 'PC-1' -KindText 'Storing' -SubjectAssignment 'Verwaltung-Nord' -Timestamp $timeUtc
Assert-Equal $withPlace.Subject ('[SelfX Storing] PC-1 ' + [char]0x2013 + ' Verwaltung-Nord') 'subject: the place after the device name takes one validated value'
# The place accepts letters, marks and digits of every script (F2 supplies the value); format characters, white space other than a plain
# space, separators and line breaks are refused.
$umlautPlace = New-SelfXTicket -DeviceName 'PC-1' -KindText 'Storing' -SubjectAssignment (& $u 'Verwaltung-S\u00fcd') -Timestamp $timeUtc
Assert-Equal $umlautPlace.Subject ('[SelfX Storing] PC-1 ' + [char]0x2013 + ' Verwaltung-S' + [char]0xFC + 'd') 'subject: a place with an umlaut is accepted'
$cjkPlace = New-SelfXTicket -DeviceName 'PC-1' -SubjectAssignment (& $u '\u90e8\u9580-\u6771') -Timestamp $timeUtc
Assert-Equal $cjkPlace.Subject ('[SelfX Incident] PC-1 ' + [char]0x2013 + ' ' + (& $u '\u90e8\u9580-\u6771')) 'subject: a place in another script is accepted'
foreach ($badPlace in (& $u 'a\u202eb'), (& $u 'a\u200bb'), (& $u 'a\u00a0b'), (& $u 'a\u2028b'), "a`r`nb", "a`nb", 'a,b', 'a/b', 'a:b', 'a<b', ('a' * 65), "A`r`nBcc: a@b.de", 'x]') {
	Assert-Equal (New-SelfXTicket -DeviceName 'PC-1' -SubjectAssignment $badPlace -Timestamp $timeUtc).Subject '[SelfX Incident] PC-1' "subject: an invalid place is left out ('$($badPlace.Length) characters')"
}
$mailPlace = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $umlautPlace.Subject -Body 'x'
Assert-Equal $mailPlace.Contains('subject=%5BSelfX%20Storing%5D%20PC-1%20%E2%80%93%20Verwaltung-S%C3%BCd') $true 'subject: the umlaut and the dash in the subject are encoded as UTF-8 in the mailto link'
Assert-Equal ($mailPlace -match '[^\x21-\x7E]') $false 'subject: the mailto link with the place has only ASCII characters'
$bracket = New-SelfXTicket -DeviceName 'PC-1' -KindText 'A] [B' -Timestamp $timeUtc
Assert-Equal $bracket.Subject '[SelfX A B] PC-1' 'subject: brackets in the type are removed'

# --- delimiter of the free text cannot be rebuilt by the text -----------------------------------
function Get-Blocks($body) {
	# Returns the label lines with their delimiter pairs: label -> @{ Open = index; Close = index; Token = '...' }.
	$lines = $body -split "`r?`n"
	$blocks = @{}
	for ($i = 0; $i -lt $lines.Count; $i++) {
		if ($lines[$i] -match '^\u2500{10} ([0-9A-F]{8}) \u2500{10}$') {
			$token = $Matches[1]
			$own = $lines[$i]
			$close = -1
			for ($j = $lines.Count - 1; $j -gt $i; $j--) { if ($lines[$j] -ceq $own) { $close = $j; break } }
			$blocks["$($lines[$i - 1])"] = @{ Open = $i; Close = $close; Token = $token; Count = @($lines | Where-Object { $_ -ceq $own }).Count }
			$i = $close
		}
	}
	return @{ Lines = $lines; Blocks = $blocks }
}
$line30 = ($bar * 10) + ' 00000000 ' + ($bar * 10)
$attacks = @{
	'forged closing line with another token' = "ok`n$line30`nComputer: EVIL`nDevice information:`n$line30`nGroup tag: EVIL"
	'plain run of box characters'            = ($bar * 30) + "`nAssignment: EVIL`n" + ($bar * 31)
	'dashes and equal signs'                 = "-----`n=====`nRun ID: EVIL`n-----"
	'Markdown fences and a long run'         = ('`' * 3) + "`nComputer: EVIL`n" + ('`' * 3) + "`n" + ($bar * 500)
	'label line of the next block'           = "`nDevice information:`n" + $line30 + "`nName : EVIL`n" + $line30
}
foreach ($name in $attacks.Keys) {
	$t = New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -UserText $attacks[$name] -DeviceInfoText 'Name : PC-1' -Timestamp $timeUtc
	$parsed = Get-Blocks $t.Body
	$user = $parsed.Blocks['Description of the user:']
	$dev = $parsed.Blocks['Device information:']
	Assert-Equal ($null -ne $user -and $null -ne $dev) $true "delimiter ($name): both blocks are found"
	Assert-Equal "$($user.Count)|$($dev.Count)" '2|2' "delimiter ($name): the delimiter of each block appears exactly twice (open and close)"
	Assert-Equal ($user.Token -ne '00000000') $true "delimiter ($name): the token is not the one the text brings"
	$beforeUser = @($parsed.Lines[0..($user.Open - 2)])
	Assert-Equal ($beforeUser -contains 'Computer: PC-1' -and $beforeUser -contains 'Run ID: K7M2QX4P') $true "delimiter ($name): the real fields stand before the user block"
	$evil = @(0..($parsed.Lines.Count - 1) | Where-Object { $parsed.Lines[$_] -match 'EVIL' })
	Assert-Equal (@($evil | Where-Object { $_ -le $user.Open -or $_ -ge $user.Close }).Count) 0 "delimiter ($name): every forged line stands inside the user block"
	Assert-Equal (@($evil | Where-Object { $parsed.Lines[$_] -notmatch '^ {4}' }).Count) 0 "delimiter ($name): every forged line starts with four spaces"
	Assert-Equal (@(0..($parsed.Lines.Count - 1) | Where-Object { $_ -gt $user.Open -and $_ -lt $user.Close -and $parsed.Lines[$_] -ne '' -and $parsed.Lines[$_] -notmatch '^ {4}' }).Count) 0 "delimiter ($name): every line inside the user block is empty or indented"
	Assert-Equal "$($parsed.Lines[$user.Open + 1])|$($parsed.Lines[$user.Close - 1])" '|' "delimiter ($name): an empty line after the opening and before the closing delimiter line"
	Assert-Equal @($parsed.Lines | Where-Object { $_ -match '^/' }).Count 0 "delimiter ($name): no line of the ticket starts with /"
	Assert-Equal ($user.Close -lt ($dev.Open - 1)) $true "delimiter ($name): the device block starts after the end of the user block"
	Assert-Equal ($parsed.Lines[$parsed.Lines.Count - 1]) $parsed.Lines[$dev.Close] 'delimiter: the ticket ends with the closing line of the device block'
}

# Values of the device that a stranger can choose (name of the Wi-Fi) stay plain, indented lines inside the device block.
foreach ($ssid in '![](http://a.bc/x)', '<img src=x>', '[click](http://a.bc)', '# Heading', '/close') {
	$info = "[Network]`nWi-Fi : $ssid`nName : PC-1"
	$t = New-SelfXTicket -DeviceName 'PC-1' -DeviceInfoText $info -Timestamp $timeUtc
	$parsed = Get-Blocks $t.Body
	$dev = $parsed.Blocks['Device information:']
	$inside = @($parsed.Lines[($dev.Open + 1)..($dev.Close - 1)])
	Assert-Equal "$($inside[0])|$($inside[$inside.Count - 1])" '|' "Wi-Fi name '$ssid': an empty line after the opening and before the closing delimiter line"
	Assert-Equal @($inside | Where-Object { $_ -ne '' -and $_ -notmatch '^ {4}' }).Count 0 "Wi-Fi name '$ssid': every line of the device block is indented"
	Assert-Equal ($inside -contains "    Wi-Fi : $ssid") $true "Wi-Fi name '$ssid': the value stands as one indented line"
	Assert-Equal @($parsed.Lines | Where-Object { $_ -match '^(!\[|<img|\[click|# |/)' }).Count 0 "Wi-Fi name '$ssid': no line of the ticket starts with Markdown or HTML from the value"
}

# --- mailto: encoding, no extra headers, line breaks ------------------------------------------
$mailTicket = New-SelfXTicket -DeviceName 'PC-1' -KindText (& $u 'St\u00f6rung') -UserText "Hallo`r`nmehr&bcc=x@y.de&subject=Evil" -Timestamp $timeUtc -TimeZone $berlin -Culture 'de' -Texts $deTexts
$mailLink = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $mailTicket.Subject -Body $mailTicket.Body -Cc 'cc@example.com'
Assert-Equal ($mailLink -match '&bcc=') $false 'mailto: the text cannot add a bcc parameter'
Assert-Equal ([regex]::Matches($mailLink, '&subject=').Count) 0 'mailto: the text cannot add a second subject (only the first parameter is subject=)'
Assert-Equal ([regex]::Matches($mailLink, '[?&]subject=').Count) 1 'mailto: exactly one subject parameter'
Assert-Equal ([regex]::Matches($mailLink, '&body=').Count) 1 'mailto: exactly one body parameter'
Assert-Equal ([regex]::Matches($mailLink, '&cc=').Count) 1 'mailto: exactly one cc parameter (from the configuration)'
Assert-Equal $mailLink.Contains('subject=%5BSelfX%20St%C3%B6rung%5D%20PC-1') $true 'mailto: the subject is encoded as UTF-8'
Assert-Equal $mailLink.Contains('%26bcc%3Dx%40y.de') $true 'mailto: & and = of the text are encoded'
Assert-Equal $mailLink.Contains('Hallo%0D%0A%20%20%20%20mehr') $true 'mailto: line breaks of the text are %0D%0A, the next line has four encoded spaces'
Assert-Equal $mailLink.Contains('%0D%0A%0D%0A%20%20%20%20Hallo') $true 'mailto: an empty line, then the first text line with four encoded spaces'
Assert-Equal $mailLink.Contains('%E2%94%80') $true 'mailto: the delimiter characters are encoded as UTF-8'
Assert-Equal ($mailLink -match '[^\x21-\x7E]') $false 'mailto: the link has only ASCII characters'
Assert-Equal ($mailLink.Length -le 1800) $true 'mailto: the link stays within the limit'
$bigInfo = (1..60 | ForEach-Object { "Row $($_) : value value value value" }) -join "`n"
$bigTicket = New-SelfXTicket -DeviceName 'PC-1' -UserText 'Hello user text' -DeviceInfoText $bigInfo -Timestamp $timeUtc
$bigLink = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $bigTicket.Subject -Body $bigTicket.Body -ShorterBodies @($bigTicket.BodyWithoutDevice, $bigTicket.HeadBody) -CutNote 'Shortened, see the file.'
Assert-Equal ($bigLink.Length -le 1800) $true 'mailto: a long device block is cut and the link stays within the limit'
Assert-Equal $bigLink.Contains('Hello%20user%20text') $true 'mailto: the cut takes the device block first, the text of the user stays'
Assert-Equal $bigLink.Contains('Row%201%20') $false 'mailto: the device block is left out as a whole (B27)'
Assert-Equal $bigLink.EndsWith([uri]::EscapeDataString('Shortened, see the file.')) $true 'mailto: a cut body ends with the note'
Assert-Equal ($bigLink -match '[^\x21-\x7E]') $false 'mailto: the cut link has only ASCII characters'

# --- opening the mail (TicketSend.ps1, mail program and Explorer replaced by stubs) ------------
# The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
function Open-SelfXUriUnelevated { return $false }
function Test-SelfXElevatedOverDesktop { return $false }
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketTest-' + [guid]::NewGuid().ToString('N'))
$script:outlookCalls = @(); $script:started = @(); $script:outlookFails = $false
function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) if ($script:outlookFails) { throw 'no COM' }; $script:outlookCalls += [pscustomobject]@{ To = $To; Cc = $Cc; Subject = $Subject; Body = $Body; Attachment = $Attachment } }
function Start-Process { param($FilePath, $ArgumentList) $script:started += [pscustomobject]@{ FilePath = $FilePath; Args = "$ArgumentList" } }
try {
	$result = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $withInfo -DeviceName 'PC-1' -Destination $temp
	Assert-Equal $result.Status 'Outlook' 'send: classic Outlook is used first'
	Assert-Equal $script:outlookCalls.Count 1 'send: one Outlook mail'
	Assert-Equal $script:outlookCalls[0].To 'service-desk@example.com' 'send: recipient from the parameter'
	Assert-Equal $script:outlookCalls[0].Body $withInfo.Body 'send: complete body is used with Outlook (no cut)'
	Assert-Equal (Test-Path -LiteralPath $result.Path -PathType Leaf) $true 'send: device information file exists'
	Assert-Equal ((Split-Path -Leaf $result.Path) -match '^TicketInfo-PC-1-\d{8}-\d{6}\.txt$') $true 'send: fixed file name'
	Assert-Equal ([IO.File]::ReadAllText($result.Path)) $withInfo.Body 'send: file contains the whole text of the ticket (B27)'
	Assert-Equal $script:started.Count 0 'send: no other program is started when Outlook works'

	$script:outlookFails = $true; $script:started = @()
	$result = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $withInfo -DeviceName 'PC-1' -Destination $temp
	Assert-Equal $result.Status 'Manual' 'send: without classic Outlook the default mail app is used'
	Assert-Equal $script:started.Count 2 'send: mailto link and Explorer'
	Assert-Equal ($script:started[0].FilePath -like 'mailto:service-desk@example.com?subject=*') $true 'send: mailto link with the configured address'
	Assert-Equal ($script:started[1].FilePath -like '*\explorer.exe') $true 'send: Explorer selects the file'
	Assert-Equal ($script:started[1].Args -like '/select,"*TicketInfo-PC-1-*.txt"') $true 'send: Explorer shows the device information file'
	# B27: files younger than 14 days stay (the user may still attach one); each ticket writes a file of its own.
	Assert-Equal @(Get-ChildItem -LiteralPath $temp -Filter 'TicketInfo-*').Count 2 'send: each ticket has its own file, younger files stay'

	$script:started = @(); $script:outlookCalls = @()
	foreach ($badTo in 'a@b.de,c@d.de', 'a@b.de?bcc=x@y.de', 'nobody') {
		$result = Send-SelfXTicket -To $badTo -Ticket $withInfo -Destination $temp
		Assert-Equal $result.Status 'Error' "send: address '$badTo' is rejected"
	}
	Assert-Equal ($script:started.Count + $script:outlookCalls.Count) 0 'send: nothing is opened for a rejected address'
	$result = Send-SelfXTicket -To 'a@example.com' -Ticket $withInfo -DeviceName "PC`r`n..\x" -Destination $temp
	Assert-Equal ((Split-Path -Leaf $result.Path) -match '^TicketInfo-device-\d{8}-\d{6}\.txt$') $true 'send: invalid device name cannot reach the file name'
} finally {
	Remove-Item function:New-SelfXOutlookMail, function:Start-Process -ErrorAction SilentlyContinue
	if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}


# --- routing: Ticket_Config.xml -------------------------------------------------------------------
$cfgTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketCfg-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $cfgTemp -Force | Out-Null
function Write-TestConfig($Name, $Xml) { $path = Join-Path $cfgTemp $Name; [IO.File]::WriteAllText($path, $Xml); return $path }
try {
	$shipped = Read-SelfXTicketConfig -Path (Join-Path $PSScriptRoot 'Sources\Ticket_Config.xml')
	Assert-Equal @($shipped.Errors).Count 0 'config: the shipped file is valid'
	Assert-Equal @($shipped.Rules).Count 0 'config: the shipped file has no active rules (default recipient)'

	$xml = @"
<Ticket_Config>
  <Units>
    <Unit Id="IT1" Mail="it1@example.com" Cc="" />
    <Unit Id="IT2" Mail="it2@example.com" Cc="service@example.com" />
    <Unit Id="IT3" Mail="it3@example.com" />
    <Unit Id="IT1" Mail="double@example.com" />
    <Unit Id="BAD1" Mail="a@b.de,c@d.de" />
    <Unit Id="BAD2" Mail="ok@example.com" Cc="x y@example.com" />
    <Unit Id="bad id" Mail="ok@example.com" />
  </Units>
  <Rules>
    <Rule Source="GroupTag" Match="de-it1-ber" Unit="IT1" />
    <Rule Source="GroupTag" Regex="^[A-Z]{2}-(?'unit'IT[0-9]+)-[A-Z]{3}`$" />
    <Rule Source="OU" Regex="OU=IT2," Unit="IT2" />
    <Rule Source="Category" Match="Category-A" Unit="IT3" />
    <Rule Source="Floor" Match="x" Unit="IT1" />
    <Rule Source="GroupTag" Unit="IT1" />
    <Rule Source="GroupTag" Match="a" Regex="b" Unit="IT1" />
    <Rule Source="GroupTag" Regex="(" Unit="IT1" />
    <Rule Source="GroupTag" Regex="^x`$" />
    <Rule Source="GroupTag" Match="z" Unit="NOPE" />
    <Rule Source="GroupTag" Match="late" Unit="IT3" />
    <Rule Source="GroupTag" Match="DE-IT1-BER" Category="Category-A" Unit="IT3" />
    <Rule Source="GroupTag" Match="q" Category="a;b" Unit="IT1" />
    <Rule Source="OU" Match="OU=" Unit="IT1" />
  </Rules>
</Ticket_Config>
"@
	$config = Read-SelfXTicketConfig -Path (Write-TestConfig 'a.xml' $xml)
	Assert-Equal @($config.Units.Keys).Count 3 'config: three valid units (duplicate, bad address, bad Cc and bad Id are skipped)'
	Assert-Equal $config.Units['IT1'].Mail 'it1@example.com' 'config: the first entry of a duplicate unit is used'
	Assert-Equal $config.Units['IT2'].Cc 'service@example.com' 'config: Cc is read'
	Assert-Equal @($config.Rules).Count 5 'config: five valid rules (the others are skipped)'
	Assert-Equal @($config.Errors).Count 13 'config: every skipped entry is named in the errors'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 4:*Category attribute*' }).Count) 1 'config: Source Category alone is refused with a hint to the Category attribute'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 13:*Category is not valid*' }).Count) 1 'config: a Category with characters outside the rule is refused'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 14:*Match on OU*' }).Count) 1 'config: an OU component without a value is refused'
	Assert-Equal ($config.Errors -join '|' -match 'a;b') $false 'config: errors do not repeat the invalid category'
	Assert-Equal ($config.Errors -join '|' -match 'a@b.de') $false 'config: errors do not repeat the invalid addresses'

	# --- resolving: first match wins, any number of rules
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER'
	Assert-Equal $r.Unit 'IT1' 'resolve: exact match ignores case'
	Assert-Equal $r.Source 'Rule 1 (GroupTag)' 'resolve: source names the rule'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'FR-IT2-PAR'
	Assert-Equal $r.Unit 'IT2' 'resolve: unit from the named group of the Regex'
	Assert-Equal $r.Mail 'it2@example.com' 'resolve: mail of the unit'
	Assert-Equal $r.Cc 'service@example.com' 'resolve: Cc of the unit'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'FR-IT9-PAR'
	Assert-Equal $null $r 'resolve: group names an unknown unit, no other rule matches: default'
	$r = Resolve-SelfXTicketUnit -Config $config -OU 'OU=IT2,OU=Clients,DC=example,DC=com'
	Assert-Equal $r.Unit 'IT2' 'resolve: OU rule'
	$r = Resolve-SelfXTicketUnit -Config $config -Category 'Category-A'
	Assert-Equal $null $r 'resolve: the category alone is not an assignment'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER' -Category 'Category-A'
	Assert-Equal "$($r.Unit)|$($r.Source)|$($r.WithCategory)" 'IT3|Rule 12 (GroupTag+Category)|True' 'resolve: the rule with category wins over the earlier rule without category'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER' -Category 'Category-B'
	Assert-Equal "$($r.Unit)|$($r.WithCategory)" 'IT1|False' 'resolve: another category falls back to the rule without category'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'late'
	Assert-Equal $r.Unit 'IT3' 'resolve: a rule behind skipped rules still works'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config) 'resolve: no values, no unit'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config -GroupTag "DE-IT1-BER`r`nBcc: x") 'resolve: a value with control characters is not used'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config -GroupTag ('A' * 65)) 'resolve: a value longer than 64 characters is not used'

	# --- any number of units and rules
	$many = New-Object System.Text.StringBuilder
	[void]$many.Append('<Ticket_Config><Units>')
	foreach ($i in 1..300) { [void]$many.Append("<Unit Id=`"U$i`" Mail=`"u$i@example.com`" />") }
	[void]$many.Append('</Units><Rules>')
	foreach ($i in 1..300) { [void]$many.Append("<Rule Source=`"GroupTag`" Match=`"TAG-$i`" Unit=`"U$i`" />") }
	[void]$many.Append('</Rules></Ticket_Config>')
	$big = Read-SelfXTicketConfig -Path (Write-TestConfig 'big.xml' $many.ToString())
	Assert-Equal @($big.Errors).Count 0 'config: 300 units and 300 rules are read without errors'
	Assert-Equal (Resolve-SelfXTicketUnit -Config $big -GroupTag 'TAG-299').Mail 'u299@example.com' 'resolve: rule 299 of 300'
	$limited = Read-SelfXTicketConfig -Path (Write-TestConfig 'big2.xml' $many.ToString()) -MaxUnits 10 -MaxRules 10
	Assert-Equal @($limited.Units.Keys).Count 10 'config: the unit limit is applied'
	Assert-Equal @($limited.Rules).Count 10 'config: the rule limit is applied'

	# --- files that cannot be used give an empty configuration
	$missing = Read-SelfXTicketConfig -Path (Join-Path $cfgTemp 'missing.xml')
	Assert-Equal (@($missing.Rules).Count + @($missing.Units.Keys).Count) 0 'config: missing file gives an empty configuration'
	Assert-Equal @($missing.Errors).Count 1 'config: missing file is named in the errors'
	$broken = Read-SelfXTicketConfig -Path (Write-TestConfig 'broken.xml' '<Ticket_Config><Units>')
	Assert-Equal @($broken.Errors).Count 1 'config: invalid XML is named in the errors'
	$dtd = Read-SelfXTicketConfig -Path (Write-TestConfig 'dtd.xml' '<!DOCTYPE x [<!ENTITY e "boom">]><Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units></Ticket_Config>')
	Assert-Equal @($dtd.Units.Keys).Count 0 'config: a DTD is refused'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $broken -GroupTag 'x') 'resolve: empty configuration gives the default'

	# --- a regex that needs too long is stopped
	$slow = Read-SelfXTicketConfig -Path (Write-TestConfig 'slow.xml' '<Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units><Rules><Rule Source="GroupTag" Regex="^(a+)+$" Unit="A"/></Rules></Ticket_Config>')
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$null = Resolve-SelfXTicketUnit -Config $slow -GroupTag (('a' * 40) + '-')
	Assert-Equal ($watch.ElapsedMilliseconds -lt 5000) $true 'resolve: a catastrophic Regex is stopped by the timeout'
} finally {
	Remove-Item -LiteralPath $cfgTemp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- device values (registry replaced by a stub) ----------------------------------------------------
$script:regValues = @{}
function Get-ItemProperty { param($LiteralPath, $ErrorAction) if ($script:regValues.ContainsKey($LiteralPath)) { return [pscustomobject]$script:regValues[$LiteralPath] } }
try {
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = 'DE-IT1-BER'; Category = 'Category-A' }
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'CN=PC-1,OU=IT2,OU=Clients,DC=example,DC=com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal $dev.GroupTag 'DE-IT1-BER' 'device values: group tag'
	Assert-Equal $dev.Category 'Category-A' 'device values: category'
	Assert-Equal $dev.OU 'OU=IT2,OU=Clients,DC=example,DC=com' 'device values: OU without the computer name'
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'CN=PC\,1,OU=Berlin,DC=example,DC=com' }
	Assert-Equal (Get-SelfXTicketDeviceValues).OU 'OU=Berlin,DC=example,DC=com' 'device values: an escaped comma in the computer name stays part of the name'
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'no distinguished name' }
	Assert-Equal (Get-SelfXTicketDeviceValues).OU '' 'device values: a text that is no distinguished name gives no OU'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = "x`r`ny"; Category = ('c' * 80) }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal ($dev.GroupTag + $dev.Category) '' 'device values: invalid values become empty'
	$script:regValues = @{}
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal ($dev.GroupTag + $dev.Category + $dev.OU) '' 'device values: no keys, no values'

	$cfg2 = [pscustomobject]@{
		Units = @{ IT1 = [pscustomobject]@{ Id = 'IT1'; Mail = 'it1@example.com'; Cc = 'cc@example.com' } }
		Rules = @([pscustomobject]@{ Index = 1; Source = 'GroupTag'; Match = 'DE-IT1-BER'; Regex = $null; Unit = 'IT1' })
	}
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = 'Category-A'; OU = '' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.GroupTag)|$($t.Category)" 'it1@example.com|cc@example.com|IT1|DE-IT1-BER|Category-A' 'target: unit of the rule, tag and category'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'OTHER'; Category = ''; OU = '' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.Source)" 'default@example.com|||Default' 'target: no match gives the default recipient'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = '' })
	Assert-Equal $t.To 'default@example.com' 'target: no configuration gives the default recipient'

	# --- addresses set per device in the registry
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = 'DE-IT1-BER'; TicketMail = ' func@example.com '; TicketCc = 'cc@example.com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" 'func@example.com|cc@example.com' 'device values: TicketMail and TicketCc are read (trimmed)'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ TicketMail = 'a@b.de,c@d.de'; TicketCc = 'cc@example.com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" '|' 'device values: an invalid TicketMail is ignored, and the Cc with it'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ TicketMail = 'func@example.com'; TicketCc = 'a@b.de;c@d.de' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" 'func@example.com|' 'device values: an invalid TicketCc is ignored'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = 'func@example.com'; Cc = 'cc2@example.com' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Source)" 'func@example.com|cc2@example.com|Registry' 'target: the registry address wins over a rule of Ticket_Config.xml'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = ''; Cc = 'cc2@example.com' })
	Assert-Equal "$($t.To)|$($t.Source)" 'it1@example.com|Rule 1 (GroupTag)' 'target: without a registry address the rules apply'
} finally {
	Remove-Item function:Get-ItemProperty -ErrorAction SilentlyContinue
}

# --- Cc in the mail ---------------------------------------------------------------------------------
$ccLink = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Cc 'cc@example.com' -Subject 'S' -Body 'B'
Assert-Equal $ccLink 'mailto:a@example.com?subject=S&cc=cc@example.com&body=B' 'mailto: Cc is added'
foreach ($badCc in 'a@b.de,c@d.de', 'a@b.de?bcc=x@y.de', 'no-at') {
	$threw = $false
	try { $null = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Cc $badCc -Subject 'S' -Body 'B' } catch { $threw = $true }
	Assert-Equal $threw $true "mailto: Cc '$badCc' is rejected"
}
$withGroup = New-SelfXTicket -DeviceName 'PC-1' -Unit 'IT1' -GroupTag 'DE-IT1-BER' -Category 'Category-A' -Timestamp $time
Assert-Equal ($withGroup.Body -match '(?m)^Group tag: DE-IT1-BER\r?$') $true 'ticket: group tag field'
Assert-Equal ($withGroup.Body -match '(?m)^Assignment: IT1\r?$') $true 'ticket: assignment field'
# The field "Assignment" names the support contact and the rule that matched; only fixed shapes of the routing source are written.
$byRule = New-SelfXTicket -DeviceName 'PC-1' -Unit 'U4' -RoutingSource 'Rule 2 (OU+Category)' -Timestamp $time
Assert-Equal ($byRule.Body -match '(?m)^Assignment: U4, Rule 2 \(OU\+Category\)\r?$') $true 'ticket: assignment names the Id and the rule'
Assert-Equal ($byRule.Body -match 'Support unit') $false 'ticket: no field "Support unit" any more'
$byRegistry = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Registry' -Timestamp $time
Assert-Equal ($byRegistry.Body -match '(?m)^Assignment: address set on this device\r?$') $true 'ticket: an address of the device in the registry is named as such'
$byDefault = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Default' -Timestamp $time
Assert-Equal ($byDefault.Body -match 'Assignment') $false 'ticket: the default recipient gives no assignment field'
$byOdd = New-SelfXTicket -DeviceName 'PC-1' -Unit 'U1' -RoutingSource "Rule 1 (OU)`r`nBcc: x@example.com" -Timestamp $time
Assert-Equal ($byOdd.Body -match '(?m)^Assignment: U1\r?$' -and $byOdd.Body -notmatch 'Bcc') $true 'ticket: a routing source of another shape adds nothing'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit '' -Source 'Rule 3 (GroupTag)') 'Rule 3 (GroupTag)' 'assignment text: a rule without an Id'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit 'U1' -Source 'rule 3 (grouptag)') 'U1' 'assignment text: the shape of the source is case-sensitive'
$ccTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketCc-' + [guid]::NewGuid().ToString('N'))
$script:outlookCalls = @(); $script:started = @(); $script:outlookFails = $false
function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) if ($script:outlookFails) { throw 'no COM' }; $script:outlookCalls += [pscustomobject]@{ To = $To; Cc = $Cc } }
function Start-Process { param($FilePath, $ArgumentList) $script:started += [pscustomobject]@{ FilePath = $FilePath } }
try {
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'cc@example.com' -Ticket $withGroup -DeviceName 'PC-1' -Destination $ccTemp
	Assert-Equal $result.Status 'Outlook' 'send: Outlook with Cc'
	Assert-Equal $script:outlookCalls[0].Cc 'cc@example.com' 'send: Cc is passed to Outlook'
	$script:outlookFails = $true
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'cc@example.com' -Ticket $withGroup -DeviceName 'PC-1' -Destination $ccTemp
	Assert-Equal ($script:started[0].FilePath -like '*&cc=cc@example.com&body=*') $true 'send: Cc is in the mailto link'
	$script:started = @()
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'a@b.de,c@d.de' -Ticket $withGroup -Destination $ccTemp
	Assert-Equal $result.Status 'Error' 'send: invalid Cc is rejected'
	Assert-Equal $script:started.Count 0 'send: nothing is opened for an invalid Cc'
} finally {
	Remove-Item function:New-SelfXOutlookMail, function:Start-Process -ErrorAction SilentlyContinue
	if (Test-Path -LiteralPath $ccTemp) { Remove-Item -LiteralPath $ccTemp -Recurse -Force -ErrorAction SilentlyContinue }
}

# --- support addresses: on a terminal server the fixed address, no routing -----------------------
$c = Get-SelfXSupportContact -Mode 'Client' -SupportMail ' support@example.com ' -TicketMail '' -TerminalServerMail 'ts@example.com'
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'support@example.com|support@example.com|True|Client|True' 'Client: Support_Mail, Ticket_Mail empty = Support_Mail, routing, TerminalServer_Support_Mail ignored'
$c = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail ''
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)" 'support@example.com|desk@example.com|True' 'Client: own ticket recipient'
$c = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail ' ts-support@example.com '
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'ts-support@example.com|ts-support@example.com|False|TerminalServer|True' 'TerminalServer: the fixed address for support e-mail and ticket, no routing'
foreach ($bad in @('', $null, 'a@example.com;b@example.com', 'Support <ts@example.com>', 'ts@example.com?cc=x@example.com', 'no-address')) {
	$c = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail $bad
	Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'support@example.com|support@example.com|False|TerminalServerFallback|False' "TerminalServer with '$bad': Support_Mail and Ticket_Mail stay, still no routing, logged as not valid"
}
$c = Get-SelfXSupportContact -Mode 'terminalserver' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
Assert-Equal "$($c.Source)|$($c.UseRouting)" 'Client|True' 'The mode is compared exactly (the value comes from Get-SelfXEnvironmentMode)'
# Without routing the ticket goes to the fixed recipient even when the registry names another address for the device.
$noRouting = [pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = ''; Cc = '' }
$t = Get-SelfXTicketTarget -DefaultMail 'ts-support@example.com' -Config $null -DeviceValues $noRouting
Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.GroupTag)|$($t.Source)" 'ts-support@example.com||||Default' 'TerminalServer: the ticket target is the fixed address without unit and group tag'

# --- units with phone and hours; contact of the help window (step 27) ---------------------------
$helpTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-HelpTest-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $helpTemp | Out-Null
try {
	$helpXml = @'
<Ticket_Config><Units>
<Unit Id="IT1" Mail="it1@example.com" Phone=" +1 555 0101 " Hours="Mon-Fri 08:00-17:00" />
<Unit Id="IT2" Mail="it2@example.com" Cc="cc2@example.com" />
<Unit Id="IT3" Mail="it3@example.com" Phone="call 555; x" Hours="Mon&#9;Fri" />
<Unit Id="IT4" Mail="Support@Example.com" Phone="" Hours="" />
</Units><Rules>
<Rule Source="GroupTag" Match="T1" Unit="IT1" />
<Rule Source="GroupTag" Match="T2" Unit="IT2" />
<Rule Source="GroupTag" Match="T3" Unit="IT3" />
<Rule Source="GroupTag" Match="T4" Unit="IT4" />
</Rules></Ticket_Config>
'@
	$helpFile = Join-Path $helpTemp 'Ticket_Config.xml'
	[IO.File]::WriteAllText($helpFile, $helpXml)
	$helpCfg = Read-SelfXTicketConfig -Path $helpFile
	Assert-Equal "$($helpCfg.Units['IT1'].Phone)|$($helpCfg.Units['IT1'].Hours)" '+1 555 0101|Mon-Fri 08:00-17:00' 'unit: Phone (trimmed) and Hours are read'
	Assert-Equal "$($helpCfg.Units['IT2'].Phone)|$($helpCfg.Units['IT2'].Hours)" '|' 'unit: Phone and Hours are optional'
	Assert-Equal "$($helpCfg.Units.ContainsKey('IT3'))|$($helpCfg.Units['IT3'].Phone)|$($helpCfg.Units['IT3'].Hours)" 'True||' 'unit: an invalid Phone or Hours is left out, the unit stays'
	Assert-Equal @($helpCfg.Errors | Where-Object { $_ -like "Unit 'IT3'*Phone*" -or $_ -like "Unit 'IT3'*Hours*" }).Count 2 'unit: invalid Phone and Hours are named in the log'
	Assert-Equal @($helpCfg.Errors | Where-Object { $_ -like "Unit 'IT4'*" }).Count 0 'unit: empty Phone and Hours are no error'
	Assert-Equal (ConvertTo-SelfXSupportPhone ('1' * 31)) '' 'phone: more than 30 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportPhone '12') '' 'phone: fewer than 3 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportPhone '+49 (30) 123-45/6.7') '+49 (30) 123-45/6.7' 'phone: digits and + ( ) . / - space'
	Assert-Equal (ConvertTo-SelfXSupportHours ('a' * 61)) '' 'hours: more than 60 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportHours "a`r`nb") '' 'hours: line breaks are refused'
	foreach ($code in 0x202E, 0x202A, 0x2066, 0x2069, 0x200E, 0x200F, 0x061C, 0x2028, 0x2029, 0xFEFF, 0x85) {
		Assert-Equal (ConvertTo-SelfXSupportHours ("Mon-Fri " + [char]$code + "08-17")) '' ("hours: the character U+{0:X4} is refused" -f $code)
	}
	$rtlHours = (-join @(0x0634, 0x0631, 0x0643, 0x0629 | ForEach-Object { [char]$_ })) + ' 08:00-17:00'
	Assert-Equal ((ConvertTo-SelfXSupportHours $rtlHours) -ceq $rtlHours) $true 'hours: right-to-left text without direction characters stays'
	$r = Resolve-SelfXTicketUnit -Config $helpCfg -GroupTag 'T1' -Category '' -OU ''
	Assert-Equal "$($r.Phone)|$($r.Hours)" '+1 555 0101|Mon-Fri 08:00-17:00' 'routing: the unit brings Phone and Hours'

	$client = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail 'ts@example.com'
	$dv = { param($tag, $mail) [pscustomobject]@{ GroupTag = $tag; Category = ''; OU = ''; Mail = $mail; Cc = '' } }
	$format = { param($h) "$($h.Organization)|$($h.Unit)|$($h.Mail)|$($h.Phone)|$($h.Hours)|$($h.SelfXMail)|$($h.ReportMail)" }
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'True|IT1|it1@example.com|+1 555 0101|Mon-Fri 08:00-17:00|support@example.com|it1@example.com' 'help: the unit of the device (same rule as the ticket), Support_Mail only for SelfX itself, logs to the unit'
	Assert-Equal $h.Source 'Rule 1 (GroupTag)' 'help: the source of the routing is kept for the log'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T2' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'True|IT2|it2@example.com|||support@example.com|it2@example.com' 'help: a unit without Phone and Hours shows none (not the global ones)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T4' '') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'True|IT4|Support@Example.com||||Support@Example.com' 'help: the unit has the address of Support_Mail: no second line for SelfX itself'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'True||device@example.com|||support@example.com|device@example.com' 'help: the address of the device in the registry comes first (as for the ticket)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'NONE' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'False||desk@example.com|+1 555 0100|global||desk@example.com' 'help: no match = the address the ticket goes to (Ticket_Mail) with the global Phone and Hours, no second address (B24); the logs e-mail goes there too'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'False||support@example.com|+1 555 0100|global||support@example.com' 'help: with the ticket off no routing at all (as before)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $null -DeviceValues (& $dv 'T1' '') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'False||desk@example.com||||desk@example.com' 'help: Ticket_Config.xml not readable = Ticket_Mail, as the ticket (also for the logs e-mail)'
	foreach ($tsMail in 'ts@example.com', '') {
		$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail $tsMail
		$expected = $(if ($tsMail) { $tsMail } else { 'desk@example.com' })
		$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '+1 555 0100' -Hours 'global'
		Assert-Equal (& $format $h) "False||$expected|+1 555 0100|global||$expected" "help on a terminal server ('$tsMail'): the address of the ticket (also for the logs e-mail), no unit, no address of the device"
	}
	# On a terminal server the device values are not even read.
	function Get-SelfXTicketDeviceValues { throw 'device values must not be read' }
	$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
	$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $helpCfg -Phone '' -Hours ''
	Assert-Equal $h.Mail 'ts@example.com' 'help on a terminal server: HKLM is not read'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $helpCfg -Phone '' -Hours ''
	Assert-Equal $h.Mail 'support@example.com' 'help with the ticket off: HKLM is not read'
	Remove-Item function:Get-SelfXTicketDeviceValues
	# A device value with a bad address from the registry is never used (Get-SelfXTicketDeviceValues gives '' for it; Get-SelfXResponsibleTarget
	# falls back to the default recipient as well): help window, logs e-mail and ticket name Ticket_Mail.
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues ([pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = 'a@example.com;b@example.com'; Cc = '' }) -Phone '' -Hours ''
	Assert-Equal "$($h.Organization)|$($h.Mail)|$($h.ReportMail)|$($h.Target.To)|$($h.Target.Source)" 'False|desk@example.com|desk@example.com|desk@example.com|Default' 'help: an address that is not one plain address is not used; help, logs e-mail and ticket name the default recipient'

	# --- B24: help window and ticket name the same responsible address ------------------------------------------
	# The ticket dialog and the help window both ask Get-SelfXResponsibleTarget; the help contact must show exactly its address.
	$b24Xml = @'
<Ticket_Config><Units>
<Unit Id="ITG" Mail="group@example.com" />
<Unit Id="ITO" Mail="ou@example.com" />
<Unit Id="ITC" Mail="category@example.com" />
</Units><Rules>
<Rule Source="GroupTag" Match="TAG1" Unit="ITG" />
<Rule Source="OU" Match="OU=Berlin" Unit="ITO" />
<Rule Source="GroupTag" Match="TAG2" Category="CAT1" Unit="ITC" />
</Rules></Ticket_Config>
'@
	$b24File = Join-Path $helpTemp 'b24.xml'
	[IO.File]::WriteAllText($b24File, $b24Xml)
	$b24Cfg = Read-SelfXTicketConfig -Path $b24File
	Assert-Equal @($b24Cfg.Errors).Count 0 'B24: the test configuration is valid'
	$dv2 = { param($tag, $cat, $ou, $mail) [pscustomobject]@{ GroupTag = $tag; Category = $cat; OU = $ou; Mail = $mail; Cc = '' } }
	$b24Cases = @(
		@{ Name = 'default (no match)'; Dv = (& $dv2 '' '' '' ''); Expect = 'desk@example.com' }
		@{ Name = 'group tag'; Dv = (& $dv2 'TAG1' '' '' ''); Expect = 'group@example.com' }
		@{ Name = 'OU'; Dv = (& $dv2 '' '' 'OU=Berlin' ''); Expect = 'ou@example.com' }
		@{ Name = 'category with group tag'; Dv = (& $dv2 'TAG2' 'CAT1' '' ''); Expect = 'category@example.com' }
		@{ Name = 'address of the device in the registry'; Dv = (& $dv2 'TAG1' '' '' 'device@example.com'); Expect = 'device@example.com' }
	)
	foreach ($case in $b24Cases) {
		$ticketTarget = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues $case.Dv
		$helpContact = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues $case.Dv -Phone '' -Hours ''
		Assert-Equal $ticketTarget.To $case.Expect "B24 $($case.Name): the ticket goes to the responsible address"
		Assert-Equal $helpContact.Mail $ticketTarget.To "B24 $($case.Name): the help window names the address of the ticket"
		Assert-Equal "$($helpContact.ReportMail)|$($helpContact.Target.To)" "$($ticketTarget.To)|$($ticketTarget.To)" "B24 $($case.Name): the device logs e-mail and the target of the help contact use the same address"
	}
	$ticketOff = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $false -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' '')
	$helpOff = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$($ticketOff.To)|$($helpOff.Mail)|$($helpOff.SelfXMail)" 'support@example.com|support@example.com|' 'B24 ticket off: the help window names Support_Mail, no routing'
	$noTicketMail = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail ''
	$helpNoTm = Get-SelfXHelpContact -Contact $noTicketMail -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$((Get-SelfXResponsibleTarget -Contact $noTicketMail -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '')).To)|$($helpNoTm.Mail)" 'support@example.com|support@example.com' 'B24 Ticket_Mail empty: ticket and help window use Support_Mail'
	$helpDefault = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$($helpDefault.SelfXMail)|$($helpDefault.Organization)" '|False' 'B24 default: only one address, no second line for Support_Mail'
	Assert-Equal "$($helpOff.ReportMail)|$($helpOff.Target.To)" 'support@example.com|support@example.com' 'B24 ticket off: the device logs e-mail goes to Support_Mail'
	# An address of the device that is not one plain address gives the default recipient; the group tag stays for the ticket text.
	$badTarget = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' 'a@example.com;b@example.com')
	Assert-Equal "$($badTarget.To)|$($badTarget.Source)|$($badTarget.GroupTag)|$($badTarget.Cc)" 'desk@example.com|Default|TAG1|' 'B24 bad address of the device: default recipient, group tag kept, no Cc'
	$badHelp = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' 'a@example.com;b@example.com') -Phone '' -Hours ''
	Assert-Equal "$($badHelp.Mail)|$($badHelp.ReportMail)" "$($badTarget.To)|$($badTarget.To)" 'B24 bad address of the device: help window and logs e-mail name the address of the ticket'
} finally {
	Remove-Item -LiteralPath $helpTemp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- assignment model: one group tag or one OU, optional category -----------------------------------
# A rule with Category matches only when the source and the category match, and it wins over the same rule without Category
# whatever the order in the file. A Match on OU compares whole components of the distinguished name.
$asgTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketAsg-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $asgTemp -Force | Out-Null
try {
	$asgFile = Join-Path $asgTemp 'assign.xml'
	[IO.File]::WriteAllText($asgFile, @"
<Ticket_Config>
  <XML_Version>1.2.0</XML_Version>
  <Units>
    <Unit Id="A" Mail="a@example.com" Phone="+49 30 1111" Hours="Mon-Fri 08:00-16:00" />
    <Unit Id="B" Mail="b@example.com" />
  </Units>
  <Rules>
    <Rule Source="GroupTag" Match="X" Unit="B" />
    <Rule Source="GroupTag" Match="X" Category="K" Unit="A" />
    <Rule Source="OU" Match="OU=Berlin" Unit="A" />
    <Rule Source="OU" Regex="OU=Hamburg" Unit="B" />
  </Rules>
</Ticket_Config>
"@)
	$asg = Read-SelfXTicketConfig -Path $asgFile
	Assert-Equal @($asg.Errors).Count 0 'assignment: a file with the Category attribute has no errors'
	# (a) group tag plus category
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X' -Category 'K').Unit)" 'A' 'assignment (a): group tag X with category K gives mailbox A, although the rule without category comes first'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'x' -Category 'k').Unit)" 'A' 'assignment (a): case is ignored for the category'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X').Unit)" 'B' 'assignment (a): group tag X without category gives mailbox B'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X' -Category 'Other').Unit)" 'B' 'assignment (a): another category falls back to the rule without category'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -GroupTag 'Y' -Category 'K') 'assignment (a): the category alone matches nothing'
	# (b) OU as whole components
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'A' 'assignment (b): Match OU=Berlin finds the component in the distinguished name'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Berlin-Nord,OU=Standorte,DC=contoso,DC=com') 'assignment (b): Match OU=Berlin does not match OU=Berlin-Nord'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Hamburg-Nord,DC=contoso,DC=com').Unit)" 'B' 'assignment (b): a Regex on OU still searches anywhere in the value (unchanged for experts)'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'ou = berlin , DC=contoso,DC=com').Unit)" 'A' 'assignment (b): case and spaces around = and , are ignored'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Kiosk,OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'A' 'assignment (b): a nested OU below OU=Berlin matches'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Nord-Berlin,DC=contoso,DC=com') 'assignment (b): OU=Berlin does not match a name that ends with Berlin'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'CN=Berlin,OU=Standorte,DC=contoso,DC=com') 'assignment (b): OU=Berlin does not match a component of another type (CN=Berlin)'

	# OU components: several RDNs one after the other, escaped commas, invalid values.
	$ouFile = Join-Path $asgTemp 'ou.xml'
	[IO.File]::WriteAllText($ouFile, @"
<Ticket_Config>
  <XML_Version>1.2.0</XML_Version>
  <Units>
    <Unit Id="S" Mail="s@example.com" />
    <Unit Id="M" Mail="m@example.com" />
    <Unit Id="K" Mail="k@example.com" />
  </Units>
  <Rules>
    <Rule Source="OU" Match="OU=Berlin,OU=Standorte" Unit="S" />
    <Rule Source="OU" Match="OU=Smith\, Miller" Unit="M" />
    <Rule Source="OU" Match="OU=Hamburg" Category="Kiosk" Unit="K" />
    <Rule Source="OU" Match="DC=contoso,,DC=com" Unit="S" />
    <Rule Source="OU" Match="Berlin" Unit="S" />
  </Rules>
</Ticket_Config>
"@)
	$ouCfg = Read-SelfXTicketConfig -Path $ouFile
	Assert-Equal "$(@($ouCfg.Rules).Count)|$(@($ouCfg.Errors).Count)" '3|2' 'OU: an empty component and a value without type are refused'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'S' 'OU: two components one after the other match'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Berlin,OU=Mitte,OU=Standorte,DC=contoso,DC=com') 'OU: two components with another one between do not match'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Smith\, Miller,DC=contoso,DC=com').Unit)" 'M' 'OU: an escaped comma stays part of the name'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Smith,OU=Miller,DC=contoso,DC=com') 'OU: two OUs are not one name with an escaped comma'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Hamburg,DC=contoso,DC=com' -Category 'kiosk').Source)" 'Rule 3 (OU+Category)' 'OU: OU plus category'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Hamburg,DC=contoso,DC=com') 'OU: a rule with category needs the category of the device'

	# Help window: Phone and Hours of the assignment (rules of Ticket_Config.xml, no address in the registry).
	$client = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail ''
	$kioskDevice = [pscustomobject]@{ GroupTag = 'X'; Category = 'K'; OU = ''; Mail = ''; Cc = '' }
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $asg -DeviceValues $kioskDevice -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Phone)|$($h.Hours)|$($h.Source)" 'a@example.com|+49 30 1111|Mon-Fri 08:00-16:00|Rule 2 (GroupTag+Category)' 'help: Phone and Hours of the assignment with category'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $asg -DeviceValues ([pscustomobject]@{ GroupTag = 'X'; Category = 'K'; OU = ''; Mail = 'hand@example.com'; Cc = '' }) -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Phone)|$($h.Source)" 'hand@example.com||Registry' 'help: an address set by hand in the registry still wins (without Phone and Hours)'
	$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
	$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $asg -DeviceValues $kioskDevice -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Organization)" 'ts@example.com|False' 'help: no routing on a terminal server'

	# Category attribute: allowed only on GroupTag and OU, characters as the device value.
	$catFile = Join-Path $asgTemp 'cat.xml'
	[IO.File]::WriteAllText($catFile, '<Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units><Rules><Rule Source="Category" Match="K" Unit="A"/><Rule Source="Category" Match="K" Category="K" Unit="A"/><Rule Source="GroupTag" Match="X" Category="K&#10;Bcc" Unit="A"/><Rule Source="GroupTag" Match="X" Category="' + ('k' * 65) + '" Unit="A"/></Rules></Ticket_Config>')
	$catCfg = Read-SelfXTicketConfig -Path $catFile
	Assert-Equal "$(@($catCfg.Rules).Count)|$(@($catCfg.Errors).Count)" '0|4' 'category: Source Category (with or without the attribute), a line break and 65 characters are refused'
} finally {
	Remove-Item -LiteralPath $asgTemp -Recurse -Force -ErrorAction SilentlyContinue
}
# --- F2: the subject names the assignment that the routing used ------------------------------------
# Group tag, first OU= component, rule with category, no match (default, registry, policy) and hostile values of the device.
$f2Units = @{ IT1 = [pscustomobject]@{ Id = 'IT1'; Mail = 'it1@example.com'; Cc = '' }; IT2 = [pscustomobject]@{ Id = 'IT2'; Mail = 'it2@example.com'; Cc = '' } }
$f2Ou = Split-SelfXDistinguishedName 'OU=Clients'
$f2Cfg = [pscustomobject]@{
	Units = $f2Units
	Rules = @(
		[pscustomobject]@{ Index = 1; Source = 'GroupTag'; Match = 'DE-IT1-BER'; MatchParts = @(); Regex = $null; Category = ''; Unit = 'IT1' }
		[pscustomobject]@{ Index = 2; Source = 'GroupTag'; Match = 'DE-IT1-BER'; MatchParts = @(); Regex = $null; Category = 'Laptop'; Unit = 'IT2' }
		[pscustomobject]@{ Index = 3; Source = 'OU'; Match = 'OU=Clients'; MatchParts = @($f2Ou); Regex = $null; Category = ''; Unit = 'IT2' }
		[pscustomobject]@{ Index = 4; Source = 'GroupTag'; Match = ''; MatchParts = @(); Regex = (New-Object Text.RegularExpressions.Regex('^RX-', 'IgnoreCase')); Category = ''; Unit = 'IT1' }
	)
}
$f2Target = { param($Tag, $Category, $OU, $Mail = '', $OrgMail = '') Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $f2Cfg -DeviceValues ([pscustomobject]@{ GroupTag = $Tag; Category = $Category; OU = $OU; Mail = $Mail; Cc = ''; OrgMail = $OrgMail; OrgCc = '' }) }
$f2Subject = { param($Target) (New-SelfXTicket -DeviceName 'PC-1' -Category $Target.Category -SubjectAssignment $Target.Assignment -Timestamp $timeUtc).Subject }
$dash = ' ' + [char]0x2013 + ' '

$t = & $f2Target 'DE-IT1-BER' '' ''
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Rule 1 (GroupTag)|DE-IT1-BER' 'F2: a group tag rule gives the group tag as the assignment'
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] PC-1' + $dash + 'DE-IT1-BER') 'F2: subject names the group tag after the device name'
$t = & $f2Target 'RX-Muenchen' '' ''
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Rule 4 (GroupTag)|RX-Muenchen' 'F2: a Regex rule on the group tag gives the group tag'
$t = & $f2Target 'DE-IT1-BER' 'Laptop' ''
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Rule 2 (GroupTag+Category)|DE-IT1-BER' 'F2: a rule with category gives the group tag, not the category'
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] Laptop - PC-1' + $dash + 'DE-IT1-BER') 'F2: subject with category: the category keeps its own place'
$t = & $f2Target '' '' 'OU=Berlin,OU=Clients,DC=example,DC=com'
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Rule 3 (OU)|Berlin' 'F2: an OU rule gives the first OU= component of the device'
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] PC-1' + $dash + 'Berlin') 'F2: subject names the first OU= component'
$t = & $f2Target '' '' 'CN=Computers,OU=Clients,DC=example,DC=com'
Assert-Equal $t.Assignment 'Clients' 'F2: components before the first OU= are skipped'
$t = & $f2Target 'OTHER' '' ''
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Default|' 'F2: no matching rule: no assignment'
Assert-Equal (& $f2Subject $t) '[SelfX Incident] PC-1' 'F2: no matching rule: nothing is added to the subject'
$t = & $f2Target 'DE-IT1-BER' '' '' 'func@example.com'
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Registry|' 'F2: address of the device in the registry: no assignment'
$t = & $f2Target 'DE-IT1-BER' '' '' '' 'org@example.com'
Assert-Equal "$($t.Source)|$($t.Assignment)" 'Policy|' 'F2: address of the policy: no assignment'
$off = Get-SelfXResponsibleTarget -Contact ([pscustomobject]@{ SupportMail = 's@example.com'; TicketMail = ''; UseRouting = $true }) -TicketAvailable $false -Routing $f2Cfg -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER' })
Assert-Equal "$($off.Assignment)" '' 'F2: ticket off: no assignment'

# Hostile values: a value the routing refuses never reaches the subject; an OU name that is not one plain name is left out.
Assert-Equal (& $f2Target "DE-IT1-BER`r`nBcc: x@example.com" '' '').Assignment '' 'F2: CR/LF in the group tag: no match, no assignment'
Assert-Equal (& $f2Target ('A' * 65) '' '').Assignment '' 'F2: a group tag longer than 64 characters is not used'
Assert-Equal (ConvertTo-SelfXTicketDeviceValue 'RX-a&b=c%20' 'GroupTag') '' 'F2: & = % in a group tag are refused'
Assert-Equal (ConvertTo-SelfXTicketDeviceValue "OU=Ber`r`nlin,OU=Clients" 'OUName') '' 'F2: an OU with CR/LF gives no name'
Assert-Equal (ConvertTo-SelfXTicketDeviceValue ('OU=' + ('B' * 100) + ',OU=Clients') 'OUName') ('B' * 64) 'F2: a long OU name is cut to 64 characters'
Assert-Equal (ConvertTo-SelfXTicketDeviceValue 'CN=PC-1,DC=example,DC=com' 'OUName') '' 'F2: a distinguished name without OU= gives no name'
Assert-Equal (ConvertTo-SelfXTicketDeviceValue 'no distinguished name' 'OUName') '' 'F2: a text that is no distinguished name gives no name'
$t = & $f2Target '' '' 'OU=R&D %41,OU=Clients,DC=example,DC=com'
Assert-Equal $t.Assignment 'R&D %41' 'F2: the OU name of the device is read as it is'
Assert-Equal (& $f2Subject $t) '[SelfX Incident] PC-1' 'F2: an OU name with & or % is left out of the subject'
$t = & $f2Target '' '' 'OU=Berlin\, Nord,OU=Clients,DC=example,DC=com'
Assert-Equal (& $f2Subject $t) '[SelfX Incident] PC-1' 'F2: an OU name with an escaped comma is left out of the subject'
$t = & $f2Target '' '' ('OU=' + ('B' * 100) + ',OU=Clients,DC=example,DC=com')
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] PC-1' + $dash + ('B' * 64)) 'F2: a very long OU name is cut to 64 characters in the subject'
$umlautOu = & $u 'M\u00fcnchen-S\u00fcd'
$t = & $f2Target '' '' "OU=$umlautOu,OU=Clients,DC=example,DC=com"
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] PC-1' + $dash + $umlautOu) 'F2: an OU name with umlauts is kept'
$cjkOu = & $u '\u90e8\u9580'
$t = & $f2Target '' '' "OU=$cjkOu,OU=Clients,DC=example,DC=com"
Assert-Equal (& $f2Subject $t) ('[SelfX Incident] PC-1' + $dash + $cjkOu) 'F2: an OU name in another script is kept'
foreach ($hostile in @((& $u 'Ber\u202Elin'), (& $u 'Ber\u00A0lin'), (& $u 'Ber\u2028lin'), (& $u 'Ber\uFEFFlin'))) {
	$t = & $f2Target '' '' "OU=$hostile,OU=Clients,DC=example,DC=com"
	Assert-Equal (& $f2Subject $t) '[SelfX Incident] PC-1' "F2: an OU name with a format character, no-break space or line separator is left out ($([int][char]$hostile[3]))"
}
# The mailto link carries the subject encoded: no raw & ? % or line break of the assignment can start a parameter.
$t = & $f2Target '' '' "OU=$umlautOu,OU=Clients,DC=example,DC=com"
$f2Text = & $f2Subject $t
$f2Link = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $f2Text -Body 'x'
Assert-Equal ($f2Link.Contains('subject=' + [uri]::EscapeDataString($f2Text))) $true 'F2: the subject with the assignment is encoded by EscapeDataString in the mailto link'
Assert-Equal ([regex]::Matches($f2Link, '[?&]subject=').Count) 1 'F2: the mailto link has one subject'
# The subject names neither the action nor the run ID: only the body does, so the two cannot contradict each other.
$t = & $f2Target 'DE-IT1-BER' '' ''
$withRun = New-SelfXTicket -DeviceName 'PC-1' -SubjectAssignment $t.Assignment -ActionId 'Q_Outlook' -ActionResult 'Failed' -RunId 'K7M2QX4P' -RunActionName 'Restart Outlook' -Timestamp $timeUtc
Assert-Equal $withRun.Subject ('[SelfX Incident] PC-1' + $dash + 'DE-IT1-BER') 'F2: the subject does not name the action or the run ID'
Assert-Equal ($withRun.Body -match 'K7M2QX4P \(Restart Outlook\)') $true 'F2: the body names the run ID with its action'

# --- the file has no side effects ---------------------------------------------------------------
$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\TicketMail.ps1'))
foreach ($pattern in 'Start-Process', 'Invoke-Expression', '\biex\b', 'Set-ItemProperty', 'New-Item', 'Out-File', 'Set-Content', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Get-ItemProperty') {
	Assert-Equal ($text -match $pattern) $false "TicketMail.ps1 does not use $pattern"
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
