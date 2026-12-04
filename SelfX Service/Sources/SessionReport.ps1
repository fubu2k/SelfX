<#
.SYNOPSIS
    Building blocks of the session report of a terminal server (action Q_/D_Device_SendSessionLogs, script
    SelfX_Device_CollectSessionLogs.ps1): sources, privacy filter, limits and the package file.

.DESCRIPTION
    Functions only, nothing runs when the file is loaded. Parses in Windows PowerShell 5.1 and runs in PowerShell 7. Context: User only (the
    script runs as its own process with the rights of the signed-in user; the service is not called).

    What the package holds, and nothing else:
      - SelfX version (SelfX.Code.json), mode of SelfX, Windows build, device name (the name of the server), session ID, time
      - the system information of the session (Get-SelfXSystemInfo -TerminalServer -ServerRows $false: the same rows as the page
        "System information" shows a normal user on a terminal server; never the rows of the class Server)
      - the own SelfX logs of the account (files *.log of the last days, no link, owned by the own SID): on a terminal server the folder
        %LOCALAPPDATA%\SelfX\Logs of the profile and, only when that folder has no log, ProgramData\SelfX\Logs\Users\<own SID> (R5b: the
        same order as the writer in SelfXLog.ps1, Get-SelfXUserLogOrder); on a client the other way round. The logs are kept per account, not
        per session (SelfXLog.ps1 has no session ID), so this is every log of the own account.
    What it never reads: logs of the machine, Logs\Runs, SelfXService.log, Reports\<SID>, the folder of another SID, event logs,
    another profile, the service (no pipe request), the problem report and the own actions of the service.

    Every source goes through Read-SelfXSessionLog or is registered with Add-SelfXSessionRead, so the list of read sources
    (Get-SelfXSessionReadLog) can be checked against a whitelist (Test-SessionLogs.ps1). A log is opened once: the checks of the owner
    (and, in PowerShell 7, of the attributes) are made at the open handle and the text is read from the same stream, so a file that is
    exchanged after the selection is skipped. The privacy filter of SelfXPrivacy.ps1 (R2) runs over every line of the package, with one
    time budget for the whole package; the newest logs are filtered first. Limits: 1 MB per log (the end of the file), 10 MB in total
    (after filtering), at most 40 log files (the newest). Notes.txt in the package says when a limit was reached.

    The package is written to the folder of the user (Downloads\<Report_Folder_Name>, Resolve-SelfXUserReportFolder) as
    SessionLogs-<device>-<yyyyMMdd-HHmmss>.zip (or .txt), with CreateNew: an existing file or a link is never overwritten or followed.

.NOTES
    Name    : SessionReport.ps1
    Package : SelfX Service
    Context : User (own process of the action)
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-04  fubu2k               R8b: initial version (session report of a terminal server)
    3.1.1    2026-12-04  fubu2k               R8b-R: the selection returns the found number (note on the file limit); the newest logs are filtered first,
                                              a note when the time budget of the filter was reached; a log is opened once and checked at the handle
                                              (owner, attributes in PowerShell 7), a file that changed after the selection is skipped with a note;
                                              no empty catch block (the type of the exception goes to the log)
    3.1.2    2026-12-04  fubu2k               R5b: the selection takes the places of the user log in the order of the mode (Get-SelfXUserLogPlaces; Mode only for tests)
    3.1.3    2026-12-04  fubu2k               R5b-R: the folder in the profile is refused when SelfX above Logs is a link, as by the writer (SelfXLog.ps1)
#>

$Script:SelfXSessionMaxLogBytes = 1MB
$Script:SelfXSessionMaxTotalBytes = 10MB
$Script:SelfXSessionMaxFiles = 40
$Script:SelfXSessionRead = New-Object System.Collections.Generic.List[string]
# Fixed reasons of a log that is not added (shown in Notes.txt); any other failure shows the type of the exception only.
$Script:SelfXSessionSkipReasons = @('outside', 'notfile', 'link', 'owner')

function Clear-SelfXSessionReadLog { $Script:SelfXSessionRead.Clear() }

function Get-SelfXSessionReadLog { return [string[]]@($Script:SelfXSessionRead.ToArray()) }

function Write-SelfXSessionWarning {
    # One fixed line to the log of the user (Write-SelfXLog of SelfXLog.ps1, loaded by the script; tests use a stub). Callers pass only
    # fixed text and the type of an exception, never its message or a path.
    param([Parameter(Mandatory = $true)][string]$Text)
    if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog $Text 'Warning' }
}

function Add-SelfXSessionRead {
    # Registers one source that the package reads. Kind: Log (full path), Version (full path), Config (full path), Registry
    # (key), SystemInfo (the system information of the session).
    param([Parameter(Mandatory = $true)][ValidateSet('Log', 'Version', 'Config', 'Registry', 'SystemInfo')][string]$Kind, [string]$Detail = '')
    $Script:SelfXSessionRead.Add(("{0}:{1}" -f $Kind, $Detail))
}

function Test-SelfXSessionPathInside {
    # $true when Path lies below Root (normalized, case ignored). A relative path, a path with .. and a UNC path to another
    # root are normalized first, so they cannot pass for a path below Root.
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Root)
    try {
        $full = [IO.Path]::GetFullPath($Path)
        $base = [IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
    } catch {
        Write-SelfXSessionWarning ('Session report: a path could not be normalized ({0}).' -f $_.Exception.GetType().Name)
        return $false
    }
    return $full.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)
}

function New-SelfXSessionSkip {
    # Exception with one of the fixed reasons; New-SelfXSessionReport writes the reason into Notes.txt.
    param([Parameter(Mandatory = $true)][ValidateSet('outside', 'notfile', 'link', 'owner')][string]$Reason)
    return (New-Object Security.SecurityException $Reason)
}

function Get-SelfXStreamOwnerSid {
    # Owner of the file behind an open stream, read at the handle (not again by the path). .NET Framework 4.8 (Windows PowerShell 5.1):
    # FileStream.GetAccessControl(); .NET 10 (PowerShell 7): FileSystemAclExtensions.GetAccessControl(FileStream).
    param([Parameter(Mandatory = $true)][IO.FileStream]$Stream)
    if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl($Stream) } else { $acl = $Stream.GetAccessControl() }
    return $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
}

function Read-SelfXSessionLog {
    # The one function that reads a log of the package. The path must be below one of the allowed roots and is no folder and no link
    # (checked by the path before the file is opened). The file is then opened once (shared read, as Read-SelfXUserLogText); at the open
    # handle the owner must be Sid and, where .NET offers it (PowerShell 7), the attributes must show a plain file. The last MaxBytes
    # bytes are read from the same stream. A refused file throws a SecurityException with a fixed reason; the read is registered
    # (Get-SelfXSessionReadLog) only when every check passed.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [long]$MaxBytes = $Script:SelfXSessionMaxLogBytes
    )
    $inside = $false
    foreach ($root in $AllowedRoots) { if (Test-SelfXSessionPathInside -Path $Path -Root $root) { $inside = $true; break } }
    if (-not $inside) { throw (New-SelfXSessionSkip 'outside') }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.PSIsContainer) { throw (New-SelfXSessionSkip 'notfile') }
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw (New-SelfXSessionSkip 'link') }
    $stream = [IO.FileStream]::new($item.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        if ($PSVersionTable.PSEdition -eq 'Core') {
            # .NET 7 and newer: the attributes of the opened object (File.GetAttributes(SafeFileHandle)); .NET Framework has no such call.
            $attributes = [IO.File]::GetAttributes($stream.SafeFileHandle)
            if ($attributes -band ([IO.FileAttributes]::Directory -bor [IO.FileAttributes]::ReparsePoint)) { throw (New-SelfXSessionSkip 'link') }
        }
        if ((Get-SelfXStreamOwnerSid -Stream $stream) -ne $Sid) { throw (New-SelfXSessionSkip 'owner') }
        Add-SelfXSessionRead -Kind Log -Detail $item.FullName
        $start = [Math]::Max(0, $stream.Length - $MaxBytes)
        [void]$stream.Seek($start, [IO.SeekOrigin]::Begin)
        $buffer = New-Object byte[] ($stream.Length - $start)
        $read = 0
        while ($read -lt $buffer.Length) { $n = $stream.Read($buffer, $read, $buffer.Length - $read); if ($n -le 0) { break }; $read += $n }
        $text = [Text.Encoding]::UTF8.GetString($buffer, 0, $read).TrimStart([char]0xFEFF)
        if ($start -gt 0) { $text = "[... only the last $([Math]::Round($MaxBytes / 1MB)) MB of this file ...]`r`n" + $text }
        return $text
    } finally { $stream.Dispose() }
}

function Get-SelfXSessionLocalLogFiles {
    # Fallback folder of the log of the user (%LOCALAPPDATA%\SelfX\Logs), used by SelfXLog.ps1 only when the folder in ProgramData is not
    # usable. Files *.log of the last Days days, no link, owned by Sid; a junction as folder gives nothing (as Get-SelfXUserLogFiles).
    param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][string]$Sid, [int]$Days = 7)
    $files = New-Object System.Collections.Generic.List[object]
    $info = New-Object IO.DirectoryInfo $Folder
    if (-not $info.Exists -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $files }
    # R5b-R: SelfX above Logs must not be a link either, the same check as the writer (Get-SelfXLocalLogFolder in SelfXLog.ps1).
    if (-not $info.Parent -or ($info.Parent.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $files }
    $limit = (Get-Date).AddDays(-$Days)
    foreach ($file in @($info.GetFiles() | Sort-Object Name)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.Name -notlike '*.log' -or $file.LastWriteTime -lt $limit) { continue }
        $owner = ''
        try { $owner = Get-SelfXItemOwnerSid -Path $file.FullName } catch {
            Write-SelfXSessionWarning ('Session report: the owner of a local log could not be read, the file is skipped ({0}).' -f $_.Exception.GetType().Name)
            $owner = ''
        }
        if ($owner -ne $Sid) { continue }
        $files.Add([pscustomobject]@{ Path = $file.FullName; Entry = "SelfX-Logs\Local\$($file.Name)"; LastWriteTime = $file.LastWriteTime })
    }
    return $files
}

function Get-SelfXSessionLogSelection {
    # The logs of the package: the places in the order of the mode (terminal server: the profile folder first; client: the own folder in ProgramData first), the second only when the first has none. Returns Files (at most
    # MaxFiles, the newest, sorted by Entry) and Found (the number of usable logs before the limit). The time of a file comes from the
    # first listing (no second look by the path).
    param(
        [Parameter(Mandatory = $true)][string]$UsersRoot,
        [Parameter(Mandatory = $true)][string]$LocalRoot,
        [Parameter(Mandatory = $true)][string]$Sid,
        [int]$Days = 7,
        [int]$MaxFiles = $Script:SelfXSessionMaxFiles,
        [string]$Mode = ''
    )
    # R5b: the places in the order of the mode (Get-SelfXUserLogPlaces: terminal server = the profile first, client = Logs\Users first); the
    # second place only when the first has no usable log.
    $files = @()
    foreach ($place in (Get-SelfXUserLogPlaces -Mode $Mode)) {
        if ($place -ceq 'Users') { $files = @(Get-SelfXUserLogFiles -UsersRoot $UsersRoot -Sid $Sid -Days $Days) }
        else { $files = @(Get-SelfXSessionLocalLogFiles -Folder $LocalRoot -Sid $Sid -Days $Days) }
        if ($files.Count) { break }
    }
    # Only plain names of log files become entries of the package.
    $files = @($files | Where-Object { (Split-Path -Leaf $_.Path) -cmatch '^[A-Za-z0-9_. -]{1,120}\.log\z' })
    $newest = @($files | Sort-Object -Property @{ Expression = { $_.LastWriteTime }; Descending = $true }, @{ Expression = { $_.Entry }; Descending = $false } | Select-Object -First $MaxFiles)
    return [pscustomobject]@{ Files = @($newest | Sort-Object Entry); Found = $files.Count }
}

function Get-SelfXSessionVersion {
    # ToolVersion of SelfX.Code.json by the rules of Get-SelfXToolVersion (Self_X.ps1): at most 1 MB, a plain version or 'unknown'.
    param([Parameter(Mandatory = $true)][string]$CodeRoot)
    try {
        $listPath = Join-Path $CodeRoot 'SelfX.Code.json'
        $item = Get-Item -LiteralPath $listPath -Force -ErrorAction Stop
        Add-SelfXSessionRead -Kind Version -Detail $item.FullName
        if (-not $item.PSIsContainer -and $item.Length -le 1048576) {
            $version = "$((Get-Content -LiteralPath $listPath -Raw -ErrorAction Stop | ConvertFrom-Json).ToolVersion)".Trim()
            if ($version -cmatch '^[0-9A-Za-z.\-]{1,30}\z') { return $version }
        }
    } catch { Write-SelfXSessionWarning ('Session report: the version could not be read ({0}).' -f $_.Exception.GetType().Name) }
    return 'unknown'
}

function Get-SelfXSessionFacts {
    # Version, mode, Windows build, device name, session ID and time of the package. Only fixed registry values of Windows and the own process.
    param([Parameter(Mandatory = $true)][string]$CodeRoot)
    $facts = [ordered]@{ Version = (Get-SelfXSessionVersion -CodeRoot $CodeRoot); Mode = 'unknown'; WindowsBuild = 'unknown'; Device = "$env:COMPUTERNAME"; SessionId = 'unknown'; Created = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }
    try {
        Add-SelfXSessionRead -Kind Registry -Detail 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions\ProductType'
        $facts.Mode = [string](Get-SelfXEnvironmentMode).Mode
    } catch { Write-SelfXSessionWarning ('Session report: the mode could not be read ({0}).' -f $_.Exception.GetType().Name) }
    try {
        Add-SelfXSessionRead -Kind Registry -Detail 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $key = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $facts.WindowsBuild = '{0}.{1}' -f $key.CurrentBuild, $key.UBR
    } catch { Write-SelfXSessionWarning ('Session report: the Windows build could not be read ({0}).' -f $_.Exception.GetType().Name) }
    try { $facts.SessionId = [string][Diagnostics.Process]::GetCurrentProcess().SessionId } catch {
        Write-SelfXSessionWarning ('Session report: the session ID could not be read ({0}).' -f $_.Exception.GetType().Name)
    }
    return [pscustomobject]$facts
}

function New-SelfXSessionPrivacyContext {
    # Filter context for the own account: SID (User-1), account name, name part, profile folder name, device names and domains. Only
    # the own process environment is read.
    param([string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value))
    $account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $domainPart = ''
    $namePart = $account
    $parts = $account.Split('\', 2)
    if ($parts.Count -eq 2) { $domainPart = $parts[0]; $namePart = $parts[1] }
    $profileNames = @()
    if ($env:USERPROFILE) { $profileNames = @(Split-Path -Leaf $env:USERPROFILE) }
    $computers = @($env:COMPUTERNAME, [Net.Dns]::GetHostName()) | Where-Object { $_ }
    $dnsDomain = ''
    try { $dnsDomain = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().DomainName } catch {
        Write-SelfXSessionWarning ('Session report: the DNS domain could not be read ({0}).' -f $_.Exception.GetType().Name)
    }
    return (New-SelfXPrivacyContext -OwnSid $Sid -AccountNames @($account, $namePart) -ComputerNames $computers `
        -ProfileNames ($profileNames + @($namePart)) -DomainNames @($domainPart, $env:USERDOMAIN) -DnsDomains @($dnsDomain))
}

function ConvertTo-SelfXSessionText {
    # Text through the privacy filter, line by line, as one text with CR LF.
    param([AllowNull()][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)]$Context)
    return ((ConvertTo-SelfXPrivacyLines -Text $Text -Context $Context) -join "`r`n")
}

function Get-SelfXSessionOverviewText {
    # Overview.txt: facts and system information, filtered. The items come from Get-SelfXSystemInfo (rows of a normal user).
    param([Parameter(Mandatory = $true)]$Facts, [object[]]$InfoItems = @(), [Parameter(Mandatory = $true)]$Context)
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('SelfX session report')
    $lines.Add(('{0,-28}: {1}' -f 'SelfX version', $Facts.Version))
    $lines.Add(('{0,-28}: {1}' -f 'Mode', $Facts.Mode))
    $lines.Add(('{0,-28}: {1}' -f 'Windows build', $Facts.WindowsBuild))
    $lines.Add(('{0,-28}: {1}' -f 'Device', $Facts.Device))
    $lines.Add(('{0,-28}: {1}' -f 'Session ID', $Facts.SessionId))
    $lines.Add(('{0,-28}: {1}' -f 'Created', $Facts.Created))
    $lines.Add('')
    $lines.Add('System information of the session')
    $lines.Add('')
    if ($InfoItems.Count) { $lines.Add((ConvertTo-SelfXSystemInfoText -Items $InfoItems)) }
    return (ConvertTo-SelfXSessionText -Text ($lines -join "`r`n") -Context $Context)
}

function New-SelfXSessionReport {
    # Writes the package into Folder as a new file SessionLogs-<device>-<yyyyMMdd-HHmmss>.zip (Compress) or .txt and returns Path, Logs
    # (number of logs added), Bytes (filtered log bytes) and Notes (fixed lines about limits and skipped logs). The logs go through the
    # filter newest first (LastWriteTime of the selection); in the package they are sorted by name. FoundLogs is the number of logs the
    # selection found (for the note on the file limit). A file that already exists or a link is never overwritten (CreateNew); a partly
    # written file is deleted when the writing fails. Throws on failure.
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)]$Facts,
        [object[]]$InfoItems = @(),
        [object[]]$LogFiles = @(),
        [int]$FoundLogs = -1,
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
        [string]$Sid = ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value),
        [bool]$Compress = $true,
        [datetime]$Now = [datetime]::Now
    )
    $device = ("$($Facts.Device)" -replace '[^A-Za-z0-9-]', '')
    if (-not $device) { $device = 'Device' }
    if ($device.Length -gt 63) { $device = $device.Substring(0, 63) }
    $name = 'SessionLogs-{0}-{1}.{2}' -f $device, $Now.ToString('yyyyMMdd-HHmmss'), $(if ($Compress) { 'zip' } else { 'txt' })
    $path = Join-Path $Folder $name
    $utf8 = New-Object Text.UTF8Encoding($false)
    $notes = New-Object System.Collections.Generic.List[string]
    $overview = Get-SelfXSessionOverviewText -Facts $Facts -InfoItems $InfoItems -Context $Context

    # The filtered texts of the logs, newest first, within the total limit; the count and the limit are checked after filtering.
    $found = $(if ($FoundLogs -ge 0) { $FoundLogs } else { @($LogFiles).Count })
    $ordered = @($LogFiles | Sort-Object -Property @{ Expression = { $_.LastWriteTime }; Descending = $true }, @{ Expression = { $_.Entry }; Descending = $false } | Select-Object -First $Script:SelfXSessionMaxFiles)
    $entries = New-Object System.Collections.Generic.List[object]
    $total = 0L
    $cut = 0
    foreach ($log in $ordered) {
        if ($total -ge $Script:SelfXSessionMaxTotalBytes) { $notes.Add('[limit of 10 MB reached, further logs not added]'); break }
        try {
            $raw = Read-SelfXSessionLog -Path $log.Path -AllowedRoots $AllowedRoots -Sid $Sid
        } catch {
            $reason = $_.Exception.GetType().Name
            if (($_.Exception -is [Security.SecurityException]) -and ($Script:SelfXSessionSkipReasons -ccontains $_.Exception.Message)) { $reason = $_.Exception.Message }
            $notes.Add(("[a log was not added: {0}]" -f $reason))
            continue
        }
        $text = ConvertTo-SelfXSessionText -Text $raw -Context $Context
        # Fail closed: the filter cuts the text at its time budget, nothing goes into the package unfiltered.
        if ($Context.Spent) { $cut++ }
        $bytes = $utf8.GetBytes($text)
        if (($total + $bytes.Length) -gt $Script:SelfXSessionMaxTotalBytes) {
            $notes.Add('[limit of 10 MB reached, further logs not added]')
            break
        }
        $total += $bytes.Length
        $entries.Add([pscustomobject]@{ Entry = $log.Entry; Text = $text; Bytes = $bytes })
    }
    if ($found -gt $Script:SelfXSessionMaxFiles) { $notes.Add(('[limit of {0} log files reached: {1} found, the {0} newest added]' -f $Script:SelfXSessionMaxFiles, $found)) }
    if ($cut) { $notes.Add(('[time limit of the privacy filter reached: {0} logs are cut or missing]' -f $cut)) }
    $sorted = @($entries | Sort-Object Entry)

    $stream = $null
    $done = $false
    $created = $false
    try {
        # CreateNew fails when the name exists (file or link); then nothing was created and nothing is deleted below.
        $stream = New-Object IO.FileStream($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        $created = $true
        if ($Compress) {
            Add-Type -AssemblyName System.IO.Compression
            $archive = New-Object IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create, $false)
            try {
                $add = {
                    param($EntryName, [byte[]]$Bytes)
                    $zipEntry = $archive.CreateEntry($EntryName, [IO.Compression.CompressionLevel]::Optimal)
                    $out = $zipEntry.Open()
                    try { $out.Write($Bytes, 0, $Bytes.Length) } finally { $out.Dispose() }
                }
                & $add 'SelfX-Session\Overview.txt' $utf8.GetBytes($overview)
                foreach ($entry in $sorted) { & $add $entry.Entry $entry.Bytes }
                if ($notes.Count) { & $add 'SelfX-Session\Notes.txt' $utf8.GetBytes(($notes -join "`r`n")) }
            } finally { $archive.Dispose() }
        } else {
            $writer = New-Object IO.StreamWriter($stream, $utf8)
            try {
                $writer.WriteLine($overview)
                foreach ($entry in $sorted) {
                    $writer.WriteLine()
                    $writer.WriteLine(('=' * 100))
                    $writer.WriteLine($entry.Entry)
                    $writer.WriteLine(('=' * 100))
                    $writer.WriteLine($entry.Text)
                }
                foreach ($note in $notes) { $writer.WriteLine($note) }
            } finally { $writer.Dispose() }
        }
        $done = $true
    } finally {
        if ($stream) { $stream.Dispose() }
        if ($created -and -not $done) {
            try { [IO.File]::Delete($path) } catch { Write-SelfXSessionWarning ('Session report: the partial file could not be deleted ({0}).' -f $_.Exception.GetType().Name) }
        }
    }
    return [pscustomobject]@{ Path = $path; Logs = $entries.Count; Bytes = $total; Notes = @($notes.ToArray()) }
}
