<#
.SYNOPSIS
    Tests the ticket model (Sources\TicketMail.ps1): cleaning of fields, free text block, subject, mailto.

.DESCRIPTION
    Pure functions, nothing is read from or changed on the device.

.NOTES
    Name    : Test-Ticket.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Get-SelfXSupportContact: fixed address and no routing on a terminal server
    3.1.0    2026-11-28  fubu2k               Units with Phone and Hours; Get-SelfXHelpContact (help window and device logs e-mail; terminal
                                              server unchanged)
    3.1.0    2026-11-28  fubu2k               Copilot Chat: -CopilotTried adds the fixed field "Copilot Chat: tried"; the description of the dialog is
                                              cleaned like every other description
    3.1.0    2026-11-29  fubu2k               Field "Run ID": written only for 8 characters of the fixed alphabet of the service; a wrong length,
                                              foreign or lower-case characters, line breaks and an empty value leave the field out
    3.1.1    2026-12-01  fubu2k               Assignment model: a rule with Category wins over the same rule without it, whatever the order;
                                              Match on OU compares whole components of the distinguished name (OU=Berlin, OU=Berlin-Nord);
                                              Source Category alone refused; escaped commas; help window with Phone and Hours of the assignment;
                                              the type of a component counts (CN=Berlin does not match OU=Berlin); field "Assignment" instead of
                                              "Support unit" (Id and rule, address of the device, nothing for the default, other shapes add nothing)
    3.1.1    2026-12-02  fubu2k               B24: Get-SelfXResponsibleTarget; help window and ticket name the same address (default, group tag, OU,
                                              category, address in the registry, ticket off, Ticket_Mail empty); without a match the help window
                                              names Ticket_Mail and no second address
    3.1.1    2026-12-02  fubu2k               Follow-up to B24: the device logs e-mail goes to the address of the ticket (ReportMail), Target of the help
                                              contact; a bad address of the device gives the default recipient for help window and ticket alike
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
. (Join-Path $PSScriptRoot 'Sources\TicketMail.ps1')
. (Join-Path $PSScriptRoot 'Sources\SupportReport.ps1')
. (Join-Path $PSScriptRoot 'Sources\TicketSend.ps1')
$time = [datetime]::new(2026, 11, 22, 14, 30, 0, [DateTimeKind]::Utc)

# --- single-line fields -----------------------------------------------------------------------
Assert-Equal (ConvertTo-SelfXTicketField $null) '' 'field: null gives empty text'
Assert-Equal (ConvertTo-SelfXTicketField "a`r`nb`tc") 'a b c' 'field: line breaks and tabs become one space'
Assert-Equal (ConvertTo-SelfXTicketField "x$([char]0)y$([char]27)z") 'x y z' 'field: control characters removed'
Assert-Equal (ConvertTo-SelfXTicketField ('a' * 300) 10) 'aaaaaaaaaa' 'field: length limited'
Assert-Equal (ConvertTo-SelfXTicketField '  two   spaces ') 'two spaces' 'field: spaces collapsed and trimmed'

# --- free text ----------------------------------------------------------------------------------
Assert-Equal (ConvertTo-SelfXTicketFreeText $null) '' 'free text: null gives empty text'
Assert-Equal (ConvertTo-SelfXTicketFreeText "  `r`n ") '' 'free text: only white space gives empty text'
$fence3 = '`' * 3
$plain = ConvertTo-SelfXTicketFreeText "Teams does not start`r`nsince Monday"
$plainExpected = $fence3 + "`nTeams does not start`nsince Monday`n" + $fence3
Assert-Equal $plain $plainExpected 'free text: fenced block with LF line breaks'
$quick = ConvertTo-SelfXTicketFreeText "/assign @boss`n/close"
Assert-Equal ($quick -match '(?m)^/') $false 'free text: no line starts with / (quick actions)'
Assert-Equal ($quick -match '(?m)^ /assign @boss$') $true 'free text: quick action line only gets a leading space'
$fenced = ConvertTo-SelfXTicketFreeText ("a`n" + $fence3 + "`n# Heading`n" + $fence3)
Assert-Equal $fenced.StartsWith('````' + "`n") $true 'free text: fence is longer than the backtick run in the text'
Assert-Equal $fenced.EndsWith("`n" + '````') $true 'free text: closing fence matches the opening fence'
$cut = ConvertTo-SelfXTicketFreeText ('x' * 5000)
Assert-Equal $cut.Length 3008 'free text: limited to 3000 characters plus the two fences'
$bell = [string][char]7
$noBell = ConvertTo-SelfXTicketFreeText ("a" + $bell + "b")
Assert-Equal $noBell.Contains($bell) $false 'free text: control characters removed'

# --- ticket -------------------------------------------------------------------------------------
$ticket = New-SelfXTicket -Tag 'SelfX' -KindText 'Stoerung' -Category 'Kategorie-A' -Unit 'IT1' -DeviceName 'PC-0815' -WindowsBuild '26300' -SelfXVersion '2.8.0' -ActionId 'Q_Outlook' -ActionResult 'Success' -DeviceStatus 'Network: ok' -UserText 'Outlook hangs' -Timestamp $time
Assert-Equal $ticket.Subject '[SelfX][Stoerung] Kategorie-A - PC-0815' 'ticket: subject follows the fixed scheme'
Assert-Equal ($ticket.Body -match '(?m)^Time \(UTC\): 2026-11-22 14:30\r?$') $true 'ticket: time is UTC'
Assert-Equal ($ticket.Body -match '(?m)^Computer: PC-0815\r?$') $true 'ticket: computer name field'
Assert-Equal ($ticket.Body -match '(?m)^Assignment: IT1\r?$') $true 'ticket: assignment field (Id only without a routing source)'
Assert-Equal ($ticket.Body -match '(?m)^Action: Q_Outlook\r?$') $true 'ticket: action field'
Assert-Equal ($ticket.Body -match 'Description of the user:\r\n```\nOutlook hangs\n```$') $true 'ticket: free text comes last in a fenced block'
$minimal = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time
Assert-Equal $minimal.Subject '[SelfX][Incident] PC-1' 'ticket: defaults and no category'
Assert-Equal ($minimal.Body -match 'Description') $false 'ticket: no free text, no description block'
Assert-Equal ($minimal.Body -match 'Assignment') $false 'ticket: empty fields are left out'
$bad = New-SelfXTicket -Tag "X]`r`nBcc: a@b.de" -KindText "Fault`r`nBcc: a@b.de" -Category "Cat`r`nBcc: a@b.de" -DeviceName "PC`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($bad.Subject -match "[\r\n]") $false 'ticket: no line break can get into the subject'
Assert-Equal $bad.Subject.StartsWith('[SelfX][') $true 'ticket: invalid tag falls back to SelfX'
Assert-Equal ($bad.Subject -match 'PC.*Bcc') $false 'ticket: invalid computer name is replaced'
Assert-Equal ($bad.Subject.EndsWith(' unknown')) $true 'ticket: invalid computer name shows unknown'
$field = New-SelfXTicket -DeviceName 'PC-1' -ActionResult "ok`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($field.Body -match '(?m)^Bcc') $false 'ticket: no field can add a line to the body'

# --- run ID of the last System action (answer of the service, protocol 1.3.0) --------------------
$withRun = New-SelfXTicket -DeviceName 'PC-1' -ActionResult 'Failed' -RunId 'K7M2QX4P' -Timestamp $time
Assert-Equal ($withRun.Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'run ID: a valid run ID is a field of its own'
Assert-Equal ($withRun.Body.IndexOf('Action result:') -lt $withRun.Body.IndexOf('Run ID:')) $true 'run ID: the field follows the action result'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -RunId ' K7M2QX4P ' -Timestamp $time).Body -match '(?m)^Run ID: K7M2QX4P\r?$') $true 'run ID: spaces around it are removed'
foreach ($badRun in @('', $null, 'K7M2QX4', 'K7M2QX4PZ', 'k7m2qx4p', 'K7M2QX40', 'K7M2QX4I', 'K7M2-X4P', "K7M2`r`nBcc: a@b.de", "K7M2QX4P`nX", 'K7M2QX4P K7M2QX4P')) {
	$t = New-SelfXTicket -DeviceName 'PC-1' -RunId $badRun -Timestamp $time
	$shown = "$badRun" -replace "`r", '\r' -replace "`n", '\n'
	Assert-Equal ($t.Body -match 'Run ID') $false "run ID: '$shown' is left out"
	Assert-Equal ($t.Body -match '(?m)^Bcc') $false "run ID: '$shown' adds no line"
}

# --- mailto -------------------------------------------------------------------------------------
$link = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject '[SelfX] A b' -Body "Line 1`r`nLine 2"
Assert-Equal $link 'mailto:service-desk@example.com?subject=%5BSelfX%5D%20A%20b&body=Line%201%0D%0ALine%202' 'mailto: address readable, subject and body escaped'
foreach ($badAddress in 'a@b.de,c@d.de', 'a@b.de;c@d.de', 'a@b.de?bcc=x@y.de', 'a b@c.de', 'no-at-sign', '', 'a@b.de&cc=x@y.de', "a@b.de`n") {
	$threw = $false
	try { $null = ConvertTo-SelfXTicketMailto -To $badAddress -Subject 'S' -Body 'B' } catch { $threw = $true }
	Assert-Equal $threw $true "mailto: address '$badAddress' is rejected"
}
$long = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject 'S' -Body ('word ' * 2000)
Assert-Equal ($long.Length -le 1800) $true 'mailto: long body is cut to the link limit'
Assert-Equal $long.EndsWith([uri]::EscapeDataString("`r`n[...]")) $true 'mailto: cut body ends with a marker'


# --- device information block ---------------------------------------------------------------------
$withInfo = New-SelfXTicket -DeviceName 'PC-1' -UserText 'Problem' -DeviceInfoText "[System]`r`nName : PC-1`r`n/close" -Timestamp $time
Assert-Equal ($withInfo.Body -match 'Device information:\r\n```\n\[System\]\nName : PC-1\n /close\n```$') $true 'ticket: device information comes last in a fenced block, quick action neutralised'
Assert-Equal ($withInfo.Body.IndexOf('Description of the user:') -lt $withInfo.Body.IndexOf('Device information:')) $true 'ticket: description comes before the device information'
$noInfo = New-SelfXTicket -DeviceName 'PC-1' -Timestamp $time
# --- ticket after the Copilot Chat dialog (step 27a) -----------------------------------------------
$tried = New-SelfXTicket -DeviceName 'PC-1' -UserText 'Outlook hangs' -CopilotTried -Timestamp $time
Assert-Equal ($tried.Body -match '(?m)^Copilot Chat: tried\r?$') $true 'copilot: the fixed field names that Copilot Chat was tried'
Assert-Equal ((New-SelfXTicket -DeviceName 'PC-1' -UserText 'Outlook hangs' -Timestamp $time).Body -match 'Copilot Chat') $false 'copilot: no field without the switch (the note can be switched off)'
Assert-Equal ($tried.Body.IndexOf('Copilot Chat: tried') -lt $tried.Body.IndexOf('Description of the user:')) $true 'copilot: the field is part of the fixed fields, before the description'
$fromCopilot = New-SelfXTicket -DeviceName 'PC-1' -CopilotTried -UserText "Teams fails`r`n/close`r`nBcc: a@b.de" -Timestamp $time
Assert-Equal ($fromCopilot.Body -match '(?m)^ /close\r?$') $true 'copilot: the description of the dialog is cleaned (quick action neutralised)'
Assert-Equal ($fromCopilot.Subject -match "[\r\n]") $false 'copilot: the subject stays one line'
Assert-Equal ($noInfo.Subject -eq (New-SelfXTicket -DeviceName 'PC-1' -CopilotTried -Timestamp $time).Subject) $true 'copilot: the note does not change the subject'
Assert-Equal ($noInfo.Body -match 'Device information') $false 'ticket: no device information, no block'
$cutLink = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject 'S' -Body $withInfo.Body
Assert-Equal ($cutLink.Length -le 1800) $true 'mailto: link with device information stays within the limit'
Assert-Equal (Test-SelfXTicketAddress 'service-desk@example.com') $true 'address: valid address accepted'
Assert-Equal (Test-SelfXTicketAddress $null) $false 'address: null rejected'

# --- opening the mail (TicketSend.ps1, mail program and Explorer replaced by stubs) ------------
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketTest-' + [guid]::NewGuid().ToString('N'))
$script:outlookCalls = @(); $script:started = @(); $script:outlookFails = $false
function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) if ($script:outlookFails) { throw 'no COM' }; $script:outlookCalls += [pscustomobject]@{ To = $To; Cc = $Cc; Subject = $Subject; Body = $Body; Attachment = $Attachment } }
function Start-Process { param($FilePath, $ArgumentList) $script:started += [pscustomobject]@{ FilePath = $FilePath; Args = "$ArgumentList" } }
try {
	$result = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $withInfo -DeviceInfoText 'Name : PC-1' -DeviceName 'PC-1' -Destination $temp
	Assert-Equal $result.Status 'Outlook' 'send: classic Outlook is used first'
	Assert-Equal $script:outlookCalls.Count 1 'send: one Outlook mail'
	Assert-Equal $script:outlookCalls[0].To 'service-desk@example.com' 'send: recipient from the parameter'
	Assert-Equal $script:outlookCalls[0].Body $withInfo.Body 'send: complete body is used with Outlook (no cut)'
	Assert-Equal (Test-Path -LiteralPath $result.Path -PathType Leaf) $true 'send: device information file exists'
	Assert-Equal ((Split-Path -Leaf $result.Path) -match '^TicketInfo-PC-1-\d{8}-\d{6}\.txt$') $true 'send: fixed file name'
	Assert-Equal ([IO.File]::ReadAllText($result.Path)) 'Name : PC-1' 'send: file contains the device information'
	Assert-Equal $script:started.Count 0 'send: no other program is started when Outlook works'

	$script:outlookFails = $true; $script:started = @()
	$result = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $withInfo -DeviceInfoText 'Name : PC-1' -DeviceName 'PC-1' -Destination $temp
	Assert-Equal $result.Status 'Manual' 'send: without classic Outlook the default mail app is used'
	Assert-Equal $script:started.Count 2 'send: mailto link and Explorer'
	Assert-Equal ($script:started[0].FilePath -like 'mailto:service-desk@example.com?subject=*') $true 'send: mailto link with the configured address'
	Assert-Equal ($script:started[1].FilePath -like '*\explorer.exe') $true 'send: Explorer selects the file'
	Assert-Equal ($script:started[1].Args -like '/select,"*TicketInfo-PC-1-*.txt"') $true 'send: Explorer shows the device information file'
	Assert-Equal @(Get-ChildItem -LiteralPath $temp -Filter 'TicketInfo-*').Count 1 'send: older device information files are removed'

	$script:started = @(); $script:outlookCalls = @()
	foreach ($badTo in 'a@b.de,c@d.de', 'a@b.de?bcc=x@y.de', 'nobody') {
		$result = Send-SelfXTicket -To $badTo -Ticket $withInfo -DeviceInfoText 'x' -Destination $temp
		Assert-Equal $result.Status 'Error' "send: address '$badTo' is rejected"
	}
	Assert-Equal ($script:started.Count + $script:outlookCalls.Count) 0 'send: nothing is opened for a rejected address'
	$result = Send-SelfXTicket -To 'a@example.com' -Ticket $withInfo -DeviceInfoText 'x' -DeviceName "PC`r`n..\x" -Destination $temp
	Assert-Equal ((Split-Path -Leaf $result.Path) -match '^TicketInfo-device-\d{8}-\d{6}\.txt$') $true 'send: invalid device name cannot reach the file name'
} finally {
	Remove-Item function:New-SelfXOutlookMail, function:Start-Process -ErrorAction SilentlyContinue
	if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}


# --- routing: Ticket_Config.xml -------------------------------------------------------------------
$cfgTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketCfg-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $cfgTemp -Force | Out-Null
function Write-TestConfig($Name, $Xml) { $path = Join-Path $cfgTemp $Name; [IO.File]::WriteAllText($path, $Xml); return $path }
try {
	$shipped = Read-SelfXTicketConfig -Path (Join-Path $PSScriptRoot 'Sources\Ticket_Config.xml')
	Assert-Equal @($shipped.Errors).Count 0 'config: the shipped file is valid'
	Assert-Equal @($shipped.Rules).Count 0 'config: the shipped file has no active rules (default recipient)'

	$xml = @"
<Ticket_Config>
  <Units>
    <Unit Id="IT1" Mail="it1@example.com" Cc="" />
    <Unit Id="IT2" Mail="it2@example.com" Cc="service@example.com" />
    <Unit Id="IT3" Mail="it3@example.com" />
    <Unit Id="IT1" Mail="double@example.com" />
    <Unit Id="BAD1" Mail="a@b.de,c@d.de" />
    <Unit Id="BAD2" Mail="ok@example.com" Cc="x y@example.com" />
    <Unit Id="bad id" Mail="ok@example.com" />
  </Units>
  <Rules>
    <Rule Source="GroupTag" Match="de-it1-ber" Unit="IT1" />
    <Rule Source="GroupTag" Regex="^[A-Z]{2}-(?'unit'IT[0-9]+)-[A-Z]{3}`$" />
    <Rule Source="OU" Regex="OU=IT2," Unit="IT2" />
    <Rule Source="Category" Match="Category-A" Unit="IT3" />
    <Rule Source="Floor" Match="x" Unit="IT1" />
    <Rule Source="GroupTag" Unit="IT1" />
    <Rule Source="GroupTag" Match="a" Regex="b" Unit="IT1" />
    <Rule Source="GroupTag" Regex="(" Unit="IT1" />
    <Rule Source="GroupTag" Regex="^x`$" />
    <Rule Source="GroupTag" Match="z" Unit="NOPE" />
    <Rule Source="GroupTag" Match="late" Unit="IT3" />
    <Rule Source="GroupTag" Match="DE-IT1-BER" Category="Category-A" Unit="IT3" />
    <Rule Source="GroupTag" Match="q" Category="a;b" Unit="IT1" />
    <Rule Source="OU" Match="OU=" Unit="IT1" />
  </Rules>
</Ticket_Config>
"@
	$config = Read-SelfXTicketConfig -Path (Write-TestConfig 'a.xml' $xml)
	Assert-Equal @($config.Units.Keys).Count 3 'config: three valid units (duplicate, bad address, bad Cc and bad Id are skipped)'
	Assert-Equal $config.Units['IT1'].Mail 'it1@example.com' 'config: the first entry of a duplicate unit is used'
	Assert-Equal $config.Units['IT2'].Cc 'service@example.com' 'config: Cc is read'
	Assert-Equal @($config.Rules).Count 5 'config: five valid rules (the others are skipped)'
	Assert-Equal @($config.Errors).Count 13 'config: every skipped entry is named in the errors'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 4:*Category attribute*' }).Count) 1 'config: Source Category alone is refused with a hint to the Category attribute'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 13:*Category is not valid*' }).Count) 1 'config: a Category with characters outside the rule is refused'
	Assert-Equal (@($config.Errors | Where-Object { $_ -like 'Rule 14:*Match on OU*' }).Count) 1 'config: an OU component without a value is refused'
	Assert-Equal ($config.Errors -join '|' -match 'a;b') $false 'config: errors do not repeat the invalid category'
	Assert-Equal ($config.Errors -join '|' -match 'a@b.de') $false 'config: errors do not repeat the invalid addresses'

	# --- resolving: first match wins, any number of rules
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER'
	Assert-Equal $r.Unit 'IT1' 'resolve: exact match ignores case'
	Assert-Equal $r.Source 'Rule 1 (GroupTag)' 'resolve: source names the rule'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'FR-IT2-PAR'
	Assert-Equal $r.Unit 'IT2' 'resolve: unit from the named group of the Regex'
	Assert-Equal $r.Mail 'it2@example.com' 'resolve: mail of the unit'
	Assert-Equal $r.Cc 'service@example.com' 'resolve: Cc of the unit'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'FR-IT9-PAR'
	Assert-Equal $null $r 'resolve: group names an unknown unit, no other rule matches: default'
	$r = Resolve-SelfXTicketUnit -Config $config -OU 'OU=IT2,OU=Clients,DC=example,DC=com'
	Assert-Equal $r.Unit 'IT2' 'resolve: OU rule'
	$r = Resolve-SelfXTicketUnit -Config $config -Category 'Category-A'
	Assert-Equal $null $r 'resolve: the category alone is not an assignment'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER' -Category 'Category-A'
	Assert-Equal "$($r.Unit)|$($r.Source)|$($r.WithCategory)" 'IT3|Rule 12 (GroupTag+Category)|True' 'resolve: the rule with category wins over the earlier rule without category'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'DE-IT1-BER' -Category 'Category-B'
	Assert-Equal "$($r.Unit)|$($r.WithCategory)" 'IT1|False' 'resolve: another category falls back to the rule without category'
	$r = Resolve-SelfXTicketUnit -Config $config -GroupTag 'late'
	Assert-Equal $r.Unit 'IT3' 'resolve: a rule behind skipped rules still works'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config) 'resolve: no values, no unit'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config -GroupTag "DE-IT1-BER`r`nBcc: x") 'resolve: a value with control characters is not used'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $config -GroupTag ('A' * 65)) 'resolve: a value longer than 64 characters is not used'

	# --- any number of units and rules
	$many = New-Object System.Text.StringBuilder
	[void]$many.Append('<Ticket_Config><Units>')
	foreach ($i in 1..300) { [void]$many.Append("<Unit Id=`"U$i`" Mail=`"u$i@example.com`" />") }
	[void]$many.Append('</Units><Rules>')
	foreach ($i in 1..300) { [void]$many.Append("<Rule Source=`"GroupTag`" Match=`"TAG-$i`" Unit=`"U$i`" />") }
	[void]$many.Append('</Rules></Ticket_Config>')
	$big = Read-SelfXTicketConfig -Path (Write-TestConfig 'big.xml' $many.ToString())
	Assert-Equal @($big.Errors).Count 0 'config: 300 units and 300 rules are read without errors'
	Assert-Equal (Resolve-SelfXTicketUnit -Config $big -GroupTag 'TAG-299').Mail 'u299@example.com' 'resolve: rule 299 of 300'
	$limited = Read-SelfXTicketConfig -Path (Write-TestConfig 'big2.xml' $many.ToString()) -MaxUnits 10 -MaxRules 10
	Assert-Equal @($limited.Units.Keys).Count 10 'config: the unit limit is applied'
	Assert-Equal @($limited.Rules).Count 10 'config: the rule limit is applied'

	# --- files that cannot be used give an empty configuration
	$missing = Read-SelfXTicketConfig -Path (Join-Path $cfgTemp 'missing.xml')
	Assert-Equal (@($missing.Rules).Count + @($missing.Units.Keys).Count) 0 'config: missing file gives an empty configuration'
	Assert-Equal @($missing.Errors).Count 1 'config: missing file is named in the errors'
	$broken = Read-SelfXTicketConfig -Path (Write-TestConfig 'broken.xml' '<Ticket_Config><Units>')
	Assert-Equal @($broken.Errors).Count 1 'config: invalid XML is named in the errors'
	$dtd = Read-SelfXTicketConfig -Path (Write-TestConfig 'dtd.xml' '<!DOCTYPE x [<!ENTITY e "boom">]><Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units></Ticket_Config>')
	Assert-Equal @($dtd.Units.Keys).Count 0 'config: a DTD is refused'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $broken -GroupTag 'x') 'resolve: empty configuration gives the default'

	# --- a regex that needs too long is stopped
	$slow = Read-SelfXTicketConfig -Path (Write-TestConfig 'slow.xml' '<Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units><Rules><Rule Source="GroupTag" Regex="^(a+)+$" Unit="A"/></Rules></Ticket_Config>')
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$null = Resolve-SelfXTicketUnit -Config $slow -GroupTag (('a' * 40) + '-')
	Assert-Equal ($watch.ElapsedMilliseconds -lt 5000) $true 'resolve: a catastrophic Regex is stopped by the timeout'
} finally {
	Remove-Item -LiteralPath $cfgTemp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- device values (registry replaced by a stub) ----------------------------------------------------
$script:regValues = @{}
function Get-ItemProperty { param($LiteralPath, $ErrorAction) if ($script:regValues.ContainsKey($LiteralPath)) { return [pscustomobject]$script:regValues[$LiteralPath] } }
try {
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = 'DE-IT1-BER'; Category = 'Category-A' }
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'CN=PC-1,OU=IT2,OU=Clients,DC=example,DC=com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal $dev.GroupTag 'DE-IT1-BER' 'device values: group tag'
	Assert-Equal $dev.Category 'Category-A' 'device values: category'
	Assert-Equal $dev.OU 'OU=IT2,OU=Clients,DC=example,DC=com' 'device values: OU without the computer name'
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'CN=PC\,1,OU=Berlin,DC=example,DC=com' }
	Assert-Equal (Get-SelfXTicketDeviceValues).OU 'OU=Berlin,DC=example,DC=com' 'device values: an escaped comma in the computer name stays part of the name'
	$script:regValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine'] = @{ 'Distinguished-Name' = 'no distinguished name' }
	Assert-Equal (Get-SelfXTicketDeviceValues).OU '' 'device values: a text that is no distinguished name gives no OU'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = "x`r`ny"; Category = ('c' * 80) }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal ($dev.GroupTag + $dev.Category) '' 'device values: invalid values become empty'
	$script:regValues = @{}
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal ($dev.GroupTag + $dev.Category + $dev.OU) '' 'device values: no keys, no values'

	$cfg2 = [pscustomobject]@{
		Units = @{ IT1 = [pscustomobject]@{ Id = 'IT1'; Mail = 'it1@example.com'; Cc = 'cc@example.com' } }
		Rules = @([pscustomobject]@{ Index = 1; Source = 'GroupTag'; Match = 'DE-IT1-BER'; Regex = $null; Unit = 'IT1' })
	}
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = 'Category-A'; OU = '' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.GroupTag)|$($t.Category)" 'it1@example.com|cc@example.com|IT1|DE-IT1-BER|Category-A' 'target: unit of the rule, tag and category'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'OTHER'; Category = ''; OU = '' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.Source)" 'default@example.com|||Default' 'target: no match gives the default recipient'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = '' })
	Assert-Equal $t.To 'default@example.com' 'target: no configuration gives the default recipient'

	# --- addresses set per device in the registry
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ GroupTag = 'DE-IT1-BER'; TicketMail = ' func@example.com '; TicketCc = 'cc@example.com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" 'func@example.com|cc@example.com' 'device values: TicketMail and TicketCc are read (trimmed)'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ TicketMail = 'a@b.de,c@d.de'; TicketCc = 'cc@example.com' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" '|' 'device values: an invalid TicketMail is ignored, and the Cc with it'
	$script:regValues['HKLM:\SOFTWARE\SelfX\Support'] = @{ TicketMail = 'func@example.com'; TicketCc = 'a@b.de;c@d.de' }
	$dev = Get-SelfXTicketDeviceValues
	Assert-Equal "$($dev.Mail)|$($dev.Cc)" 'func@example.com|' 'device values: an invalid TicketCc is ignored'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = 'func@example.com'; Cc = 'cc2@example.com' })
	Assert-Equal "$($t.To)|$($t.Cc)|$($t.Source)" 'func@example.com|cc2@example.com|Registry' 'target: the registry address wins over a rule of Ticket_Config.xml'
	$t = Get-SelfXTicketTarget -DefaultMail 'default@example.com' -Config $cfg2 -DeviceValues ([pscustomobject]@{ GroupTag = 'DE-IT1-BER'; Category = ''; OU = ''; Mail = ''; Cc = 'cc2@example.com' })
	Assert-Equal "$($t.To)|$($t.Source)" 'it1@example.com|Rule 1 (GroupTag)' 'target: without a registry address the rules apply'
} finally {
	Remove-Item function:Get-ItemProperty -ErrorAction SilentlyContinue
}

# --- Cc in the mail ---------------------------------------------------------------------------------
$ccLink = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Cc 'cc@example.com' -Subject 'S' -Body 'B'
Assert-Equal $ccLink 'mailto:a@example.com?subject=S&cc=cc@example.com&body=B' 'mailto: Cc is added'
foreach ($badCc in 'a@b.de,c@d.de', 'a@b.de?bcc=x@y.de', 'no-at') {
	$threw = $false
	try { $null = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Cc $badCc -Subject 'S' -Body 'B' } catch { $threw = $true }
	Assert-Equal $threw $true "mailto: Cc '$badCc' is rejected"
}
$withGroup = New-SelfXTicket -DeviceName 'PC-1' -Unit 'IT1' -GroupTag 'DE-IT1-BER' -Category 'Category-A' -Timestamp $time
Assert-Equal ($withGroup.Body -match '(?m)^Group tag: DE-IT1-BER\r?$') $true 'ticket: group tag field'
Assert-Equal ($withGroup.Body -match '(?m)^Assignment: IT1\r?$') $true 'ticket: assignment field'
# The field "Assignment" names the support contact and the rule that matched; only fixed shapes of the routing source are written.
$byRule = New-SelfXTicket -DeviceName 'PC-1' -Unit 'U4' -RoutingSource 'Rule 2 (OU+Category)' -Timestamp $time
Assert-Equal ($byRule.Body -match '(?m)^Assignment: U4, Rule 2 \(OU\+Category\)\r?$') $true 'ticket: assignment names the Id and the rule'
Assert-Equal ($byRule.Body -match 'Support unit') $false 'ticket: no field "Support unit" any more'
$byRegistry = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Registry' -Timestamp $time
Assert-Equal ($byRegistry.Body -match '(?m)^Assignment: address set on this device\r?$') $true 'ticket: an address of the device in the registry is named as such'
$byDefault = New-SelfXTicket -DeviceName 'PC-1' -RoutingSource 'Default' -Timestamp $time
Assert-Equal ($byDefault.Body -match 'Assignment') $false 'ticket: the default recipient gives no assignment field'
$byOdd = New-SelfXTicket -DeviceName 'PC-1' -Unit 'U1' -RoutingSource "Rule 1 (OU)`r`nBcc: x@example.com" -Timestamp $time
Assert-Equal ($byOdd.Body -match '(?m)^Assignment: U1\r?$' -and $byOdd.Body -notmatch 'Bcc') $true 'ticket: a routing source of another shape adds nothing'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit '' -Source 'Rule 3 (GroupTag)') 'Rule 3 (GroupTag)' 'assignment text: a rule without an Id'
Assert-Equal (ConvertTo-SelfXTicketAssignmentText -Unit 'U1' -Source 'rule 3 (grouptag)') 'U1' 'assignment text: the shape of the source is case-sensitive'
$ccTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketCc-' + [guid]::NewGuid().ToString('N'))
$script:outlookCalls = @(); $script:started = @(); $script:outlookFails = $false
function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) if ($script:outlookFails) { throw 'no COM' }; $script:outlookCalls += [pscustomobject]@{ To = $To; Cc = $Cc } }
function Start-Process { param($FilePath, $ArgumentList) $script:started += [pscustomobject]@{ FilePath = $FilePath } }
try {
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'cc@example.com' -Ticket $withGroup -DeviceInfoText 'x' -DeviceName 'PC-1' -Destination $ccTemp
	Assert-Equal $result.Status 'Outlook' 'send: Outlook with Cc'
	Assert-Equal $script:outlookCalls[0].Cc 'cc@example.com' 'send: Cc is passed to Outlook'
	$script:outlookFails = $true
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'cc@example.com' -Ticket $withGroup -DeviceInfoText 'x' -DeviceName 'PC-1' -Destination $ccTemp
	Assert-Equal ($script:started[0].FilePath -like '*&cc=cc@example.com&body=*') $true 'send: Cc is in the mailto link'
	$script:started = @()
	$result = Send-SelfXTicket -To 'it1@example.com' -Cc 'a@b.de,c@d.de' -Ticket $withGroup -DeviceInfoText 'x' -Destination $ccTemp
	Assert-Equal $result.Status 'Error' 'send: invalid Cc is rejected'
	Assert-Equal $script:started.Count 0 'send: nothing is opened for an invalid Cc'
} finally {
	Remove-Item function:New-SelfXOutlookMail, function:Start-Process -ErrorAction SilentlyContinue
	if (Test-Path -LiteralPath $ccTemp) { Remove-Item -LiteralPath $ccTemp -Recurse -Force -ErrorAction SilentlyContinue }
}

# --- support addresses: on a terminal server the fixed address, no routing -----------------------
$c = Get-SelfXSupportContact -Mode 'Client' -SupportMail ' support@example.com ' -TicketMail '' -TerminalServerMail 'ts@example.com'
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'support@example.com|support@example.com|True|Client|True' 'Client: Support_Mail, Ticket_Mail empty = Support_Mail, routing, TerminalServer_Support_Mail ignored'
$c = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail ''
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)" 'support@example.com|desk@example.com|True' 'Client: own ticket recipient'
$c = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail ' ts-support@example.com '
Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'ts-support@example.com|ts-support@example.com|False|TerminalServer|True' 'TerminalServer: the fixed address for support e-mail and ticket, no routing'
foreach ($bad in @('', $null, 'a@example.com;b@example.com', 'Support <ts@example.com>', 'ts@example.com?cc=x@example.com', 'no-address')) {
	$c = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail $bad
	Assert-Equal "$($c.SupportMail)|$($c.TicketMail)|$($c.UseRouting)|$($c.Source)|$($c.Valid)" 'support@example.com|support@example.com|False|TerminalServerFallback|False' "TerminalServer with '$bad': Support_Mail and Ticket_Mail stay, still no routing, logged as not valid"
}
$c = Get-SelfXSupportContact -Mode 'terminalserver' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
Assert-Equal "$($c.Source)|$($c.UseRouting)" 'Client|True' 'The mode is compared exactly (the value comes from Get-SelfXEnvironmentMode)'
# Without routing the ticket goes to the fixed recipient even when the registry names another address for the device.
$noRouting = [pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = ''; Cc = '' }
$t = Get-SelfXTicketTarget -DefaultMail 'ts-support@example.com' -Config $null -DeviceValues $noRouting
Assert-Equal "$($t.To)|$($t.Cc)|$($t.Unit)|$($t.GroupTag)|$($t.Source)" 'ts-support@example.com||||Default' 'TerminalServer: the ticket target is the fixed address without unit and group tag'

# --- units with phone and hours; contact of the help window (step 27) ---------------------------
$helpTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-HelpTest-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $helpTemp | Out-Null
try {
	$helpXml = @'
<Ticket_Config><Units>
<Unit Id="IT1" Mail="it1@example.com" Phone=" +1 555 0101 " Hours="Mon-Fri 08:00-17:00" />
<Unit Id="IT2" Mail="it2@example.com" Cc="cc2@example.com" />
<Unit Id="IT3" Mail="it3@example.com" Phone="call 555; x" Hours="Mon&#9;Fri" />
<Unit Id="IT4" Mail="Support@Example.com" Phone="" Hours="" />
</Units><Rules>
<Rule Source="GroupTag" Match="T1" Unit="IT1" />
<Rule Source="GroupTag" Match="T2" Unit="IT2" />
<Rule Source="GroupTag" Match="T3" Unit="IT3" />
<Rule Source="GroupTag" Match="T4" Unit="IT4" />
</Rules></Ticket_Config>
'@
	$helpFile = Join-Path $helpTemp 'Ticket_Config.xml'
	[IO.File]::WriteAllText($helpFile, $helpXml)
	$helpCfg = Read-SelfXTicketConfig -Path $helpFile
	Assert-Equal "$($helpCfg.Units['IT1'].Phone)|$($helpCfg.Units['IT1'].Hours)" '+1 555 0101|Mon-Fri 08:00-17:00' 'unit: Phone (trimmed) and Hours are read'
	Assert-Equal "$($helpCfg.Units['IT2'].Phone)|$($helpCfg.Units['IT2'].Hours)" '|' 'unit: Phone and Hours are optional'
	Assert-Equal "$($helpCfg.Units.ContainsKey('IT3'))|$($helpCfg.Units['IT3'].Phone)|$($helpCfg.Units['IT3'].Hours)" 'True||' 'unit: an invalid Phone or Hours is left out, the unit stays'
	Assert-Equal @($helpCfg.Errors | Where-Object { $_ -like "Unit 'IT3'*Phone*" -or $_ -like "Unit 'IT3'*Hours*" }).Count 2 'unit: invalid Phone and Hours are named in the log'
	Assert-Equal @($helpCfg.Errors | Where-Object { $_ -like "Unit 'IT4'*" }).Count 0 'unit: empty Phone and Hours are no error'
	Assert-Equal (ConvertTo-SelfXSupportPhone ('1' * 31)) '' 'phone: more than 30 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportPhone '12') '' 'phone: fewer than 3 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportPhone '+49 (30) 123-45/6.7') '+49 (30) 123-45/6.7' 'phone: digits and + ( ) . / - space'
	Assert-Equal (ConvertTo-SelfXSupportHours ('a' * 61)) '' 'hours: more than 60 characters are refused'
	Assert-Equal (ConvertTo-SelfXSupportHours "a`r`nb") '' 'hours: line breaks are refused'
	foreach ($code in 0x202E, 0x202A, 0x2066, 0x2069, 0x200E, 0x200F, 0x061C, 0x2028, 0x2029, 0xFEFF, 0x85) {
		Assert-Equal (ConvertTo-SelfXSupportHours ("Mon-Fri " + [char]$code + "08-17")) '' ("hours: the character U+{0:X4} is refused" -f $code)
	}
	$rtlHours = (-join @(0x0634, 0x0631, 0x0643, 0x0629 | ForEach-Object { [char]$_ })) + ' 08:00-17:00'
	Assert-Equal ((ConvertTo-SelfXSupportHours $rtlHours) -ceq $rtlHours) $true 'hours: right-to-left text without direction characters stays'
	$r = Resolve-SelfXTicketUnit -Config $helpCfg -GroupTag 'T1' -Category '' -OU ''
	Assert-Equal "$($r.Phone)|$($r.Hours)" '+1 555 0101|Mon-Fri 08:00-17:00' 'routing: the unit brings Phone and Hours'

	$client = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail 'ts@example.com'
	$dv = { param($tag, $mail) [pscustomobject]@{ GroupTag = $tag; Category = ''; OU = ''; Mail = $mail; Cc = '' } }
	$format = { param($h) "$($h.Organization)|$($h.Unit)|$($h.Mail)|$($h.Phone)|$($h.Hours)|$($h.SelfXMail)|$($h.ReportMail)" }
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'True|IT1|it1@example.com|+1 555 0101|Mon-Fri 08:00-17:00|support@example.com|it1@example.com' 'help: the unit of the device (same rule as the ticket), Support_Mail only for SelfX itself, logs to the unit'
	Assert-Equal $h.Source 'Rule 1 (GroupTag)' 'help: the source of the routing is kept for the log'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T2' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'True|IT2|it2@example.com|||support@example.com|it2@example.com' 'help: a unit without Phone and Hours shows none (not the global ones)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T4' '') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'True|IT4|Support@Example.com||||Support@Example.com' 'help: the unit has the address of Support_Mail: no second line for SelfX itself'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'True||device@example.com|||support@example.com|device@example.com' 'help: the address of the device in the registry comes first (as for the ticket)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'NONE' '') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'False||desk@example.com|+1 555 0100|global||desk@example.com' 'help: no match = the address the ticket goes to (Ticket_Mail) with the global Phone and Hours, no second address (B24); the logs e-mail goes there too'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '+1 555 0100' -Hours 'global'
	Assert-Equal (& $format $h) 'False||support@example.com|+1 555 0100|global||support@example.com' 'help: with the ticket off no routing at all (as before)'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $null -DeviceValues (& $dv 'T1' '') -Phone '' -Hours ''
	Assert-Equal (& $format $h) 'False||desk@example.com||||desk@example.com' 'help: Ticket_Config.xml not readable = Ticket_Mail, as the ticket (also for the logs e-mail)'
	foreach ($tsMail in 'ts@example.com', '') {
		$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail 'desk@example.com' -TerminalServerMail $tsMail
		$expected = $(if ($tsMail) { $tsMail } else { 'desk@example.com' })
		$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $helpCfg -DeviceValues (& $dv 'T1' 'device@example.com') -Phone '+1 555 0100' -Hours 'global'
		Assert-Equal (& $format $h) "False||$expected|+1 555 0100|global||$expected" "help on a terminal server ('$tsMail'): the address of the ticket (also for the logs e-mail), no unit, no address of the device"
	}
	# On a terminal server the device values are not even read.
	function Get-SelfXTicketDeviceValues { throw 'device values must not be read' }
	$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
	$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $helpCfg -Phone '' -Hours ''
	Assert-Equal $h.Mail 'ts@example.com' 'help on a terminal server: HKLM is not read'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $helpCfg -Phone '' -Hours ''
	Assert-Equal $h.Mail 'support@example.com' 'help with the ticket off: HKLM is not read'
	Remove-Item function:Get-SelfXTicketDeviceValues
	# A device value with a bad address from the registry is never used (Get-SelfXTicketDeviceValues gives '' for it; Get-SelfXResponsibleTarget
	# falls back to the default recipient as well): help window, logs e-mail and ticket name Ticket_Mail.
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $helpCfg -DeviceValues ([pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = 'a@example.com;b@example.com'; Cc = '' }) -Phone '' -Hours ''
	Assert-Equal "$($h.Organization)|$($h.Mail)|$($h.ReportMail)|$($h.Target.To)|$($h.Target.Source)" 'False|desk@example.com|desk@example.com|desk@example.com|Default' 'help: an address that is not one plain address is not used; help, logs e-mail and ticket name the default recipient'

	# --- B24: help window and ticket name the same responsible address ------------------------------------------
	# The ticket dialog and the help window both ask Get-SelfXResponsibleTarget; the help contact must show exactly its address.
	$b24Xml = @'
<Ticket_Config><Units>
<Unit Id="ITG" Mail="group@example.com" />
<Unit Id="ITO" Mail="ou@example.com" />
<Unit Id="ITC" Mail="category@example.com" />
</Units><Rules>
<Rule Source="GroupTag" Match="TAG1" Unit="ITG" />
<Rule Source="OU" Match="OU=Berlin" Unit="ITO" />
<Rule Source="GroupTag" Match="TAG2" Category="CAT1" Unit="ITC" />
</Rules></Ticket_Config>
'@
	$b24File = Join-Path $helpTemp 'b24.xml'
	[IO.File]::WriteAllText($b24File, $b24Xml)
	$b24Cfg = Read-SelfXTicketConfig -Path $b24File
	Assert-Equal @($b24Cfg.Errors).Count 0 'B24: the test configuration is valid'
	$dv2 = { param($tag, $cat, $ou, $mail) [pscustomobject]@{ GroupTag = $tag; Category = $cat; OU = $ou; Mail = $mail; Cc = '' } }
	$b24Cases = @(
		@{ Name = 'default (no match)'; Dv = (& $dv2 '' '' '' ''); Expect = 'desk@example.com' }
		@{ Name = 'group tag'; Dv = (& $dv2 'TAG1' '' '' ''); Expect = 'group@example.com' }
		@{ Name = 'OU'; Dv = (& $dv2 '' '' 'OU=Berlin' ''); Expect = 'ou@example.com' }
		@{ Name = 'category with group tag'; Dv = (& $dv2 'TAG2' 'CAT1' '' ''); Expect = 'category@example.com' }
		@{ Name = 'address of the device in the registry'; Dv = (& $dv2 'TAG1' '' '' 'device@example.com'); Expect = 'device@example.com' }
	)
	foreach ($case in $b24Cases) {
		$ticketTarget = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues $case.Dv
		$helpContact = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues $case.Dv -Phone '' -Hours ''
		Assert-Equal $ticketTarget.To $case.Expect "B24 $($case.Name): the ticket goes to the responsible address"
		Assert-Equal $helpContact.Mail $ticketTarget.To "B24 $($case.Name): the help window names the address of the ticket"
		Assert-Equal "$($helpContact.ReportMail)|$($helpContact.Target.To)" "$($ticketTarget.To)|$($ticketTarget.To)" "B24 $($case.Name): the device logs e-mail and the target of the help contact use the same address"
	}
	$ticketOff = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $false -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' '')
	$helpOff = Get-SelfXHelpContact -Contact $client -TicketAvailable $false -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$($ticketOff.To)|$($helpOff.Mail)|$($helpOff.SelfXMail)" 'support@example.com|support@example.com|' 'B24 ticket off: the help window names Support_Mail, no routing'
	$noTicketMail = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail ''
	$helpNoTm = Get-SelfXHelpContact -Contact $noTicketMail -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$((Get-SelfXResponsibleTarget -Contact $noTicketMail -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '')).To)|$($helpNoTm.Mail)" 'support@example.com|support@example.com' 'B24 Ticket_Mail empty: ticket and help window use Support_Mail'
	$helpDefault = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 '' '' '' '') -Phone '' -Hours ''
	Assert-Equal "$($helpDefault.SelfXMail)|$($helpDefault.Organization)" '|False' 'B24 default: only one address, no second line for Support_Mail'
	Assert-Equal "$($helpOff.ReportMail)|$($helpOff.Target.To)" 'support@example.com|support@example.com' 'B24 ticket off: the device logs e-mail goes to Support_Mail'
	# An address of the device that is not one plain address gives the default recipient; the group tag stays for the ticket text.
	$badTarget = Get-SelfXResponsibleTarget -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' 'a@example.com;b@example.com')
	Assert-Equal "$($badTarget.To)|$($badTarget.Source)|$($badTarget.GroupTag)|$($badTarget.Cc)" 'desk@example.com|Default|TAG1|' 'B24 bad address of the device: default recipient, group tag kept, no Cc'
	$badHelp = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $b24Cfg -DeviceValues (& $dv2 'TAG1' '' '' 'a@example.com;b@example.com') -Phone '' -Hours ''
	Assert-Equal "$($badHelp.Mail)|$($badHelp.ReportMail)" "$($badTarget.To)|$($badTarget.To)" 'B24 bad address of the device: help window and logs e-mail name the address of the ticket'
} finally {
	Remove-Item -LiteralPath $helpTemp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- assignment model: one group tag or one OU, optional category -----------------------------------
# A rule with Category matches only when the source and the category match, and it wins over the same rule without Category
# whatever the order in the file. A Match on OU compares whole components of the distinguished name.
$asgTemp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTicketAsg-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $asgTemp -Force | Out-Null
try {
	$asgFile = Join-Path $asgTemp 'assign.xml'
	[IO.File]::WriteAllText($asgFile, @"
<Ticket_Config>
  <XML_Version>1.2.0</XML_Version>
  <Units>
    <Unit Id="A" Mail="a@example.com" Phone="+49 30 1111" Hours="Mon-Fri 08:00-16:00" />
    <Unit Id="B" Mail="b@example.com" />
  </Units>
  <Rules>
    <Rule Source="GroupTag" Match="X" Unit="B" />
    <Rule Source="GroupTag" Match="X" Category="K" Unit="A" />
    <Rule Source="OU" Match="OU=Berlin" Unit="A" />
    <Rule Source="OU" Regex="OU=Hamburg" Unit="B" />
  </Rules>
</Ticket_Config>
"@)
	$asg = Read-SelfXTicketConfig -Path $asgFile
	Assert-Equal @($asg.Errors).Count 0 'assignment: a file with the Category attribute has no errors'
	# (a) group tag plus category
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X' -Category 'K').Unit)" 'A' 'assignment (a): group tag X with category K gives mailbox A, although the rule without category comes first'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'x' -Category 'k').Unit)" 'A' 'assignment (a): case is ignored for the category'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X').Unit)" 'B' 'assignment (a): group tag X without category gives mailbox B'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -GroupTag 'X' -Category 'Other').Unit)" 'B' 'assignment (a): another category falls back to the rule without category'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -GroupTag 'Y' -Category 'K') 'assignment (a): the category alone matches nothing'
	# (b) OU as whole components
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'A' 'assignment (b): Match OU=Berlin finds the component in the distinguished name'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Berlin-Nord,OU=Standorte,DC=contoso,DC=com') 'assignment (b): Match OU=Berlin does not match OU=Berlin-Nord'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Hamburg-Nord,DC=contoso,DC=com').Unit)" 'B' 'assignment (b): a Regex on OU still searches anywhere in the value (unchanged for experts)'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'ou = berlin , DC=contoso,DC=com').Unit)" 'A' 'assignment (b): case and spaces around = and , are ignored'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Kiosk,OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'A' 'assignment (b): a nested OU below OU=Berlin matches'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'OU=Nord-Berlin,DC=contoso,DC=com') 'assignment (b): OU=Berlin does not match a name that ends with Berlin'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $asg -OU 'CN=Berlin,OU=Standorte,DC=contoso,DC=com') 'assignment (b): OU=Berlin does not match a component of another type (CN=Berlin)'

	# OU components: several RDNs one after the other, escaped commas, invalid values.
	$ouFile = Join-Path $asgTemp 'ou.xml'
	[IO.File]::WriteAllText($ouFile, @"
<Ticket_Config>
  <XML_Version>1.2.0</XML_Version>
  <Units>
    <Unit Id="S" Mail="s@example.com" />
    <Unit Id="M" Mail="m@example.com" />
    <Unit Id="K" Mail="k@example.com" />
  </Units>
  <Rules>
    <Rule Source="OU" Match="OU=Berlin,OU=Standorte" Unit="S" />
    <Rule Source="OU" Match="OU=Smith\, Miller" Unit="M" />
    <Rule Source="OU" Match="OU=Hamburg" Category="Kiosk" Unit="K" />
    <Rule Source="OU" Match="DC=contoso,,DC=com" Unit="S" />
    <Rule Source="OU" Match="Berlin" Unit="S" />
  </Rules>
</Ticket_Config>
"@)
	$ouCfg = Read-SelfXTicketConfig -Path $ouFile
	Assert-Equal "$(@($ouCfg.Rules).Count)|$(@($ouCfg.Errors).Count)" '3|2' 'OU: an empty component and a value without type are refused'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Berlin,OU=Standorte,DC=contoso,DC=com').Unit)" 'S' 'OU: two components one after the other match'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Berlin,OU=Mitte,OU=Standorte,DC=contoso,DC=com') 'OU: two components with another one between do not match'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Smith\, Miller,DC=contoso,DC=com').Unit)" 'M' 'OU: an escaped comma stays part of the name'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Smith,OU=Miller,DC=contoso,DC=com') 'OU: two OUs are not one name with an escaped comma'
	Assert-Equal "$((Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Hamburg,DC=contoso,DC=com' -Category 'kiosk').Source)" 'Rule 3 (OU+Category)' 'OU: OU plus category'
	Assert-Equal $null (Resolve-SelfXTicketUnit -Config $ouCfg -OU 'OU=Hamburg,DC=contoso,DC=com') 'OU: a rule with category needs the category of the device'

	# Help window: Phone and Hours of the assignment (rules of Ticket_Config.xml, no address in the registry).
	$client = Get-SelfXSupportContact -Mode 'Client' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail ''
	$kioskDevice = [pscustomobject]@{ GroupTag = 'X'; Category = 'K'; OU = ''; Mail = ''; Cc = '' }
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $asg -DeviceValues $kioskDevice -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Phone)|$($h.Hours)|$($h.Source)" 'a@example.com|+49 30 1111|Mon-Fri 08:00-16:00|Rule 2 (GroupTag+Category)' 'help: Phone and Hours of the assignment with category'
	$h = Get-SelfXHelpContact -Contact $client -TicketAvailable $true -Routing $asg -DeviceValues ([pscustomobject]@{ GroupTag = 'X'; Category = 'K'; OU = ''; Mail = 'hand@example.com'; Cc = '' }) -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Phone)|$($h.Source)" 'hand@example.com||Registry' 'help: an address set by hand in the registry still wins (without Phone and Hours)'
	$ts = Get-SelfXSupportContact -Mode 'TerminalServer' -SupportMail 'support@example.com' -TicketMail '' -TerminalServerMail 'ts@example.com'
	$h = Get-SelfXHelpContact -Contact $ts -TicketAvailable $true -Routing $asg -DeviceValues $kioskDevice -Phone '' -Hours ''
	Assert-Equal "$($h.Mail)|$($h.Organization)" 'ts@example.com|False' 'help: no routing on a terminal server'

	# Category attribute: allowed only on GroupTag and OU, characters as the device value.
	$catFile = Join-Path $asgTemp 'cat.xml'
	[IO.File]::WriteAllText($catFile, '<Ticket_Config><Units><Unit Id="A" Mail="a@example.com"/></Units><Rules><Rule Source="Category" Match="K" Unit="A"/><Rule Source="Category" Match="K" Category="K" Unit="A"/><Rule Source="GroupTag" Match="X" Category="K&#10;Bcc" Unit="A"/><Rule Source="GroupTag" Match="X" Category="' + ('k' * 65) + '" Unit="A"/></Rules></Ticket_Config>')
	$catCfg = Read-SelfXTicketConfig -Path $catFile
	Assert-Equal "$(@($catCfg.Rules).Count)|$(@($catCfg.Errors).Count)" '0|4' 'category: Source Category (with or without the attribute), a line break and 65 characters are refused'
} finally {
	Remove-Item -LiteralPath $asgTemp -Recurse -Force -ErrorAction SilentlyContinue
}
# --- the file has no side effects ---------------------------------------------------------------
$text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\TicketMail.ps1'))
foreach ($pattern in 'Start-Process', 'Invoke-Expression', '\biex\b', 'Set-ItemProperty', 'New-Item', 'Out-File', 'Set-Content', 'Invoke-WebRequest', 'Invoke-RestMethod', 'Get-ItemProperty') {
	Assert-Equal ($text -match $pattern) $false "TicketMail.ps1 does not use $pattern"
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
