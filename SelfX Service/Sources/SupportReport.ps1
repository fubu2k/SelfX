<#
.SYNOPSIS
    Open a new e-mail to the support with the device logs report attached (GUI helper).

.DESCRIPTION
    Loaded by the SelfX GUI in the signed-in user session; defining these functions alone
    performs no action. After the System action SelfX_Device_CollectLogs.ps1 (catalog
    Post_Action MailReport) has written the report to ProgramData\SelfXService\Reports\<SID of the
    user>, Send-SelfXSupportReport:
      1. takes the newest DeviceLogs-* file of the current user (only that user can read it),
      2. copies it to the folder of the user that the window names (Resolve-SelfXUserReportFolder: Downloads\<name of the
         language>, for example Downloads\SelfX-Berichte; %LOCALAPPDATA%\SelfX\Reports when that folder cannot be used).
         SelfX files there that are older than 14 days are deleted (Remove-SelfXOldReportFiles); a copy of the same report
         is replaced,
      3. adds the user's own SelfX logs (ProgramData\SelfXService\Logs\Users\<own SID>, last DeviceLogs_Days
         days) to the copy with the rights of the user. They are not read by the System
         action: the folder is user-writable, so a read as SYSTEM could be redirected to protected
         files. Only the own SID folder is used, never the logs of another user. A problem here never
         stops the e-mail,
      4. opens a new e-mail with the copy attached:
         - classic Outlook through COM (recipient, subject and text filled in), else
         - outlook.exe /a <file> (Outlook fills in nothing, the user adds the recipient), else
         - the default mail app through mailto: and an Explorer window with the file selected,
           so the user can attach the file (for example new Outlook, which has no COM interface). A mailto link cannot carry a
           file: the text for this way (ManualBody) does not say that a file is attached, and the window tells the user to
           attach it. A link that is too long is shortened by whole lines and ends with a note (ConvertTo-SelfXMailtoLink).
    The e-mail is only displayed, never sent: the user describes the issue and sends it.
    Nothing runs elevated and nothing is sent automatically.

.NOTES
    Name    : SupportReport.ps1
    Package : SelfX Service
    Context : GUI helper (signed-in user)
    Version : 3.1.12
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Own user logs: owner check also on Windows PowerShell 5.1 (File.GetAccessControl);
                                              still fails closed when the owner cannot be read
    3.1.1    2026-12-01  fubu2k               Empty catch blocks write one fixed line to the log (the type of the exception, never its text) when the log function exists.
    3.1.2    2026-12-03  fubu2k               B27/B43: folder of the user Downloads\<name> with checks and fallback (Resolve-SelfXUserReportFolder,
                                              Get-SelfXReportFolderName, Get-SelfXDownloadsFolder, Get-SelfXItemOwnerSid), cleanup of own SelfX
                                              files older than 14 days (Remove-SelfXOldReportFiles), Explorer with a checked path
                                              (Show-SelfXFileInFolder), mailto link that leaves out whole lines and adds a note
                                              (ConvertTo-SelfXMailtoLink), Send-SelfXSupportReport -ManualBody -CutNote
    3.1.2    2026-12-03  fubu2k               B-2-R: ConvertTo-SelfXMailtoLink tries the whole text with the note before it takes lines away; the former folder
                                              %LOCALAPPDATA%\SelfX\Reports is cleaned like the folder of the user (Clear-SelfXLegacyReportFolder);
                                              comment on the second copy of the address pattern
    3.1.3    2026-12-04  fubu2k               R8b: Send-SelfXReportMail (mail step taken out of Send-SelfXSupportReport, behaviour unchanged), Get-SelfXLatestSessionReport and
                                              Send-SelfXSessionReport for the session report of a terminal server; Remove-SelfXOldReportFiles also removes SessionLogs-* files
    3.1.4    2026-12-04  fubu2k               R8b-R: Get-SelfXUserLogFiles returns LastWriteTime of the listing; exit code of the missing folder of the session report and its text (Get-SelfXSessionReportExitTextKey)
    3.1.5    2026-12-04  fubu2k               R5b: the user logs of the report come from the places of the mode (Get-SelfXUserLogPlaces: terminal server profile first,
                                              client Logs\Users first; the second only when the first has no log); Get-SelfXUserLogFiles reads a given folder
    3.1.6    2026-12-04  fubu2k               R5b-R: the folder in the profile is refused when SelfX above Logs is a link, as by the writer (SelfXLog.ps1);
                                              Send-SelfXSupportReport -Mode (the window passes its mode: the background runspace has no
                                              SelfXEnvironment.ps1); without Get-SelfXUserLogOrder only the exact mode Client reads Logs\Users first
    3.1.7    2026-12-06  fubu2k               F26: Logs\Users\<SID> is read only when that user owns the folder (as the writer); Read-SelfXUserLogText checks
                                              the owner of the open file (and in PowerShell 7 its attributes) at the handle before it reads
    3.1.8    2026-12-06  fubu2k               F21: the folder of the user is used only inside the profile (Downloads and the fallback), with no link
                                              between the profile and it, and only while nobody but the user, SYSTEM and the administrators has a
                                              right on it (Test-SelfXFolderPrivate, also rules that only new files inherit; else SharedFolder or
                                              OutsideProfile); a new folder is created with that protected DACL in one step (New-SelfXPrivateUserFolder)
    3.1.9    2026-12-06  fubu2k               One check for every user log that a report reads (Open-SelfXOwnLogFile, also used by the session report): below
                                              the own log folders, no folder and no link by the path, then at the open handle a plain file owned by the
                                              user; Read-SelfXUserLogText takes AllowedRoots (the own folder Logs\Users\<SID> and the folder in the
                                              profile) and refuses with the fixed reasons of the session report (outside, notfile, link, owner). PowerShell
                                              7 only (the attributes of the handle); Get-SelfXStreamOwnerSid moved here from SessionReport.ps1.
                                              Send-SelfXReportMail and Send-SelfXSessionReport take Cc (the ticket path of the session report)
    3.1.10   2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.11   2026-12-13  fubu2k               F34: the report folder and the user log folders are below Get-SelfXLogDataRoot when SelfXPaths.ps1 is
                                              loaded
    3.1.12   2026-12-25  fubu2k               The report is taken only from a folder and a file that SYSTEM or administrators own (no link); no fixed path when the
                                              data folder is not known; an elevated window opens the e-mail with the token of the desktop
#>

function ConvertTo-SelfXMailtoLink {
    # mailto link for the default mail app. To and Cc are empty or one plain address (from the configuration; never from the user).
    # Some mail apps do not open a link longer than MaxLength. Then the text is shortened, never inside a line:
    #   1. each of ShorterBodies in turn (the caller gives them in order, for example the ticket without the device block, then the
    #      fixed fields only), each followed by an empty line and CutNote;
    #   2. whole lines from the end of the shortest text, then CutNote;
    #   3. CutNote alone.
    # CutNote tells the user where the whole text is (the window puts the name of the file in it). It is encoded like the body.
    param(
        [AllowEmptyString()][string]$To = '',
        [AllowEmptyString()][string]$Subject = '',
        [AllowEmptyString()][string]$Body = '',
        [AllowEmptyString()][string]$Cc = '',
        [string[]]$ShorterBodies = @(),
        [AllowEmptyString()][string]$CutNote = '',
        [int]$MaxLength = 1800
    )
    # Same pattern as Test-SelfXTicketAddress of TicketMail.ps1 (this file also runs as text in the background runspace, without
    # TicketMail.ps1); change both together (Test-ReportMail.ps1 checks it).
    $addressPattern = '^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,}\z'
    if ($To -and $To -notmatch $addressPattern) { throw 'Invalid recipient address.' }
    if ($Cc -and $Cc -notmatch $addressPattern) { throw 'Invalid Cc address.' }
    $note = "$CutNote".Trim()
    # Without a note of the window an English one (like every other fallback text).
    if (-not $note) { $note = '[The text was too long for the mail program and was shortened.]' }
    $prefix = 'mailto:{0}?subject={1}' -f $To, [uri]::EscapeDataString("$Subject")
    if ($Cc) { $prefix += "&cc=$Cc" }
    $prefix += '&body='
    $encode = { param([string]$Text) [uri]::EscapeDataString($Text) }
    $fits = { param([string]$Text) (($prefix.Length + (& $encode $Text).Length) -le $MaxLength) }
    $withNote = {
        param([string]$Text)
        $kept = "$Text".TrimEnd()
        if ($kept) { return ($kept + "`r`n`r`n" + $note) }
        return $note
    }
    if (& $fits $Body) { return ($prefix + (& $encode $Body)) }
    $shorter = @($ShorterBodies | Where-Object { $null -ne $_ })
    if (-not $shorter.Count) {
        # The whole text with the note first (a text that ends with empty lines or spaces can fit then).
        $text = & $withNote $Body
        if (& $fits $text) { return ($prefix + (& $encode $text)) }
    }
    foreach ($candidate in $shorter) {
        $text = & $withNote $candidate
        if (& $fits $text) { return ($prefix + (& $encode $text)) }
    }
    $base = if ($shorter.Count) { $shorter[$shorter.Count - 1] } else { $Body }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in ("$base" -split "\r?\n")) { $lines.Add($line) }
    while ($lines.Count -gt 0) {
        $lines.RemoveAt($lines.Count - 1)
        $text = & $withNote ($lines -join "`r`n")
        if (& $fits $text) { return ($prefix + (& $encode $text)) }
    }
    if (& $fits $note) { return ($prefix + (& $encode $note)) }
    return $prefix
}

function Get-SelfXReportFolderName {
    # Name of the folder in Downloads, from the language file (UI key Report_Folder_Name). A name that is not one plain folder name
    # (path characters, control characters, leading or trailing space, trailing dot, a reserved device name, more than 64
    # characters) gives the English default, so the language file can never point outside the folder of the user.
    param([AllowNull()][AllowEmptyString()][string]$Name)
    $default = 'SelfX Reports'
    $text = "$Name"
    if ($text -cnotmatch '^[^\x00-\x1F\x7F\\/:*?"<>| ][^\x00-\x1F\x7F\\/:*?"<>|]{0,63}\z') { return $default }
    if ($text -match '[. ]\z') { return $default }
    if ($text -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\..*)?\z') { return $default }
    return $text
}

function Get-SelfXDownloadsFolder {
    # The Downloads folder of the signed-in user, as the Windows shell knows it (known folder Downloads, also when it was moved).
    # Empty when it cannot be read; the caller then uses the fallback.
    $shell = $null
    try {
        $shell = New-Object -ComObject Shell.Application
        $space = $shell.NameSpace('shell:Downloads')
        if ($space) { return "$($space.Self.Path)" }
    } catch {
        if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Report folder: the Downloads folder could not be read ({0}).') -f $_.Exception.GetType().Name) 'Warning' }
    } finally {
        if ($shell -and [Runtime.InteropServices.Marshal]::IsComObject($shell)) { $null = [Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
    }
    return ''
}

function Get-SelfXItemOwnerSid {
    # SID of the owner of a file or folder (the link itself is not followed: callers refuse reparse points before).
    param([Parameter(Mandatory = $true)][string]$Path)
    $item = Get-Item -LiteralPath $Path -Force
    $sections = [Security.AccessControl.AccessControlSections]::Owner
    if ($PSVersionTable.PSEdition -eq 'Core') {
        $acl = [IO.FileSystemAclExtensions]::GetAccessControl($item, $sections)
    } elseif ($item.PSIsContainer) {
        $acl = [IO.Directory]::GetAccessControl($item.FullName, $sections)
    } else {
        $acl = [IO.File]::GetAccessControl($item.FullName, $sections)
    }
    return $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
}

function Get-SelfXPrivateFolderSids {
    # F21: the accounts that may have a right on a folder of the user: the user, SYSTEM, the administrators, and the placeholders
    # CREATOR OWNER (S-1-3-0) and OWNER RIGHTS (S-1-3-4), which stand for the owner of a file or folder (the user who creates it).
    param([Parameter(Mandatory = $true)][string]$Sid)
    return @($Sid, 'S-1-5-18', 'S-1-5-32-544', 'S-1-3-0', 'S-1-3-4')
}

function Test-SelfXFolderPrivate {
    # F21: '' when no account other than the user, SYSTEM and the administrators has a right on the folder that reads, writes, deletes
    # or changes anything; also rules that only new files and folders inherit count (a new report would get them). Deny rules are not
    # needed for this. Otherwise 'SharedFolder'; rules that cannot be read are 'SharedFolder' too (fail closed).
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Sid)
    # ReadData/ListDirectory, WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete,
    # ChangePermissions, TakeOwnership and the generic rights (GENERIC_ALL, GENERIC_EXECUTE, GENERIC_WRITE, GENERIC_READ).
    $relevant = [long]0xF00D0157
    try {
        $sections = [Security.AccessControl.AccessControlSections]::Access
        if ($PSVersionTable.PSEdition -eq 'Core') {
            $acl = [IO.FileSystemAclExtensions]::GetAccessControl((New-Object IO.DirectoryInfo $Path), $sections)
        } else {
            $acl = [IO.Directory]::GetAccessControl($Path, $sections)
        }
        $allowed = Get-SelfXPrivateFolderSids -Sid $Sid
        foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
            $mask = ([long][int]$rule.FileSystemRights) -band [long]4294967295
            if (($mask -band $relevant) -eq 0) { continue }
            if ($allowed -notcontains $rule.IdentityReference.Value) { return 'SharedFolder' }
        }
    } catch {
        return 'SharedFolder'
    }
    return ''
}

function New-SelfXPrivateUserFolder {
    # F21: creates the folder (the folders above it must exist) with its final, protected DACL in one step: the user, SYSTEM and the
    # administrators full control, nothing inherited from above. So no other account can open it in the moment after it was created.
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Sid)
    $security = New-Object Security.AccessControl.DirectorySecurity
    $security.SetAccessRuleProtection($true, $false)
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    foreach ($account in @($Sid, 'S-1-5-18', 'S-1-5-32-544')) {
        $identity = New-Object Security.Principal.SecurityIdentifier $account
        $security.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($identity, [Security.AccessControl.FileSystemRights]::FullControl, $inherit, [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow)))
    }
    if ($PSVersionTable.PSEdition -eq 'Core') {
        [IO.FileSystemAclExtensions]::Create((New-Object IO.DirectoryInfo $Path), $security)
    } else {
        $null = [IO.Directory]::CreateDirectory($Path, $security)
    }
}

function Test-SelfXPathInProfile {
    # F21: '' when Path lies below the profile folder and no folder between the profile and Path (Path included) is a junction or a
    # link: then no other account can rename or replace a folder above it. Otherwise 'OutsideProfile' or 'ReparsePoint'.
    param([Parameter(Mandatory = $true)][string]$Path, [AllowNull()][AllowEmptyString()][string]$ProfileRoot)
    if ("$ProfileRoot" -notmatch '^[A-Za-z]:\\') { return 'OutsideProfile' }
    $profileFull = [IO.Path]::GetFullPath($ProfileRoot).TrimEnd('\')
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    if (-not $full.StartsWith($profileFull + '\', [StringComparison]::OrdinalIgnoreCase)) { return 'OutsideProfile' }
    $current = $full
    while ($current.Length -gt $profileFull.Length) {
        $info = New-Object IO.DirectoryInfo $current
        if ([int]$info.Attributes -ne -1 -and ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'ReparsePoint' }
        $current = [IO.Path]::GetDirectoryName($current)
        if (-not $current) { return 'OutsideProfile' }
    }
    return ''
}

function Initialize-SelfXOwnFolder {
    # Makes the folder when it is missing and checks it: a folder, no junction or link, owned by Sid or by one of Owners, and (F21)
    # nobody but the user, SYSTEM and the administrators has a right on it. A missing folder is created with that protected DACL in
    # one step; the folders above it are created as usual (they inherit the rights of the profile).
    # Returns '' when the folder can be used, otherwise the reason (ReparsePoint, NotFolder, CreateFailed, NotOwner, SharedFolder).
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Sid, [string[]]$Owners = @())
    $info = New-Object IO.DirectoryInfo $Path
    if ([int]$info.Attributes -eq -1) {
        try {
            $parent = [IO.Path]::GetDirectoryName($info.FullName)
            if ($parent) { $null = [IO.Directory]::CreateDirectory($parent) }
            New-SelfXPrivateUserFolder -Path $info.FullName -Sid $Sid
        } catch { return 'CreateFailed' }
        $info.Refresh()
    }
    if ($info.Attributes -band [IO.FileAttributes]::ReparsePoint) { return 'ReparsePoint' }
    if (-not ($info.Attributes -band [IO.FileAttributes]::Directory)) { return 'NotFolder' }
    $owner = ''
    try { $owner = Get-SelfXItemOwnerSid -Path $info.FullName } catch { $owner = '' }
    if (-not $owner -or (@($Sid) + @($Owners)) -notcontains $owner) { return 'NotOwner' }
    return (Test-SelfXFolderPrivate -Path $info.FullName -Sid $Sid)
}

function Resolve-SelfXUserReportFolder {
    # Folder of the user for the ticket file and the copy of the device logs report: <Downloads>\<Name> (Name from the language file,
    # checked by Get-SelfXReportFolderName). Everything is in the profile of the signed-in user and runs with the rights of the user.
    # The folder is used only when
    #   - the Downloads folder is a local folder on a fixed drive (no UNC path, no \?\ path, no network or removable drive),
    #   - F21: the Downloads folder lies inside the profile of the user (ProfileRoot), so no other account can rename a folder above it,
    #   - neither the Downloads folder, nor a folder between the profile and it, nor the folder below it is a junction or a link,
    #   - the Downloads folder is not inside a OneDrive folder (CloudRoots; the report holds logs and should not be synchronized),
    #   - the folder below it belongs to the user (Sid) and (F21) nobody but the user, SYSTEM and the administrators has a right on it
    #     (a new folder is created with these rights only).
    # Otherwise the fallback %LOCALAPPDATA%\SelfX\Reports is used (Fallback = $true, Reason says why) when it passes the same checks (in
    # the profile, no link, rights; its owner may also be the administrators: an elevated window creates it so); otherwise Path is ''.
    # Returns Path ('' when no folder can be used), Display (Downloads > <name>, without the profile path), Fallback, Reason.
    param(
        [AllowNull()][AllowEmptyString()][string]$Name,
        [AllowNull()][AllowEmptyString()][string]$KnownFolder = (Get-SelfXDownloadsFolder),
        [string]$Fallback = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports'),
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [string[]]$CloudRoots = @($env:OneDrive, $env:OneDriveCommercial, $env:OneDriveConsumer),
        [AllowNull()][AllowEmptyString()][string]$ProfileRoot = ([Environment]::GetFolderPath('UserProfile'))
    )
    $folderName = Get-SelfXReportFolderName $Name
    $known = "$KnownFolder".Trim()
    $reason = ''
    $full = ''
    if (-not $known) { $reason = 'KnownFolderMissing' }
    elseif ($known -notmatch '^[A-Za-z]:\\') { $reason = 'NotLocal' }
    elseif (-not [IO.Directory]::Exists($known)) { $reason = 'KnownFolderMissing' }
    else {
        $full = [IO.Path]::GetFullPath($known).TrimEnd('\')
        $drive = $null
        try { $drive = New-Object IO.DriveInfo ($full.Substring(0, 3)) } catch { $drive = $null }
        if (-not $drive -or $drive.DriveType -ne [IO.DriveType]::Fixed) { $reason = 'NotLocal' }
        elseif ((New-Object IO.DirectoryInfo $full).Attributes -band [IO.FileAttributes]::ReparsePoint) { $reason = 'ReparsePoint' }
        elseif (Test-SelfXPathInProfile -Path $full -ProfileRoot $ProfileRoot) { $reason = Test-SelfXPathInProfile -Path $full -ProfileRoot $ProfileRoot }
        else {
            foreach ($cloud in @($CloudRoots | Where-Object { "$_" -match '^[A-Za-z]:\\' })) {
                $cloudFull = [IO.Path]::GetFullPath("$cloud").TrimEnd('\')
                if ($full.Equals($cloudFull, [StringComparison]::OrdinalIgnoreCase) -or $full.StartsWith($cloudFull + '\', [StringComparison]::OrdinalIgnoreCase)) { $reason = 'CloudFolder'; break }
            }
        }
    }
    if (-not $reason) {
        $target = Join-Path $full $folderName
        $reason = Initialize-SelfXOwnFolder -Path $target -Sid $Sid
        if (-not $reason) {
            return [pscustomobject]@{ Path = $target; Display = ('{0} {1} {2}' -f (Split-Path -Leaf $full), [char]0x203A, $folderName); Fallback = $false; Reason = '' }
        }
    }
    $fallbackPath = ''
    if ("$Fallback" -match '^[A-Za-z]:\\' -and -not (Test-SelfXPathInProfile -Path $Fallback -ProfileRoot $ProfileRoot) -and
        -not (Initialize-SelfXOwnFolder -Path $Fallback -Sid $Sid -Owners @('S-1-5-32-544'))) { $fallbackPath = $Fallback }
    return [pscustomobject]@{ Path = $fallbackPath; Display = ''; Fallback = $true; Reason = $reason }
}

function Remove-SelfXOldReportFiles {
    # Deletes the own SelfX files of the folder that are older than Days: ticket files (TicketInfo-<device>-<time>.txt) and copies of
    # the device logs report (DeviceLogs-<device>-<time>.zip or .txt) and the session report of a terminal server (SessionLogs-<device>-<time>.zip
    # or .txt, SessionReport.ps1). Never other files, folders, links or files of another owner;
    # nothing when the folder itself is a junction or a link. Returns the number of deleted files.
    param([Parameter(Mandatory = $true)][string]$Folder, [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value), [int]$Days = 14, [datetime]$Now = [datetime]::Now)
    if ($Days -lt 1) { $Days = 1 }
    $info = New-Object IO.DirectoryInfo $Folder
    if (-not $info.Exists -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 0 }
    $limit = $Now.AddDays(-$Days)
    $deleted = 0
    foreach ($file in $info.GetFiles()) {
        if ($file.Name -notmatch '^(TicketInfo-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.txt|DeviceLogs-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.(zip|txt)|SessionLogs-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.(zip|txt))\z') { continue }
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.LastWriteTime -ge $limit) { continue }
        $owner = ''
        try { $owner = Get-SelfXItemOwnerSid -Path $file.FullName } catch { $owner = '' }
        if ($owner -ne $Sid) { continue }
        try { $file.Delete(); $deleted++ } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Report folder: an old SelfX file could not be deleted ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
    }
    return $deleted
}

function Clear-SelfXLegacyReportFolder {
    # The folder that SelfX used before Downloads (%LOCALAPPDATA%\SelfX\Reports, the same place as the fallback): when the files now go
    # elsewhere, own SelfX files older than 14 days are deleted there too, with the same rules (Remove-SelfXOldReportFiles: name
    # pattern, own SID, no links, no folders, nothing through a junction). A missing folder is not created. A problem here never stops
    # the ticket or the report: one log line with the type of the exception.
    param([string]$Folder, [string]$Destination, [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value))
    if (-not $Folder -or $Folder -notmatch '^[A-Za-z]:\\') { return }
    try {
        $legacy = [IO.Path]::GetFullPath($Folder).TrimEnd('\')
        if ($Destination -and $legacy.Equals([IO.Path]::GetFullPath($Destination).TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)) { return }
        $null = Remove-SelfXOldReportFiles -Folder $legacy -Sid $Sid
    } catch {
        if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Report folder: the former SelfX folder could not be cleaned up ({0}).') -f $_.Exception.GetType().Name) 'Warning' }
    }
}

function Show-SelfXFileInFolder {
    # Opens Explorer with the file selected. Only a local file that SelfX wrote (absolute path on a drive, no quote, no link).
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -notmatch '^[A-Za-z]:\\' -or $Path.Contains('"')) { throw 'The file is not a local file.' }
    $info = New-Object IO.FileInfo $Path
    if (-not $info.Exists) { throw 'The file does not exist.' }
    if ($info.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The file is a link.' }
    Start-Process -FilePath ([IO.Path]::Combine($env:SystemRoot, 'explorer.exe')) -ArgumentList "/select,`"$($info.FullName)`""
}

function Get-SelfXReportFolder {
    # Report folder of the current user, written by the System action and readable only by this user.
    # The place comes from SelfXPaths.ps1 only: ProgramData\SelfXService can belong to another user while the service uses a fallback name.
    param([string]$Root = (Join-Path (Get-SelfXLogDataRoot) 'Reports'))
    return (Join-Path $Root ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value))
}

function Test-SelfXReportSource {
    # True when Path is no link and SYSTEM or the administrators own it (the service writes the reports as SYSTEM). TrustedOwnerSids: tests.
    param([Parameter(Mandatory = $true)][string]$Path, [string[]]$TrustedOwnerSids = @('S-1-5-18', 'S-1-5-32-544'))
    try {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
        return ($TrustedOwnerSids -contains (Get-SelfXItemOwnerSid -Path $item.FullName))
    } catch { return $false }
}

function Get-SelfXLatestReport {
    param([Parameter(Mandatory = $true)][string]$Folder)
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { return $null }
    return (Get-ChildItem -LiteralPath $Folder -File -Filter 'DeviceLogs-*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.zip', '.txt' } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1)
}

function Copy-SelfXReport {
    # A copy in the folder of the user stays available after the next run replaces the System copy. Own SelfX files older than
    # 14 days are deleted first, also in the former folder (Clear-SelfXLegacyReportFolder); a copy of the same report is replaced.
    # The copy is written as a new file (no link is followed).
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Destination = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports'),
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [string]$LegacyFolder = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports')
    )
    $folder = [IO.Directory]::CreateDirectory($Destination)
    if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The report folder is a link.' }
    $null = Remove-SelfXOldReportFiles -Folder $folder.FullName -Sid $Sid
    Clear-SelfXLegacyReportFolder -Folder $LegacyFolder -Destination $folder.FullName -Sid $Sid
    $target = Join-Path $folder.FullName (Split-Path -Leaf $Path)
    $existing = New-Object IO.FileInfo $target
    if ([int]$existing.Attributes -ne -1) {
        if ($existing.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Directory)) { throw 'The copy cannot be written.' }
        $existing.Delete()
    }
    [IO.File]::Copy($Path, $target, $false)
    return $target
}

function ConvertTo-SelfXLogDays {
    # DeviceLogs_Days of Tool_Config.xml: 1-60, otherwise 7 (same rule as the System action).
    param($Value)
    $days = 0
    if ([int]::TryParse("$Value", [ref]$days) -and $days -ge 1 -and $days -le 60) { return $days }
    return 7
}

function Get-SelfXSessionNoFolderExitCode {
    # Exit code of the session report (SelfX_Device_CollectSessionLogs.ps1) when no folder of the user can hold the file. The script returns
    # it and the window shows Report_Folder_Failed_Text for it (Get-SelfXSessionReportExitTextKey); both load this file. A function, so
    # that this file only defines functions.
    return 4
}

function Get-SelfXSessionReportExitTextKey {
    # Text key of the window for the end of a user action without the mail step: Report_Folder_Failed_Text for the session report with
    # the exit code of the missing folder, otherwise '' (the texts of the action stay).
    param([string]$PostAction, $ExitCode = $null)
    if (([string]$PostAction).Trim() -ceq 'MailSessionReport' -and "$ExitCode" -ceq "$(Get-SelfXSessionNoFolderExitCode)") { return 'Report_Folder_Failed_Text' }
    return ''
}

function Get-SelfXUserLogPlaces {
    # R5b: the places of the user log in the order of the mode: 'Local' (%LOCALAPPDATA%\SelfX\Logs) and 'Users' (ProgramData\SelfXService\Logs\Users\<SID>).
    # The one reader-side function; the order itself is Get-SelfXUserLogOrder (SelfXEnvironment.ps1, also used by the writer in SelfXLog.ps1).
    # Without that file (the background runspace of the window gets SupportReport.ps1 only) the mode given by the caller decides: only the exact
    # mode Client reads Logs\Users first; any other or no mode reads the profile first (fail closed, the same rule as Get-SelfXUserLogOrder).
    param([string]$Mode = '')
    if (Get-Command -Name Get-SelfXUserLogOrder -CommandType Function -ErrorAction SilentlyContinue) { return @(Get-SelfXUserLogOrder -Mode $Mode) }
    if ($Mode -ceq 'Client') { return @('Users', 'Local') }
    return @('Local', 'Users')
}

function Get-SelfXUserLogFiles {
    # The own logs of the signed-in user: Logs\Users\<own SID>, files *.log of the last Days days. R5b: with Folder (the folder in the
    # profile, %LOCALAPPDATA%\SelfX\Logs) the files of that folder, listed under SelfX-Logs\<EntryFolder>; the same checks.
    # Runs with the rights of the user, so it can only list what this user can read anyway. Nothing of
    # another user is returned: only the folder of the own SID is used. A junction as folder, links and
    # files that another account owns (for example planted in a folder that account created in advance)
    # are skipped, as in SelfXLog.ps1 (Get-SelfXUserLogFolder).
    param(
        [string]$UsersRoot = $(if (Get-Command -Name Get-SelfXLogDataRoot -CommandType Function -ErrorAction Ignore) { Join-Path (Get-SelfXLogDataRoot) 'Logs\Users' } else { Join-Path $env:ProgramData 'SelfXService\Logs\Users' }),
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [int]$Days = 7,
        [string]$Folder = '',
        [ValidateSet('User', 'Local')][string]$EntryFolder = 'User'
    )
    $files = New-Object System.Collections.Generic.List[object]
    # PowerShell names are not case sensitive: $folder below replaces $Folder, so the kind of folder is kept first.
    $profileFolder = [bool]$Folder
    $folder = $(if ($Folder) { $Folder } else { Join-Path $UsersRoot $Sid })
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) { return $files }
    if ((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return $files }
    # F26: the folder Logs\Users\<SID> is used only when this user owns it, the same rule as the writer (Get-SelfXUserLogFolder in
    # SelfXLog.ps1). Another local user can create the folder of a SID before the SelfX of that user does; its content is never read.
    if (-not $profileFolder) {
        $folderOwner = ''
        try { $folderOwner = Get-SelfXItemOwnerSid -Path $folder } catch { $folderOwner = '' }
        if ($folderOwner -ne $Sid) { return $files }
    }
    # R5b-R: the folder in the profile (SelfX\Logs) is refused when SelfX is a link, the same check as the writer (Get-SelfXLocalLogFolder).
    if ($profileFolder -and (([IO.File]::GetAttributes((Split-Path -Parent $folder))) -band [IO.FileAttributes]::ReparsePoint)) { return $files }
    $limit = (Get-Date).AddDays(-$Days)
    foreach ($file in @(Get-ChildItem -LiteralPath $folder -File -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.Name -notlike '*.log' -or $file.LastWriteTime -lt $limit) { continue }
        $owner = $null
        # Fails closed: when the owner cannot be read, the file is skipped. .NET 10 (PowerShell 7) has the
        # FileSystemAclExtensions only; .NET Framework (Windows PowerShell 5.1) has File.GetAccessControl.
        try {
            if ($PSVersionTable.PSEdition -eq 'Core') {
                $sections = [Security.AccessControl.AccessControlSections]::Owner
                $acl = [IO.FileSystemAclExtensions]::GetAccessControl($file, $sections)
            } else {
                $acl = [IO.File]::GetAccessControl($file.FullName)
            }
            $owner = $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
        } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Support report: the owner of a user log could not be read, the file is skipped ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
        if ($owner -ne $Sid) { continue }
        $files.Add([pscustomobject]@{ Path = $file.FullName; Entry = "SelfX-Logs\$EntryFolder\$($file.Name)"; LastWriteTime = $file.LastWriteTime })
    }
    return $files
}

function New-SelfXLogSkip {
    # SecurityException with one of the fixed reasons of Open-SelfXOwnLogFile (a user log that a report does not read; the session report
    # names the reason in Notes.txt).
    param([Parameter(Mandatory = $true)][ValidateSet('outside', 'notfile', 'link', 'owner')][string]$Reason)
    return [Security.SecurityException]::new($Reason)
}

function Test-SelfXReportPathInside {
    # $true when Path lies below Root (normalized, case ignored). A relative path, a path with .. and a UNC path to another root are
    # normalized first, so they cannot pass for a path below Root. A path that cannot be normalized is not inside.
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Root)
    try {
        $full = [IO.Path]::GetFullPath($Path)
        $base = [IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
    } catch { return $false }
    return $full.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)
}

function Get-SelfXStreamOwnerSid {
    # Owner of the file behind an open stream, read at the handle (not again by the path; FileSystemAclExtensions of .NET).
    param([Parameter(Mandatory = $true)][IO.FileStream]$Stream)
    return ([IO.FileSystemAclExtensions]::GetAccessControl($Stream)).GetOwner([Security.Principal.SecurityIdentifier]).Value
}

function Open-SelfXOwnLogFile {
    # The one check of a user log before a report reads it (device logs report: Read-SelfXUserLogText; session report: Read-SelfXSessionLog).
    # By the path: below one of AllowedRoots (normalized), no folder, no link. Then the file is opened once (shared read, so a log that is
    # still written can be read) and checked at the open handle: a plain file (File.GetAttributes(SafeFileHandle): no folder, no reparse
    # point) owned by Sid. A file that was swapped after the listing (for example for a link to another file) is not read. Returns the open
    # stream (the caller reads from it and closes it); a refused file throws a SecurityException with one of the fixed reasons outside,
    # notfile, link or owner. PowerShell 7 only.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
        [Parameter(Mandatory = $true)][string]$Sid
    )
    $inside = $false
    foreach ($root in $AllowedRoots) { if ($root -and (Test-SelfXReportPathInside -Path $Path -Root $root)) { $inside = $true; break } }
    if (-not $inside) { throw (New-SelfXLogSkip 'outside') }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.PSIsContainer) { throw (New-SelfXLogSkip 'notfile') }
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw (New-SelfXLogSkip 'link') }
    $stream = [IO.FileStream]::new($item.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    $keep = $false
    try {
        $attributes = [IO.File]::GetAttributes($stream.SafeFileHandle)
        if ($attributes -band ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReparsePoint)) { throw (New-SelfXLogSkip 'link') }
        if ((Get-SelfXStreamOwnerSid -Stream $stream) -ne $Sid) { throw (New-SelfXLogSkip 'owner') }
        $keep = $true
        return $stream
    } finally { if (-not $keep) { $stream.Dispose() } }
}

function Read-SelfXLogTail {
    # The last MaxBytes bytes of an open log as text (UTF-8, without the byte order mark); a note in front when the file was longer.
    param([Parameter(Mandatory = $true)][IO.FileStream]$Stream, [long]$MaxBytes = 2MB)
    $start = [Math]::Max(0, $Stream.Length - $MaxBytes)
    [void]$Stream.Seek($start, [IO.SeekOrigin]::Begin)
    $buffer = [byte[]]::new($Stream.Length - $start)
    $read = 0
    while ($read -lt $buffer.Length) { $n = $Stream.Read($buffer, $read, $buffer.Length - $read); if ($n -le 0) { break }; $read += $n }
    $text = [Text.Encoding]::UTF8.GetString($buffer, 0, $read).TrimStart([char]0xFEFF)
    if ($start -gt 0) { $text = "[... only the last $([Math]::Round($MaxBytes / 1MB)) MB of this file ...]`r`n" + $text }
    return $text
}

function Read-SelfXUserLogText {
    # Reads a user log for the device logs report (R2: the report goes through the privacy filter afterwards), at most the last MaxBytes
    # bytes, as text. The same checks as the session report (Open-SelfXOwnLogFile): below AllowedRoots, no folder, no link, and at the open
    # handle a plain file owned by Sid. A refused file throws a SecurityException with a fixed reason; the caller logs or shows it.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
        [long]$MaxBytes = 2MB,
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    )
    $stream = Open-SelfXOwnLogFile -Path $Path -AllowedRoots $AllowedRoots -Sid $Sid
    try { return (Read-SelfXLogTail -Stream $stream -MaxBytes $MaxBytes) } finally { $stream.Dispose() }
}

function Add-SelfXUserLogsToReport {
    # Adds the own user logs to the user's COPY of the report: as files in SelfX-Logs\User in a .zip, as a
    # last section in a .txt. At most the last 2 MB of each file and 30 MB in total. Returns the number of
    # logs added. The copy is in the profile of the user, so nothing here crosses a privilege boundary.
    param(
        [Parameter(Mandatory = $true)][string]$Report,
        [string]$UsersRoot = $(if (Get-Command -Name Get-SelfXLogDataRoot -CommandType Function -ErrorAction Ignore) { Join-Path (Get-SelfXLogDataRoot) 'Logs\Users' } else { Join-Path $env:ProgramData 'SelfXService\Logs\Users' }),
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [int]$Days = 7,
        [string]$LocalRoot = (Join-Path $env:LOCALAPPDATA 'SelfX\Logs'),
        [string]$Mode = ''
    )
    # R5b: the places in the order of the mode (Get-SelfXUserLogPlaces); the second place only when the first has no log.
    $logs = @()
    foreach ($place in (Get-SelfXUserLogPlaces -Mode $Mode)) {
        if ($place -ceq 'Users') { $logs = @(Get-SelfXUserLogFiles -UsersRoot $UsersRoot -Sid $Sid -Days $Days) }
        else { $logs = @(Get-SelfXUserLogFiles -Folder $LocalRoot -EntryFolder Local -Sid $Sid -Days $Days) }
        if ($logs.Count) { break }
    }
    if (-not $logs.Count) { return 0 }
    # The folders the listing used: the own folder of the SID in Logs\Users and the folder in the profile. A path outside them is not read.
    $roots = @((Join-Path $UsersRoot $Sid), $LocalRoot)
    $added = 0
    $total = 0L
    $totalLimit = 30MB
    if ($Report -like '*.zip') {
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::Open($Report, [IO.Compression.ZipArchiveMode]::Update)
        try {
            foreach ($log in $logs) {
                if ($total -ge $totalLimit) { break }
                try {
                    $bytes = [Text.Encoding]::UTF8.GetBytes((Read-SelfXUserLogText -Path $log.Path -AllowedRoots $roots -Sid $Sid))
                    $entry = $archive.CreateEntry($log.Entry, [IO.Compression.CompressionLevel]::Optimal)
                    $stream = $entry.Open()
                    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
                    $total += $bytes.Length
                    $added++
                } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Support report: a user log could not be added to the report ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
            }
        } finally { $archive.Dispose() }
    } else {
        $section = [Text.StringBuilder]::new()
        [void]$section.AppendLine().AppendLine('=' * 100).AppendLine('SelfX logs of the user (own log folder)').AppendLine('=' * 100)
        foreach ($log in $logs) {
            if ($total -ge $totalLimit) { [void]$section.AppendLine('[limit of 30 MB reached, further user logs not added]'); break }
            try {
                $text = Read-SelfXUserLogText -Path $log.Path -AllowedRoots $roots -Sid $Sid
                [void]$section.AppendLine().AppendLine("----- $($log.Entry) -----").AppendLine($text)
                $total += $text.Length
                $added++
            } catch { [void]$section.AppendLine("----- $($log.Entry): not readable ($($_.Exception.Message)) -----") }
        }
        [IO.File]::AppendAllText($Report, $section.ToString(), [Text.UTF8Encoding]::new($false))
    }
    return $added
}

function Test-SelfXClassicOutlook {
    # New Outlook registers no COM ProgID; only classic Outlook can be automated.
    return [bool][type]::GetTypeFromProgID('Outlook.Application')
}

function New-SelfXOutlookMail {
    # Classic Outlook only; new Outlook has no COM interface and fails here.
    param([string]$To, [string]$Subject, [string]$Body, [string]$Attachment, [string]$Cc = '')
    if (-not (Test-SelfXClassicOutlook)) { throw 'Classic Outlook is not installed.' }
    $outlook = $null
    $mail = $null
    try {
        $outlook = New-Object -ComObject Outlook.Application
        $mail = $outlook.CreateItem(0)
        if ($To) { $mail.To = $To }
        if ($Cc) { $mail.CC = $Cc }
        $mail.Subject = $Subject
        $mail.Body = $Body
        $null = $mail.Attachments.Add($Attachment)
        # Not modal: the SelfX window stays usable while the e-mail is open.
        $mail.Display($false)
    } finally {
        foreach ($comObject in @($mail, $outlook)) {
            if ($comObject -and [Runtime.InteropServices.Marshal]::IsComObject($comObject)) {
                $null = [Runtime.InteropServices.Marshal]::ReleaseComObject($comObject)
            }
        }
    }
}

function Get-SelfXOutlookPath {
    foreach ($key in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE',
                     'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE') {
        $path = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'(default)'
        if ($path -and (Test-Path -LiteralPath $path.Trim('"') -PathType Leaf)) { return $path.Trim('"') }
    }
    return $null
}

function Start-SelfXOutlookCommandLine {
    param([string]$Attachment)
    $outlookExe = Get-SelfXOutlookPath
    if (-not $outlookExe) { throw 'outlook.exe was not found.' }
    Start-Process -FilePath $outlookExe -ArgumentList '/a', "`"$Attachment`""
}

function Start-SelfXManualMail {
    # Default mail app with recipient, subject and text, plus the file selected in Explorer. mailto cannot attach a file: the user
    # attaches it from the Explorer window. CutNote ({0} = name of the file) ends a text that was too long for the link.
    param([string]$To, [string]$Subject, [string]$Body, [string]$Attachment, [string]$CutNote = '', [string]$Cc = '')
    try {
        # The address keeps its @ readable; some mail apps do not decode %40 in the recipient.
        $note = "$CutNote".Replace('{0}', (Split-Path -Leaf "$Attachment"))
        $mailto = ConvertTo-SelfXMailtoLink -To "$To" -Cc "$Cc" -Subject "$Subject" -Body "$Body" -CutNote $note
        # An elevated window hands the mail to the desktop of the user; Windows limits that command line, so a long text is left out.
        if ($mailto.Length -gt 900 -and (Test-SelfXElevatedOverDesktop)) { $mailto = ConvertTo-SelfXMailtoLink -To "$To" -Cc "$Cc" -Subject "$Subject" -Body '' -CutNote '' }
        if (-not (Open-SelfXUriUnelevated $mailto)) { Start-Process -FilePath $mailto }
    } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Support report: the mail program could not be started with the prepared mail ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
    Show-SelfXFileInFolder -Path $Attachment
}

function Send-SelfXSupportReport {
    <#
    .SYNOPSIS
        Opens a new e-mail with the latest report attached. Returns Status (Outlook,
        OutlookCommandLine, Manual, NotFound or Error), Path (attached copy), Message and
        UserLogs (number of own user logs added to the copy).
        Days is DeviceLogs_Days of Tool_Config.xml (1-60, otherwise 7). UsersRoot is only for tests.
        Body is the text for Outlook (the report is attached there); ManualBody the text for mailto (the user attaches the file;
        empty = Body); CutNote the note when the mailto text is too long ({0} = name of the file). Destination is the folder of the
        user (Resolve-SelfXUserReportFolder). Mode is the mode of the window (Client or TerminalServer); it decides the order of the places
        of the user logs (Get-SelfXUserLogPlaces). Empty = the order of Get-SelfXUserLogOrder, or the profile first without it.
    #>
    param(
        [string]$To,
        [string]$Subject,
        [string]$Body,
        [string]$ManualBody = '',
        [string]$CutNote = '',
        [string]$ReportFolder = (Get-SelfXReportFolder),
        [string]$Destination = (Join-Path $env:LOCALAPPDATA 'SelfX\Reports'),
        $Days = 7,
        [string]$UsersRoot = $(if (Get-Command -Name Get-SelfXLogDataRoot -CommandType Function -ErrorAction Ignore) { Join-Path (Get-SelfXLogDataRoot) 'Logs\Users' } else { Join-Path $env:ProgramData 'SelfXService\Logs\Users' }),
        [string]$Mode = '',
        [string[]]$TrustedOwnerSids = @('S-1-5-18', 'S-1-5-32-544')
    )
    $report = Get-SelfXLatestReport -Folder $ReportFolder
    # Another user could have made the folder or the file: only a report of the service is attached.
    if ($report) {
        foreach ($place in @((Split-Path -Parent $ReportFolder), $ReportFolder, $report.FullName)) {
            if (-not (Test-SelfXReportSource -Path $place -TrustedOwnerSids $TrustedOwnerSids)) { return [pscustomobject]@{ Status = 'Error'; Path = $null; Message = 'The report was not written by the SelfX service.'; UserLogs = 0 } }
        }
    }
    if (-not $report) { return [pscustomobject]@{ Status = 'NotFound'; Path = $null; Message = $ReportFolder; UserLogs = 0 } }
    try {
        $copy = Copy-SelfXReport -Path $report.FullName -Destination $Destination
    } catch {
        return [pscustomobject]@{ Status = 'Error'; Path = $report.FullName; Message = $_.Exception.Message; UserLogs = 0 }
    }

    # The own user logs are added to the copy with the rights of the user. A problem never stops the e-mail.
    $userLogs = 0
    $placeArgs = @{}
    if ($Mode) { $placeArgs['Mode'] = $Mode }
    try { $userLogs = Add-SelfXUserLogsToReport -Report $copy -UsersRoot $UsersRoot -Days (ConvertTo-SelfXLogDays $Days) @placeArgs } catch { $userLogs = 0 }

    $mail = Send-SelfXReportMail -File $copy -To $To -Subject $Subject -Body $Body -ManualBody $ManualBody -CutNote $CutNote
    $mail.UserLogs = $userLogs
    return $mail
}

function Send-SelfXReportMail {
    <#
    .SYNOPSIS
        Opens a new e-mail for a report file that lies in the folder of the user: classic Outlook (file attached), then outlook.exe /a,
        then the default mail program with the file selected in Explorer. Returns Status (Outlook, OutlookCommandLine, Manual or Error),
        Path (the file), Message and UserLogs (always 0 here). Nothing is sent. Used by the device logs report (Send-SelfXSupportReport)
        and the session report of a terminal server (Send-SelfXSessionReport). Cc (the ticket path of the session report: the Cc of the
        ticket target) is empty or one plain address; anything else is left out.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$File,
        [string]$To,
        [string]$Subject,
        [string]$Body,
        [string]$ManualBody = '',
        [string]$CutNote = '',
        [string]$Cc = ''
    )
    # Same pattern as ConvertTo-SelfXMailtoLink (this file also runs without TicketMail.ps1 in the background runspace).
    if ($Cc -and $Cc -notmatch '^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,}\z') { $Cc = '' }
    $errors = @()
    try {
        New-SelfXOutlookMail -To $To -Cc $Cc -Subject $Subject -Body $Body -Attachment $File
        return [pscustomobject]@{ Status = 'Outlook'; Path = $File; Message = ''; UserLogs = 0 }
    } catch { $errors += "Outlook: $($_.Exception.Message)" }
    try {
        Start-SelfXOutlookCommandLine -Attachment $File
        return [pscustomobject]@{ Status = 'OutlookCommandLine'; Path = $File; Message = ($errors -join ' / '); UserLogs = 0 }
    } catch { $errors += "outlook.exe: $($_.Exception.Message)" }
    try {
        Start-SelfXManualMail -To $To -Cc $Cc -Subject $Subject -Body $(if ($ManualBody) { $ManualBody } else { $Body }) -Attachment $File -CutNote $CutNote
        return [pscustomobject]@{ Status = 'Manual'; Path = $File; Message = ($errors -join ' / '); UserLogs = 0 }
    } catch {
        $errors += "Explorer: $($_.Exception.Message)"
        return [pscustomobject]@{ Status = 'Error'; Path = $File; Message = ($errors -join ' / '); UserLogs = 0 }
    }
}

function Get-SelfXLatestSessionReport {
    <#
    .SYNOPSIS
        The newest session report (SessionLogs-<device>-<time>.zip or .txt) in the own folder, or $null. Only a file with the exact
        name pattern, no link, owned by Sid, not older than Since (so a file of an earlier run is never taken for the new one).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [datetime]$Since = [datetime]::MinValue
    )
    $info = New-Object IO.DirectoryInfo $Folder
    if (-not $info.Exists -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
    foreach ($file in @($info.GetFiles() | Sort-Object LastWriteTime -Descending)) {
        if ($file.Name -notmatch '^SessionLogs-[A-Za-z0-9-]{1,63}-\d{8}-\d{6}\.(zip|txt)\z') { continue }
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.LastWriteTime -lt $Since) { continue }
        $owner = ''
        try { $owner = Get-SelfXItemOwnerSid -Path $file.FullName } catch { $owner = '' }
        if ($owner -ne $Sid) { continue }
        return $file
    }
    return $null
}

function Send-SelfXSessionReport {
    <#
    .SYNOPSIS
        Terminal server: opens a new e-mail for the session report that the action Q_/D_Device_SendSessionLogs wrote into the folder of the
        user. Returns the same result as Send-SelfXSupportReport (Status Outlook, OutlookCommandLine, Manual, NotFound or Error). The file is
        not copied and nothing is added: it is the package of the own session (SessionReport.ps1) and stays where it is.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [string]$To,
        [string]$Subject,
        [string]$Body,
        [string]$ManualBody = '',
        [string]$CutNote = '',
        [datetime]$Since = [datetime]::MinValue,
        [string]$Cc = ''
    )
    $report = Get-SelfXLatestSessionReport -Folder $Folder -Since $Since
    if (-not $report) { return [pscustomobject]@{ Status = 'NotFound'; Path = $null; Message = 'The session report was not found.'; UserLogs = 0 } }
    return (Send-SelfXReportMail -File $report.FullName -To $To -Cc $Cc -Subject $Subject -Body $Body -ManualBody $ManualBody -CutNote $CutNote)
}
