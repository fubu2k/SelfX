<#
.SYNOPSIS
    Privacy filter for text that leaves the device in a report: one function for the report of "Send device logs" and the
    shared building blocks of the Copilot text (CopilotPrompt.ps1).

.DESCRIPTION
    Pure functions without side effects: they read nothing from the device, write nothing and start nothing. PowerShell 7 and
    Windows PowerShell 5.1 (no compiled code, no PowerShell 7 syntax). They run as SYSTEM (the collector action) and as the signed-in user.

    ConvertTo-SelfXPrivacyText cleans ONE line. It replaces
      - control characters by '?' (the tab stays); the line is cut at 4000 characters
      - secrets: PEM blocks, JSON Web Tokens, Authorization / Bearer values, values of password=, pwd=, secret=, token=, key=
        and similar keys, parts of connection strings (<secret>, <conn>); runs of 40 or more Base64 / hex characters with a digit
      - e-mail addresses and UPNs (<upn>), MAC addresses (<mac>), IPv4 and IPv6 addresses (<ip>)
      - SIDs of accounts by Nutzer-1, Nutzer-2, ... (the same SID gets the same number in one report; the own SID is Nutzer-1
        when the context knows it); SIDs of well-known groups and services stay
      - profile folders (C:\Users\<own name> becomes %USERPROFILE%, other C:\Users\<name> become C:\Users\<user>)
      - account names that the context lists and DOMAIN\name of the domains of the context (<account>)
      - host names under the own DNS domain (<host>.<domain>; the name of this device stays: <device name>.<domain>)
    The name of this device stays. A user name that equals the device name is not replaced as a user (the device wins).
    A version number ("1.463.553.0"), a drive letter ("C:"), a time ("13:29:56") and a drive with a doubled colon ("C::") stay.

    The patterns are one named list, $Script:SelfXPrivacyPatterns (name, kind, pattern). Every regular expression runs with a time
    limit (2 s) and every line is cut at 4000 characters, so no input can hold the filter. A line that fails (time limit, error)
    is replaced by one fixed text and never passed on (fail closed).

    The filter is not complete: a single-word server name, the name of a person in free text or a secret without a key name and
    shorter than 40 characters are not recognised. The report says so (docs\User-Manual.md).

    Shared with CopilotPrompt.ps1 (one basis, no second version of the IP rules): Protect-SelfXIPv4Text, Protect-SelfXIPv6Text,
    Remove-SelfXSecretValues, Remove-SelfXLongTokens. They are moved here unchanged (same patterns, same result); the optional
    parameter Timeout was added (default: no limit, as before). ConvertTo-SelfXStatusMessage (SystemInfo.ps1) and ConvertTo-SelfXLogText
    (SelfXLog.ps1) stay apart on purpose: they cut or clean a text for a banner or a log line, they do not remove personal data.

.NOTES
    Name    : SelfXPrivacy.ps1
    Package : SelfX Service
    Context : functions only (SYSTEM in SelfX_Device_CollectLogs.ps1, signed-in user in CopilotPrompt.ps1)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): privacy filter for the report; IPv4, IPv6 and secret rules moved from CopilotPrompt.ps1 unchanged
#>

# Limits: characters of one line, time of one regular expression, characters of the cut mark.
$Script:SelfXPrivacyMaxLineLength = 4000
$Script:SelfXPrivacyTimeout = [TimeSpan]::FromSeconds(2)
$Script:SelfXPrivacyLineRemoved = '[line removed by the privacy filter]'
$Script:SelfXPrivacyLineCut = ' [line cut by the privacy filter]'
# Folders of C:\Users that are no person and stay as they are.
$Script:SelfXPrivacyProfileKeep = @('public', 'default', 'default user', 'all users', 'defaultuser0')
# State of the current call (used by the match evaluators; set by ConvertTo-SelfXPrivacyText only).
$Script:SelfXPrivacyState = $null

# The patterns, in the order in which they run. Kind 'Regex': Pattern and Replacement (with groups) are used as written.
# Kind 'Function': the shared function Target. Kind 'Sid', 'Profile', 'Account' and 'DnsHost': they need the context (names of this
# device and of the user), so their code is in Invoke-SelfXPrivacyStep. A new pattern is one new entry here and one test in Test-SelfXPrivacy.ps1.
$Script:SelfXPrivacyPatterns = @(
    [pscustomobject]@{ Name = 'Secrets';          Kind = 'Function'; Target = 'Remove-SelfXSecretValues' }
    [pscustomobject]@{ Name = 'BearerToken';      Kind = 'Regex'; Pattern = '\bBearer\s+[A-Za-z0-9._~+/=-]{8,}'; Replacement = 'Bearer <secret>'; Ignore = $true }
    [pscustomobject]@{ Name = 'KeyValue';         Kind = 'Regex'; Pattern = '(?<![A-Za-z0-9])([A-Za-z_-]{0,20}key)(\s*=\s*)("[^"]*"|''[^'']*''|[^\s;,&][^;,&]*)'; Replacement = '$1$2<secret>'; Ignore = $true }
    [pscustomobject]@{ Name = 'ConnectionString'; Kind = 'Regex'; Pattern = '(?<![A-Za-z0-9])(Server|Data Source|Host|Endpoint|User ID|Uid|Initial Catalog|Database|SharedAccessKeyName)(\s*=\s*)[^;]+'; Replacement = '$1$2<conn>'; Ignore = $true }
    [pscustomobject]@{ Name = 'MailOrUpn';        Kind = 'Regex'; Pattern = '(?<![A-Za-z0-9._%+''-])[A-Za-z0-9._%+''-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+'; Replacement = '<upn>'; Ignore = $false }
    [pscustomobject]@{ Name = 'MacAddress';       Kind = 'Regex'; Pattern = '(?<![0-9A-Fa-f:-])[0-9A-Fa-f]{2}(?:[:-][0-9A-Fa-f]{2}){5}(?![0-9A-Fa-f:-])'; Replacement = '<mac>'; Ignore = $false }
    [pscustomobject]@{ Name = 'Sid';              Kind = 'Sid' }
    [pscustomobject]@{ Name = 'IPv4';             Kind = 'Function'; Target = 'Protect-SelfXIPv4Text' }
    [pscustomobject]@{ Name = 'IPv6';             Kind = 'Function'; Target = 'Protect-SelfXIPv6Text' }
    [pscustomobject]@{ Name = 'ProfilePath';      Kind = 'Profile' }
    [pscustomobject]@{ Name = 'AccountName';      Kind = 'Account' }
    [pscustomobject]@{ Name = 'DnsHost';          Kind = 'DnsHost' }
    [pscustomobject]@{ Name = 'LongToken';        Kind = 'Function'; Target = 'Remove-SelfXLongTokens' }
)

function Remove-SelfXSecretValues {
	<#
	.SYNOPSIS
	    Replaces secrets that have a recognisable shape by <secret>: JSON Web Tokens, values of password=, pwd=,
	    secret=, token=, apikey= and similar keys (also in connection strings), Authorization headers and PEM blocks.
	    The name of a key stays ("password=<secret>"). An unquoted value is replaced up to the next ';', ',' or '&'
	    (or the end of the text), so a value with a space ("Password=ab cd;") is removed completely. Runs before the
	    other placeholders, so a token is never turned into a host name placeholder.
	#>
	param([AllowNull()][AllowEmptyString()][string]$Text, [TimeSpan]$Timeout = [regex]::InfiniteMatchTimeout)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	$options = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Singleline
	$text = [regex]::Replace($Text, '-----BEGIN[ A-Z0-9]{0,40}-----.*?(?:-----END[ A-Z0-9]{0,40}-----|\z)', '<secret>', $options, $Timeout)
	$text = [regex]::Replace($text, '\beyJ[A-Za-z0-9_-]{4,}\.[A-Za-z0-9_-]{4,}\.[A-Za-z0-9_-]*', '<secret>', [System.Text.RegularExpressions.RegexOptions]::None, $Timeout)
	$text = [regex]::Replace($text, '\bAuthorization\s*:\s*(?:(?:Bearer|Basic|Negotiate|NTLM|Digest)\s+)?[^\s,;]+', 'Authorization: <secret>', $options, $Timeout)
	$text = [regex]::Replace($text, '\b(password|passwd|pwd|secret|client_secret|token|access_token|refresh_token|id_token|apikey|api_key|api-key|sharedaccesskey|accountkey)(\s*[=:]\s*)("[^"]*"|''[^'']*''|[^\s;,&][^;,&]*)', '$1$2<secret>', $options, $Timeout)
	return $text
}

function Remove-SelfXLongTokens {
	<#
	.SYNOPSIS
	    Replaces runs of 40 or more Base64, Base64url or hex characters that contain a digit by <secret> (keys,
	    hashes, tokens without a key name). Runs after the other placeholders, so GUIDs and SIDs keep <id>.
	#>
	param([AllowNull()][AllowEmptyString()][string]$Text, [TimeSpan]$Timeout = [regex]::InfiniteMatchTimeout)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	# The digit is checked per match (not with a lookahead at every position), so the time stays linear for long texts.
	return [regex]::Replace($Text, '(?<![A-Za-z0-9+/_=-])[A-Za-z0-9+/_-]{40,}={0,2}(?![A-Za-z0-9+/_=-])', [System.Text.RegularExpressions.MatchEvaluator] {
		param($m)
		if ($m.Value -match '[0-9]') { return '<secret>' }
		return $m.Value
	}, [System.Text.RegularExpressions.RegexOptions]::None, $Timeout)
}

function Protect-SelfXIPv4Text {
	<#
	.SYNOPSIS
	    Replaces IPv4 addresses by <ip> (the rules of the A4 tests: a version number such as 1.463.553.0 stays).
	#>
	param([AllowNull()][AllowEmptyString()][string]$Text, [TimeSpan]$Timeout = [regex]::InfiniteMatchTimeout)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	# IPv4: every run of four or more dotted numbers is checked as a whole, whatever stands before it ("...192.168.1.10",
	# "Gateway.10.0.0.1"). When any four parts in a row are an address (one to three digits, each up to 255), the whole run becomes
	# <ip> (fail closed: "3.10.0.0.1" holds 10.0.0.1). A version number such as 1.463.553.0 or 10.0.26100.4652 has no such four parts
	# and stays. Only ASCII digits: \d would also take other digits, which the conversion to a number does not accept.
	return [regex]::Replace($Text, '(?<![0-9])[0-9]+(?:\.[0-9]+){3,}(?![0-9]|\.[0-9])', [System.Text.RegularExpressions.MatchEvaluator] {
		param($m)
		$parts = $m.Value.Split('.')
		for ($i = 0; $i -le ($parts.Count - 4); $i++) {
			$window = $parts[$i..($i + 3)]
			if (@($window | Where-Object { $_.Length -le 3 -and [int]$_ -le 255 }).Count -eq 4) { return '<ip>' }
		}
		return $m.Value
	}, [System.Text.RegularExpressions.RegexOptions]::None, $Timeout)
}

function Protect-SelfXIPv6Text {
	<#
	.SYNOPSIS
	    Replaces IPv6 addresses by <ip> (the rules of the A4 tests: a time, a drive letter with a doubled colon stay).
	#>
	param([AllowNull()][AllowEmptyString()][string]$Text, [TimeSpan]$Timeout = [regex]::InfiniteMatchTimeout)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	# IPv6: only groups that cannot be a time (a "::", a hex letter or eight groups), only when .NET reads it as an IPv6 address, and
	# never a drive letter with a doubled colon ("C::"). The pattern also takes a colon of the sentence before or after the address
	# ("fe80::1: no ping", " :fe80::1"), up to nine parts for eight groups with such colons. These colons are cut off one by one and
	# kept in the text, so the address is replaced and the punctuation stays; a time with a colon after it ("13:29:56:") stays. An
	# address with a port and without brackets ("2001:db8:0:0:0:0:0:1:443") is read without the last part (a decimal port of up to
	# five digits, so the last part of the pattern takes five characters) and becomes "<ip>:443".
	return [regex]::Replace($Text, '(?<![\w:])(?:[0-9A-Fa-f]{0,4}:){2,9}[0-9A-Fa-f]{0,5}(?![\w:])', [System.Text.RegularExpressions.MatchEvaluator] {
		param($m)
		$v = $m.Value
		if ($v -match '^[A-Za-z]::?$') { return $v }
		$isIPv6 = {
			param([string]$Candidate)
			if (-not ($Candidate.Contains('::') -or $Candidate -match '[A-Fa-f]' -or ($Candidate -split ':').Count -eq 8)) { return $false }
			$address = $null
			return ([System.Net.IPAddress]::TryParse($Candidate, [ref]$address) -and $address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6)
		}
		$leads = @('')
		if ($v.StartsWith(':')) { $leads += ':' }
		foreach ($lead in $leads) {
			$core = $v.Substring($lead.Length)
			$trail = ''
			while ($core.Length -gt 0) {
				if (& $isIPv6 $core) { return $lead + '<ip>' + $trail }
				if (-not $core.EndsWith(':')) { break }
				$core = $core.Substring(0, $core.Length - 1)
				$trail = ':' + $trail
			}
			if ($v.Substring($lead.Length) -match '^(.+):([0-9]{1,5})$' -and (& $isIPv6 $Matches[1])) { return $lead + '<ip>:' + $Matches[2] }
		}
		return $v
	}, [System.Text.RegularExpressions.RegexOptions]::None, $Timeout)
}


function New-SelfXPrivacyContext {
    <#
    .SYNOPSIS
        The names of this device and of the user for ConvertTo-SelfXPrivacyText. One context per report: the numbers Nutzer-1,
        Nutzer-2, ... of the SIDs are kept in it, so a SID has the same number in every file of the report.
    .PARAMETER OwnSid
        SID of the user whose report it is. It becomes Nutzer-1 (also when it does not appear first).
    .PARAMETER AccountNames
        Names of the user account ('mmustermann', 'CONTOSO\mmustermann', display name). A name that equals a name of this device is dropped.
    .PARAMETER ComputerNames
        Names of this device (NetBIOS name and the name in DNS). They stay in the text.
    .PARAMETER ProfileNames
        Folder names below C:\Users that belong to the user (C:\Users\<name> becomes %USERPROFILE%).
    .PARAMETER DomainNames
        NetBIOS domain names (CONTOSO): CONTOSO\name becomes <account>.
    .PARAMETER DnsDomains
        DNS domains of this device (corp.contoso.com): host names below them become <host>.<domain>.
    #>
    param(
        [string]$OwnSid = '',
        [string[]]$AccountNames = @(),
        [string[]]$ComputerNames = @(),
        [string[]]$ProfileNames = @(),
        [string[]]$DomainNames = @(),
        [string[]]$DnsDomains = @()
    )
    $timeout = $Script:SelfXPrivacyTimeout
    $options = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
    $clean = { param($list) @(@($list) | ForEach-Object { "$_".Trim() } | Where-Object { $_.Length -ge 2 } | Sort-Object -Unique) }
    $computers = @(& $clean $ComputerNames)
    # The device wins: a user name that equals the device name is not replaced as a user.
    $accounts = @(& $clean $AccountNames | Where-Object { $computers -notcontains $_ -and ($computers -notcontains ($_.Split('\')[-1])) })
    $profiles = @(& $clean $ProfileNames)
    $domains = @(& $clean $DomainNames | Where-Object { $computers -notcontains $_ })
    $dns = @(& $clean $DnsDomains | Where-Object { $_.Contains('.') -and $_ -match '^[A-Za-z0-9.-]+$' })

    $accountRegexes = New-Object System.Collections.Generic.List[object]
    foreach ($name in @($accounts | Sort-Object { $_.Length } -Descending)) {
        $accountRegexes.Add([regex]::new('(?<![A-Za-z0-9])' + [regex]::Escape($name) + '(?![A-Za-z0-9])', $options, $timeout))
    }
    foreach ($domain in $domains) {
        $accountRegexes.Add([regex]::new('(?<![A-Za-z0-9\\])' + [regex]::Escape($domain) + '\\[A-Za-z0-9._$-]+', $options, $timeout))
    }
    $profileRegexes = New-Object System.Collections.Generic.List[object]
    foreach ($name in @($profiles | Sort-Object { $_.Length } -Descending)) {
        $profileRegexes.Add([regex]::new('(?<![A-Za-z0-9])[A-Za-z]:\\Users\\' + [regex]::Escape($name) + '(?![A-Za-z0-9_.$-])', $options, $timeout))
    }
    $hostRegexes = New-Object System.Collections.Generic.List[object]
    $domainRegexes = New-Object System.Collections.Generic.List[object]
    foreach ($domain in @($dns | Sort-Object { $_.Length } -Descending)) {
        $escaped = [regex]::Escape($domain)
        $hostRegexes.Add([regex]::new('(?<![A-Za-z0-9-])((?:[A-Za-z0-9-]{1,63}\.){1,5})' + $escaped + '(?![A-Za-z0-9-])', $options, $timeout))
        $domainRegexes.Add([regex]::new('(?<![A-Za-z0-9.-])' + $escaped + '(?![A-Za-z0-9-])', $options, $timeout))
    }
    $context = [pscustomobject]@{
        ComputerNames  = $computers
        AccountRegexes = $accountRegexes.ToArray()
        ProfileRegexes = $profileRegexes.ToArray()
        HostRegexes    = $hostRegexes.ToArray()
        DomainRegexes  = $domainRegexes.ToArray()
        SidMap         = @{}
    }
    if ($OwnSid -and (Get-SelfXPrivacySidKind $OwnSid) -eq 'Account') { $context.SidMap[$OwnSid.ToUpperInvariant()] = 'Nutzer-1' }
    return $context
}

function Get-SelfXPrivacySidKind {
    # 'Account' (a person: local, domain or Entra ID account), 'DomainGroup' (domain-relative id below 1000), 'Keep' (well-known group,
    # service, logon session, app container) or 'Other' (any other form).
    param([string]$Sid)
    $value = "$Sid".ToUpperInvariant()
    if ($value -match '^S-1-5-21-\d+-\d+-\d+-(\d+)$') { if ([long]$Matches[1] -ge 1000) { return 'Account' } else { return 'DomainGroup' } }
    if ($value -match '^S-1-12-1-\d+-\d+-\d+-\d+$') { return 'Account' }
    if ($value -match '^S-1-1-0$' -or $value -match '^S-1-5-(?:\d{1,2})$' -or $value -match '^S-1-5-32-\d+$' -or $value -match '^S-1-5-5-\d+-\d+$' -or
        $value -match '^S-1-5-(?:80|82|83|90|96|99)-[0-9-]+$' -or $value -match '^S-1-15-[0-9-]+$' -or $value -match '^S-1-16-\d+$') { return 'Keep' }
    return 'Other'
}

function Invoke-SelfXPrivacyStep {
    # One entry of the pattern list on one line. Throws on a time limit; the caller then removes the line.
    param([Parameter(Mandatory = $true)]$Step, [Parameter(Mandatory = $true)][string]$Line, [Parameter(Mandatory = $true)]$Context)
    $timeout = $Script:SelfXPrivacyTimeout
    $none = [System.Text.RegularExpressions.RegexOptions]::None
    switch ($Step.Kind) {
        'Regex' {
            $options = $none
            if ($Step.Ignore) { $options = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase }
            return [regex]::Replace($Line, $Step.Pattern, $Step.Replacement, $options, $timeout)
        }
        'Function' { return (& $Step.Target $Line $timeout) }
        'Sid' {
            return [regex]::Replace($Line, '(?<![A-Za-z0-9-])S-1-\d+(?:-\d+)+(?![0-9-])', [System.Text.RegularExpressions.MatchEvaluator] {
                param($m)
                $state = $Script:SelfXPrivacyState
                $kind = Get-SelfXPrivacySidKind $m.Value
                if ($kind -eq 'Keep') { return $m.Value }
                if ($kind -eq 'DomainGroup') { return ($m.Value -replace '^(S-1-5-21)-\d+-\d+-\d+-(\d+)$', '$1-<domain>-$2') }
                if ($kind -ne 'Account') { return '<sid>' }
                $key = $m.Value.ToUpperInvariant()
                if (-not $state.SidMap.ContainsKey($key)) { $state.SidMap[$key] = 'Nutzer-{0}' -f ($state.SidMap.Count + 1) }
                return $state.SidMap[$key]
            }, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase, $timeout)
        }
        'Profile' {
            $text = $Line
            foreach ($rx in $Context.ProfileRegexes) { $text = $rx.Replace($text, '%USERPROFILE%') }
            return [regex]::Replace($text, '(?<![A-Za-z0-9])([A-Za-z]:\\Users\\)([^\\\s"''<>|:*?]+)', [System.Text.RegularExpressions.MatchEvaluator] {
                param($m)
                if ($Script:SelfXPrivacyProfileKeep -contains $m.Groups[2].Value.ToLowerInvariant()) { return $m.Value }
                return $m.Groups[1].Value + '<user>'
            }, $none, $timeout)
        }
        'Account' {
            $text = $Line
            foreach ($rx in $Context.AccountRegexes) { $text = $rx.Replace($text, '<account>') }
            return $text
        }
        'DnsHost' {
            $text = $Line
            foreach ($rx in $Context.HostRegexes) {
                $text = $rx.Replace($text, [System.Text.RegularExpressions.MatchEvaluator] {
                    param($m)
                    $labels = $m.Groups[1].Value.TrimEnd('.').Split('.')
                    $first = $labels[0]
                    if ($labels.Count -eq 1 -and ($Script:SelfXPrivacyState.ComputerNames -contains $first)) { return $first + '.<domain>' }
                    return '<host>.<domain>'
                })
            }
            foreach ($rx in $Context.DomainRegexes) { $text = $rx.Replace($text, '<domain>') }
            return $text
        }
        default { throw "Unknown step kind '$($Step.Kind)'." }
    }
}

function ConvertTo-SelfXPrivacyText {
    <#
    .SYNOPSIS
        Cleans one line of a log or report (see the description of this file). Returns the cleaned line. Never throws: a line that cannot
        be cleaned (time limit, error) becomes the fixed text '[line removed by the privacy filter]'.
    #>
    param(
        [AllowNull()][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory = $true)]$Context
    )
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $cut = $false
    $line = $Text
    if ($line.Length -gt $Script:SelfXPrivacyMaxLineLength) { $line = $line.Substring(0, $Script:SelfXPrivacyMaxLineLength); $cut = $true }
    $previous = $Script:SelfXPrivacyState
    $Script:SelfXPrivacyState = $Context
    try {
        $line = [regex]::Replace($line, '[\x00-\x08\x0A-\x1F\x7F-\x9F\u2028\u2029]', '?', [System.Text.RegularExpressions.RegexOptions]::None, $Script:SelfXPrivacyTimeout)
        foreach ($step in $Script:SelfXPrivacyPatterns) { $line = [string](Invoke-SelfXPrivacyStep -Step $step -Line $line -Context $Context) }
    } catch {
        return $Script:SelfXPrivacyLineRemoved
    } finally {
        $Script:SelfXPrivacyState = $previous
    }
    if ($cut) { $line += $Script:SelfXPrivacyLineCut }
    return $line
}

function ConvertTo-SelfXPrivacyLines {
    <#
    .SYNOPSIS
        Splits a text into lines (CR LF, CR, LF, U+0085, U+2028, U+2029) and cleans every line. At most MaxLines lines are cleaned;
        the rest is dropped with one fixed line.
    #>
    param(
        [AllowNull()][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory = $true)]$Context,
        [int]$MaxLines = 100000
    )
    if ([string]::IsNullOrEmpty($Text)) { return [string[]]@() }
    $result = New-Object System.Collections.Generic.List[string]
    $count = 0
    foreach ($line in [regex]::Split($Text, '\r\n|[\r\n\u0085\u2028\u2029]')) {
        if ($count -ge $MaxLines) { $result.Add('[further lines not added]'); break }
        $result.Add((ConvertTo-SelfXPrivacyText -Text $line -Context $Context))
        $count++
    }
    return [string[]]$result.ToArray()
}

