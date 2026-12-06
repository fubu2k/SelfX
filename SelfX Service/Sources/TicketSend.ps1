<#
.SYNOPSIS
    Opens the ticket e-mail in the mail program of the user (GUI helper).

.DESCRIPTION
    Needs TicketMail.ps1 (ticket model) and SupportReport.ps1 (Outlook helper) in the same session.
    Loaded by the SelfX GUI in the signed-in user session; defining these functions alone performs no
    action. Send-SelfXTicket:
      1. checks the recipient and the Cc address (they come from the package configuration, never from the user),
      2. saves the whole text of the ticket as a text file in the folder of the user that the window names
         (Resolve-SelfXUserReportFolder in SupportReport.ps1: Downloads\<name of the language>, else %LOCALAPPDATA%\SelfX\Reports).
         Own TicketInfo-* files there older than 14 days are deleted; the file name is fixed, nothing the user typed is in it,
      3. opens a new e-mail with subject, text and the file attached:
         - classic Outlook through COM (everything filled in, file attached), else
         - the default mail app through a mailto link (new Outlook or any other program) and an Explorer window with the
           file selected, so the user can attach it: a mailto link cannot carry a file. A text too long for the link leaves
           out whole blocks (device information first) and ends with CutNote, which names the file.
    The e-mail is only displayed, never sent: the user checks it and sends it. Nothing runs
    elevated and nothing is sent automatically.

.NOTES
    Name    : TicketSend.ps1
    Package : SelfX Service
    Context : GUI helper (signed-in user)
    Version : 3.1.5

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Get-SelfXSupportContact: on a terminal server TerminalServer_Support_Mail is the support e-mail and
                                              the ticket recipient; the ticket routing is not used there
    3.1.0    2026-11-28  fubu2k               Get-SelfXHelpContact: the help window and the device logs e-mail use the address of the own
                                              support unit (same routing as the ticket, only with the ticket on, only on Windows 11); Phone and
                                              Hours of the unit
    3.1.1    2026-12-01  fubu2k               Get-SelfXTicketDeviceValues: OU through Get-SelfXOuFromDistinguishedName (escaped comma in the
                                              computer name); comments: the scripts of the wizard set only GroupTag or Category; comment of
                                              Get-SelfXSupportContact names assignment, group tag and category; comment of
                                              Get-SelfXTicketTarget names the assignment
    3.1.1    2026-12-02  fubu2k               B24: Get-SelfXResponsibleTarget is the one place that names the responsible address (registry, assignment,
                                              Ticket_Mail, Support_Mail); the help window and the ticket both use it. Without a match the help
                                              window names Ticket_Mail (as the ticket does) and no second address
    3.1.1    2026-12-02  fubu2k               Follow-up to B24: an address of the device or of an assignment that is not one plain address gives the
                                              default recipient (group tag and category stay); Get-SelfXHelpContact returns the whole target
                                              (Target) and the device logs e-mail goes to the same address as the ticket (ReportMail = Mail with
                                              the ticket on)
    3.1.2    2026-12-03  fubu2k               B27: the file holds the whole text of the ticket and is written as a new file into the folder of the user
                                              (-Destination from Resolve-SelfXUserReportFolder); own files older than 14 days are deleted instead of all
                                              older ones; mailto leaves out whole blocks and ends with -CutNote; Explorer through Show-SelfXFileInFolder;
                                              -DeviceInfoText removed
    3.1.2    2026-12-03  fubu2k               B-2-R: mailto shortens the description by whole lines (-Ticket); the former folder %LOCALAPPDATA%\SelfX\Reports
                                              is cleaned too (-LegacyFolder, Clear-SelfXLegacyReportFolder)
    3.1.3    2026-12-04  fubu2k               R4: address of the organization from the policy (Ticket_Org_Mail, Ticket_Org_Cc of
                                              HKLM\SOFTWARE\Policies\SelfX, Get-SelfXPolicy): after the address set by hand for the device and
                                              before the assignments of Ticket_Config.xml (Source Policy); the help window then shows the phone
                                              and hours of the configuration (policy before file)
    3.1.4    2026-12-04  fubu2k               R4-R: the comment of Get-SelfXResponsibleTarget names the address of the organization from the
                                              policy in the order (only with the ticket on)
    3.1.5    2026-12-06  fubu2k               F2: Get-SelfXTicketTarget returns Assignment (value of the device that the matching rule of
                                              Ticket_Config.xml used, for the subject); empty for the registry, the policy and the default
#>

function Get-SelfXTicketDeviceValues {
    # Reads the values for the routing (read only): group tag and category as set by the administrator in
    # HKLM\SOFTWARE\SelfX\Support (GroupTag and Category, each written by its own Intune platform script of the package wizard;
    # TicketMail and TicketCc only when an administrator sets an address for this device by hand; only administrators can write
    # there) and the OU of the computer account (Distinguished-Name of the Group Policy state, hybrid devices). Invalid values become
    # empty; an address must be exactly one plain address.
    # R4: OrgMail and OrgCc are Ticket_Org_Mail and Ticket_Org_Cc of the policy of SelfX (SelfXPolicy.ps1; checked there, only from the
    # protected key HKLM\SOFTWARE\Policies\SelfX). SelfXPolicy is the result of Get-SelfXPolicy; without it the policy is read here when
    # SelfXPolicy.ps1 is loaded, otherwise there is no address of the organization.
    param(
        [string]$SupportKey = 'HKLM:\SOFTWARE\SelfX\Support',
        [string]$PolicyKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine',
        $SelfXPolicy = $null
    )
    $support = Get-ItemProperty -LiteralPath $SupportKey -ErrorAction SilentlyContinue
    $policy = Get-ItemProperty -LiteralPath $PolicyKey -ErrorAction SilentlyContinue
    $groupTag = ''; $category = ''; $ou = ''; $mail = ''; $cc = ''; $orgMail = ''; $orgCc = ''
    if ($null -eq $SelfXPolicy -and (Get-Command -Name Get-SelfXPolicy -CommandType Function -ErrorAction SilentlyContinue)) { $SelfXPolicy = Get-SelfXPolicy }
    if ($null -ne $SelfXPolicy -and $SelfXPolicy.State -ceq 'Applied') {
        $orgValue = "$($SelfXPolicy.Values['Ticket_Org_Mail'])".Trim()
        $orgCcValue = "$($SelfXPolicy.Values['Ticket_Org_Cc'])".Trim()
        if (Test-SelfXTicketAddress $orgValue) { $orgMail = $orgValue }
        if ($orgMail -and (Test-SelfXTicketAddress $orgCcValue)) { $orgCc = $orgCcValue }
    }
    if ($support) {
        $groupTag = ConvertTo-SelfXTicketDeviceValue $support.GroupTag 'GroupTag'
        $category = ConvertTo-SelfXTicketDeviceValue $support.Category 'Category'
        $mailValue = ("$($support.TicketMail)").Trim()
        $ccValue = ("$($support.TicketCc)").Trim()
        if (Test-SelfXTicketAddress $mailValue) { $mail = $mailValue }
        if ($mail -and (Test-SelfXTicketAddress $ccValue)) { $cc = $ccValue }
    }
    if ($policy) {
        $distinguishedName = "$($policy.'Distinguished-Name')"
        # OU part of the distinguished name (without the computer name; an escaped comma in the name is part of the name)
        $ou = ConvertTo-SelfXTicketDeviceValue (Get-SelfXOuFromDistinguishedName $distinguishedName) 'OU'
    }
    return [pscustomobject]@{ GroupTag = $groupTag; Category = $category; OU = $ou; Mail = $mail; Cc = $cc; OrgMail = $orgMail; OrgCc = $orgCc }
}

function Get-SelfXSupportContact {
    # Support addresses of the window, from the configuration only (Tool_Config.xml).
    #  - Client (Windows 11): Support_Mail; Ticket_Mail (empty = Support_Mail); the ticket routing is used (Ticket_Config.xml and the
    #    address set for the device in the registry, Get-SelfXTicketTarget).
    #  - TerminalServer (Windows Server): TerminalServer_Support_Mail is the support e-mail, the ticket recipient and the address in the
    #    help window. The ticket routing is never used there: the assignment, the group tag and the category describe a device of
    #    one person, not a server for many. Without one plain address in TerminalServer_Support_Mail Support_Mail and Ticket_Mail stay,
    #    still without routing, and Valid is $false so that the window can log it.
    # Needs Test-SelfXTicketAddress (TicketMail.ps1).
    param(
        [string]$Mode,
        [AllowNull()][AllowEmptyString()][string]$SupportMail,
        [AllowNull()][AllowEmptyString()][string]$TicketMail,
        [AllowNull()][AllowEmptyString()][string]$TerminalServerMail
    )
    $support = "$SupportMail".Trim()
    $ticket = "$TicketMail".Trim()
    if (-not $ticket) { $ticket = $support }
    if ($Mode -cne 'TerminalServer') {
        return [pscustomobject]@{ SupportMail = $support; TicketMail = $ticket; UseRouting = $true; Source = 'Client'; Valid = $true }
    }
    $fixed = "$TerminalServerMail".Trim()
    if (Test-SelfXTicketAddress $fixed) {
        return [pscustomobject]@{ SupportMail = $fixed; TicketMail = $fixed; UseRouting = $false; Source = 'TerminalServer'; Valid = $true }
    }
    return [pscustomobject]@{ SupportMail = $support; TicketMail = $ticket; UseRouting = $false; Source = 'TerminalServerFallback'; Valid = $false }
}

function Get-SelfXTicketTarget {
    # Recipient, Cc and assignment for this device (Unit = Id of the support contact, Source = how it was found): 1. the address set by hand for this device in the registry (TicketMail,
    # TicketCc; then without Phone and Hours of a unit), 2. the address of the organization from the policy (Ticket_Org_Mail,
    # Ticket_Org_Cc; Source Policy, without Phone and Hours of a unit), 3. the matching assignment of Ticket_Config.xml (a rule with
    # category first), 4. DefaultMail. Assignment is the value of the device that the matching rule used (group tag or first OU= component,
    # Resolve-SelfXTicketUnit) for the subject of the ticket; it stays empty for 1., 2. and 4.
    param(
        [Parameter(Mandatory = $true)][string]$DefaultMail,
        $Config,
        $DeviceValues = (Get-SelfXTicketDeviceValues)
    )
    $target = [pscustomobject]@{
        To = $DefaultMail; Cc = ''; Unit = ''; Phone = ''; Hours = ''; GroupTag = $DeviceValues.GroupTag; Category = $DeviceValues.Category; Source = 'Default'
        Assignment = ''
    }
    if ($DeviceValues.Mail) {
        $target.To = $DeviceValues.Mail; $target.Cc = $DeviceValues.Cc; $target.Source = 'Registry'
        return $target
    }
    if ("$($DeviceValues.OrgMail)") {
        $target.To = "$($DeviceValues.OrgMail)"; $target.Cc = "$($DeviceValues.OrgCc)"; $target.Source = 'Policy'
        return $target
    }
    if ($Config) {
        $resolved = Resolve-SelfXTicketUnit -Config $Config -GroupTag $DeviceValues.GroupTag -Category $DeviceValues.Category -OU $DeviceValues.OU
        if ($resolved) {
            $target.To = $resolved.Mail; $target.Cc = $resolved.Cc; $target.Unit = $resolved.Unit; $target.Source = $resolved.Source
            $target.Phone = "$($resolved.Phone)"; $target.Hours = "$($resolved.Hours)"; $target.Assignment = "$($resolved.Assignment)"
        }
    }
    return $target
}

function Get-SelfXResponsibleTarget {
    # The one place that names the responsible support address of this device, for the help window and for the ticket (both show and use
    # the same value). Order with the ticket on: 1. the address set by hand for the device in the registry, 2. the address of the
    # organization from the policy (Ticket_Org_Mail, Ticket_Org_Cc), 3. the matching assignment of Ticket_Config.xml, 4. Ticket_Mail
    # (empty = Support_Mail, see Get-SelfXSupportContact). With the ticket off: Support_Mail (the policy address is not used).
    # Without routing (terminal server, Contact.UseRouting is not $true) the registry and Ticket_Config.xml are not read at all.
    # An address of the device or of an assignment that is not one plain address is never used: then the default recipient applies (the
    # group tag and the category of the device stay for the ticket text).
    # Returns the result of Get-SelfXTicketTarget (To, Cc, Unit, Phone, Hours, GroupTag, Category, Source, Assignment). Needs Get-SelfXTicketTarget
    # (this file) and Test-SelfXTicketAddress (TicketMail.ps1). Reads HKLM only through Get-SelfXTicketDeviceValues.
    param(
        [Parameter(Mandatory = $true)]$Contact,
        [bool]$TicketAvailable,
        $Routing,
        $DeviceValues
    )
    $support = "$($Contact.SupportMail)".Trim()
    $ticket = "$($Contact.TicketMail)".Trim()
    if (-not $TicketAvailable) {
        return [pscustomobject]@{ To = $support; Cc = ''; Unit = ''; Phone = ''; Hours = ''; GroupTag = ''; Category = ''; Source = 'Default'; Assignment = '' }
    }
    if (-not $ticket) { $ticket = $support }
    if ($Contact.UseRouting -eq $true) {
        if ($null -eq $DeviceValues) { $DeviceValues = Get-SelfXTicketDeviceValues }
        $target = Get-SelfXTicketTarget -DefaultMail $ticket -Config $Routing -DeviceValues $DeviceValues
        if ($target.Source -cne 'Default' -and -not (Test-SelfXTicketAddress "$($target.To)")) {
            $noAddress = [pscustomobject]@{ GroupTag = "$($DeviceValues.GroupTag)"; Category = "$($DeviceValues.Category)"; OU = ''; Mail = ''; Cc = ''; OrgMail = ''; OrgCc = '' }
            $target = Get-SelfXTicketTarget -DefaultMail $ticket -Config $null -DeviceValues $noAddress
        }
        return $target
    }
    $none = [pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = ''; Cc = ''; OrgMail = ''; OrgCc = '' }
    return Get-SelfXTicketTarget -DefaultMail $ticket -Config $null -DeviceValues $none
}

function Get-SelfXHelpContact {
    # Contact of the help window and recipient of the device logs e-mail. Values only from the configuration and HKLM, nothing from the user.
    #  - Routing (Contact.UseRouting, i.e. Windows 11, and the ticket on): the same routing as the ticket (Get-SelfXTicketTarget: address of
    #    the device in the registry, then the rules of Ticket_Config.xml). When it finds a unit or an address of the device (Source is not
    #    Default), that is the address of the own organization: Mail, and Phone and Hours of the unit (empty = not shown). Support_Mail is
    #    then only SelfXMail ("problems with SelfX itself"), unless it is the same address.
    #  - Ticket on, no match (or terminal server): Mail = the address the ticket goes to (Ticket_Mail, empty = Support_Mail; on a terminal
    #    server the fixed address), the global Phone and Hours; no SelfXMail (the help window names exactly one address).
    #  - Ticket off: Mail = SupportMail of the contact, the global Phone and Hours; no SelfXMail.
    # The address comes from Get-SelfXResponsibleTarget, the same function the ticket dialog uses. Target is its whole result: the ticket
    # dialog takes its recipient from there, so the help window, the ticket and the device logs e-mail name one address.
    # ReportMail is the recipient of the device logs e-mail: with the ticket on the same address as Mail (the address the ticket goes to),
    # with the ticket off SupportMail.
    # Needs Get-SelfXResponsibleTarget (this file).
    param(
        [Parameter(Mandatory = $true)]$Contact,
        [bool]$TicketAvailable,
        $Routing,
        $DeviceValues,
        [AllowNull()][AllowEmptyString()][string]$Phone,
        [AllowNull()][AllowEmptyString()][string]$Hours
    )
    $support = "$($Contact.SupportMail)".Trim()
    $target = Get-SelfXResponsibleTarget -Contact $Contact -TicketAvailable $TicketAvailable -Routing $Routing -DeviceValues $DeviceValues
    $result = [pscustomobject]@{
        Organization = $false; Unit = ''; Source = 'Default'; Mail = $support; Phone = "$Phone".Trim(); Hours = "$Hours".Trim()
        SelfXMail = ''; ReportMail = $support; Target = $target
    }
    if (-not $TicketAvailable) { return $result }
    # With the ticket on, the help window and the device logs e-mail name the address the ticket goes to.
    $result.Mail = "$($target.To)"
    $result.ReportMail = "$($target.To)"
    if ($target.Source -ceq 'Default') {
        # No assignment: only this one address, the global Phone and Hours.
        return $result
    }
    $result.Organization = $true
    $result.Unit = "$($target.Unit)"
    $result.Source = "$($target.Source)"
    # R4: the address of the organization from the policy keeps the phone and hours of the configuration (the policy sets them per
    # organization too); an assignment and the address of the device use their own (empty = not shown).
    if ($target.Source -cne 'Policy') {
        $result.Phone = "$($target.Phone)"
        $result.Hours = "$($target.Hours)"
    }
    if ($support -and $support -ine $target.To) { $result.SelfXMail = $support }
    return $result
}

function Save-SelfXTicketAttachment {
    # Whole text of the ticket as a file for the attachment. Returns the path. Own ticket files older than 14 days are deleted first
    # (Remove-SelfXOldReportFiles, SupportReport.ps1). The file is created as a new file: an existing file or link of the same name
    # (same second) gets the next free number, nothing is overwritten and no link is followed.
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text,
        [string]$DeviceName,
        [string]$Destination = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports'),
        [datetime]$Timestamp = [datetime]::Now,
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [string]$LegacyFolder = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports')
    )
    $name = if ($DeviceName -match '^[A-Za-z0-9-]{1,63}\z') { $DeviceName } else { 'device' }
    $folder = [IO.Directory]::CreateDirectory($Destination)
    if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The report folder is a link.' }
    $null = Remove-SelfXOldReportFiles -Folder $folder.FullName -Sid $Sid
    # Old files in the former folder %LOCALAPPDATA%\SelfX\Reports (SupportReport.ps1; never stops the ticket file).
    Clear-SelfXLegacyReportFolder -Folder $LegacyFolder -Destination $folder.FullName -Sid $Sid
    $stamp = $Timestamp.ToString('yyyyMMdd-HHmmss')
    $bytes = [byte[]]((New-Object Text.UTF8Encoding($true)).GetPreamble() + [Text.Encoding]::UTF8.GetBytes($Text))
    for ($n = 1; $n -le 20; $n++) {
        $suffix = if ($n -eq 1) { '' } else { "-$n" }
        $path = Join-Path $folder.FullName ('TicketInfo-{0}{1}-{2}.txt' -f $name, $suffix, $stamp)
        try {
            $stream = New-Object IO.FileStream($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        } catch [IO.IOException] { continue }
        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        return $path
    }
    throw 'No free file name for the ticket file.'
}

function Send-SelfXTicket {
    <#
    .SYNOPSIS
        Opens the ticket e-mail. Returns Status (Outlook, Manual or Error), Path (attached file) and Message.
        Ticket is the result of New-SelfXTicket, To the address from the configuration. Destination is the folder of the user
        (Resolve-SelfXUserReportFolder); CutNote the note at the end of a mailto text that was too long ({0} = name of the file).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$To,
        [Parameter(Mandatory = $true)]$Ticket,
        [string]$DeviceName = $env:COMPUTERNAME,
        [string]$Destination = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports'),
        [string]$Cc = '',
        [string]$CutNote = ''
    )
    if (-not (Test-SelfXTicketAddress $To)) {
        return [pscustomobject]@{ Status = 'Error'; Path = $null; Message = 'Invalid recipient address.' }
    }
    if ($Cc -and -not (Test-SelfXTicketAddress $Cc)) {
        return [pscustomobject]@{ Status = 'Error'; Path = $null; Message = 'Invalid Cc address.' }
    }
    try {
        $file = Save-SelfXTicketAttachment -Text "$($Ticket.Body)" -DeviceName $DeviceName -Destination $Destination
    } catch {
        return [pscustomobject]@{ Status = 'Error'; Path = $null; Message = $_.Exception.Message }
    }
    $errors = @()
    try {
        New-SelfXOutlookMail -To $To -Cc $Cc -Subject $Ticket.Subject -Body $Ticket.Body -Attachment $file
        return [pscustomobject]@{ Status = 'Outlook'; Path = $file; Message = '' }
    } catch { $errors += "Outlook: $($_.Exception.Message)" }
    try {
        # A text too long for the link: the device block first, then the description by whole lines; the fixed fields stay
        # (Get-SelfXTicketMailtoBody). A ticket object without the parts of New-SelfXTicket uses its shorter bodies.
        $shorter = @(foreach ($property in 'BodyWithoutDevice', 'HeadBody') { if ($Ticket.PSObject.Properties[$property]) { "$($Ticket.$property)" } })
        $note = "$CutNote".Replace('{0}', (Split-Path -Leaf $file))
        $link = ConvertTo-SelfXTicketMailto -To $To -Cc $Cc -Subject $Ticket.Subject -Body $Ticket.Body -ShorterBodies $shorter -CutNote $note -Ticket $Ticket
        Start-Process -FilePath $link
        Show-SelfXFileInFolder -Path $file
        return [pscustomobject]@{ Status = 'Manual'; Path = $file; Message = ($errors -join ' / ') }
    } catch {
        $errors += "mailto: $($_.Exception.Message)"
        return [pscustomobject]@{ Status = 'Error'; Path = $file; Message = ($errors -join ' / ') }
    }
}
