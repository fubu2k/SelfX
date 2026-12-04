<#
.SYNOPSIS
    Building blocks of the session report of a terminal server (action Q_/D_Device_SendSessionLogs, script
    SelfX_Device_CollectSessionLogs.ps1): sources, privacy filter, limits and the package file.

.DESCRIPTION
    Functions only, nothing runs when the file is loaded. Parses in Windows PowerShell 5.1 and runs in PowerShell 7. Context: User only (the
    script runs as its own process with the rights of the signed-in user; the service is not called).

    What the package holds, and nothing else:
      - SelfX version (SelfX.Code.json), mode of SelfX, Windows build, device name, session ID, time
      - the system information of the session (Get-SelfXSystemInfo -TerminalServer -ServerRows $false: the same rows as the page
        "System information" shows a normal user on a terminal server; never the rows of the class Server)
      - the own SelfX logs of the account: ProgramData\SelfX\Logs\Users\<own SID> (files *.log of the last days, no link, owned by the
        own SID) and, only when that folder is not usable, %LOCALAPPDATA%\SelfX\Logs. The logs are kept per account, not per session
        (SelfXLog.ps1 has no session ID), so this is every log of the own account.
    What it never reads: logs of the machine, Logs\Runs, SelfXService.log, Reports\<SID>, the folder of another SID, event logs,
    another profile, the service (no pipe request), the problem report and the own actions of the service.

    Every source goes through Read-SelfXSessionLog or is registered with Add-SelfXSessionRead, so the list of read sources
    (Get-SelfXSessionReadLog) can be checked against a whitelist (Test-SessionLogs.ps1). The privacy filter of SelfXPrivacy.ps1
    (R2) runs over every line of the package, with one time budget for the whole package. Limits: 1 MB per log (the end of the file),
    10 MB in total (after filtering), at most 40 log files.

    The package is written to the folder of the user (Downloads\<Report_Folder_Name>, Resolve-SelfXUserReportFolder) as
    SessionLogs-<device>-<yyyyMMdd-HHmmss>.zip (or .txt), with CreateNew: an existing file or a link is never overwritten or followed.

.NOTES
    Name    : SessionReport.ps1
    Package : SelfX Service
    Context : User (own process of the action)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-04  fubu2k               R8b: initial version (session report of a terminal server)
#>

$Script:SelfXSessionMaxLogBytes = 1MB
$Script:SelfXSessionMaxTotalBytes = 10MB
$Script:SelfXSessionMaxFiles = 40
$Script:SelfXSessionRead = New-Object System.Collections.Generic.List[string]

function Clear-SelfXSessionReadLog { $Script:SelfXSessionRead.Clear() }

function Get-SelfXSessionReadLog { return [string[]]@($Script:SelfXSessionRead.ToArray()) }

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
    } catch { return $false }
    return $full.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)
}

function Read-SelfXSessionLog {
    # The one function that reads a log of the package: the path must be below one of the allowed roots, a file and no link. At most
    # the last MaxBytes bytes. The read is registered (Get-SelfXSessionReadLog).
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
        [long]$MaxBytes = $Script:SelfXSessionMaxLogBytes
    )
    $inside = $false
    foreach ($root in $AllowedRoots) { if (Test-SelfXSessionPathInside -Path $Path -Root $root) { $inside = $true; break } }
    if (-not $inside) { throw 'The log is outside the allowed folders.' }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The log is not a plain file.' }
    Add-SelfXSessionRead -Kind Log -Detail $item.FullName
    return (Read-SelfXUserLogText -Path $item.FullName -MaxBytes $MaxBytes)
}

function Get-SelfXSessionLocalLogFiles {
    # Fallback folder of the log of the user (%LOCALAPPDATA%\SelfX\Logs), used by SelfXLog.ps1 only when the folder in ProgramData is not
    # usable. Files *.log of the last Days days, no link, owned by Sid; a junction as folder gives nothing (as Get-SelfXUserLogFiles).
    param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][string]$Sid, [int]$Days = 7)
    $files = New-Object System.Collections.Generic.List[object]
    $info = New-Object IO.DirectoryInfo $Folder
    if (-not $info.Exists -or ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $files }
    $limit = (Get-Date).AddDays(-$Days)
    foreach ($file in @($info.GetFiles() | Sort-Object Name)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.Name -notlike '*.log' -or $file.LastWriteTime -lt $limit) { continue }
        $owner = ''
        try { $owner = Get-SelfXItemOwnerSid -Path $file.FullName } catch { $owner = '' }
        if ($owner -ne $Sid) { continue }
        $files.Add([pscustomobject]@{ Path = $file.FullName; Entry = "SelfX-Logs\Local\$($file.Name)" })
    }
    return $files
}

function Get-SelfXSessionLogSelection {
    # The logs of the package: first the own folder in ProgramData, the local folder only when it has none. At most MaxFiles files, the
    # newest first; the entries are sorted by name again. Returns objects with Path and Entry.
    param(
        [Parameter(Mandatory = $true)][string]$UsersRoot,
        [Parameter(Mandatory = $true)][string]$LocalRoot,
        [Parameter(Mandatory = $true)][string]$Sid,
        [int]$Days = 7,
        [int]$MaxFiles = $Script:SelfXSessionMaxFiles
    )
    $files = @(Get-SelfXUserLogFiles -UsersRoot $UsersRoot -Sid $Sid -Days $Days)
    if (-not $files.Count) { $files = @(Get-SelfXSessionLocalLogFiles -Folder $LocalRoot -Sid $Sid -Days $Days) }
    # Only plain names of log files become entries of the package.
    $files = @($files | Where-Object { (Split-Path -Leaf $_.Path) -cmatch '^[A-Za-z0-9_. -]{1,120}\.log\z' })
    $newest = @($files | Sort-Object { (Get-Item -LiteralPath $_.Path -Force).LastWriteTime } -Descending | Select-Object -First $MaxFiles)
    return @($newest | Sort-Object Entry)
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
    } catch { }
    return 'unknown'
}

function Get-SelfXSessionFacts {
    # Version, mode, Windows build, device name, session ID and time of the package. Only fixed registry values of Windows and the own process.
    param([Parameter(Mandatory = $true)][string]$CodeRoot)
    $facts = [ordered]@{ Version = (Get-SelfXSessionVersion -CodeRoot $CodeRoot); Mode = 'unknown'; WindowsBuild = 'unknown'; Device = "$env:COMPUTERNAME"; SessionId = 'unknown'; Created = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }
    try {
        Add-SelfXSessionRead -Kind Registry -Detail 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions\ProductType'
        $facts.Mode = [string](Get-SelfXEnvironmentMode).Mode
    } catch { }
    try {
        Add-SelfXSessionRead -Kind Registry -Detail 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $key = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $facts.WindowsBuild = '{0}.{1}' -f $key.CurrentBuild, $key.UBR
    } catch { }
    try { $facts.SessionId = [string][Diagnostics.Process]::GetCurrentProcess().SessionId } catch { }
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
    try { $dnsDomain = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().DomainName } catch { }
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
    # (number of logs added), Bytes (filtered log bytes) and Notes (fixed lines about limits). A file that already exists or a link is
    # never overwritten (CreateNew); a partly written file is deleted when the writing fails. Throws on failure.
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)]$Facts,
        [object[]]$InfoItems = @(),
        [object[]]$LogFiles = @(),
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)][string[]]$AllowedRoots,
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

    # The filtered texts of the logs, within the total limit; the count and the limit are checked after filtering.
    $entries = New-Object System.Collections.Generic.List[object]
    $total = 0L
    foreach ($log in @($LogFiles | Select-Object -First $Script:SelfXSessionMaxFiles)) {
        if ($total -ge $Script:SelfXSessionMaxTotalBytes) { $notes.Add('[limit of 10 MB reached, further logs not added]'); break }
        try {
            $text = ConvertTo-SelfXSessionText -Text (Read-SelfXSessionLog -Path $log.Path -AllowedRoots $AllowedRoots) -Context $Context
        } catch {
            $notes.Add(("[a log was not added: {0}]" -f $_.Exception.GetType().Name))
            continue
        }
        $bytes = $utf8.GetBytes($text)
        if (($total + $bytes.Length) -gt $Script:SelfXSessionMaxTotalBytes) {
            $notes.Add('[limit of 10 MB reached, further logs not added]')
            break
        }
        $total += $bytes.Length
        $entries.Add([pscustomobject]@{ Entry = $log.Entry; Text = $text; Bytes = $bytes })
    }
    if (@($LogFiles).Count -gt $Script:SelfXSessionMaxFiles) { $notes.Add(('[limit of {0} log files reached, older logs not added]' -f $Script:SelfXSessionMaxFiles)) }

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
                foreach ($entry in $entries) { & $add $entry.Entry $entry.Bytes }
                if ($notes.Count) { & $add 'SelfX-Session\Notes.txt' $utf8.GetBytes(($notes -join "`r`n")) }
            } finally { $archive.Dispose() }
        } else {
            $writer = New-Object IO.StreamWriter($stream, $utf8)
            try {
                $writer.WriteLine($overview)
                foreach ($entry in $entries) {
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
        if ($created -and -not $done) { try { [IO.File]::Delete($path) } catch { } }
    }
    return [pscustomobject]@{ Path = $path; Logs = $entries.Count; Bytes = $total; Notes = @($notes.ToArray()) }
}
