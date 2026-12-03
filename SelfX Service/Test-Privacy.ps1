<#
.SYNOPSIS
    Tests the privacy filter of the report (Sources\SelfXPrivacy.ps1): every pattern with a hit and a near miss, the numbering of the
    SIDs, the device name that stays, run time and malicious input, and that the Copilot text uses the same IP rules.

.DESCRIPTION
    Pure functions only. The test reads nothing from the device and changes nothing. All names, addresses and identifiers in this
    test are invented examples.

.NOTES
    Name    : Test-Privacy.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               New (R2): privacy filter, near misses (version numbers, drive letters, device name = user name), run time
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -cne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXPrivacy.ps1')
. (Join-Path $sources 'CopilotPrompt.ps1')

$ownSid = 'S-1-5-21-1111111111-2222222222-3333333333-1001'
$otherSid = 'S-1-5-21-1111111111-2222222222-3333333333-1002'
$entraSid = 'S-1-12-1-1111111111-2222222222-3333333333-4444444444'
function New-Context {
	New-SelfXPrivacyContext -OwnSid $ownSid -AccountNames @('CONTOSO\mmuster', 'mmuster') -ComputerNames @('PC12345', 'pc12345.corp.contoso.com') `
		-ProfileNames @('mmuster') -DomainNames @('CONTOSO') -DnsDomains @('corp.contoso.com')
}
$context = New-Context
function Clean($text) { ConvertTo-SelfXPrivacyText -Text $text -Context $context }

# --- the list of patterns ---------------------------------------------------------------------------------------
$names = @($Script:SelfXPrivacyPatterns | ForEach-Object { $_.Name })
Assert-Equal (@($names | Sort-Object -Unique).Count) $names.Count 'patterns: every name once'
Assert-Equal (@($Script:SelfXPrivacyPatterns | Where-Object { $_.Kind -notin 'Regex', 'Function', 'Sid', 'Profile', 'Account', 'DnsHost' }).Count) 0 'patterns: only known kinds'
foreach ($entry in @($Script:SelfXPrivacyPatterns | Where-Object { $_.Kind -eq 'Function' })) {
	Assert-Equal ($null -ne (Get-Command $entry.Target -ErrorAction SilentlyContinue)) $true "patterns: the function $($entry.Target) exists"
}
$fileText = [IO.File]::ReadAllText((Join-Path $sources 'SelfXPrivacy.ps1'))
Assert-Equal ($fileText -match 'Add-Type|Invoke-Expression|iex ') $false 'static: no Add-Type, no Invoke-Expression'

# --- secrets -------------------------------------------------------------------------------------------------------
Assert-Equal (Clean 'login password=hunter2; next') 'login password=<secret>; next' 'secret: password='
Assert-Equal (Clean 'the passwords are managed centrally') 'the passwords are managed centrally' 'secret near miss: the word password without a value'
Assert-Equal (Clean 'secret: abc123 end') 'secret: <secret>' 'secret: secret: (an unquoted value runs to the next ; , & or the end)'
Assert-Equal (Clean 'header Bearer abcdefgh12345678 sent') 'header Bearer <secret> sent' 'secret: Bearer token'
Assert-Equal (Clean 'a bearer of news') 'a bearer of news' 'secret near miss: the word bearer'
Assert-Equal (Clean 'Authorization: Bearer abc.def.ghi') 'Authorization: <secret>' 'secret: Authorization header'
Assert-Equal ((Clean 'jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVP end') -like 'jwt <secret>*') $true 'secret: JSON Web Token form'
Assert-Equal (Clean 'text eyJ.x not a token') 'text eyJ.x not a token' 'secret near miss: eyJ without the three parts'
Assert-Equal (Clean 'apikey=ABC123') 'apikey=<secret>' 'secret: apikey='
Assert-Equal (Clean 'set key=abcdef now') 'set key=<secret>' 'secret: key= (the value runs to the next ;)'
Assert-Equal (Clean 'registrykey=1') 'registrykey=<secret>' 'secret: a name that ends in key'
Assert-Equal (Clean 'keyboard=de-DE layout') 'keyboard=de-DE layout' 'secret near miss: keyboard= does not end in key'
Assert-Equal (Clean 'press the key to go on') 'press the key to go on' 'secret near miss: the word key'
Assert-Equal (Clean 'Server=sql01;Database=db1;User Id=sa;Password=pw') 'Server=<conn>;Database=<conn>;User Id=<conn>;Password=<secret>' 'secret: connection string'
Assert-Equal (Clean 'The server is down; Hostname=abc') 'The server is down; Hostname=abc' 'secret near miss: Server without = and Hostname='
$pem = '-----BEGIN PRIVATE KEY----- MIIB -----END PRIVATE KEY-----'
Assert-Equal (Clean "key $pem done") 'key <secret> done' 'secret: PEM block'
$longToken = 'A1' * 25
Assert-Equal (Clean "value $longToken end") 'value <secret> end' 'secret: 40 or more characters with a digit'
Assert-Equal (Clean ('value ' + ('a' * 45) + ' end')) ('value ' + ('a' * 45) + ' end') 'secret near miss: a long word without a digit'

# --- addresses -----------------------------------------------------------------------------------------------------
Assert-Equal (Clean 'mail max.muster@corp.contoso.com failed') 'mail <upn> failed' 'UPN / e-mail'
Assert-Equal (Clean 'a @ b and @{Name=1}') 'a @ b and @{Name=1}' 'UPN near miss: an @ without an address'
Assert-Equal (Clean 'mac 00:1A:2B:3C:4D:5E ok') 'mac <mac> ok' 'MAC address'
Assert-Equal (Clean 'mac 00-1A-2B-3C-4D-5E ok') 'mac <mac> ok' 'MAC address with hyphens'
Assert-Equal (Clean 'five groups 00:1A:2B:3C:4D stay') 'five groups 00:1A:2B:3C:4D stay' 'MAC near miss: five groups'
Assert-Equal (Clean 'Gateway 192.168.1.1 and 10.20.30.40') 'Gateway <ip> and <ip>' 'IPv4'
Assert-Equal (Clean 'signature version 1.463.553.0 is current') 'signature version 1.463.553.0 is current' 'IPv4 near miss: version 1.463.553.0 (A4)'
Assert-Equal (Clean 'Windows 10.0.26100.4652 build') 'Windows 10.0.26100.4652 build' 'IPv4 near miss: Windows version'
Assert-Equal (Clean 'addr fe80::1 and 2001:db8::8a2e:370:7334') 'addr <ip> and <ip>' 'IPv6'
Assert-Equal (Clean 'loopback ::1 and 2001:db8:: and fe80::1ff:fe23:4567:890a') 'loopback <ip> and <ip> and <ip>' 'IPv6: abbreviated forms (A4)'
Assert-Equal (Clean 'C:: 43.6% used') 'C:: 43.6% used' 'IPv6 near miss: a drive with a doubled colon (A4)'
Assert-Equal (Clean 'drive C: has 43% free') 'drive C: has 43% free' 'IPv6 near miss: a drive letter'
Assert-Equal (Clean 'at 13:29:56 it failed') 'at 13:29:56 it failed' 'IPv6 near miss: a time'

# --- SIDs ---------------------------------------------------------------------------------------------------------
Assert-Equal (Clean "own $ownSid, other $otherSid, own again $ownSid, other again $otherSid") 'own Nutzer-1, other Nutzer-2, own again Nutzer-1, other again Nutzer-2' 'SID: the own SID is Nutzer-1, the same SID gets the same number'
$late = New-SelfXPrivacyContext -OwnSid $ownSid
Assert-Equal (ConvertTo-SelfXPrivacyText -Text "first $otherSid then $ownSid" -Context $late) 'first Nutzer-2 then Nutzer-1' 'SID: the own SID is Nutzer-1 although it appears later'
$lines = ConvertTo-SelfXPrivacyLines -Text "a $otherSid`nb $entraSid`nc $otherSid" -Context (New-SelfXPrivacyContext -OwnSid $ownSid)
Assert-Equal ($lines -join '|') 'a Nutzer-2|b Nutzer-3|c Nutzer-2' 'SID: consistent over several lines, Entra ID SID is an account'
Assert-Equal (Clean 'SYSTEM S-1-5-18, admins S-1-5-32-544, everyone S-1-1-0') 'SYSTEM S-1-5-18, admins S-1-5-32-544, everyone S-1-1-0' 'SID near miss: well-known SIDs stay'
Assert-Equal (Clean 'group S-1-5-21-1111111111-2222222222-3333333333-512') 'group S-1-5-21-<domain>-512' 'SID: a domain group keeps only its relative id'
Assert-Equal (Clean 'text S-10-5-21 and S-1 alone') 'text S-10-5-21 and S-1 alone' 'SID near miss: not a SID'

# --- profile folders and names -----------------------------------------------------------------------------------
Assert-Equal (Clean 'file C:\Users\mmuster\AppData\Local\x.log') 'file %USERPROFILE%\AppData\Local\x.log' 'profile: own folder'
Assert-Equal (Clean 'file D:\Users\mmuster\Documents') 'file %USERPROFILE%\Documents' 'profile: another drive'
Assert-Equal (Clean 'file C:\Users\jdoe\Documents') 'file C:\Users\<user>\Documents' 'profile: folder of another person'
Assert-Equal (Clean 'file C:\Users\Public\Desktop') 'file C:\Users\Public\Desktop' 'profile near miss: Public stays'
Assert-Equal (Clean 'file C:\Usersx\a and C:\Users alone') 'file C:\Usersx\a and C:\Users alone' 'profile near miss: not the folder Users'
$spaceContext = New-SelfXPrivacyContext -OwnSid $ownSid -ProfileNames @('Marc Muster')
Assert-Equal (ConvertTo-SelfXPrivacyText -Text 'in C:\Users\Marc Muster\Docs here' -Context $spaceContext) 'in %USERPROFILE%\Docs here' 'profile: a folder name with a space'
Assert-Equal (Clean 'CONTOSO\mmuster logged on, user mmuster') '<account> logged on, user <account>' 'account: DOMAIN\name and name'
Assert-Equal (Clean 'CONTOSO\jdoe logged on') '<account> logged on' 'account: DOMAIN\name of another person'
Assert-Equal (Clean 'mmusterxyz and xmmuster stay') 'mmusterxyz and xmmuster stay' 'account near miss: a name inside a longer word'
Assert-Equal (Clean 'other\mmuster is no domain of the context') 'other\<account> is no domain of the context' 'account: the name alone is replaced (only the domain stays)'

# --- the device name stays -----------------------------------------------------------------------------------------
$same = New-SelfXPrivacyContext -OwnSid $ownSid -AccountNames @('PC12345', 'CONTOSO\PC12345') -ComputerNames @('PC12345') -ProfileNames @('PC12345') -DomainNames @('CONTOSO')
Assert-Equal (ConvertTo-SelfXPrivacyText -Text 'PC12345 started a task for PC12345' -Context $same) 'PC12345 started a task for PC12345' 'device: user name = device name, the device name stays'
Assert-Equal (ConvertTo-SelfXPrivacyText -Text 'C:\Users\PC12345\x on PC12345' -Context $same) '%USERPROFILE%\x on PC12345' 'device: user name = device name, the profile path is replaced, the device stays'
Assert-Equal (Clean 'device PC12345 and pc12345 are the same') 'device PC12345 and pc12345 are the same' 'device: the name of the device stays'

# --- host names of the own DNS domain ----------------------------------------------------------------------------
Assert-Equal (Clean 'to srv01.corp.contoso.com port 443') 'to <host>.<domain> port 443' 'DNS host: a server of the own domain'
Assert-Equal (Clean 'pc12345.corp.contoso.com joined') 'pc12345.<domain> joined' 'DNS host: this device keeps its name'
Assert-Equal (Clean 'domain corp.contoso.com ok') 'domain <domain> ok' 'DNS host: the domain alone'
Assert-Equal (Clean 'a.b.notcorp.contoso.com and www.other.com') 'a.b.notcorp.contoso.com and www.other.com' 'DNS host near miss: another domain'

# --- lines, control characters, limits -----------------------------------------------------------------------------
Assert-Equal (Clean ('a' + [char]27 + '[31mb')) 'a?[31mb' 'control characters become ?'
Assert-Equal (Clean ('a' + [char]9 + 'b')) ('a' + [char]9 + 'b') 'the tab stays'
$cut = Clean ('x' * 5000)
Assert-Equal ($cut.Length) (4000 + $Script:SelfXPrivacyLineCut.Length) 'a line is cut at 4000 characters and says so'
Assert-Equal ((ConvertTo-SelfXPrivacyLines -Text "one`r`ntwo`rthree`nfour" -Context $context) -join '|') 'one|two|three|four' 'lines are split at CR LF, CR and LF'
Assert-Equal ((ConvertTo-SelfXPrivacyLines -Text ('a' + [char]0x2028 + 'b') -Context $context) -join '|') 'a|b' 'lines are split at U+2028'
Assert-Equal (@(ConvertTo-SelfXPrivacyLines -Text '' -Context $context).Count) 0 'an empty text has no lines'
Assert-Equal ((ConvertTo-SelfXPrivacyLines -Text "1`n2`n3" -Context $context -MaxLines 2) -join '|') '1|2|[further lines not added]' 'a limit of lines'
# Fail closed: a step that throws removes the line, the text is never passed on.
function Throw-Test { param($Text, $Timeout) throw 'test' }
$savedPatterns = $Script:SelfXPrivacyPatterns
$Script:SelfXPrivacyPatterns = @([pscustomobject]@{ Name = 'Test'; Kind = 'Function'; Target = 'Throw-Test' })
Assert-Equal (Clean 'password=hunter2') $Script:SelfXPrivacyLineRemoved 'fail closed: a failing step removes the line'
$Script:SelfXPrivacyPatterns = $savedPatterns
Assert-Equal (Clean 'password=hunter2') 'password=<secret>' 'the patterns are back'

# --- run time and malicious input -----------------------------------------------------------------------------------
$watch = [Diagnostics.Stopwatch]::StartNew()
$bad = @(
	('a' * 100000), ('A' * 5000 + '@'), ('1.' * 3000), (':' * 3000), ('a1' * 3000), ('S-1-5-21-' * 600), ('-----BEGIN ' * 400),
	('password=' * 500), ('key=' * 1000), ('a.' * 2500), ('0:' * 2000 + 'g'), ('Bearer ' + ('a' * 4000)), ('corp.contoso.com' * 300),
	('C:\Users\' * 400), ('a@' * 2000), ('00:1A:' * 800), ('Server=' * 600), ('CONTOSO\' * 500), (('1.2.3.' * 1000)), ('eyJabcd.' * 500)
)
foreach ($line in $bad) { $null = Clean $line }
$watch.Stop()
Assert-Equal ($watch.Elapsed.TotalSeconds -lt 20) $true "run time: 20 hostile lines in $([int]$watch.Elapsed.TotalMilliseconds) ms (limit 20 s)"
$big = 'x' * 4000
$watch = [Diagnostics.Stopwatch]::StartNew()
$null = Clean ($big)
$one = $watch.Elapsed.TotalMilliseconds
$watch.Restart()
$null = Clean ($big + $big)
Assert-Equal ($watch.Elapsed.TotalMilliseconds -lt ([Math]::Max(2000, 8 * $one + 200))) $true 'run time: twice the input (cut at 4000) does not take much longer'

# --- the Copilot text uses the same rules -------------------------------------------------------------------------------
$plain = New-SelfXPrivacyContext
foreach ($sample in @('Gateway 192.168.1.1 and 10.20.30.40', 'signature version 1.463.553.0 is current', 'C:: 43.6% used', 'addr fe80::1 and 2001:db8::8a2e:370:7334', 'at 13:29:56 it failed', 'gw (fe80::1) down', 'Windows 10.0.26100.4652')) {
	$viaCopilot = ConvertTo-SelfXCopilotText -Value $sample -MaxLength 300
	$viaFilter = ConvertTo-SelfXPrivacyText -Text $sample -Context $plain
	Assert-Equal $viaFilter $viaCopilot "same IP rules in the report filter and in the Copilot text: $sample"
}
Assert-Equal (Protect-SelfXIPv4Text 'x 10.0.0.1 y') 'x <ip> y' 'shared: Protect-SelfXIPv4Text'
Assert-Equal (Protect-SelfXIPv6Text 'x fe80::1 y') 'x <ip> y' 'shared: Protect-SelfXIPv6Text'
Assert-Equal (Remove-SelfXSecretValues 'token=abc') 'token=<secret>' 'shared: Remove-SelfXSecretValues'
Assert-Equal (Remove-SelfXLongTokens ('x ' + ('A1' * 25))) 'x <secret>' 'shared: Remove-SelfXLongTokens'
$copilotText = [IO.File]::ReadAllText((Join-Path $sources 'CopilotPrompt.ps1'))
Assert-Equal ($copilotText -match "(?m)^\. \(Join-Path \`$PSScriptRoot 'SelfXPrivacy\.ps1'\)") $true 'CopilotPrompt.ps1 loads SelfXPrivacy.ps1'
Assert-Equal ($copilotText -match 'function Protect-SelfXIPv4Text|function Remove-SelfXSecretValues') $false 'CopilotPrompt.ps1 has no second version of the IP and secret rules'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
