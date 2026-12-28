<#
.SYNOPSIS
    Ticket model for "open a ticket from SelfX" (building blocks only, no user interface yet).

.DESCRIPTION
    Pure functions without side effects: they read nothing from the device and send nothing.
    They turn a few validated fields and one free text of the user into a standardised e-mail
    (subject, body, mailto link) for a ticket system that creates tickets from e-mail
    (for example GitLab Service Desk).

    Security rules:
      - The recipient address comes only from the package configuration, never from the user.
        ConvertTo-SelfXTicketMailto accepts exactly one plain address and rejects everything else. It builds the link with
        ConvertTo-SelfXMailtoLink (SupportReport.ps1, loaded by the window before this file is used): a link that is too long
        for some mail apps leaves out whole blocks (device information first, then the description), never part of a line,
        and ends with a note that names the file with the whole text.
      - Every field is cleaned: control characters and line breaks are removed from single-line
        fields (no header or line injection), lengths are limited, the computer name must look
        like a NetBIOS name.
      - The free text of the user and the device information are put between two delimiter lines that carry a random token
        chosen after the text is known (a text that contains the token gets another one). The text cannot rebuild the closing
        line, so it cannot end its block and add fields of its own. Every line of the text stands four spaces in, after an empty
        line behind the opening delimiter and before the closing one: a ticket system that shows the e-mail as Markdown shows
        such lines as code (CommonMark, indented code blocks), so a link, an image or HTML in the text, for example the name of a
        Wi-Fi, is not run. A reader sees every line of the text inside the block; a forged delimiter line or a forged field
        stands indented, too. No Markdown fence is written, and no line of the block starts with / (quick actions of a ticket system).
      - Field labels, the time format and the type in the subject come from the language of the window
        (Get-SelfXTicketTexts, UI keys Ticket_Label_*, Ticket_Value_CopilotTried, Ticket_Time_Format, Ticket_Kind_Text). Texts
        that are missing or invalid fall back to English; a label is cleaned like every other field (one line, limited length).
      - The time is the local time of the PC with its offset from UTC, in the date and time format of the culture of the window.

    Routing: Ticket_Config.xml lists the assignments. A rule is one assignment: exactly one group tag or one OU of the device,
    optionally narrowed by the device category; it points to a support contact (Unit: mail address, optional Cc, Phone, Hours)
    (Read-SelfXTicketConfig, Resolve-SelfXTicketUnit). A rule with a category wins over the same rule without one.
    The ticket names the assignment in the field "Assignment" (ConvertTo-SelfXTicketAssignmentText).
    Names and patterns are not fixed in the code. The file is read by the
    GUI from the install folder (administrators only can change it).
    Not part of this file: user interface (Self_X.ps1), opening the mail and reading the device values (TicketSend.ps1). Sending is done by TicketSend.ps1.

.NOTES
    Name    : TicketMail.ps1
    Package : SelfX Service
    Context : GUI helper (signed-in user), functions only
    Version : 3.2.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Units: optional Phone and Hours for the help window (ConvertTo-SelfXSupportPhone, ConvertTo-SelfXSupportHours);
                                              Hours with characters that change the reading direction or separate lines are refused
    3.1.0    2026-11-28  fubu2k               New-SelfXTicket: switch -CopilotTried adds the fixed field "Copilot Chat: tried" (ticket after the Copilot Chat dialog)
    3.1.0    2026-11-29  fubu2k               Comment only: UserName.ps1 (greeting with the first name) is removed
    3.1.0    2026-11-29  fubu2k               New-SelfXTicket: field "Run ID" (run ID of the last System action, from the answer of the service);
                                              cleaned by ConvertTo-SelfXTicketField and written only when it is 8 characters of the fixed alphabet
    3.1.1    2026-12-01  fubu2k               Assignments: optional Category attribute of a GroupTag or OU rule (XML_Version 1.2.0); Source Category
                                              alone is refused; two passes (rules with Category first); Match on OU compares whole components of
                                              the distinguished name (Split-SelfXDistinguishedName, Test-SelfXOuComponentMatch); escaped commas;
                                              Get-SelfXOuFromDistinguishedName; New-SelfXTicket: field "Assignment" (Id of the support contact
                                              and the matching rule, or "address set on this device") instead of "Support unit"
                                              (-RoutingSource, ConvertTo-SelfXTicketAssignmentText)
    3.1.2    2026-12-03  fubu2k               B26: labels of the fields and the blocks in the language of the window (-Texts, Get-SelfXTicketTexts), run ID shown
                                              as the number for the support; time as local time with offset in the format of the culture
                                              (Get-SelfXTicketTimeText, -TimeZone, -Culture); subject [<tag> <type>] <category> - <device>;
                                              the place for the assignment after the device name stays empty (-SubjectAssignment); free
                                              text and device information between delimiter lines with a token instead of Markdown fences
    3.1.2    2026-12-03  fubu2k               B26 review: blocks indented after an empty line (Markdown shows them as code), assignment text of the registry
                                              address translated (-DeviceText, key AssignmentDevice), place for the assignment accepts letters of all scripts
    3.1.3    2026-12-03  fubu2k               B46: New-SelfXTicket -RunActionName: the run ID is followed by the name of the action it belongs to, "<run ID> (<name>)"
    3.1.4    2026-12-03  fubu2k               B27: New-SelfXTicket returns BodyWithoutDevice and HeadBody; ConvertTo-SelfXTicketMailto -ShorterBodies -CutNote
                                              leaves out whole blocks and adds a note (ConvertTo-SelfXMailtoLink) instead of cutting inside a line with [...]
    3.1.4    2026-12-03  fubu2k               B-2-R: New-SelfXTicket returns UserLabel, UserLines and UserToken; Get-SelfXTicketMailtoBody shortens the description
                                              by whole lines (a long line at a word boundary) in a closed block, the fixed fields never; ConvertTo-SelfXTicketMailto
                                              -Ticket; comment on the second copy of the address pattern
    3.1.5    2026-12-04  fubu2k               R4: ConvertTo-SelfXTicketAssignmentText: Source Policy (address of the organization from the policy)
                                              gives the fixed text "Policy"
    3.1.6    2026-12-06  fubu2k               F2: Resolve-SelfXTicketUnit returns Assignment, the value of the device that the matching rule used (the
                                              group tag, or the first OU= component of the OU through ConvertTo-SelfXTicketDeviceValue -Kind OUName);
                                              New-SelfXTicket writes it after the device name in the subject
    3.2.0    2026-12-28  fubu2k               New-SelfXTicket -Attempts: block "Already tried" after the fixed fields (HeadWithAttempts); a shortened
                                              mailto text keeps it when it fits
#>

function ConvertTo-SelfXTicketAssignmentText {
    # Text of the ticket field "Assignment": why the e-mail goes to this support. Unit is the Id of the support contact, Source the
    # result of the routing (Get-SelfXTicketTarget: "Rule <n> (<kind>)", "Registry", "Policy" or "Default"). Only these fixed shapes are
    # written; any other Source adds nothing, so the field holds at most the cleaned Id. '' = the field is left out.
    # DeviceText is the sentence for an address set on this device (language of the window, cleaned by the caller). The shapes
    # "<Id>, Rule <n> (...)" are technical values that filters of a ticket system match: they stay English.
    param(
        [AllowNull()][AllowEmptyString()][string]$Unit,
        [AllowNull()][AllowEmptyString()][string]$Source,
        [string]$DeviceText = 'address set on this device'
    )
    $unitText = ConvertTo-SelfXTicketField $Unit 40
    $sourceText = ConvertTo-SelfXTicketField $Source 40
    if ($sourceText -ceq 'Registry') { return $DeviceText }
    # R4: the address of the organization from the policy; a fixed technical value like the rule shapes.
    if ($sourceText -ceq 'Policy') { return 'Policy' }
    if ($sourceText -cmatch '^Rule [0-9]{1,4} \((GroupTag|OU)(\+Category)?\)\z') {
        if ($unitText) { return "$unitText, $sourceText" }
        return $sourceText
    }
    return $unitText
}

function ConvertTo-SelfXTicketField {
    # Single-line field: no control characters or line breaks, one space between words, limited length.
    param($Value, [int]$MaxLength = 100)
    if ($null -eq $Value) { return '' }
    $text = [regex]::Replace("$Value", '[\x00-\x1F\x7F]+', ' ')
    $text = [regex]::Replace($text, '\s+', ' ').Trim()
    if ($text.Length -gt $MaxLength) { $text = $text.Substring(0, $MaxLength).TrimEnd() }
    return $text
}

function ConvertTo-SelfXTicketFreeText {
    # Free text between two delimiter lines: "---------- <token> ----------" above and below. The token (8 characters 0-9 A-F) is made
    # after the text is known and is never one that occurs in the text, so the text cannot write the closing line and cannot end its
    # block. Token is only for tests (a token that is not valid or occurs in the text is replaced).
    # Shape: delimiter, empty line, every line of the text indented by four spaces, empty line, delimiter. Markdown shows such lines
    # as code (an indented code block needs an empty line in front, it cannot interrupt a paragraph), so a link, an image or HTML in
    # the text (a Wi-Fi name can bring one) is shown as it is and not run; for a reader every line of the text stands inside the block,
    # also a forged delimiter line or a forged field. Empty lines (and lines of white space only) stay empty, a tab stays. The indentation also keeps a line from
    # starting with / (quick actions of a ticket system). MaxLength counts the text before the indentation. No Markdown fence.
    param($Text, [int]$MaxLength = 3000, [string]$Token = '')
    if ($null -eq $Text) { return '' }
    $clean = ("$Text" -replace "`r`n?", "`n")
    $clean = [regex]::Replace($clean, '[\x00-\x08\x0B-\x1F\x7F]', '')
    if ($clean.Length -gt $MaxLength) { $clean = $clean.Substring(0, $MaxLength) }
    $clean = $clean.Trim()
    if (-not $clean) { return '' }
    if ($Token -cnotmatch '^[0-9A-F]{8}\z') { $Token = '' }
    while (-not $Token -or $clean.IndexOf($Token, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        $Token = [guid]::NewGuid().ToString('N').Substring(0, 8).ToUpperInvariant()
    }
    $bar = [string][char]0x2500 * 10
    $delimiter = "$bar $Token $bar"
    $lines = foreach ($line in ($clean -split "`n")) {
        if ([string]::IsNullOrWhiteSpace($line)) { '' } else { '    ' + $line }
    }
    return ($delimiter + "`n`n" + ($lines -join "`n") + "`n`n" + $delimiter)
}

function Get-SelfXTicketDefaultTexts {
    # English texts of the ticket: used when no language text is given or a given one is not valid.
    return @{
        Time = 'Time'; Computer = 'Computer'; Assignment = 'Assignment'; GroupTag = 'Group tag'; Category = 'Device category'
        WindowsBuild = 'Windows build'; SelfXVersion = 'SelfX version'; Action = 'Action'; ActionResult = 'Action result'
        RunId = 'Run ID'; Attempts = 'Already tried'; DeviceStatus = 'Device status'; UserDescription = 'Description of the user'
        DeviceInformation = 'Device information'; CopilotTried = 'tried'; TimeFormat = '{0} (UTC{1})'
        AssignmentDevice = 'address set on this device'
    }
}

function Get-SelfXTicketTexts {
    # Texts of the ticket in the language of the window (UI texts through Get-SelfXString). A text that is missing stays English.
    $ids = @{
        Time = 'Ticket_Label_Time'; Computer = 'Ticket_Label_Computer'; Assignment = 'Ticket_Label_Assignment'
        GroupTag = 'Ticket_Label_GroupTag'; Category = 'Ticket_Label_Category'; WindowsBuild = 'Ticket_Label_WindowsBuild'
        SelfXVersion = 'Ticket_Label_SelfXVersion'; Action = 'Ticket_Label_Action'; ActionResult = 'Ticket_Label_ActionResult'
        RunId = 'Ticket_Label_RunId'; Attempts = 'Ticket_Label_Attempts'; DeviceStatus = 'Ticket_Label_DeviceStatus'; UserDescription = 'Ticket_Label_UserDescription'
        DeviceInformation = 'Ticket_Label_DeviceInformation'; CopilotTried = 'Ticket_Value_CopilotTried'; TimeFormat = 'Ticket_Time_Format'
        AssignmentDevice = 'Ticket_Value_AssignmentDevice'
    }
    $texts = Get-SelfXTicketDefaultTexts
    foreach ($key in @($ids.Keys)) {
        $value = "$(Get-SelfXString $ids[$key])"
        if ($value -and $value -cne $ids[$key]) { $texts[$key] = $value }
    }
    return $texts
}

function Get-SelfXTicketTimeText {
    # Local time of the PC with the offset from UTC: "<date and time of the culture> (UTC+01:00)". The offset is the one valid at that
    # moment (summer time included). Date and time follow the short patterns of the culture, always in the Gregorian calendar (a Thai,
    # Persian or Hijri year would confuse the support). An unknown culture gives yyyy-MM-dd HH:mm. Format has {0} (date and time) and {1}
    # (offset without "UTC"); anything else gives the default.
    param(
        [Parameter(Mandatory = $true)][datetime]$Utc,
        [TimeZoneInfo]$TimeZone = [TimeZoneInfo]::Local,
        [string]$Culture = '',
        [string]$Format = '{0} (UTC{1})'
    )
    $instant = [datetime]::SpecifyKind($Utc.ToUniversalTime(), [DateTimeKind]::Utc)
    $local = [TimeZoneInfo]::ConvertTimeFromUtc($instant, $TimeZone)
    $offset = $TimeZone.GetUtcOffset($instant)
    $sign = if ($offset -lt [TimeSpan]::Zero) { '-' } else { '+' }
    $offsetText = '{0}{1:00}:{2:00}' -f $sign, [Math]::Abs($offset.Hours), [Math]::Abs($offset.Minutes)
    $dateText = ''
    if ($Culture) {
        try {
            $info = [Globalization.CultureInfo]::GetCultureInfo($Culture)
            $patterns = $info.DateTimeFormat.Clone()
            if ($patterns.Calendar -isnot [Globalization.GregorianCalendar]) { $patterns.Calendar = New-Object Globalization.GregorianCalendar }
            $dateText = $local.ToString("$($patterns.ShortDatePattern) $($patterns.ShortTimePattern)", $patterns)
        } catch { $dateText = '' }
    }
    if (-not $dateText) { $dateText = $local.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
    if ($Format.Length -gt 40 -or $Format -cnotmatch '^[^{}\x00-\x1F]*\{0\}[^{}\x00-\x1F]*\{1\}[^{}\x00-\x1F]*\z') { $Format = '{0} (UTC{1})' }
    return ($Format -f $dateText, $offsetText)
}

function New-SelfXTicket {
    <#
    .SYNOPSIS
        Builds the ticket: Subject (one line) and Body (fixed fields, then the free text and the device information).
        Subject: [<Tag> <type>] <category> - <device> (the category only when there is one). Tag is the subject marker from the
        configuration (letters, digits . _ -, up to 20, otherwise SelfX). KindText is the short type in the language of the user.
        SubjectAssignment is the place after the device name for the assignment of the device (" - <value>"): the window passes the
        value of the device that the matching rule used (Assignment of Get-SelfXTicketTarget: the group tag or the first OU= component of
        the OU); without a matching rule (default recipient, address of the device or of the policy) it is empty and nothing is added.
        A value that is not one plain name (letters, marks and digits of any script, . _ - and a plain space, up to 64 characters) is
        left out. The subject never names the action or the run ID: those are only fields of the body, so subject and body cannot
        name them differently.
        Texts holds the labels, the values "tried" and "address set on this device" and the time format in the language of the window
        (Get-SelfXTicketTexts); a text that is missing or empty is English, a text is cleaned to one line of at most 60 characters.
        Timestamp is the moment in UTC; the ticket shows it as local time of TimeZone (default: the PC) with the offset from UTC,
        in the date and time format of Culture (culture name of the window language; empty or unknown: yyyy-MM-dd HH:mm).
        Unit and RoutingSource (Get-SelfXTicketTarget) give the field "Assignment" (ConvertTo-SelfXTicketAssignmentText).
        RunId is the run ID of the System run whose result the ticket was opened from (answer of the service); anything that is not
        8 characters of the fixed alphabet of the service is left out. RunActionName is the name of that action (cleaned to one line of
        at most 60 characters); the field then reads "<run ID> (<name>)". Without a valid run ID the name is left out too.
        Attempts are the solutions the user tried in this window (Get-SelfXAttemptLines), one line each: cleaned to one line of at most
        250 characters, at most 8 lines, each behind "- ".
    #>
    param(
        [string]$Tag = 'SelfX',
        [string]$KindText = 'Incident',
        [string]$Category,
        [string]$Unit,
        [string]$RoutingSource,
        [string]$GroupTag,
        [string]$DeviceName,
        [string]$WindowsBuild,
        [string]$SelfXVersion,
        [string]$ActionId,
        [string]$ActionResult,
        [string]$RunId,
        [string]$RunActionName,
        [string[]]$Attempts = @(),
        [string]$DeviceStatus,
        [string]$UserText,
        [string]$DeviceInfoText,
        [switch]$CopilotTried,
        [datetime]$Timestamp = [datetime]::UtcNow,
        [TimeZoneInfo]$TimeZone = [TimeZoneInfo]::Local,
        [string]$Culture = '',
        [hashtable]$Texts = @{},
        [string]$SubjectAssignment = ''
    )
    if ($Tag -notmatch '^[A-Za-z0-9._-]{1,20}\z') { $Tag = 'SelfX' }
    $computer = if ($DeviceName -match '^[A-Za-z0-9-]{1,63}\z') { $DeviceName } else { 'unknown' }
    $kind = ConvertTo-SelfXTicketField ($KindText -replace '[\[\]]', '') 30
    if (-not $kind) { $kind = 'Incident' }
    $categoryText = ConvertTo-SelfXTicketField $Category 40
    # Same alphabet as the service (RunIdAlphabet in SelfXService.cs), case-sensitive.
    # Cleaned with room for more than 8 characters, so a longer value fails the check and is not cut to a valid-looking one.
    $runIdText = ConvertTo-SelfXTicketField $RunId 20
    if ($runIdText -cnotmatch '^[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}\z') { $runIdText = '' }
    # The name of the action the run belongs to (B46): the support sees which action the number is about.
    $runNameText = ConvertTo-SelfXTicketField $RunActionName 60
    if ($runIdText -and $runNameText) { $runIdText = "$runIdText ($runNameText)" }

    # Texts of the language: only known keys, cleaned to one line; the time format is checked by Get-SelfXTicketTimeText.
    $t = Get-SelfXTicketDefaultTexts
    foreach ($key in @($t.Keys)) {
        if ($key -ceq 'TimeFormat' -or -not $Texts.ContainsKey($key)) { continue }
        $given = ConvertTo-SelfXTicketField $Texts[$key] 60
        if ($given) { $t[$key] = $given }
    }
    if ($Texts.ContainsKey('TimeFormat') -and "$($Texts['TimeFormat'])") { $t['TimeFormat'] = "$($Texts['TimeFormat'])" }

    $subject = "[$Tag $kind] "
    if ($categoryText) { $subject += "$categoryText - " }
    $subject += $computer
    # Place for the assignment of the device (feature V7, F2): one plain name or nothing.
    # The value comes from ConvertTo-SelfXTicketDeviceValue (Resolve-SelfXTicketUnit); this check keeps the subject one clean line:
    # letters, marks and digits of any script, . _ - and a plain space. Format and control characters, other white space (no-break space), separators and line breaks are refused as they
    # are (not cleaned into something valid). The subject is encoded by EscapeDataString in the mailto link.
    $place = "$SubjectAssignment".Trim()
    if ($place -cmatch '^[\p{L}\p{M}\p{Nd}._ -]{1,64}\z') { $subject += ' ' + [char]0x2013 + ' ' + $place }

    $rows = @(
        , @($t['Time'], (Get-SelfXTicketTimeText -Utc $Timestamp -TimeZone $TimeZone -Culture $Culture -Format $t['TimeFormat']))
        , @($t['Computer'], $computer)
        , @($t['Assignment'], (ConvertTo-SelfXTicketAssignmentText -Unit $Unit -Source $RoutingSource -DeviceText $t['AssignmentDevice']))
        , @($t['GroupTag'], (ConvertTo-SelfXTicketField $GroupTag 64))
        , @($t['Category'], $categoryText)
        , @($t['WindowsBuild'], (ConvertTo-SelfXTicketField $WindowsBuild 30))
        , @($t['SelfXVersion'], (ConvertTo-SelfXTicketField $SelfXVersion 20))
        , @($t['Action'], (ConvertTo-SelfXTicketField $ActionId 60))
        , @($t['ActionResult'], (ConvertTo-SelfXTicketField $ActionResult 60))
        , @($t['RunId'], $runIdText)
        # "Copilot Chat" is a product name and stays English in every language; only the value is translated.
        , @('Copilot Chat', $(if ($CopilotTried) { $t['CopilotTried'] } else { '' }))
        , @($t['DeviceStatus'], (ConvertTo-SelfXTicketField $DeviceStatus 200))
    )
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($row in $rows) {
        if ($row[1]) { $lines.Add("$($row[0]): $($row[1])") }
    }
    $headCount = $lines.Count
    $attemptLines = @($Attempts | ForEach-Object { ConvertTo-SelfXTicketField $_ 250 } | Where-Object { $_ } | Select-Object -Last 8)
    if ($attemptLines.Count) {
        $lines.Add('')
        $lines.Add("$($t['Attempts']):")
        foreach ($attemptLine in $attemptLines) { $lines.Add("- $attemptLine") }
    }
    $attemptCount = $lines.Count
    $freeText = ConvertTo-SelfXTicketFreeText $UserText
    if ($freeText) {
        $lines.Add('')
        $lines.Add("$($t['UserDescription']):")
        $lines.Add($freeText)
    }
    $userCount = $lines.Count
    # The lines of the description as the block holds them (without the indentation) and its token: a mailto text that is too long
    # rebuilds a shorter block from them with the same token (Get-SelfXTicketMailtoBody).
    $userLines = @()
    $userToken = ''
    if ($freeText) {
        $blockLines = @($freeText -split "`n")
        $userToken = [regex]::Match($blockLines[0], '[0-9A-F]{8}').Value
        $userLines = @($blockLines[2..($blockLines.Count - 3)] | ForEach-Object { if ($_.StartsWith('    ')) { $_.Substring(4) } else { $_ } })
    }
    # Device information (all rows of System information and Device status) comes last, so a cut mailto link loses it first.
    $deviceBlock = ConvertTo-SelfXTicketFreeText $DeviceInfoText 20000
    if ($deviceBlock) {
        $lines.Add('')
        $lines.Add("$($t['DeviceInformation']):")
        $lines.Add($deviceBlock)
    }
    # One kind of line break in the whole body: the blocks are joined with LF inside, the mail wants CR LF.
    # BodyWithoutDevice and HeadBody are the same body without the device block, and with the fixed fields only: a mailto link that
    # is too long takes the next shorter one, so a block is always left out as a whole and never stays open (ConvertTo-SelfXTicketMailto).
    $join = { param([int]$Count) [regex]::Replace(($lines.GetRange(0, $Count) -join "`r`n"), '(?<!\r)\n', "`r`n") }
    return [pscustomobject]@{
        Subject           = $subject
        Body              = & $join $lines.Count
        BodyWithoutDevice = & $join $userCount
        HeadBody          = & $join $headCount
        HeadWithAttempts  = & $join $attemptCount
        UserLabel         = "$($t['UserDescription']):"
        UserLines         = [string[]]$userLines
        UserToken         = $userToken
    }
}

function Test-SelfXTicketAddress {
    # One plain e-mail address (no list, no display name, no mailto parameters). The same pattern is in ConvertTo-SelfXMailtoLink of
    # SupportReport.ps1, which runs as text in the background runspace without this file; change both together (Test-ReportMail.ps1 checks it).
    param($Address)
    return ("$Address" -match '^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,}\z')
}

function Get-SelfXTicketMailtoBody {
    # Text of a ticket for a mailto link of at most MaxLength characters (Prefix = the link without the body). Order:
    #   1. the whole text;
    #   2. without the device block, with CutNote;
    #   3. the fixed fields and the description, shortened by whole lines from the end, with CutNote;
    #   4. when not even its first line fits: that line up to the last word boundary that fits (never inside a word), with CutNote;
    #   5. the fixed fields and CutNote.
    # The attempts ("Already tried") stay with the fixed fields in 3 to 5 as long as a third of the length is left for the description.
    # The fixed fields (with the run ID) are never shortened. A shortened description stays a closed block of ConvertTo-SelfXTicketFreeText
    # with the token of the ticket (the token is not in the text, so a part of the text cannot contain it either). Lengths are the encoded
    # lengths (umlauts and other characters count as %XX).
    param([Parameter(Mandatory = $true)]$Ticket, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Prefix, [string]$CutNote = '', [int]$MaxLength = 1800)
    $note = "$CutNote".Trim()
    if (-not $note) { $note = '[The text was too long for the mail program and was shortened.]' }
    $fits = { param([string]$Text) (($Prefix.Length + [uri]::EscapeDataString($Text).Length) -le $MaxLength) }
    $withNote = { param([string]$Text) $kept = "$Text".TrimEnd(); if ($kept) { $kept + "`r`n`r`n" + $note } else { $note } }
    $body = "$($Ticket.Body)"
    if (& $fits $body) { return $body }
    $text = & $withNote "$($Ticket.BodyWithoutDevice)"
    if (& $fits $text) { return $text }
    $head = "$($Ticket.HeadBody)"
    $tried = "$($Ticket.HeadWithAttempts)"
    if ($tried -and ($Prefix.Length + [uri]::EscapeDataString((& $withNote $tried)).Length) -le [int]($MaxLength * 2 / 3)) { $head = $tried }
    $userLines = @($Ticket.UserLines)
    if ($userLines.Count -and "$($Ticket.UserToken)") {
        $withBlock = {
            param([string[]]$Part)
            $block = ConvertTo-SelfXTicketFreeText ($Part -join "`n") -Token "$($Ticket.UserToken)"
            if (-not $block) { return '' }
            & $withNote ($head + "`r`n`r`n" + "$($Ticket.UserLabel)" + "`r`n" + [regex]::Replace($block, '(?<!\r)\n', "`r`n"))
        }
        # Starts with the whole description: without the attempts it can fit.
        for ($count = $userLines.Count; $count -ge 1; $count--) {
            $text = & $withBlock $userLines[0..($count - 1)]
            if ($text -and (& $fits $text)) { return $text }
        }
        $first = "$($userLines[0])"
        for ($end = $first.Length - 1; $end -gt 0; $end--) {
            if (-not [char]::IsWhiteSpace($first[$end])) { continue }
            $part = $first.Substring(0, $end).TrimEnd()
            if (-not $part) { continue }
            $text = & $withBlock @($part)
            if ($text -and (& $fits $text)) { return $text }
        }
    }
    return (& $withNote $head)
}

function ConvertTo-SelfXTicketMailto {
    # mailto link for the default mail app. The address must be one plain address (from the configuration).
    # Too long a link is not opened by some mail apps. With Ticket (New-SelfXTicket) the text is shortened by Get-SelfXTicketMailtoBody:
    # the device block first, then the description by whole lines (a long line at a word boundary); the fixed fields stay; CutNote names
    # the file with the whole text. Without Ticket: the next of ShorterBodies, then whole lines (ConvertTo-SelfXMailtoLink in SupportReport.ps1).
    param(
        [Parameter(Mandatory = $true)][string]$To,
        [Parameter(Mandatory = $true)][string]$Subject,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Body,
        [int]$MaxLength = 1800,
        [string]$Cc = '',
        [string[]]$ShorterBodies = @(),
        [string]$CutNote = '',
        $Ticket = $null
    )
    if (-not (Test-SelfXTicketAddress $To)) { throw 'Invalid recipient address.' }
    if ($Cc -and -not (Test-SelfXTicketAddress $Cc)) { throw 'Invalid Cc address.' }
    if ($Ticket -and $Ticket.PSObject.Properties['UserLines']) {
        $prefix = ConvertTo-SelfXMailtoLink -To $To -Cc $Cc -Subject $Subject -Body '' -MaxLength ([int]::MaxValue)
        $Body = Get-SelfXTicketMailtoBody -Ticket $Ticket -Prefix $prefix -CutNote $CutNote -MaxLength $MaxLength
        $ShorterBodies = @()
    }
    return (ConvertTo-SelfXMailtoLink -To $To -Cc $Cc -Subject $Subject -Body $Body -ShorterBodies $ShorterBodies -CutNote $CutNote -MaxLength $MaxLength)
}

function ConvertTo-SelfXTicketDeviceValue {
    # Value read from the device (group tag, category, OU) for the routing: invalid values become empty.
    # Kind OUName: the value of the first OU= component of an OU (OU=Berlin,OU=Sites,DC=... gives Berlin) for the subject of the ticket;
    # control characters are removed and the result is cut to 64 characters. '' when the text is no OU or has no OU= component.
    param($Value, [ValidateSet('GroupTag', 'Category', 'OU', 'OUName')][string]$Kind)
    if ($Kind -eq 'OUName') {
        $ou = ConvertTo-SelfXTicketDeviceValue $Value 'OU'
        if (-not $ou) { return '' }
        $components = Split-SelfXDistinguishedName $ou
        if ($null -eq $components) { return '' }
        $first = @($components) | Where-Object { [string]::Equals("$($_.Type)", 'OU', [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
        if (-not $first) { return '' }
        $name = [regex]::Replace("$($first.Value)", '[\x00-\x1F\x7F]+', '').Trim()
        if ($name.Length -gt 64) { $name = $name.Substring(0, 64).TrimEnd() }
        return $name
    }
    $text = "$Value".Trim()
    $pattern = if ($Kind -eq 'OU') { '^[^\x00-\x1F\x7F]{1,400}\z' } else { '^[A-Za-z0-9._ -]{1,64}\z' }
    if ($text -match $pattern) { return $text }
    return ''
}

function ConvertTo-SelfXSupportPhone {
    # Phone number of a support contact: digits, space and + ( ) . / - only, 3 to 30 characters. Anything else gives '' (not shown).
    param($Value)
    $text = "$Value".Trim()
    if ($text -match '^[0-9+()./ -]{3,30}\z') { return $text }
    return ''
}

# Characters that a shown text must not contain: control characters, the marks and embeddings that change the reading direction
# (they could turn the shown text around) and line separators. Same set as SupportLinks.ps1.
$script:SelfXDisplayTextForbidden = '[\x00-\x1F\x7F-\x9F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069\uFEFF]'

function ConvertTo-SelfXSupportHours {
    # Support hours of a unit (free text such as Mon-Fri 08:00-17:00): no control characters, no characters that change the reading
    # direction, no line separators, at most 60 characters. Anything else gives ''.
    param($Value)
    $text = "$Value".Trim()
    if ($text.Length -le 60 -and $text -notmatch $script:SelfXDisplayTextForbidden) { return $text }
    return ''
}

function Split-SelfXDistinguishedName {
    # Splits a distinguished name, or a part of one, into its components at the commas that are not escaped (\,).
    # Each component is Type=Value: spaces around = and , are dropped, escapes stay as written (\, stays \,), an escaped space at the
    # end of a value stays. Returns $null when a component has no valid type or no value: the text is then not a distinguished name.
    param([AllowNull()][AllowEmptyString()][string]$Value)
    $text = "$Value"
    if (-not $text.Trim()) { return $null }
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
        if ($char -eq ',') {
            $parts.Add($current.ToString())
            [void]$current.Clear()
            continue
        }
        [void]$current.Append($char)
    }
    $parts.Add($current.ToString())
    $components = New-Object System.Collections.Generic.List[object]
    foreach ($part in $parts) {
        # The type has no backslash, so the first = ends it.
        $equals = $part.IndexOf('=')
        if ($equals -lt 1) { return $null }
        $type = $part.Substring(0, $equals).Trim()
        $raw = $part.Substring($equals + 1).TrimStart()
        $name = $raw.TrimEnd()
        if ($name.Length -lt $raw.Length) {
            # An odd number of backslashes at the end escapes the first trailing space: keep that space.
            $slashes = $name.Length - $name.TrimEnd('\').Length
            if ($slashes % 2 -eq 1) { $name += ' ' }
        }
        if ($type -notmatch '^[A-Za-z][A-Za-z0-9-]{0,30}\z' -or -not $name) { return $null }
        $components.Add([pscustomobject]@{ Type = $type; Value = $name })
    }
    return , $components.ToArray()
}

function Get-SelfXOuFromDistinguishedName {
    # OU part of the distinguished name of the computer account: every component after the first one (the computer name).
    # An escaped comma in the computer name (CN=PC\,1) is part of that name. Returns '' when the text is not a distinguished name.
    param([AllowNull()][AllowEmptyString()][string]$DistinguishedName)
    $components = Split-SelfXDistinguishedName $DistinguishedName
    if ($null -eq $components) { return '' }
    $list = @($components)
    if ($list.Count -lt 2) { return '' }
    return (($list[1..($list.Count - 1)] | ForEach-Object { "$($_.Type)=$($_.Value)" }) -join ',')
}

function Test-SelfXOuComponentMatch {
    # True when the components of Pattern (one or more RDNs, e.g. OU=Berlin or OU=Berlin,OU=Sites) appear one after the other in the
    # components of the OU of the device. Only whole components count: OU=Berlin does not match OU=Berlin-Nord. Case is ignored.
    param([object[]]$Components, [object[]]$Pattern)
    $have = @($Components)
    $want = @($Pattern)
    if ($want.Count -eq 0 -or $have.Count -lt $want.Count) { return $false }
    for ($start = 0; $start -le ($have.Count - $want.Count); $start++) {
        $all = $true
        for ($k = 0; $k -lt $want.Count; $k++) {
            $a = $have[$start + $k]
            $b = $want[$k]
            $sameType = [string]::Equals("$($a.Type)", "$($b.Type)", [StringComparison]::OrdinalIgnoreCase)
            $sameValue = [string]::Equals("$($a.Value)", "$($b.Value)", [StringComparison]::OrdinalIgnoreCase)
            if (-not ($sameType -and $sameValue)) { $all = $false; break }
        }
        if ($all) { return $true }
    }
    return $false
}

function Read-SelfXTicketConfig {
    <#
    .SYNOPSIS
        Reads Ticket_Config.xml: Units (the support contacts: Id, Mail, optional Cc, Phone and Hours) and Rules. A rule is one assignment: Source GroupTag or
        OU, Match = exact value (on OU: one or more whole components of the distinguished name) or Regex, optional Category (exact device
        category, case is ignored), Unit = Id of the support contact or the named group "unit" of the Regex.
        Any number of units and rules (limits MaxUnits and MaxRules). Entries that are not valid are skipped and named in Errors (without
        addresses or values of the device); a file that cannot be read gives an empty configuration (the default recipient is used).
    #>
    param([Parameter(Mandatory = $true)][string]$Path, [int]$MaxUnits = 500, [int]$MaxRules = 2000)
    $errors = New-Object System.Collections.Generic.List[string]
    $units = @{}
    $rules = New-Object System.Collections.Generic.List[object]
    $doc = New-Object Xml.XmlDocument
    $doc.XmlResolver = $null
    $reader = $null
    try {
        $settings = New-Object Xml.XmlReaderSettings
        $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $reader = [Xml.XmlReader]::Create($Path, $settings)
        $doc.Load($reader)
    } catch {
        $errors.Add("The file cannot be read: $($_.Exception.Message)")
        return [pscustomobject]@{ Units = $units; Rules = @(); Errors = $errors.ToArray() }
    } finally {
        if ($reader) { $reader.Dispose() }
    }

    $count = 0
    foreach ($node in @($doc.SelectNodes('/Ticket_Config/Units/Unit'))) {
        $count++
        if ($count -gt $MaxUnits) { $errors.Add("More than $MaxUnits units: the rest is ignored."); break }
        $id = $node.GetAttribute('Id').Trim()
        $mail = $node.GetAttribute('Mail').Trim()
        $cc = $node.GetAttribute('Cc').Trim()
        if ($id -notmatch '^[A-Za-z0-9._-]{1,40}\z') { $errors.Add("Unit $count has no valid Id (letters, digits . _ -, up to 40)."); continue }
        if ($units.ContainsKey($id)) { $errors.Add("Unit '$id' is listed twice: the first entry is used."); continue }
        if (-not (Test-SelfXTicketAddress $mail)) { $errors.Add("Unit '$id' has no valid Mail address: skipped."); continue }
        if ($cc -and -not (Test-SelfXTicketAddress $cc)) { $errors.Add("Unit '$id' has no valid Cc address: skipped."); continue }
        # Phone and Hours are optional and only shown in the help window: an invalid value is left out, the unit stays.
        $phoneValue = $node.GetAttribute('Phone')
        $hoursValue = $node.GetAttribute('Hours')
        $phone = ConvertTo-SelfXSupportPhone $phoneValue
        $hours = ConvertTo-SelfXSupportHours $hoursValue
        if ($phoneValue.Trim() -and -not $phone) { $errors.Add("Unit '$id' has no valid Phone (digits, space + ( ) . / -, 3 to 30 characters): not shown.") }
        if ($hoursValue.Trim() -and -not $hours) { $errors.Add("Unit '$id' has no valid Hours (up to 60 characters without control characters): not shown.") }
        $units[$id] = [pscustomobject]@{ Id = $id; Mail = $mail; Cc = $cc; Phone = $phone; Hours = $hours }
    }

    $count = 0
    foreach ($node in @($doc.SelectNodes('/Ticket_Config/Rules/Rule'))) {
        $count++
        if ($count -gt $MaxRules) { $errors.Add("More than $MaxRules rules: the rest is ignored."); break }
        $source = $node.GetAttribute('Source').Trim()
        $match = $node.GetAttribute('Match')
        $pattern = $node.GetAttribute('Regex')
        $unit = $node.GetAttribute('Unit').Trim()
        $category = $node.GetAttribute('Category').Trim()
        if ($source -eq 'Category') {
            $errors.Add("Rule ${count}: Source Category alone is not an assignment; write the category as the Category attribute of a GroupTag or OU rule: skipped.")
            continue
        }
        $sourceName = @('GroupTag', 'OU') | Where-Object { $_ -eq $source } | Select-Object -First 1
        if (-not $sourceName) { $errors.Add("Rule ${count}: Source must be GroupTag or OU: skipped."); continue }
        if ($category -and $category -notmatch '^[A-Za-z0-9._ -]{1,64}\z') { $errors.Add("Rule ${count}: Category is not valid (letters, digits, space . _ -, up to 64 characters): skipped."); continue }
        if ((-not $match -and -not $pattern) -or ($match -and $pattern)) { $errors.Add("Rule ${count}: use exactly one of Match and Regex: skipped."); continue }
        $regex = $null
        $matchParts = @()
        if ($pattern) {
            if ($pattern.Length -gt 300) { $errors.Add("Rule ${count}: Regex is longer than 300 characters: skipped."); continue }
            try {
                $regex = New-Object Text.RegularExpressions.Regex($pattern, ([Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant'), [timespan]::FromMilliseconds(200))
            } catch { $errors.Add("Rule ${count}: Regex is not valid: skipped."); continue }
            if (-not $unit -and $regex.GroupNumberFromName('unit') -lt 0) { $errors.Add("Rule ${count}: needs Unit or a named group 'unit' in the Regex: skipped."); continue }
        } else {
            if (-not $unit) { $errors.Add("Rule ${count}: needs a Unit: skipped."); continue }
            if ($sourceName -eq 'OU') {
                # Match on OU: one or more whole components (OU=... or CN=...), no control characters, up to 400 characters.
                $parsed = $null
                if ($match.Length -le 400 -and $match -notmatch '[\x00-\x1F\x7F]') { $parsed = Split-SelfXDistinguishedName $match }
                if ($null -eq $parsed) { $errors.Add("Rule ${count}: Match on OU must be one or more components such as OU=Berlin or OU=Berlin,OU=Sites: skipped."); continue }
                $matchParts = @($parsed)
            }
        }
        if ($unit -and -not $units.ContainsKey($unit)) { $errors.Add("Rule ${count}: unit '$unit' is not listed: skipped."); continue }
        $rules.Add([pscustomobject]@{ Index = $count; Source = $sourceName; Match = $match; MatchParts = $matchParts; Regex = $regex; Category = $category; Unit = $unit })
    }
    # Plain arrays (not generic lists) in the result.
    return [pscustomobject]@{ Units = $units; Rules = $rules.ToArray(); Errors = $errors.ToArray() }
}

function Resolve-SelfXTicketUnit {
    # Two passes: first every rule with Category, then every rule without; in each pass the order of the file counts and the first
    # matching rule wins. A rule with Category matches only when its source and the category of the device both match, so it wins over
    # the same rule without Category wherever it stands. Returns Unit, Mail, Cc, Phone, Hours, Source, WithCategory and Assignment, or
    # $null (default recipient). Assignment is the value of the device the rule used, for the subject: the group tag, or the first OU=
    # component of the OU (ConvertTo-SelfXTicketDeviceValue -Kind OUName); the category never, it has its own place in the subject.
    param([Parameter(Mandatory = $true)]$Config, [string]$GroupTag, [string]$Category, [string]$OU)
    $values = @{
        GroupTag = ConvertTo-SelfXTicketDeviceValue $GroupTag 'GroupTag'
        Category = ConvertTo-SelfXTicketDeviceValue $Category 'Category'
        OU       = ConvertTo-SelfXTicketDeviceValue $OU 'OU'
    }
    $ouParts = @()
    $ouValid = $false
    if ($values.OU) {
        $parsed = Split-SelfXDistinguishedName $values.OU
        if ($null -ne $parsed) { $ouParts = @($parsed); $ouValid = $true }
    }
    foreach ($withCategory in @($true, $false)) {
        foreach ($rule in @($Config.Rules)) {
            $ruleCategory = "$($rule.Category)"
            if ([bool]$ruleCategory -ne $withCategory) { continue }
            if ($withCategory -and -not [string]::Equals($ruleCategory, $values.Category, [StringComparison]::OrdinalIgnoreCase)) { continue }
            $value = $values[$rule.Source]
            if (-not $value) { continue }
            $unitId = ''
            if ($rule.Regex) {
                try { $found = $rule.Regex.Match($value) } catch { continue }
                if (-not $found.Success) { continue }
                $unitId = if ($rule.Unit) { $rule.Unit } else { $found.Groups['unit'].Value }
            } elseif ($rule.Source -eq 'OU') {
                if (-not $ouValid -or -not (Test-SelfXOuComponentMatch -Components $ouParts -Pattern @($rule.MatchParts))) { continue }
                $unitId = $rule.Unit
            } else {
                if ($value -ne $rule.Match) { continue }
                $unitId = $rule.Unit
            }
            if ($unitId -and $Config.Units.ContainsKey($unitId)) {
                $unit = $Config.Units[$unitId]
                $label = if ($withCategory) { "$($rule.Source)+Category" } else { "$($rule.Source)" }
                $assignment = if ($rule.Source -eq 'OU') { ConvertTo-SelfXTicketDeviceValue $values.OU 'OUName' } else { $values.GroupTag }
                return [pscustomobject]@{
                    Unit = $unit.Id; Mail = $unit.Mail; Cc = $unit.Cc; Phone = "$($unit.Phone)"; Hours = "$($unit.Hours)"
                    Source = "Rule $($rule.Index) ($label)"; WithCategory = [bool]$withCategory; Assignment = "$assignment"
                }
            }
        }
    }
    return $null
}
