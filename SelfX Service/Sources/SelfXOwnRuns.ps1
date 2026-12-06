<#
.SYNOPSIS
    The own actions of one user for the report of "Send device logs" (R2): run files, end lines of the service log, script log
    lines, and the problem report SelfX-Problembericht.md.

.DESCRIPTION
    Functions only. They run as SYSTEM inside SelfX_Device_CollectLogs.ps1 and read only what SYSTEM and administrators may read:
    Logs\Runs (run files of the debug mode), SelfXService.log, SelfXService.Requests.log (each with its older files) and the script logs
    directly in Logs. Before anything is read, Logs and
    Logs\Runs must be folders (no link) that only SYSTEM, administrators and the account of this process own and may change
    (Test-SelfXProtectedLogFolder); otherwise nothing is read. Everything that is handed to the user passes ConvertTo-SelfXPrivacyText
    (SelfXPrivacy.ps1) first. Parses in Windows PowerShell 5.1; runs in PowerShell 7.

    Who owns an action (only by the SID that the service wrote, never by a name that a user or another account can carry):
      - A run file belongs to the user when its content says so: the line "Caller SID: <SID>" that the service wrote, compared exactly
        with SELFX_CALLER_SID. The file name and the folder are not used. Only the head of the file (a fixed number of bytes) is read
        first, up to the line "Output ("; the whole file is read only when its SID matches. The lines of the script output below it are
        indented by the service ("    out | ", "    err | ") and are never read as a head line.
      - Without debug mode there are no run files. The service writes the SID of the caller into the start line, the end line and the
        refusals of a checked script name, BEFORE the account name: "Start '<script>.ps1' for <SID> requested by <name> (timeout ..
        s, run <id>..", "End '<script>.ps1' for <SID> requested by <name>: DONE <n> | TIMEOUT after .. s (run <id>..", and
        "[Rnn] Request for '<script>.ps1' from <SID> (<name>) refused..", the same with "Rate limit: request for" and "Busy: request
        for". The SID is compared exactly (case-sensitive) with the SID of the caller. A line without a SID (an older service) or with
        "-" is never assigned (fail closed). The service cleans every line, so a text cannot start a line of its own; the output of a
        script is indented. The account name stays in the line for administrators and decides nothing.
      - Script log lines (Logs\<script>_<date>.log) count only with a run ID that one of these lines gave to this user ("[Run <id>]" in
        the fixed form of the service). Never a run ID from a file name.
    Actions of other users, background checks and status checks (HealthStatus.ps1) never appear.

    Limits (constants below): number of actions, size of a run file and of its head, lines per action, size read from a log, lines of
    the problem report (80). The time of the privacy filter for one report is limited in the context (SelfXPrivacy.ps1).

.NOTES
    Name    : SelfXOwnRuns.ps1
    Package : SelfX Service
    Context : functions only (SYSTEM, SelfX_Device_CollectLogs.ps1)
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): own actions, service log events, problem report
    3.1.1    2026-12-03  fubu2k               R2-R: run file output in the form of the service ("    out | "); service log assigned by the SID that the
                                              service writes before the name (no name comparison); head of a run file first; Logs and Logs\Runs
                                              checked (owner, write rights); status checks left out; one rule for the problem report for both
                                              sources, said in the report; empty run file output falls back to the service and script logs; the
                                              problem lines are cut to 80 before they are filtered
    3.1.1    2026-12-03  fubu2k               R2-R review: every log file starts without a current run (indented lines at the start of a file are never added
                                              to a run of this user); an empty or invalid ExcludeRunId leaves out nothing (refusals have no run ID)
    3.1.2    2026-12-04  fubu2k               R33 (job object per run): the head line "Processes ended" of a run file is a known head line (a run file with it
                                              was skipped before); the number of ended processes from the run file and from ", R33: <n> processes ended" at
                                              the end of an end line is shown in the section (ProcessesEnded)
    3.1.2    2026-12-06  fubu2k               F8 (two service logs): reads SelfXService.log and SelfXService.Requests.log with three older files each
                                              (.old, .2.old, .3.old); the whole output of an own run ("Output of run <id> of '<script>' for <SID>")
                                              replaces the shortened output of its end line; still assigned by the SID only
#>

# The alphabet of the run IDs of the service (RunIdAlphabet in SelfXService.cs): 8 characters without 0, 1, I, L, O and U.
$Script:SelfXOwnRunIdClass = '[23456789ABCDEFGHJKMNPQRSTVWXYZ]'
$Script:SelfXOwnRunIdPattern = '^' + $Script:SelfXOwnRunIdClass + '{8}\z'
# The form of a SID that the service writes (SidFormPattern in SelfXService.cs: ^S-1-[0-9]+(-[0-9]+){1,14}\z), case-sensitive.
$Script:SelfXOwnSidClass = 'S-1-[0-9]+(?:-[0-9]+){1,14}'
# R33 of the service (job object per run): the end of an end line and the head line of a run file with the number of processes of the
# run that still ran after PowerShell had ended and were ended by the service.
$Script:SelfXOwnEndedEndLine = ', R33: ([1-9][0-9]{0,5}) processes ended\)\.\z'
$Script:SelfXOwnEndedHead = '^([1-9][0-9]{0,5}) \(R33,'
# Limits.
$Script:SelfXOwnMaxRuns = 20                 # actions in the report (newest first)
$Script:SelfXOwnMaxRunFileBytes = 1MB        # a run file is at most 1 MB (MaxRunFileBytes of the service); a larger file is not read
$Script:SelfXOwnRunHeadBytes = 4KB           # the head of a run file (up to "Output (") is read first; only a matching SID reads the rest
$Script:SelfXOwnMaxLinesPerRun = 200         # output lines of one action
$Script:SelfXOwnMaxEvents = 30               # lines of the service log in the report
$Script:SelfXOwnMaxLogTailBytes = 2MB        # read from the end of one log file
$Script:SelfXOwnMaxScriptLogFiles = 40       # script log files that are looked at
$Script:SelfXOwnMaxSectionLines = 3000       # all lines of the section together
$Script:SelfXOwnMaxSectionChars = 1MB        # and its size (characters)
$Script:SelfXProblemLines = 80               # log lines of the problem report
# F8: the logs of the service, every file in the order it is read: the audit log (start and end lines of the actions) and its older
# files, then the request log (refusals, the whole output of the actions) and its older files, each from the oldest file to the current
# one (LogOldFiles = 3 of the service).
$Script:SelfXOwnServiceLogNames = @(
    'SelfXService.log.3.old', 'SelfXService.log.2.old', 'SelfXService.log.old', 'SelfXService.log',
    'SelfXService.Requests.log.3.old', 'SelfXService.Requests.log.2.old', 'SelfXService.Requests.log.old', 'SelfXService.Requests.log')
# The script name of the service log: a plain file name of the catalogue.
$Script:SelfXOwnScriptClass = '[A-Za-z0-9_.\-]{1,100}\.ps1'
# Status checks of the window (HEALTH): no action of the user, never listed and never chosen for the problem report.
$Script:SelfXOwnStatusScripts = @('HealthStatus.ps1')
# Who may own and change Logs and Logs\Runs (by SID): SYSTEM and administrators; the account of this process is added at the check
# (SYSTEM on a device, the test account in a test), as the service does for Logs\Runs (PrepareRunFolder).
$Script:SelfXLogWriterSids = @('S-1-5-18', 'S-1-5-32-544')
# Fixed lines.
$Script:SelfXOwnRuleLine = 'Chosen by a fixed rule: the newest action of this user that failed (exit code not 0, time-out or refused), otherwise the newest action. The run ID can differ from the one in a ticket.'
$Script:SelfXOwnOldLinesLine = 'Lines of the service log without the SID of the caller (written by an older SelfX service) are never assigned to a user.'
$Script:SelfXOwnUnsafeLine = '(not read: the log folder is a link or can be changed by an account other than SYSTEM and administrators)'

function Test-SelfXOwnFolder {
    # True for a folder that exists and is no link (junction or symbolic link).
    param([string]$Path)
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Container)) { return $false }
    return (-not ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint))
}

function Test-SelfXProtectedLogFolder {
    <#
    .SYNOPSIS
        True for a folder that exists, is no link, is owned by SYSTEM, administrators or the account of this process, and gives no other
        SID a right to change it (write, append, delete, change rights, take ownership). By SID; a folder that cannot be checked is
        not protected (fail closed).
    #>
    param([string]$Path)
    if (-not (Test-SelfXOwnFolder -Path $Path)) { return $false }
    try {
        $trusted = @($Script:SelfXLogWriterSids) + @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
        # .NET directly (owner and rules only), the same in PowerShell 7 and 5.1, without the module of Get-Acl.
        $sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
        if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]::new($Path), $sections) }
        else { $acl = [IO.Directory]::GetAccessControl($Path, $sections) }
        $ownerSid = $acl.GetOwner([Security.Principal.SecurityIdentifier])
        if ($null -eq $ownerSid -or $trusted -notcontains $ownerSid.Value) { return $false }
        $write = [Security.AccessControl.FileSystemRights]'WriteData, AppendData, WriteExtendedAttributes, WriteAttributes, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
        foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
            if (($rule.FileSystemRights -band $write) -eq 0) { continue }
            if ($trusted -notcontains $rule.IdentityReference.Value) { return $false }
        }
        return $true
    } catch { return $false }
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

function Read-SelfXOwnFileHead {
    # Reads at most MaxBytes from the start of a file (shared read) and returns the complete lines (the last, maybe cut line is left
    # out when the file is longer). A link is never opened.
    param([string]$Path, [int]$MaxBytes = $Script:SelfXOwnRunHeadBytes)
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [string[]]@() }
    $stream = [IO.FileStream]::new($item.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        $buffer = [byte[]]::new([Math]::Min([long]$MaxBytes, $stream.Length))
        $read = 0
        while ($read -lt $buffer.Length) { $n = $stream.Read($buffer, $read, $buffer.Length - $read); if ($n -le 0) { break }; $read += $n }
        $more = $stream.Length -gt $read
    } finally { $stream.Dispose() }
    $lines = [regex]::Split([Text.Encoding]::UTF8.GetString($buffer, 0, $read).TrimStart([char]0xFEFF), '\r\n|\n|\r')
    if ($more -and $lines.Count -gt 1) { $lines = $lines[0..($lines.Count - 2)] }
    return [string[]]$lines
}

function Get-SelfXOwnAccountName {
    # The account name of a SID ("DOMAIN\name"), made by Windows. Only for the privacy filter (names to replace); it decides nothing.
    # $null when Windows cannot name the SID.
    param([string]$Sid)
    try {
        $account = ([Security.Principal.SecurityIdentifier]::new($Sid)).Translate([Security.Principal.NTAccount]).Value
        if ($account -match '^[^\r\n]{1,256}$') { return $account }
    } catch { }
    return $null
}

function Read-SelfXOwnRunHead {
    # The head of a run file as a hashtable (Run ID, Script, Caller SID, ...) and the index of the first output line, or $null when the
    # lines are not a head in the fixed form of the service: first line, known head lines only, each once, then "Output (".
    param([string[]]$Lines)
    if ($Lines.Count -lt 3 -or $Lines[0] -cne 'SelfX run file (debug mode)') { return $null }
    $head = @{}
    for ($i = 1; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].StartsWith('Output (')) { return [pscustomobject]@{ Head = $head; OutputStart = $i + 1 } }
        if ($Lines[$i] -cmatch '^(Run ID|Script|Caller SID|Caller elevated|Started \(UTC\)|Ended \(UTC\)|Result|Checks|Process start|Run time|Processes ended): (.*)$') {
            if ($head.ContainsKey($Matches[1])) { return $null }
            $head[$Matches[1]] = $Matches[2]
        } else { return $null }
    }
    return $null
}

function Get-SelfXOwnRunFiles {
    <#
    .SYNOPSIS
        The run files of the debug mode (Logs\Runs) that belong to the user with this SID, newest first, at most MaxRuns. Status checks
        are left out. Returns objects with RunId, Script, Result, ExitCode, StartedUtc, EndedUtc and Output (the output lines without the
        indent and the mark "out | " or "err | ").
    #>
    param(
        [Parameter(Mandatory = $true)][string]$RunsRoot,
        [Parameter(Mandatory = $true)][string]$Sid,
        [int]$Days = 7,
        [int]$MaxRuns = $Script:SelfXOwnMaxRuns
    )
    $found = New-Object System.Collections.Generic.List[object]
    # Only a real SID is a user: the marker of a background run ('-') or any other text never selects a file (fail closed).
    if ($Sid -cnotmatch ('^' + $Script:SelfXOwnSidClass + '\z')) { return $found.ToArray() }
    if (-not (Test-SelfXOwnFolder -Path $RunsRoot)) { return $found.ToArray() }
    $limit = (Get-Date).AddDays(-$Days)
    $namePattern = '^[0-9]{8}T[0-9]{6}Z-' + $Script:SelfXOwnRunIdClass + '{8}-[A-Za-z0-9_\-\.]{1,100}\.log\z'
    $files = @(Get-ChildItem -LiteralPath $RunsRoot -File -Force -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -cmatch $namePattern -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            $_.Length -le $Script:SelfXOwnMaxRunFileBytes -and $_.LastWriteTime -ge $limit } | Sort-Object Name -Descending)
    foreach ($file in $files) {
        if ($found.Count -ge $MaxRuns) { break }
        # The head first (a few KB); the whole file only for a run of this user.
        try { $parsed = Read-SelfXOwnRunHead -Lines @(Read-SelfXOwnFileHead -Path $file.FullName) } catch { continue }
        if ($null -eq $parsed) { continue }
        $head = $parsed.Head
        if (-not $head['Caller SID'] -or $head['Caller SID'] -cne $Sid) { continue }
        if ($head['Run ID'] -cnotmatch $Script:SelfXOwnRunIdPattern) { continue }
        if ($head['Script'] -cnotmatch ('^' + $Script:SelfXOwnScriptClass + '\z')) { continue }
        if ($Script:SelfXOwnStatusScripts -contains $head['Script']) { continue }
        # The ID in the content and the ID in the name must agree; a file with a changed name is not taken.
        if (-not $file.Name.Contains('-' + $head['Run ID'] + '-')) { continue }
        try { $lines = @(Read-SelfXOwnLogTail -Path $file.FullName -MaxBytes $Script:SelfXOwnMaxRunFileBytes) } catch { continue }
        $parsed = Read-SelfXOwnRunHead -Lines $lines
        # The file changed between the two readings: it is not taken.
        if ($null -eq $parsed -or $parsed.Head['Caller SID'] -cne $Sid -or $parsed.Head['Run ID'] -cne $head['Run ID']) { continue }
        $output = New-Object System.Collections.Generic.List[string]
        # The form of WriteRunFile in SelfXService.cs: four spaces, "out " or "err ", "| ", the cleaned line.
        for ($i = $parsed.OutputStart; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -cmatch '^    (?:out|err) \| (.*)$') { $output.Add($Matches[1]) }
            elseif ($lines[$i] -cmatch '^\[run file cut') { $output.Add('[run file cut at its size limit]') }
        }
        $kept = [string[]]$output.ToArray()
        if ($kept.Count -gt $Script:SelfXOwnMaxLinesPerRun) { $kept = [string[]]@($kept | Select-Object -Last $Script:SelfXOwnMaxLinesPerRun) }
        $exit = $null
        if ($head['Result'] -cmatch '^DONE (-?\d{1,10})$') { $exit = [int]$Matches[1] }
        $ended = 0
        if ($head['Processes ended'] -and $head['Processes ended'] -cmatch $Script:SelfXOwnEndedHead) { $ended = [int]$Matches[1] }
        $found.Add([pscustomobject]@{
                RunId = $head['Run ID']; Script = $head['Script']; Result = $head['Result']; ExitCode = $exit
                StartedUtc = $head['Started (UTC)']; EndedUtc = $head['Ended (UTC)']; ProcessesEnded = $ended; Output = $kept
            })
    }
    return $found.ToArray()
}

function Get-SelfXOwnServiceEvents {
    <#
    .SYNOPSIS
        The actions of the user with this SID in the two logs of the service and their older files (SelfXOwnServiceLogNames: the audit
        log SelfXService.log with start and end lines, the request log SelfXService.Requests.log with the refusals and the whole output
        of the actions): end lines with their output, start times and refused requests, in time order, at most MaxEvents (the newest).
        Kind 'Run' (Script, Result, ExitCode, RunId, Time, StartTime, Output) or 'Refused' (Script, ReasonCode, Time). Only lines that
        name this SID at the fixed place count; lines of other users, of the background checks, of status checks, lines without a SID
        and every line that is not in the fixed form are ignored. The output of a run is the output below its end line; when the request
        log holds "Output of run <id> of '<script>' for <SID>: .." with the same run ID, script and SID, that whole output is used.
    .PARAMETER Stats
        Optional hashtable; OldForm gets the number of start, end and refusal lines without a SID (written by an older service).
    #>
    param(
        [Parameter(Mandatory = $true)][string]$LogRoot,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Sid,
        [int]$Days = 7,
        [int]$MaxEvents = $Script:SelfXOwnMaxEvents,
        [hashtable]$Stats = $null
    )
    $events = New-Object System.Collections.Generic.List[object]
    if ($null -ne $Stats) { $Stats['OldForm'] = 0 }
    if ($Sid -cnotmatch ('^' + $Script:SelfXOwnSidClass + '\z') -or -not (Test-SelfXOwnFolder -Path $LogRoot)) { return $events.ToArray() }
    $limit = (Get-Date).AddDays(-$Days)
    $id = $Script:SelfXOwnRunIdClass + '{8}'
    $scriptClass = $Script:SelfXOwnScriptClass
    $sidClass = $Script:SelfXOwnSidClass
    # The SID stands before the account name; only text of the service and the checked script name stand before it. The run ID is the
    # last one in the line (greedy), so a name that contains "(timeout .., run ..)" cannot give another run ID.
    $startPattern = "^Start '(?<script>$scriptClass)' for (?<sid>$sidClass|-) requested by .* \(timeout \d+ s, run (?<id>$id)[,)]"
    $endPattern = "^End '(?<script>$scriptClass)' for (?<sid>$sidClass|-) requested by .*: (?<result>DONE -?\d{1,10}|TIMEOUT) after \d+ s \(run (?<id>$id)[,)]"
    $refusedPattern = "^\[(?<code>R\d{2})\] (?:Request|Rate limit: request|Busy: request) for '(?<script>$scriptClass)' from (?<sid>$sidClass|-) \("
    $oldPattern = "^(?:Start '$scriptClass' requested by |End '$scriptClass' requested by |\[R\d{2}\] (?:Request|Rate limit: request|Busy: request) from )"
    # F8: the whole output of an action in the request log (LogRunEnd of the service); the output lines follow it indented.
    $outputPattern = "^Output of run (?<id>$id) of '(?<script>$scriptClass)' for (?<sid>$sidClass|-): \d+ characters\.\z"
    $starts = @{}
    $fullOutput = @{}
    $current = $null
    foreach ($name in $Script:SelfXOwnServiceLogNames) {
        # Every file starts without a current run: indented lines at the start of a file (or of its cut tail) belong to an end line
        # that is not in what was read, maybe of another user, and are never added to a run of this user.
        $current = $null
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
                if ($message -cmatch $outputPattern) {
                    if ($Matches['sid'] -ceq $Sid -and $Script:SelfXOwnStatusScripts -notcontains $Matches['script']) {
                        # Collected like the output below an end line; used only for a run of this user with the same ID and script.
                        $current = [pscustomobject]@{ Script = $Matches['script']; Output = (New-Object System.Collections.Generic.List[string]) }
                        $fullOutput[$Matches['id']] = $current
                    }
                } elseif ($message -cmatch $startPattern) {
                    if ($Matches['sid'] -ceq $Sid) { $starts[$Matches['id']] = $stamp }
                } elseif ($message -cmatch $endPattern) {
                    # Read the groups first: the next -cmatch replaces $Matches.
                    $lineSid = $Matches['sid']
                    $result = $Matches['result']
                    $endScript = $Matches['script']
                    $endId = $Matches['id']
                    if ($lineSid -ceq $Sid -and $Script:SelfXOwnStatusScripts -notcontains $endScript) {
                        $exit = $null
                        if ($result -cmatch '^DONE (-?\d+)$') { $exit = [int]$Matches[1] }
                        $ended = 0
                        if ($message -cmatch $Script:SelfXOwnEndedEndLine) { $ended = [int]$Matches[1] }
                        $current = [pscustomobject]@{ Kind = 'Run'; Time = $stamp; Script = $endScript; Result = $result; ExitCode = $exit; RunId = $endId; ProcessesEnded = $ended
                            StartTime = $(if ($starts.ContainsKey($endId)) { $starts[$endId] } else { '' }); ReasonCode = ''; Output = (New-Object System.Collections.Generic.List[string])
                            Order = $events.Count }
                        $events.Add($current)
                    }
                } elseif ($message -cmatch $refusedPattern) {
                    if ($Matches['sid'] -ceq $Sid -and $Script:SelfXOwnStatusScripts -notcontains $Matches['script']) {
                        $events.Add([pscustomobject]@{ Kind = 'Refused'; Time = $stamp; Script = $Matches['script']; Result = 'REFUSED'; ExitCode = $null; RunId = ''
                                StartTime = ''; ReasonCode = $Matches['code']; Output = (New-Object System.Collections.Generic.List[string]); Order = $events.Count })
                    }
                } elseif ($null -ne $Stats -and $message -cmatch $oldPattern) {
                    $Stats['OldForm'] = [int]$Stats['OldForm'] + 1
                }
            } elseif ($null -ne $current -and $line.StartsWith('    ')) {
                # Output of the script below an end line of this user (the service indents it by four spaces).
                if ($current.Output.Count -lt $Script:SelfXOwnMaxLinesPerRun) { $current.Output.Add($line.Substring(4)) }
            } elseif ($line.Length -gt 0) {
                $current = $null
            }
        }
    }
    foreach ($item in $events) {
        # F8: the whole output from the request log, only with the same run ID, script and SID (the SID was compared when it was read).
        if ($item.Kind -eq 'Run' -and $fullOutput.ContainsKey($item.RunId) -and $fullOutput[$item.RunId].Script -ceq $item.Script -and $fullOutput[$item.RunId].Output.Count) {
            $item.Output = $fullOutput[$item.RunId].Output
        }
    }
    # Time order of both logs (the time of the line, then the order in which the lines were read: audit log before request log, older
    # files before newer ones).
    $list = @($events.ToArray() | Sort-Object -Property Time, Order | ForEach-Object {
            [pscustomobject]@{ Kind = $_.Kind; Time = $_.Time; Script = $_.Script; Result = $_.Result; ExitCode = $_.ExitCode; RunId = $_.RunId
                ProcessesEnded = $_.ProcessesEnded; StartTime = $_.StartTime; ReasonCode = $_.ReasonCode; Output = [string[]]$_.Output.ToArray() } })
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

function Test-SelfXOwnFailed {
    # True for an action that failed: refused, time-out or an exit code other than 0.
    param($Action)
    return ($Action.Kind -eq 'Refused' -or $Action.Result -eq 'TIMEOUT' -or ($null -ne $Action.ExitCode -and $Action.ExitCode -ne 0))
}

function Select-SelfXProblemRun {
    # The action that the problem report describes: the newest one that failed (exit code not 0, time-out or refused), otherwise the
    # newest one ($Script:SelfXOwnRuleLine). The list is in time order (oldest first). The collector gets no value from the user (no
    # parameter), so the rule decides. $null when there is none.
    param([object[]]$Events = @())
    $list = @($Events | Where-Object { $null -ne $_ })
    if (-not $list.Count) { return $null }
    $failed = @($list | Where-Object { Test-SelfXOwnFailed $_ })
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
        The text of SelfX-Problembericht.md. Fields: SelfX version, Windows build, mode, trust mode, action IDs (all catalogue entries
        that start the script), script, exit code, run ID, reason code, times, the rule that chose the action, and the last 80 lines of
        the action (they must be filtered before: ConvertTo-SelfXPrivacyLines).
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
    $text.Add($Script:SelfXOwnRuleLine)
    $text.Add('')
    foreach ($row in @(
            @('SelfX version', $version), @('Windows build', $build), @('Mode', $mode), @('Trust mode', $trust),
            @('Action IDs (all catalogue entries that start this script)', $action), @('Script', $scriptName), @('Exit code', $exit),
            @('Run ID', $runId), @('Reason code', $reason), @('Started', $started), @('Ended', $ended))) {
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

function Format-SelfXOwnEnded {
    # The addition of an action line when the service ended processes of the run after PowerShell had ended (R33); empty otherwise.
    param($Count)
    if ($null -ne $Count -and [int]$Count -gt 0) { return ('  R33: {0} processes ended' -f [int]$Count) }
    return ''
}

function ConvertTo-SelfXOwnSortTime {
    # A sortable time of an action: local time of the service log, or the UTC time of a run file made local. MinValue when unknown.
    param([string]$Local, [string]$Utc)
    $value = [datetime]::MinValue
    if ($Local -and [datetime]::TryParseExact($Local, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$value)) { return $value }
    if ($Utc -and [datetime]::TryParseExact($Utc, 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal', [ref]$value)) { return $value.ToLocalTime() }
    return [datetime]::MinValue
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
        [int]$Days = 7,
        [hashtable]$Fields = @{},
        [hashtable]$ScriptActions = @{},
        [string]$ExcludeRunId = ''
    )
    $logSafe = Test-SelfXProtectedLogFolder -Path $LogRoot
    $runsRoot = Join-Path $LogRoot 'Runs'
    $runsPresent = Test-Path -LiteralPath $runsRoot
    $runsSafe = $logSafe -and $runsPresent -and (Test-SelfXProtectedLogFolder -Path $runsRoot)
    $runs = @()
    $events = @()
    $stats = @{ OldForm = 0 }
    # Only a run ID in the fixed form is left out; an empty value leaves out nothing (a refusal has no run ID).
    $exclude = $(if ("$ExcludeRunId" -cmatch $Script:SelfXOwnRunIdPattern) { $ExcludeRunId } else { $null })
    if ($runsSafe) { $runs = @(Get-SelfXOwnRunFiles -RunsRoot $runsRoot -Sid $Sid -Days $Days | Where-Object { $null -eq $exclude -or $_.RunId -cne $exclude }) }
    if ($logSafe) { $events = @(Get-SelfXOwnServiceEvents -LogRoot $LogRoot -Sid $Sid -Days $Days -Stats $stats | Where-Object { $null -eq $exclude -or $_.RunId -cne $exclude }) }
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($item in $events) { if ($item.RunId -and -not $ids.Contains($item.RunId)) { $ids.Add($item.RunId) } }
    foreach ($run in $runs) { if (-not $ids.Contains($run.RunId)) { $ids.Add($run.RunId) } }
    $scriptLogs = @{}
    if ($logSafe) { foreach ($entry in @(Get-SelfXOwnScriptLogLines -LogRoot $LogRoot -RunIds $ids.ToArray() -Days $Days)) { $scriptLogs[$entry.RunId] = $entry.Lines } }

    # One list of actions for the problem report, both sources, in time order: the lines of the service log, and the run files that the
    # service log does not list (for example a run whose end line is older than the part of the log that was read).
    $actions = New-Object System.Collections.Generic.List[object]
    foreach ($item in $events) {
        $actions.Add([pscustomobject]@{ Kind = $item.Kind; Script = $item.Script; Result = $item.Result; ExitCode = $item.ExitCode; RunId = $item.RunId
                ReasonCode = $item.ReasonCode; Started = $(if ($item.StartTime) { $item.StartTime + ' (local)' } else { '' }); Ended = $item.Time + ' (local)'
                Output = @($item.Output); SortTime = (ConvertTo-SelfXOwnSortTime -Local $item.Time); Order = $actions.Count })
    }
    foreach ($run in $runs) {
        if (@($events | Where-Object { $_.RunId -ceq $run.RunId }).Count) { continue }
        $actions.Add([pscustomobject]@{ Kind = 'Run'; Script = $run.Script; Result = $run.Result; ExitCode = $run.ExitCode; RunId = $run.RunId; ReasonCode = ''
                Started = $(if ($run.StartedUtc) { $run.StartedUtc + ' (UTC)' } else { '' }); Ended = $(if ($run.EndedUtc) { $run.EndedUtc + ' (UTC)' } else { '' })
                Output = @(); SortTime = (ConvertTo-SelfXOwnSortTime -Utc $run.EndedUtc); Order = $actions.Count })
    }
    $ordered = @($actions.ToArray() | Sort-Object -Property SortTime, Order)
    $chosen = Select-SelfXProblemRun -Events $ordered

    # The problem report first (at most 80 lines, cut before they are filtered), so the time of the filter goes to it first.
    $problemFields = @{}
    foreach ($key in @($Fields.Keys)) { $problemFields[$key] = $Fields[$key] }
    $lines = @()
    if ($chosen) {
        $problemFields.Script = $chosen.Script
        $problemFields.RunId = $chosen.RunId
        $problemFields.ReasonCode = $chosen.ReasonCode
        $problemFields.ExitCode = $(if ($chosen.Kind -eq 'Refused') { 'refused' } elseif ($chosen.Result -eq 'TIMEOUT') { 'timeout' } elseif ($null -ne $chosen.ExitCode) { "$($chosen.ExitCode)" } else { '' })
        $problemFields.Started = $chosen.Started
        $problemFields.Ended = $chosen.Ended
        if ($ScriptActions.ContainsKey($chosen.Script)) { $problemFields.ActionId = ($ScriptActions[$chosen.Script] -join ', ') }
        $match = @($runs | Where-Object { $chosen.RunId -and $_.RunId -ceq $chosen.RunId } | Select-Object -First 1)
        if ($match.Count -and @($match[0].Output).Count) { $lines = @($match[0].Output) }
        else {
            # No run file or a run file without output: the output below the end line and the lines of the script log.
            $lines = @($chosen.Output)
            if ($chosen.RunId -and $scriptLogs.ContainsKey($chosen.RunId)) { $lines = @($scriptLogs[$chosen.RunId]) + $lines }
        }
    }
    if ($lines.Count -gt $Script:SelfXProblemLines) { $lines = @($lines | Select-Object -Last $Script:SelfXProblemLines) }
    $filteredLines = @()
    if ($lines.Count) { $filteredLines = @(ConvertTo-SelfXPrivacyLines -Text (@($lines) -join "`n") -Context $Context -MaxLines $Script:SelfXProblemLines) }
    $problem = New-SelfXProblemReport -Fields $problemFields -Lines $filteredLines

    $section = New-Object System.Collections.Generic.List[string]
    $section.Add('SelfX actions of the requesting user (filtered)')
    $section.Add('Names, addresses, SIDs and secrets are replaced (SelfXPrivacy.ps1); the filter is not complete. Only actions that the SelfX service')
    $section.Add('assigned to the SID of this user are listed; actions of other users, background checks and status checks are never part of it.')
    $section.Add('')
    $section.Add('== Actions (service log) ==')
    if (-not $logSafe) { $section.Add($Script:SelfXOwnUnsafeLine) }
    elseif (-not $events.Count) { $section.Add('(none in the last ' + $Days + ' days)') }
    if ($stats.OldForm -gt 0) { $section.Add($Script:SelfXOwnOldLinesLine) }
    foreach ($item in $events) {
        if ($item.Kind -eq 'Refused') { $section.Add(('{0}  {1}  refused, reason {2}' -f $item.Time, $item.Script, $item.ReasonCode)) }
        else { $section.Add(('{0}  {1}  {2}  run {3}{4}' -f $item.Time, $item.Script, $item.Result, $item.RunId, (Format-SelfXOwnEnded $item.ProcessesEnded))) }
        foreach ($line in @($item.Output)) { $section.Add('    ' + $line) }
    }
    $section.Add('')
    $section.Add('== Run files of the debug mode ==')
    if ($logSafe -and $runsPresent -and -not $runsSafe) { $section.Add($Script:SelfXOwnUnsafeLine) }
    elseif (-not $runs.Count) { $section.Add('(none; the debug mode is off or no run of this user is kept)') }
    foreach ($run in $runs) {
        $section.Add(('--- run {0}  {1}  {2}  started {3} UTC, ended {4} UTC{5}' -f $run.RunId, $run.Script, $run.Result, $run.StartedUtc, $run.EndedUtc, (Format-SelfXOwnEnded $run.ProcessesEnded)))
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

    $source = 'none'
    if ($runs.Count) { $source = 'run files' } elseif ($events.Count) { $source = 'service log' }
    return [pscustomobject]@{ Section = $sectionText; ProblemReport = $problem; Runs = $ordered.Count; Source = $source }
}
