<#
.SYNOPSIS
    Collect the device logs with administrator rights and hand the report to the requesting user.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service and named pipe
    "SelfX.Service" when the user runs the action "Send device logs to the support" (catalog
    Post_Action MailReport). Starts the read-only collector Collect-DeviceLogs.ps1 from the same
    folder in a separate 64-bit Windows PowerShell and writes its single report to
    ProgramData\SelfX\Reports\<SID of the requesting user>\DeviceLogs-<computer>-<time>.txt.
    The report is compressed to a .zip file with the same name unless DeviceLogs_Compress is False
    in Tool_Config.xml. DeviceLogs_Days (1-60, default 7) sets the event log history.

    The machine logs of SelfX itself are added: the logs of the SelfX service and scripts in
    ProgramData\SelfX\Logs (SelfXService.log, Install.log and Uninstall.log always, the other
    *.log files of the last DeviceLogs_Days days). In the .zip they are separate files in the
    folder SelfX-Logs; in a .txt report they are appended as the last section. At most the last
    2 MB of each file and 30 MB in total are added.

    A normal user (not an elevated administrator) gets no machine logs, but the own actions, filtered by the privacy filter
    (SelfXPrivacy.ps1): the run files of the debug mode (Logs\Runs) whose content names the SID of the caller, the end lines of
    the service log that name the account of the caller and the script log lines with the run IDs of these actions
    (SelfXOwnRuns.ps1), as SelfX-Logs\Own-Actions.txt in the .zip (a last section in a .txt report), and the problem report
    SelfX-Problembericht.md for the newest failed action. Nothing of other users and no background check is part of it.

    The logs of the user in Logs\Users\<SID> are NOT read here: users can create and change
    that folder, so reading it as SYSTEM could be redirected (junction swap between check and read)
    to protected files. The SelfX GUI adds the user's own logs to its copy of the report with the
    rights of the user (SupportReport.ps1, Add-SelfXUserLogsToReport), so a user can only add what
    that user can read anyway.

    Scope: the service also sets SELFX_CALLER_ADMIN (1 = the client token has the local Administrators
    group enabled, otherwise 0). Only then the report is complete. For every other caller (also when the variable
    is missing, for example with an older service) the collector runs with -UserView and the machine logs of
    SelfX (they name all users) are not added; the report contains only the data of the requesting user.

    The SID comes from the service (SELFX_CALLER_SID, read from the pipe client token). The
    report folder gets a protected ACL: SYSTEM and administrators full control, the requesting
    user read only; no other user can read the report. Previous reports of that user are
    deleted before each run; reports of any user older than 7 days are deleted. The SelfX GUI
    then attaches the report to a new e-mail to the support (the GUI never runs as SYSTEM).

    The collector only reads the device (logs, registry, event logs, settings) and sends nothing.
    The report contains computer, user and tenant names and log content of this device.
    Does not restart Windows, sign out the user or change device settings.
    Exit 0 = report created; 1 = collection or compression failed;
    2 = requesting user unknown (no SELFX_CALLER_SID, e.g. SelfX service older than 2.4.0).

.PARAMETER ReportRoot
    Folder for the reports. Default: ProgramData\SelfX\Reports. Only for tests; the service
    starts the script without arguments.

.PARAMETER CollectorPath
    Path of Collect-DeviceLogs.ps1. Default: the same folder. Only for tests.

.PARAMETER ConfigPath
    Path of Tool_Config.xml. Default: the configuration folder (Config next to App; SelfXPaths.ps1). Only for tests.

.PARAMETER LogRoot
    Folder of the SelfX logs. Default: ProgramData\SelfX\Logs. Only for tests.

.NOTES
    Name    : SelfX_Device_CollectLogs.ps1
    Package : SelfX Service
    Context : System
    Version : 2.9.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    2.9.0    2026-12-03  fubu2k               R2: a normal user gets the own actions (run files of the debug mode, end lines of the service log, script log lines of
                                              the own run IDs) and SelfX-Problembericht.md, all through the privacy filter (SelfXPrivacy.ps1, SelfXOwnRuns.ps1); administrators unchanged
#>

[CmdletBinding()]
param(
    [string]$ReportRoot = (Join-Path $env:ProgramData 'SelfX\Reports'),
    [string]$CollectorPath,
    [string]$ConfigPath,
    [string]$LogRoot = (Join-Path $env:ProgramData 'SelfX\Logs')
)

# Windows PowerShell 5.1 leaves $PSScriptRoot empty in parameter defaults, so the paths are resolved here.
if (-not $CollectorPath) { $CollectorPath = Join-Path $PSScriptRoot 'Collect-DeviceLogs.ps1' }
if (-not $ConfigPath) {
    $codeRoot = Split-Path -Parent $PSScriptRoot
    . (Join-Path $codeRoot 'SelfXPaths.ps1')
    $ConfigPath = Get-SelfXConfigPath -Name 'Tool_Config.xml' -CodeRoot $codeRoot
}

# The privacy filter and the own actions (R2). A normal user's report needs them; when they cannot be loaded the report simply has no
# own-actions section (fail closed), the rest of the report is unchanged. Administrators never use them.
$Script:SelfXOwnRunsAvailable = $false
try {
    $selfxCodeRoot = Split-Path -Parent $PSScriptRoot
    . (Join-Path $selfxCodeRoot 'SelfXPrivacy.ps1')
    . (Join-Path $selfxCodeRoot 'SelfXOwnRuns.ps1')
    $Script:SelfXOwnRunsAvailable = $true
} catch { Write-Verbose "Own actions are not available: $($_.Exception.GetType().Name)" }

# Returns a setting of Tool_Config.xml, or Default when the file or the value is missing.
function Get-ConfigValue {
    param([string]$ConfigPath, [string]$Name, [string]$Default)
    try {
        $config = New-Object System.Xml.XmlDocument
        $config.XmlResolver = $null
        $XmlSettings = New-Object System.Xml.XmlReaderSettings
        $XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $XmlSettings.XmlResolver = $null
        $XmlReader = [System.Xml.XmlReader]::Create($ConfigPath, $XmlSettings)
        Try { $config.Load($XmlReader) } Finally { $XmlReader.Dispose() }
        $node = $config.SelectSingleNode("/GUI_Config/$Name")
        if ($node -and -not [string]::IsNullOrWhiteSpace($node.InnerText)) { return $node.InnerText.Trim() }
    } catch { }
    return $Default
}

# Creates a folder and refuses junctions or symbolic links, so SYSTEM never writes through a link.
function New-SafeFolder {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -Force
        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "'$Path' is not a normal folder."
        }
    } else {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

# True only for the SID of a user account: local or domain account (S-1-5-21-a-b-c-rid) or Entra ID account
# (S-1-12-1-a-b-c-d). Groups and well-known SIDs (Everyone S-1-1-0, Authenticated Users S-1-5-11, Users S-1-5-32-545,
# SYSTEM, Administrators, ...) are refused: a report must never become readable for more than one person.
function Test-SelfXReaderSid {
    param([string]$Sid)
    return ($Sid -match '^S-1-5-21-\d+-\d+-\d+-\d+$' -or $Sid -match '^S-1-12-1-\d+-\d+-\d+-\d+$')
}

# Replaces the ACL of a folder: SYSTEM and administrators full control, optional reader SID read only.
function Set-ReportAcl {
    param([string]$Path, [string]$ReaderSid)
    if ($ReaderSid -and -not (Test-SelfXReaderSid -Sid $ReaderSid)) { throw "The report reader '$ReaderSid' is not a user account SID." }
    $grants = @('*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F')
    if ($ReaderSid) { $grants += "*$($ReaderSid):(OI)(CI)RX" }
    $icacls = Join-Path $env:SystemRoot 'System32\icacls.exe'
    $null = & $icacls $Path /inheritance:r /grant:r @grants
    if ($LASTEXITCODE -ne 0) { throw "icacls failed for '$Path' (exit code $LASTEXITCODE)." }
}

# Runs the collector in a separate 64-bit process, which keeps its settings and exit away from this script.
function Invoke-DeviceLogCollector {
    param([string]$CollectorPath, [string]$OutputPath, [int]$Days, [switch]$UserView, [string]$CallerSid)
    # PowerShell 7 at its fixed machine-wide path (64-bit); Collect-DeviceLogs.ps1 runs in 7 and in Windows PowerShell 5.1.
    $powershell = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
    if (-not (Test-Path -LiteralPath $powershell -PathType Leaf)) { throw 'PowerShell 7 is not installed (expected: %ProgramFiles%\PowerShell\7\pwsh.exe).' }
    $arguments = @('-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $CollectorPath, '-OutputPath', $OutputPath, '-Days', $Days)
    # Normal users get the reduced report of their own data only.
    if ($UserView) { $arguments += @('-UserView', '-CallerSid', $CallerSid) }
    return @(& $powershell @arguments 2>&1)
}

# Only an elevated administrator (SELFX_CALLER_ADMIN=1, set by the service from the pipe client token) gets the full
# report. Missing or any other value (older service, unknown caller) means normal user: the reduced report.
function Test-SelfXCallerIsAdmin { return ("$env:SELFX_CALLER_ADMIN" -eq '1') }


# SelfX machine logs for the report: the logs of the SelfX service and scripts (ProgramData\SelfX\Logs, written by
# SYSTEM, readable only by SYSTEM and administrators). Only the files directly in that folder are listed: the
# subfolder Logs\Users is user-writable and is never read as SYSTEM (the GUI adds the user's own logs instead).
# Only *.log / *.log.old files changed in the last Days days; SelfXService.log, Install.log and Uninstall.log
# are always added.
function Get-SelfXServiceLogFiles {
    param([string]$LogRoot, [int]$Days = 7)
    $files = New-Object System.Collections.Generic.List[object]
    if (-not $LogRoot -or -not (Test-Path -LiteralPath $LogRoot -PathType Container)) { return $files }
    $root = Get-Item -LiteralPath $LogRoot -Force
    if ($root.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $files }
    $limit = (Get-Date).AddDays(-$Days)
    $always = @('SelfXService.log', 'SelfXService.log.old', 'Install.log', 'Uninstall.log')
    foreach ($file in @(Get-ChildItem -LiteralPath $LogRoot -File -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($file.Name -notlike '*.log' -and $file.Name -notlike '*.log.old') { continue }
        if ($always -notcontains $file.Name -and $file.LastWriteTime -lt $limit) { continue }
        $files.Add([pscustomobject]@{ Path = $file.FullName; Entry = "SelfX-Logs\$($file.Name)" })
    }
    return $files
}

# Reads a log file that may still be written (shared read), at most the last MaxBytes bytes, as text.
function Read-SelfXLogText {
    param([string]$Path, [long]$MaxBytes = 2MB)
    $stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        $start = [Math]::Max(0, $stream.Length - $MaxBytes)
        [void]$stream.Seek($start, [IO.SeekOrigin]::Begin)
        $buffer = [byte[]]::new($stream.Length - $start)
        $read = 0
        while ($read -lt $buffer.Length) { $n = $stream.Read($buffer, $read, $buffer.Length - $read); if ($n -le 0) { break }; $read += $n }
        $text = [Text.Encoding]::UTF8.GetString($buffer, 0, $read).TrimStart([char]0xFEFF)
        if ($start -gt 0) { $text = "[... only the last $([Math]::Round($MaxBytes / 1MB)) MB of this file ...]`r`n" + $text }
        return $text
    } finally { $stream.Dispose() }
}

# Fixed device facts of the problem report; every value is read by SYSTEM from the device, none comes from the user.
function Get-SelfXProblemReportFacts {
    param([string]$CodeRoot)
    $facts = @{ Version = 'unknown'; WindowsBuild = 'unknown'; Mode = 'unknown'; TrustMode = 'unknown' }
    try { $facts.Version = [string](Get-Content -LiteralPath (Join-Path $CodeRoot 'SelfX.Code.json') -Raw -ErrorAction Stop | ConvertFrom-Json).Version } catch { }
    try {
        $key = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $facts.WindowsBuild = '{0}.{1}' -f $key.CurrentBuild, $key.UBR
    } catch { }
    try {
        . (Join-Path $CodeRoot 'SelfXEnvironment.ps1')
        $facts.Mode = Get-SelfXEnvironmentMode
    } catch { }
    try { $facts.TrustMode = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\SelfX\Trust' -Name Mode -ErrorAction Stop).Mode } catch { }
    return $facts
}

# Script name -> IDs of the catalogue entries that start it (installed Issues_List.xml, read without DTD).
function Get-SelfXCatalogScriptActions {
    param([string]$CodeRoot)
    $map = @{}
    try {
        . (Join-Path $CodeRoot 'SelfXPaths.ps1')
        $path = Get-SelfXConfigPath -Name 'Issues_List.xml' -CodeRoot $CodeRoot
        $XmlSettings = New-Object System.Xml.XmlReaderSettings
        $XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $XmlSettings.XmlResolver = $null
        $XmlReader = [System.Xml.XmlReader]::Create($path, $XmlSettings)
        $catalog = New-Object System.Xml.XmlDocument
        $catalog.XmlResolver = $null
        try { $catalog.Load($XmlReader) } finally { $XmlReader.Dispose() }
        foreach ($action in @($catalog.SelectNodes('//Action[Script]'))) {
            $name = "$($action.Script)".Trim()
            $id = "$($action.GetAttribute('Id'))"
            if ($name -cmatch '^[A-Za-z0-9_.\-]{1,100}\.ps1$' -and $id -cmatch '^[A-Za-z0-9_.\-]{1,80}$') {
                if (-not $map.ContainsKey($name)) { $map[$name] = New-Object System.Collections.Generic.List[string] }
                if (-not $map[$name].Contains($id)) { $map[$name].Add($id) }
            }
        }
    } catch { }
    $result = @{}
    foreach ($name in $map.Keys) { $result[$name] = [string[]]$map[$name].ToArray() }
    return $result
}

# The own actions and the problem report for a normal user (R2): everything passes the privacy filter. Returns $null when the helper
# files are missing. Never throws.
function Get-SelfXUserActionsReport {
    param([string]$CallerSid, [string]$LogRoot, [int]$Days, [string]$CodeRoot)
    if (-not $Script:SelfXOwnRunsAvailable) { return $null }
    try {
        $account = Get-SelfXOwnAccountName -Sid $CallerSid
        $domainPart = ''
        $namePart = ''
        if ($account) { $parts = $account.Split('\', 2); if ($parts.Count -eq 2) { $domainPart = $parts[0]; $namePart = $parts[1] } else { $namePart = $account } }
        $profileNames = @()
        try {
            $profilePath = [string](Get-ItemProperty -LiteralPath ('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $CallerSid) -Name ProfileImagePath -ErrorAction Stop).ProfileImagePath
            if ($profilePath) { $profileNames = @(Split-Path -Leaf $profilePath) }
        } catch { }
        $computers = @($env:COMPUTERNAME, [Net.Dns]::GetHostName()) | Where-Object { $_ }
        $dnsDomain = ''
        try { $dnsDomain = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().DomainName } catch { }
        $context = New-SelfXPrivacyContext -OwnSid $CallerSid -AccountNames @($account, $namePart) -ComputerNames $computers `
            -ProfileNames ($profileNames + @($namePart)) -DomainNames @($domainPart, $env:USERDOMAIN) -DnsDomains @($dnsDomain)
        return Get-SelfXOwnRunsReport -Sid $CallerSid -LogRoot $LogRoot -Context $context -UserName $account -Days $Days `
            -Fields (Get-SelfXProblemReportFacts -CodeRoot $CodeRoot) -ScriptActions (Get-SelfXCatalogScriptActions -CodeRoot $CodeRoot) `
            -ExcludeRunId "$env:SELFX_RUN_ID"
    } catch {
        Write-Output "Own actions not added: $($_.Exception.GetType().Name)"
        return $null
    }
}

# Collects the report for the caller in SELFX_CALLER_SID and returns the exit code of the action.
function Invoke-SelfXCollectLogs {
    param([string]$ReportRoot, [string]$CollectorPath, [string]$ConfigPath, [int]$KeepDays = 7, [string]$LogRoot = '')
    $ErrorActionPreference = 'Stop'

    # The SID is set by the service from the client token; it is validated before it is used in a path.
    try {
        $callerSid = ([Security.Principal.SecurityIdentifier]::new("$env:SELFX_CALLER_SID")).Value
    } catch {
        Write-Output 'Requesting user unknown (SELFX_CALLER_SID missing or invalid). The SelfX service must be version 2.4.0 or later.'
        return 2
    }
    if (-not (Test-SelfXReaderSid -Sid $callerSid)) {
        Write-Output 'Requesting user is not a user account (SELFX_CALLER_SID is a group or a well-known SID). No report was created.'
        return 2
    }

    try {
        $days = 7
        $configuredDays = 0
        if ([int]::TryParse((Get-ConfigValue $ConfigPath 'DeviceLogs_Days' '7'), [ref]$configuredDays) -and $configuredDays -ge 1 -and $configuredDays -le 60) {
            $days = $configuredDays
        }
        $compress = (Get-ConfigValue $ConfigPath 'DeviceLogs_Compress' 'True') -ne 'False'

        if (-not (Test-Path -LiteralPath $CollectorPath -PathType Leaf)) { throw "Collector not found: $CollectorPath" }

        New-SafeFolder -Path $ReportRoot
        Set-ReportAcl -Path $ReportRoot
        $userFolder = Join-Path $ReportRoot $callerSid
        New-SafeFolder -Path $userFolder
        Set-ReportAcl -Path $userFolder -ReaderSid $callerSid

        # Only the latest report of a user is kept; old reports of all users are removed (privacy).
        Get-ChildItem -LiteralPath $userFolder -File -Force | Remove-Item -Force
        $limit = (Get-Date).AddDays(-$KeepDays)
        foreach ($folder in @(Get-ChildItem -LiteralPath $ReportRoot -Directory -Force |
                Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })) {
            Get-ChildItem -LiteralPath $folder.FullName -File -Force | Where-Object { $_.LastWriteTime -lt $limit } | Remove-Item -Force
            if ($folder.FullName -ne $userFolder -and -not (Get-ChildItem -LiteralPath $folder.FullName -Force)) {
                Remove-Item -LiteralPath $folder.FullName -Force
            }
        }

        $baseName = 'DeviceLogs-{0}-{1}' -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss')
        $textFile = Join-Path $userFolder "$baseName.txt"

        $userView = -not (Test-SelfXCallerIsAdmin)
        Write-Output ('Report scope: {0}' -f $(if ($userView) { 'own data of the requesting user' } else { 'administrator (full report)' }))
        $collectorOutput = @(Invoke-DeviceLogCollector -CollectorPath $CollectorPath -OutputPath $textFile -Days $days -UserView:$userView -CallerSid $callerSid)
        # Only the summary (findings and the final line) goes to the bounded service log.
        $collectorOutput | Select-Object -Last 15 | ForEach-Object { Write-Output "$_" }

        if (-not (Test-Path -LiteralPath $textFile -PathType Leaf) -or (Get-Item -LiteralPath $textFile).Length -eq 0) {
            throw 'The collector did not create a report.'
        }

        $report = $textFile
        # SelfX machine logs (service, scripts); a problem here never fails the report. The logs of the user are
        # added later by the GUI with the rights of the user (SupportReport.ps1), never read here as SYSTEM.
        $ownLogs = @()
        try { $ownLogs = @(Get-SelfXServiceLogFiles -LogRoot $LogRoot -Days $days) } catch { Write-Output "SelfX logs not added: $($_.Exception.Message)" }
        # Machine logs (service and script logs) name all users; only administrators get them. A normal user gets
        # no machine logs here; the GUI adds the own user logs.
        if ($userView) { $ownLogs = @() }
        # R2: a normal user gets the own actions and the problem report, filtered. Administrators get the machine logs above, unchanged.
        $userActions = $null
        if ($userView) { $userActions = Get-SelfXUserActionsReport -CallerSid $callerSid -LogRoot $LogRoot -Days $days -CodeRoot (Split-Path -Parent $PSScriptRoot) }
        $logTotal = 0L
        $logLimit = 30MB
        if ($compress) {
            $zipFile = Join-Path $userFolder "$baseName.zip"
            Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
            $archive = [IO.Compression.ZipFile]::Open($zipFile, [IO.Compression.ZipArchiveMode]::Create)
            try {
                $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $textFile, "$baseName.txt", [IO.Compression.CompressionLevel]::Optimal)
                foreach ($log in $ownLogs) {
                    if ($logTotal -ge $logLimit) { Write-Output "SelfX logs: limit of 30 MB reached, $($log.Entry) and further files not added."; break }
                    try {
                        $bytes = [Text.Encoding]::UTF8.GetBytes((Read-SelfXLogText -Path $log.Path))
                        $entry = $archive.CreateEntry($log.Entry, [IO.Compression.CompressionLevel]::Optimal)
                        $stream = $entry.Open()
                        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
                        $logTotal += $bytes.Length
                    } catch { Write-Output "SelfX log not added ($($log.Entry)): $($_.Exception.Message)" }
                }
                if ($userActions) {
                    foreach ($item in @(@('SelfX-Logs\Own-Actions.txt', $userActions.Section), @('SelfX-Problembericht.md', $userActions.ProblemReport))) {
                        $bytes = [Text.UTF8Encoding]::new($false).GetBytes($item[1])
                        $entry = $archive.CreateEntry($item[0], [IO.Compression.CompressionLevel]::Optimal)
                        $stream = $entry.Open()
                        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
                    }
                }
            } finally {
                $archive.Dispose()
            }
            Remove-Item -LiteralPath $textFile -Force
            $report = $zipFile
        } elseif ($ownLogs.Count) {
            # Text report: the SelfX logs are appended as a last section.
            $section = [Text.StringBuilder]::new()
            [void]$section.AppendLine().AppendLine('=' * 100).AppendLine('SelfX logs (ProgramData\SelfX\Logs)').AppendLine('=' * 100)
            foreach ($log in $ownLogs) {
                if ($logTotal -ge $logLimit) { [void]$section.AppendLine('[limit of 30 MB reached, further SelfX logs not added]'); break }
                try {
                    $text = Read-SelfXLogText -Path $log.Path
                    [void]$section.AppendLine().AppendLine("----- $($log.Entry) -----").AppendLine($text)
                    $logTotal += $text.Length
                } catch { [void]$section.AppendLine("----- $($log.Entry): not readable ($($_.Exception.Message)) -----") }
            }
            [IO.File]::AppendAllText($textFile, $section.ToString(), [Text.UTF8Encoding]::new($false))
        }
        if ($userActions -and -not $compress) {
            $extra = [Text.StringBuilder]::new()
            [void]$extra.AppendLine().AppendLine('=' * 100).AppendLine('SelfX actions of the user (filtered)').AppendLine('=' * 100).AppendLine($userActions.Section)
            [void]$extra.AppendLine('=' * 100).AppendLine('SelfX-Problembericht.md').AppendLine('=' * 100).AppendLine($userActions.ProblemReport)
            [IO.File]::AppendAllText($textFile, $extra.ToString(), [Text.UTF8Encoding]::new($false))
        }
        if ($userActions) { Write-Output ('Own actions added: {0} (source: {1}); problem report added' -f $userActions.Runs, $userActions.Source) }
        Write-Output ('SelfX logs added: {0} file(s)' -f $ownLogs.Count)

        Write-Output ('Report: {0} ({1} KB)' -f $report, [math]::Round((Get-Item -LiteralPath $report).Length / 1KB))
        return 0
    } catch {
        Write-Output "Collecting the device logs failed: $($_.Exception.Message)"
        return 1
    }
}

# Dot-sourcing (tests) only defines the functions; the service runs the script with -File.
if ($MyInvocation.InvocationName -ne '.') {
    # Logging to ProgramData\SelfX\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
    $SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
    if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
    else { function Write-SelfXLog { param($Message, $Level) } }
    $output = @(Invoke-SelfXCollectLogs -ReportRoot $ReportRoot -CollectorPath $CollectorPath -ConfigPath $ConfigPath -LogRoot $LogRoot)
    $exitCode = [int]($output | Select-Object -Last 1)
    $output | Select-Object -SkipLast 1 | ForEach-Object { Write-Output $_; Write-SelfXLog "$_" }
    Write-SelfXLog "Finished with exit code $exitCode." $(if ($exitCode) { 'Error' } else { 'Info' })
    exit $exitCode
}