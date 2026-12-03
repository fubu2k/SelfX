<#
.SYNOPSIS
    The own actions of one user for the report of "Send device logs" (R2): run files, end lines of the service log, script log
    lines, and the problem report SelfX-Problembericht.md.

.DESCRIPTION
    Functions only. They run as SYSTEM inside SelfX_Device_CollectLogs.ps1 and read only what SYSTEM and administrators may read:
    Logs\Runs (run files of the debug mode), SelfXService.log and the script logs directly in Logs. Everything that is handed to the
    user passes ConvertTo-SelfXPrivacyText (SelfXPrivacy.ps1) first. Windows PowerShell 5.1 compatible.

    Who owns an action (never from a name that a user can influence):
      - A run file belongs to the user when its content says so: the line "Caller SID: <SID>" that the service wrote, compared with
        SELFX_CALLER_SID. The file name and the folder are not used. The header is read only up to the line "Output (": the lines of
        the script output below it are indented by the service and are never read as a header, so no output can fake a header line.
      - Without debug mode there are no run files. The service log names the caller of an action by the account name that the pipe
        client had ("requested by DOMAIN\name"), not by the SID. The name is made from the SID here (SID to account name by Windows) and
        compared as a whole; an account that cannot be named gets nothing (fail closed). Only the lines that the service wrote in
        its fixed form count: "Start '<script>.ps1' requested by <name> (timeout .. s, run <id>", "End '<script>.ps1' requested by
        <name>: DONE <n> | TIMEOUT after .. s (run <id>, ..)." and the refusals "[Rnn] .. request from <name> for '<script>.ps1'
        refused". The service cleans every line, so a text cannot start a line of its own; the output of a script is indented.
      - Script log lines (Logs\<script>_<date>.log) count only with a run ID that one of these lines gave to this user
        ("[Run <id>]" in the fixed form of the service). Never a run ID from a file name.
    Actions of other users and the background checks never appear: another SID or another name, or the caller "background".

    Limits (constants below): number of actions, size of a run file, lines per action, size read from a log, lines of the problem
    report (80).

.NOTES
    Name    : SelfXOwnRuns.ps1
    Package : SelfX Service
    Context : functions only (SYSTEM, SelfX_Device_CollectLogs.ps1)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): own actions, service log events, problem report
#>

# The alphabet of the run IDs of the service (RunIdAlphabet in SelfXService.cs): 8 characters without 0, 1, I, L, O and U.
$Script:SelfXOwnRunIdClass = '[23456789ABCDEFGHJKMNPQRSTVWXYZ]'
$Script:SelfXOwnRunIdPattern = '^' + $Script:SelfXOwnRunIdClass + '{8}\z'
# Limits.
$Script:SelfXOwnMaxRuns = 20                 # actions in the report (newest first)
$Script:SelfXOwnMaxRunFileBytes = 1MB        # a run file is at most 1 MB (MaxRunFileBytes of the service); a larger file is not read
$Script:SelfXOwnMaxLinesPerRun = 200         # output lines of one action
$Script:SelfXOwnMaxEvents = 30               # lines of the service log in the report
$Script:SelfXOwnMaxLogTailBytes = 2MB        # read from the end of one log file
$Script:SelfXOwnMaxScriptLogFiles = 40       # script log files that are looked at
$Script:SelfXOwnMaxSectionLines = 3000       # all lines of the section together
$Script:SelfXOwnMaxSectionChars = 1MB        # and its size (characters)
$Script:SelfXProblemLines = 80               # log lines of the problem report
# The script name of the service log: a plain file name of the catalogue.
$Script:SelfXOwnScriptClass = '[A-Za-z0-9_.\-]{1,100}\.ps1'

function Test-SelfXOwnFolder {
    # True for a folder that exists and is no link (junction or symbolic link).
    param([string]$Path)
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Container)) { return $false }
    return (-not ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint))
}

function Read-SelfXOwnLogTail {
    # Reads at most MaxBytes from the end of a log file that may still be written (shared read). Returns the lines; the first line is
    # left out when the file was cut (it can start in the middle of a line). A link is never opened.
    param([string]$Path, [long]$MaxBytes = $Script:SelfXOwnMaxLogTailBytes)
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [string[]]@() }
    $stream = [IO.FileStream]::new($item.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        $start = [Math]::Max(0, $stream.Length - $MaxBytes)
        [void]$stream.Seek($start, [IO.SeekOrigin]::Begin)
        $buffer = [byte[]]::new($stream.Length - $start)
        $read = 0
        while ($read -lt $buffer.Length) { $n = $stream.Read($buffer, $read, $buffer.Length - $read); if ($n -le 0) { break }; $read += $n }
        $text = [Text.Encoding]::UTF8.GetString($buffer, 0, $read).TrimStart([char]0xFEFF)
    } finally { $stream.Dispose() }
    $lines = [regex]::Split($text, '\r\n|\n|\r')
    if ($start -gt 0 -and $lines.Count -gt 1) { $lines = $lines[1..($lines.Count - 1)] }
    return [string[]]$lines
}

function Get-SelfXOwnAccountName {
    # The account name that the pipe client had ("DOMAIN\name"), made from the SID by Windows. $null when Windows cannot name the SID.
    param([string]$Sid)
    try {
        $account = ([Security.Principal.SecurityIdentifier]::new($Sid)).Translate([Security.Principal.NTAccount]).Value
        if ($account -match '^[^\r\n]{1,256}$') { return $account }
    } catch { }
    return $null
}

function Get-SelfXOwnRunFiles {
    <#
    .SYNOPSIS
        The run files of the debug mode (Logs\Runs) that belong to the user with this SID, newest first, at most MaxRuns.
        Returns objects with RunId, Script, Result, ExitCode, StartedUtc, EndedUtc and Output (the output lines without the indent).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$RunsRoot,
        [Parameter(Mandatory = $true)][string]$Sid,
        [int]$Days = 7,
        [int]$MaxRuns = $Script:SelfXOwnMaxRuns
    )
    $found = New-Object System.Collections.Generic.List[object]
    # Only a real SID is a user: the marker of a background run ('-') or any other text never selects a file (fail closed).
    if ($Sid -cnotmatch '^S-1-\d{1,2}(?:-\d{1,10}){1,15}\z') { return $found.ToArray() }
    if (-not (Test-SelfXOwnFolder -Path $RunsRoot)) { return $found.ToArray() }
    $limit = (Get-Date).AddDays(-$Days)
    $namePattern = '^[0-9]{8}T[0-9]{6}Z-' + $Script:SelfXOwnRunIdClass + '{8}-[A-Za-z0-9_\-\.]{1,100}\.log\z'
    $files = @(Get-ChildItem -LiteralPath $RunsRoot -File -Force -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -cmatch $namePattern -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            $_.Length -le $Script:SelfXOwnMaxRunFileBytes -and $_.LastWriteTime -ge $limit } | Sort-Object Name -Descending)
    foreach ($file in $files) {
        if ($found.Count -ge $MaxRuns) { break }
        try { $lines = @(Read-SelfXOwnLogTail -Path $file.FullName -MaxBytes $Script:SelfXOwnMaxRunFileBytes) } catch { continue }
        # The header: unindented lines up to the line "Output (". Everything below is output of the script and is never read as a header.
        if ($lines.Count -lt 3 -or $lines[0] -cne 'SelfX run file (debug mode)') { continue }
        $header = @{}
        $outputStart = -1
        for ($i = 1; $i -lt $lines.Count; $i++) {
            if ($lines[$i].StartsWith('Output (')) { $outputStart = $i + 1; break }
            if ($lines[$i] -cmatch '^(Run ID|Script|Caller SID|Caller elevated|Started \(UTC\)|Ended \(UTC\)|Result|Checks|Process start|Run time): (.*)$') {
                if (-not $header.ContainsKey($Matches[1])) { $header[$Matches[1]] = $Matches[2] }
            } else { $header = $null; break }
        }
        if ($null -eq $header -or $outputStart -lt 0) { continue }
        if (-not $header['Caller SID'] -or $header['Caller SID'] -cne $Sid) { continue }
        if ($header['Run ID'] -cnotmatch $Script:SelfXOwnRunIdPattern) { continue }
        if ($header['Script'] -cnotmatch ('^' + $Script:SelfXOwnScriptClass + '\z')) { continue }
        # The ID in the content and the ID in the name must agree; a file with a changed name is not taken.
        if (-not $file.Name.Contains('-' + $header['Run ID'] + '-')) { continue }
        $output = New-Object System.Collections.Generic.List[string]
        for ($i = $outputStart; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -cmatch '^    (?:out|err)\| (.*)$') { $output.Add($Matches[1]) }
            elseif ($lines[$i] -cmatch '^\[run file cut') { $output.Add('[run file cut at its size limit]') }
        }
        if ($output.Count -gt $Script:SelfXOwnMaxLinesPerRun) { $output = [System.Collections.Generic.List[string]]::new([string[]]@($output | Select-Object -Last $Script:SelfXOwnMaxLinesPerRun)) }
        $exit = $null
        if ($header['Result'] -cmatch '^DONE (-?\d{1,10})$') { $exit = [int]$Matches[1] }
        $found.Add([pscustomobject]@{
                RunId = $header['Run ID']; Script = $header['Script']; Result = $header['Result']; ExitCode = $exit
                StartedUtc = $header['Started (UTC)']; EndedUtc = $header['Ended (UTC)']; Output = [string[]]$output.ToArray()
            })
    }
    return $found.ToArray()
}

function Get-SelfXOwnServiceEvents {
    <#
    .SYNOPSIS
        The actions of the user with this account name in the service log (SelfXService.log.old and SelfXService.log): end lines with their
        output, start times and refused requests, in the order of the log, at most MaxEvents (the newest). Kind 'Run' (Script, Result,
        ExitCode, RunId, Time, StartTime, Output) or 'Refused' (Script, ReasonCode, Time). Lines of other users, of the background checks
        and every line that is not in the fixed form are ignored.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$LogRoot,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$UserName,
        [int]$Days = 7,
        [int]$MaxEvents = $Script:SelfXOwnMaxEvents
    )
    $events = New-Object System.Collections.Generic.List[object]
    if (-not $UserName -or -not (Test-SelfXOwnFolder -Path $LogRoot)) { return $events.ToArray() }
    $limit = (Get-Date).AddDays(-$Days)
    $id = $Script:SelfXOwnRunIdClass + '{8}'
    $scriptClass = $Script:SelfXOwnScriptClass
    $startPattern = "^Start '(?<script>$scriptClass)' requested by (?<user>.+?) \(timeout \d+ s, run (?<id>$id)[,)]"
    $endPattern = "^End '(?<script>$scriptClass)' requested by (?<user>.+?): (?<result>DONE -?\d{1,10}|TIMEOUT) after \d+ s \(run (?<id>$id)[,)]"
    $refusedPattern = "^\[(?<code>R\d{2})\] (?:Request from|Rate limit: request from|Busy: request from) (?<user>.+?) for '(?<script>$scriptClass)' refused"
    $starts = @{}
    $current = $null
    foreach ($name in @('SelfXService.log.old', 'SelfXService.log')) {
        $path = Join-Path $LogRoot $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        try { $lines = @(Read-SelfXOwnLogTail -Path $path) } catch { continue }
        foreach ($line in $lines) {
            if ($line -cmatch '^(?<time>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})  (?<message>.*)$') {
                $current = $null
                $time = [datetime]::MinValue
                if (-not [datetime]::TryParseExact($Matches['time'], 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$time)) { continue }
                if ($time -lt $limit) { continue }
                $stamp = $Matches['time']
                $message = $Matches['message']
                if ($message -cmatch $startPattern) {
                    if ($Matches['user'] -ieq $UserName) { $starts[$Matches['id']] = $stamp }
                } elseif ($message -cmatch $endPattern) {
                    if ($Matches['user'] -ieq $UserName) {
                        # Read the groups first: the next -cmatch replaces $Matches.
                        $result = $Matches['result']
                        $endScript = $Matches['script']
                        $endId = $Matches['id']
                        $exit = $null
                        if ($result -cmatch '^DONE (-?\d+)$') { $exit = [int]$Matches[1] }
                        $current = [pscustomobject]@{ Kind = 'Run'; Time = $stamp; Script = $endScript; Result = $result; ExitCode = $exit; RunId = $endId
                            StartTime = $(if ($starts.ContainsKey($endId)) { $starts[$endId] } else { '' }); ReasonCode = ''; Output = (New-Object System.Collections.Generic.List[string]) }
                        $events.Add($current)
                    }
                } elseif ($message -cmatch $refusedPattern) {
                    if ($Matches['user'] -ieq $UserName) {
                        $events.Add([pscustomobject]@{ Kind = 'Refused'; Time = $stamp; Script = $Matches['script']; Result = 'REFUSED'; ExitCode = $null; RunId = ''
                                StartTime = ''; ReasonCode = $Matches['code']; Output = (New-Object System.Collections.Generic.List[string]) })
                    }
                }
            } elseif ($null -ne $current -and $line.StartsWith('    ')) {
                # Output of the script below an end line of this user (the service indents it by four spaces).
                if ($current.Output.Count -lt $Script:SelfXOwnMaxLinesPerRun) { $current.Output.Add($line.Substring(4)) }
            } elseif ($line.Length -gt 0) {
                $current = $null
            }
        }
    }
    $list = @($events.ToArray() | ForEach-Object { $_.Output = [string[]]$_.Output.ToArray(); $_ })
    if ($list.Count -gt $MaxEvents) { $list = @($list | Select-Object -Last $MaxEvents) }
    return $list
}

function Get-SelfXOwnScriptLogLines {
    <#
    .SYNOPSIS
        Lines of the script logs directly in Logs (not in a subfolder) that carry "[Run <id>]" with one of the given run IDs. A
        continuation line (indented by 49 spaces) follows the line before it. Returns objects RunId and Lines (at most
        MaxLinesPerRun, the newest).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$LogRoot,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$RunIds,
        [int]$Days = 7,
        [int]$MaxLinesPerRun = $Script:SelfXOwnMaxLinesPerRun
    )
    $result = @{}
    $wanted = @{}
    foreach ($id in $RunIds) { if ("$id" -cmatch $Script:SelfXOwnRunIdPattern) { $wanted[$id] = $true } }
    if ($wanted.Count -eq 0 -or -not (Test-SelfXOwnFolder -Path $LogRoot)) { return @() }
    $limit = (Get-Date).AddDays(-$Days)
    $files = @(Get-ChildItem -LiteralPath $LogRoot -File -Force -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -like '*.log' -and $_.Name -notlike 'SelfXService.log*' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $_.LastWriteTime -ge $limit } |
            Sort-Object LastWriteTime | Select-Object -Last $Script:SelfXOwnMaxScriptLogFiles)
    $linePattern = '^(?<time>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3}) \| (?<level>[A-Za-z]+) *\| +\d+ \| \[Run (?<id>' + $Script:SelfXOwnRunIdClass + '{8})\] (?<text>.*)$'
    foreach ($file in $files) {
        try { $lines = @(Read-SelfXOwnLogTail -Path $file.FullName) } catch { continue }
        $currentId = $null
        foreach ($line in $lines) {
            if ($line -cmatch $linePattern) {
                $currentId = $null
                if ($wanted.ContainsKey($Matches['id'])) {
                    $currentId = $Matches['id']
                    if (-not $result.ContainsKey($currentId)) { $result[$currentId] = New-Object System.Collections.Generic.List[string] }
                    $result[$currentId].Add(('{0} | {1} | {2}' -f $Matches['time'], $Matches['level'], $Matches['text']))
                }
            } elseif ($null -ne $currentId -and $line.StartsWith(' ' * 49)) {
                $result[$currentId].Add('    ' + $line.Substring(49))
            } else { $currentId = $null }
        }
    }
    return @($result.Keys | Sort-Object | ForEach-Object {
            $all = @($result[$_].ToArray())
            if ($all.Count -gt $MaxLinesPerRun) { $all = @($all | Select-Object -Last $MaxLinesPerRun) }
            [pscustomobject]@{ RunId = $_; Lines = [string[]]$all }
        })
}

function Select-SelfXProblemRun {
    # The action that the problem report describes: the newest one that failed (exit code not 0, time-out or refused), otherwise the
    # newest one. The collector gets no value from the user (no parameter), so the rule decides. $null when there is none.
    param([object[]]$Events = @())
    $list = @($Events)
    if (-not $list.Count) { return $null }
    $failed = @($list | Where-Object { $_.Kind -eq 'Refused' -or $_.Result -eq 'TIMEOUT' -or ($null -ne $_.ExitCode -and $_.ExitCode -ne 0) })
    if ($failed.Count) { return $failed[-1] }
    return $list[-1]
}

function ConvertTo-SelfXMarkdownField {
    <#
    .SYNOPSIS
        A value for a line of Markdown: one line, at most 200 characters, & < > and every character that Markdown reads as a mark
        (backslash, backtick, * _ [ ] ( ) # ! | ~ { }) escaped. No value can become a heading, a link, an image or HTML.
    #>
    param([AllowNull()]$Value)
    $text = [regex]::Replace("$Value", '[\x00-\x1F\x7F-\x9F\u2028\u2029]+', ' ').Trim()
    if ($text.Length -gt 200) { $text = $text.Substring(0, 200) }
    $text = $text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    return [regex]::Replace($text, '([\\`*_\[\]()#!|~{}])', '\$1')
}

function ConvertTo-SelfXMarkdownBlock {
    <#
    .SYNOPSIS
        Lines of a log as an indented code block (four spaces, a blank line before and after). Inside such a block nothing is read as
        a heading, a link, a list or HTML, and no line can end the block. A line is made one line first.
    #>
    param([string[]]$Lines = @())
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('')
    foreach ($line in @($Lines)) {
        $one = [regex]::Replace("$line", '[\x00-\x08\x0A-\x1F\x7F-\x9F\u2028\u2029]', '?')
        $out.Add('    ' + $one)
    }
    $out.Add('')
    return [string[]]$out.ToArray()
}

function Get-SelfXProblemReportField {
    # A field value in a fixed form, otherwise 'unknown' (so a value that does not look as expected never reaches the report).
    param($Value, [string]$Pattern)
    if ($null -ne $Value -and "$Value" -cmatch $Pattern) { return "$Value" }
    return 'unknown'
}

function New-SelfXProblemReport {
    <#
    .SYNOPSIS
        The text of SelfX-Problembericht.md. Fields: SelfX version, Windows build, mode, trust mode, action ID, script, exit code, run ID,
        reason code, times, and the last 80 lines of the action (they must be filtered before: ConvertTo-SelfXPrivacyLines).
    .PARAMETER Fields
        Hashtable with Version, WindowsBuild, Mode, TrustMode, ActionId, Script, ExitCode, RunId, ReasonCode, Started, Ended.
    #>
    param([Parameter(Mandatory = $true)][hashtable]$Fields, [string[]]$Lines = @())
    $version = Get-SelfXProblemReportField $Fields.Version '^[0-9A-Za-z.+\-]{1,40}$'
    $build = Get-SelfXProblemReportField $Fields.WindowsBuild '^[0-9.]{1,40}$'
    $mode = Get-SelfXProblemReportField $Fields.Mode '^(?:Client|TerminalServer)$'
    $trust = Get-SelfXProblemReportField $Fields.TrustMode '^(?:Hash|Signature)$'
    $action = Get-SelfXProblemReportField $Fields.ActionId '^[A-Za-z0-9_.,\- ]{1,200}$'
    $scriptName = Get-SelfXProblemReportField $Fields.Script ('^' + $Script:SelfXOwnScriptClass + '$')
    $exit = Get-SelfXProblemReportField $Fields.ExitCode '^(?:-?\d{1,10}|timeout|refused)$'
    $runId = Get-SelfXProblemReportField $Fields.RunId ('^' + $Script:SelfXOwnRunIdClass + '{8}$')
    $reason = Get-SelfXProblemReportField $Fields.ReasonCode '^R\d{2}$'
    $started = Get-SelfXProblemReportField $Fields.Started '^[0-9T:. \-]{1,40}(?: \(local\)| \(UTC\))?$'
    $ended = Get-SelfXProblemReportField $Fields.Ended '^[0-9T:. \-]{1,40}(?: \(local\)| \(UTC\))?$'
    $text = New-Object System.Collections.Generic.List[string]
    $text.Add('# SelfX problem report')
    $text.Add('')
    $text.Add('Made by SelfX on the device. The log lines are filtered (names, addresses, secrets); check the text before you send it.')
    $text.Add('')
    foreach ($row in @(
            @('SelfX version', $version), @('Windows build', $build), @('Mode', $mode), @('Trust mode', $trust),
            @('Action ID', $action), @('Script', $scriptName), @('Exit code', $exit), @('Run ID', $runId),
            @('Reason code', $reason), @('Started', $started), @('Ended', $ended))) {
        $text.Add('- ' + $row[0] + ': ' + (ConvertTo-SelfXMarkdownField $row[1]))
    }
    $text.Add('')
    $text.Add('## Last log lines of this action')
    $shown = @($Lines)
    if ($shown.Count -gt $Script:SelfXProblemLines) { $shown = @($shown | Select-Object -Last $Script:SelfXProblemLines) }
    if ($shown.Count -eq 0) { $text.Add(''); $text.Add('(no log lines of this action found)') }
    else { foreach ($line in (ConvertTo-SelfXMarkdownBlock -Lines $shown)) { $text.Add($line) } }
    return (($text.ToArray()) -join "`r`n") + "`r`n"
}

function Get-SelfXOwnRunsReport {
    <#
    .SYNOPSIS
        Builds, for the user with Sid, the section "own actions" (text, filtered) and the problem report (Markdown). Returns Section
        (string), ProblemReport (string), Runs (number of actions listed) and Source ('run files', 'service log', 'none').
    .PARAMETER Fields
        Fixed fields of the problem report that the caller read from the device (Version, WindowsBuild, Mode, TrustMode) and the map
        ScriptActions (script name -> action IDs of the catalogue).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Sid,
        [Parameter(Mandatory = $true)][string]$LogRoot,
        [Parameter(Mandatory = $true)]$Context,
        [string]$UserName = $null,
        [int]$Days = 7,
        [hashtable]$Fields = @{},
        [hashtable]$ScriptActions = @{},
        [string]$ExcludeRunId = ''
    )
    $runs = @(Get-SelfXOwnRunFiles -RunsRoot (Join-Path $LogRoot 'Runs') -Sid $Sid -Days $Days | Where-Object { $_.RunId -cne $ExcludeRunId })
    $events = @()
    if ($UserName) { $events = @(Get-SelfXOwnServiceEvents -LogRoot $LogRoot -UserName $UserName -Days $Days | Where-Object { $_.RunId -cne $ExcludeRunId }) }
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($event in $events) { if ($event.RunId) { $ids.Add($event.RunId) } }
    foreach ($run in $runs) { if (-not $ids.Contains($run.RunId)) { $ids.Add($run.RunId) } }
    $scriptLogs = @{}
    foreach ($entry in @(Get-SelfXOwnScriptLogLines -LogRoot $LogRoot -RunIds $ids.ToArray() -Days $Days)) { $scriptLogs[$entry.RunId] = $entry.Lines }

    $section = New-Object System.Collections.Generic.List[string]
    $section.Add('SelfX actions of the requesting user (filtered)')
    $section.Add('Names, addresses, SIDs and secrets are replaced (SelfXPrivacy.ps1); the filter is not complete. Only actions that the SelfX service')
    $section.Add('assigned to this user are listed; actions of other users and background checks are never part of it.')
    $section.Add('')
    $section.Add('== Actions (service log) ==')
    if (-not $UserName) { $section.Add('(the account name of the user could not be read; no actions from the service log)') }
    elseif (-not $events.Count) { $section.Add('(none in the last ' + $Days + ' days)') }
    foreach ($event in $events) {
        if ($event.Kind -eq 'Refused') { $section.Add(('{0}  {1}  refused, reason {2}' -f $event.Time, $event.Script, $event.ReasonCode)) }
        else { $section.Add(('{0}  {1}  {2}  run {3}' -f $event.Time, $event.Script, $event.Result, $event.RunId)) }
        foreach ($line in @($event.Output)) { $section.Add('    ' + $line) }
    }
    $section.Add('')
    $section.Add('== Run files of the debug mode ==')
    if (-not $runs.Count) { $section.Add('(none; the debug mode is off or no run of this user is kept)') }
    foreach ($run in $runs) {
        $section.Add(('--- run {0}  {1}  {2}  started {3} UTC, ended {4} UTC' -f $run.RunId, $run.Script, $run.Result, $run.StartedUtc, $run.EndedUtc))
        foreach ($line in @($run.Output)) { $section.Add('    ' + $line) }
    }
    $section.Add('')
    $section.Add('== Lines of the script logs ==')
    if (-not $scriptLogs.Count) { $section.Add('(none)') }
    foreach ($id in @($scriptLogs.Keys | Sort-Object)) {
        $section.Add('--- run ' + $id)
        foreach ($line in $scriptLogs[$id]) { $section.Add($line) }
    }
    $filtered = ConvertTo-SelfXPrivacyLines -Text ($section.ToArray() -join "`n") -Context $Context -MaxLines $Script:SelfXOwnMaxSectionLines
    $sectionText = ($filtered -join "`r`n") + "`r`n"
    if ($sectionText.Length -gt $Script:SelfXOwnMaxSectionChars) { $sectionText = $sectionText.Substring(0, $Script:SelfXOwnMaxSectionChars) + "`r`n[section cut at its size limit]`r`n" }

    # The problem report: the chosen action, its lines (run file first, otherwise output in the service log and script log lines).
    $chosen = Select-SelfXProblemRun -Events $events
    $problemFields = @{}
    foreach ($key in @($Fields.Keys)) { $problemFields[$key] = $Fields[$key] }
    $lines = @()
    $source = 'none'
    if ($runs.Count) { $source = 'run files' } elseif ($events.Count) { $source = 'service log' }
    $match = $null
    if ($chosen) {
        $match = @($runs | Where-Object { $_.RunId -ceq $chosen.RunId } | Select-Object -First 1)
        $problemFields.Script = $chosen.Script
        $problemFields.RunId = $chosen.RunId
        $problemFields.ReasonCode = $chosen.ReasonCode
        $problemFields.ExitCode = $(if ($chosen.Kind -eq 'Refused') { 'refused' } elseif ($chosen.Result -eq 'TIMEOUT') { 'timeout' } else { "$($chosen.ExitCode)" })
        $problemFields.Started = $(if ($chosen.StartTime) { $chosen.StartTime + ' (local)' } else { '' })
        $problemFields.Ended = $chosen.Time + ' (local)'
        if ($ScriptActions.ContainsKey($chosen.Script)) { $problemFields.ActionId = ($ScriptActions[$chosen.Script] -join ', ') }
        if ($match.Count -and $match[0]) { $lines = @($match[0].Output) }
        else {
            $lines = @($chosen.Output)
            if ($chosen.RunId -and $scriptLogs.ContainsKey($chosen.RunId)) { $lines = @($scriptLogs[$chosen.RunId]) + $lines }
        }
    } elseif ($runs.Count) {
        $run = $runs[0]
        $problemFields.Script = $run.Script
        $problemFields.RunId = $run.RunId
        $problemFields.ExitCode = $(if ($null -ne $run.ExitCode) { "$($run.ExitCode)" } else { '' })
        $problemFields.Started = $run.StartedUtc + ' (UTC)'
        $problemFields.Ended = $run.EndedUtc + ' (UTC)'
        if ($ScriptActions.ContainsKey($run.Script)) { $problemFields.ActionId = ($ScriptActions[$run.Script] -join ', ') }
        $lines = @($run.Output)
    }
    $filteredLines = @(ConvertTo-SelfXPrivacyLines -Text (@($lines) -join "`n") -Context $Context -MaxLines 2000)
    if (-not $lines.Count) { $filteredLines = @() }
    $problem = New-SelfXProblemReport -Fields $problemFields -Lines $filteredLines
    return [pscustomobject]@{ Section = $sectionText; ProblemReport = $problem; Runs = ([Math]::Max($events.Count, $runs.Count)); Source = $source }
}
