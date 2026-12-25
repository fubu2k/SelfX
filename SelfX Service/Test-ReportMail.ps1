<#
.SYNOPSIS
    Tests what the user gets when the ticket or the device logs e-mail opens without classic Outlook (mailto, B27 and B43).

.DESCRIPTION
    Covers the folder in the profile of the user that holds the ticket file and the copy of the device logs report
    (Resolve-SelfXUserReportFolder: Downloads\<name of the language>, checks and fallback), the cleanup of old files there,
    the Explorer window with the file selected, the mailto link that never cuts a line in the middle and says when it was
    shortened, the file of the ticket (whole text of the ticket), the run ID in the result of "Send logs", and the texts of the
    24 language files and of the catalogue (no promise of an attachment the mail program cannot add, du form).
    Nothing on the device is changed: files are made in a temporary folder only, Start-Process is replaced by a stub, the known
    folder and the owner of a folder are given by the test where it needs another value. Context: build machine / CI (any user).

.NOTES
    Name    : Test-ReportMail.ps1
    Package : SelfX Service
    Context : Build machine / CI (any user)
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-03  fubu2k               Initial version (B27, B43)
    3.1.1    2026-12-03  fubu2k               B-2-R: description shortened by whole lines and at a word boundary in a closed block (R5); former folder
                                              cleaned (R8); no profile path in result and log, no mail without a folder (R9); one address pattern (R11);
                                              Ticket_Info_Text, Ticket_Row_Text and Loses (R6, R10); Report_Folder_Failed_Text
    3.1.1    2026-12-03  fubu2k               B-2-R: passes in an elevated run too (Set-TestOwner, Test-ElevatedRun by the owner SID of a new file;
                                              the folder created by an elevated window gives NotOwner and the fallback, checked)
    3.1.1    2026-12-03  fubu2k               de: Mail_Cut_Text is in the Sie form (checked here instead of the Du check)
    3.1.2    2026-12-06  fubu2k               F21: the test folder stands for the profile (ProfileRoot); a new folder gets a protected DACL of the user,
                                              SYSTEM and the administrators; Downloads outside the profile, a junction between the profile and
                                              Downloads, a rule of another account (also one that only new files inherit), a deny rule, a shared
                                              fallback and a fallback outside the profile
    3.1.3    2026-12-25  fubu2k               Stand-ins for the elevation check of links (Open-SelfXUriUnelevated, Test-SelfXElevatedOverDesktop),
                                              owner of the test reports
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($env:SELFX_TEST_TRACE) { [Console]::Out.WriteLine("ok: $Message") }
	if ($Actual -ne $Expected) { $script:errors.Add("$Message : expected '$Expected', got '$Actual'.") }
}
function Test-Defined([string]$Name) { [bool](Get-Command -Name $Name -CommandType Function -ErrorAction SilentlyContinue) }

$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'TicketMail.ps1')
. (Join-Path $sources 'SupportReport.ps1')
. (Join-Path $sources 'TicketSend.ps1')
. (Join-Path $sources 'SelfXFlow.ps1')
$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
# An elevated administrator (for example a CI runner) creates files owned by the Administrators group (S-1-5-32-544), not by
# the own SID. SelfX accepts only files and folders of the own SID, so the test gives its files that owner (PowerShell 7 and 5.1).
function Set-TestOwner([string]$Path) {
	$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
	if ([IO.Directory]::Exists($Path)) { $item = New-Object IO.DirectoryInfo($Path) } else { $item = New-Object IO.FileInfo($Path) }
	if ($PSVersionTable.PSEdition -eq 'Core') {
		$acl = [IO.FileSystemAclExtensions]::GetAccessControl($item)
		$acl.SetOwner($sid)
		[IO.FileSystemAclExtensions]::SetAccessControl($item, $acl)
	} elseif ($item -is [IO.DirectoryInfo]) {
		$acl = [IO.Directory]::GetAccessControl($Path); $acl.SetOwner($sid); [IO.Directory]::SetAccessControl($Path, $acl)
	} else {
		$acl = [IO.File]::GetAccessControl($Path); $acl.SetOwner($sid); [IO.File]::SetAccessControl($Path, $acl)
	}
}
# Elevated or not is read from the owner of a new file (a SID, never a group name).
function Test-ElevatedRun {
	$probe = Join-Path ([IO.Path]::GetTempPath()) ('SelfXOwnerProbe-' + [guid]::NewGuid().ToString('N'))
	[IO.File]::WriteAllText($probe, 'x')
	try {
		$item = New-Object IO.FileInfo($probe)
		$sections = [Security.AccessControl.AccessControlSections]::Owner
		if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl($item, $sections) } else { $acl = [IO.File]::GetAccessControl($probe, $sections) }
		return ($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
	} finally { [IO.File]::Delete($probe) }
}
$script:elevated = Test-ElevatedRun

# The former folder %LOCALAPPDATA%\SelfX\Reports is cleaned by SelfX (B-2-R); the tests never touch the real one of the test machine.
$legacyTestFolder = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLegacy-' + [guid]::NewGuid().ToString('N'))
$PSDefaultParameterValues['Save-SelfXTicketAttachment:LegacyFolder'] = $legacyTestFolder
$PSDefaultParameterValues['Copy-SelfXReport:LegacyFolder'] = $legacyTestFolder
Write-Output "Run: $(if ($script:elevated) { 'elevated (new files belong to the Administrators group)' } else { 'not elevated' })"
$u = { param($s) [regex]::Unescape($s) }
$time = [datetime]::new(2026, 12, 3, 9, 15, 0, [DateTimeKind]::Utc)

foreach ($name in 'ConvertTo-SelfXMailtoLink', 'Resolve-SelfXUserReportFolder', 'Get-SelfXReportFolderName', 'Remove-SelfXOldReportFiles', 'Show-SelfXFileInFolder', 'Get-SelfXItemOwnerSid') {
	Assert-Equal (Test-Defined $name) $true "function $name exists"
}

# --- mailto: whole lines only, a note when shortened ------------------------------------------------
try {
$infoRows = (1..60 | ForEach-Object { "Row $($_) : value value value value" }) -join "`n"
$ticket = New-SelfXTicket -DeviceName 'PC-1' -UserText "Outlook starts`r`nbut closes again" -DeviceInfoText $infoRows -RunId 'K7M2QX4P' -RunActionName 'Restart Outlook' -Timestamp $time
Assert-Equal ([bool]$ticket.PSObject.Properties['BodyWithoutDevice']) $true 'ticket: has the body without the device block'
Assert-Equal ([bool]$ticket.PSObject.Properties['HeadBody']) $true 'ticket: has the body with the fixed fields only'
$noBlock = "$($ticket.BodyWithoutDevice)"
$head = "$($ticket.HeadBody)"
Assert-Equal ($noBlock.Contains('Device information')) $false 'ticket: body without the device block has no device block'
Assert-Equal ($noBlock.Contains('Outlook starts')) $true 'ticket: body without the device block keeps the text of the user'
Assert-Equal ($ticket.Body.StartsWith($noBlock)) $true 'ticket: body without the device block is the start of the body'
Assert-Equal ($noBlock.StartsWith($head)) $true 'ticket: the fixed fields are the start of the body'
Assert-Equal ($head -match 'Outlook starts|Device information') $false 'ticket: the fixed fields hold no block'
Assert-Equal ($head -match '(?m)^Run ID: K7M2QX4P \(Restart Outlook\)\r?$') $true 'ticket: the fixed fields keep the run ID with the name'

$note = 'The text was too long for your mail program. The whole text is in the file TicketInfo-PC-1.txt. Please attach it.'
$cutLink = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $ticket.Subject -Body $ticket.Body -ShorterBodies @($noBlock, $head) -CutNote $note
$cutBody = [uri]::UnescapeDataString(($cutLink -split '&body=', 2)[1])
Assert-Equal ($cutLink.Length -le 1800) $true 'mailto: the shortened link stays within the limit'
Assert-Equal $cutBody.Contains('[...]') $false 'mailto: no bare [...] marker'
Assert-Equal $cutBody.EndsWith($note) $true 'mailto: a shortened body ends with the note'
Assert-Equal $cutBody.Contains('Row 1 :') $false 'mailto: the device block is left out as a whole'
Assert-Equal $cutBody.Contains('    but closes again') $true 'mailto: the text of the user stays complete'
$bar = [string][char]0x2500
$delims = @([regex]::Matches($cutBody, "(?m)^$bar{10} [0-9A-F]{8} $bar{10}\r?$")).Count
Assert-Equal ($delims % 2) 0 'mailto: every block in the shortened body is closed (delimiter lines in pairs)'

$fullLink = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject 'S' -Body "Line 1`r`nLine 2" -ShorterBodies @('Line 1') -CutNote $note
Assert-Equal $fullLink 'mailto:service-desk@example.com?subject=S&body=Line%201%0D%0ALine%202' 'mailto: a body that fits is not changed and gets no note'

# A long text of the user (B-2-R, R5): the fixed fields stay, the description is shortened by whole lines, then the note.
$longUser = New-SelfXTicket -DeviceName 'PC-1' -UserText ((1..40 | ForEach-Object { "Zeile $($_): " + (& $u 'Gr\u00fc\u00dfe ') * 6 }) -join "`n") -Timestamp $time
$userLink = ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject $longUser.Subject -Body $longUser.Body -Ticket $longUser -CutNote $note
$userBody = [uri]::UnescapeDataString(($userLink -split '&body=', 2)[1])
Assert-Equal ($userLink.Length -le 1800) $true 'mailto: a long text of the user stays within the limit'
Assert-Equal ($userBody.StartsWith($longUser.HeadBody)) $true 'mailto: the fixed fields stay when the text of the user is too long'
Assert-Equal $userBody.Contains('    Zeile 1: ') $true 'mailto: the start of a long text of the user stays (B-2-R)'
Assert-Equal $userBody.EndsWith($note) $true 'mailto: the note says that the text was shortened'
Assert-Equal (@([regex]::Matches($userBody, "(?m)^$bar{10} ")).Count % 2) 0 'mailto: no block is left open'

# Without shorter bodies (device logs e-mail): whole lines from the end, then the note.
$lines = (1..200 | ForEach-Object { "Line $($_) with some text" }) -join "`r`n"
$plainLink = ConvertTo-SelfXMailtoLink -To '' -Subject 'S' -Body $lines -CutNote $note
$plainBody = [uri]::UnescapeDataString(($plainLink -split '&body=', 2)[1])
Assert-Equal ($plainLink.Length -le 1800) $true 'mailto (plain): within the limit'
Assert-Equal ($plainLink.StartsWith('mailto:?subject=S&body=')) $true 'mailto (plain): without a recipient the user adds one'
$kept = @($plainBody -split "`r`n" | Where-Object { $_ -like 'Line *' })
Assert-Equal ($kept.Count -gt 0) $true 'mailto (plain): the start of the text stays'
Assert-Equal @($kept | Where-Object { $_ -notmatch '^Line \d+ with some text$' }).Count 0 'mailto (plain): no line is cut in the middle'
Assert-Equal $plainBody.EndsWith($note) $true 'mailto (plain): the note ends the body'
$defaultNote = ConvertTo-SelfXMailtoLink -To '' -Subject 'S' -Body $lines
Assert-Equal ([uri]::UnescapeDataString(($defaultNote -split '&body=', 2)[1]) -match 'shortened') $true 'mailto (plain): an English note when none is given'
$umlaut = ConvertTo-SelfXMailtoLink -To '' -Subject 'S' -Body ((1..300 | ForEach-Object { & $u 'Gr\u00fc\u00dfe \u2500' }) -join "`r`n") -CutNote $note
Assert-Equal ($umlaut.Length -le 1800) $true 'mailto (plain): encoded characters count with their encoded length'
foreach ($bad in 'a@b.de,c@d.de', 'a@b.de?bcc=x@y.de', "a@b.de`n", 'nobody') {
	$threw = $false
	try { $null = ConvertTo-SelfXMailtoLink -To $bad -Subject 'S' -Body 'B' } catch { $threw = $true }
	Assert-Equal $threw $true "mailto (plain): address '$bad' is rejected"
}
$evilNote = ConvertTo-SelfXMailtoLink -To 'a@example.com' -Subject 'S' -Body $lines -CutNote 'x&bcc=evil@example.com'
Assert-Equal ($evilNote -match '&bcc=') $false 'mailto (plain): the note is encoded like the body'
} catch { $script:errors.Add("mailto section stopped: $($_.Exception.Message)") }

# --- B-2-R (R5): the description is shortened by whole lines, never left out at once; the fixed fields never -----------------
try {
	$lineOf = { param($n) "Zeile $($n): " + (& $u 'Gr\u00fc\u00dfe \u2013 \u00fc \u00e4 \u00f6') + ' with some words' }
	$t40 = New-SelfXTicket -DeviceName 'PC-1' -UserText ((1..40 | ForEach-Object { & $lineOf $_ }) -join "`n") -DeviceInfoText $infoRows -RunId 'K7M2QX4P' -RunActionName 'Restart Outlook' -Timestamp $time
	$l40 = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $t40.Subject -Body $t40.Body -Ticket $t40 -CutNote $note
	$b40 = [uri]::UnescapeDataString(($l40 -split '&body=', 2)[1])
	Assert-Equal ($l40.Length -le 1800) $true 'R5: 40 lines of description, the link stays within the limit (umlauts count encoded)'
	Assert-Equal $b40.StartsWith($t40.HeadBody) $true 'R5: the fixed fields stay whole'
	Assert-Equal $b40.Contains('    ' + (& $lineOf 1)) $true 'R5: the start of the description is in the e-mail'
	Assert-Equal $b40.Contains((& $lineOf 40)) $false 'R5: the description was shortened (its last line is not there)'
	$keptLines = @([regex]::Matches($b40, '(?m)^    Zeile \d+: .*?\r?$') | ForEach-Object { $_.Value.TrimEnd("`r") })
	Assert-Equal ($keptLines.Count -ge 1) $true 'R5: at least one line of the description is kept'
	Assert-Equal @($keptLines | Where-Object { $_ -notmatch '^    Zeile \d+: .* with some words$' }).Count 0 'R5: every kept line is whole (the last one too)'
	$tokens = @([regex]::Matches($b40, "(?m)^$bar{10} ([0-9A-F]{8}) $bar{10}\r?$") | ForEach-Object { $_.Groups[1].Value })
	Assert-Equal "$($tokens.Count)|$(@($tokens | Select-Object -Unique).Count)" '2|1' 'R5: the description stays one closed block (two delimiter lines with the same token)'
	Assert-Equal $b40.EndsWith($note) $true 'R5: the note ends the shortened text'
	Assert-Equal $b40.Contains('Row 1 :') $false 'R5: the device block is left out as a whole'

	# One line of 2500 characters: the start is there, it ends at a word boundary.
	$words = 1..400 | ForEach-Object { "wort$($_)" }
	$para = ''
	foreach ($w in $words) { if (($para.Length + $w.Length + 1) -gt 2500) { break }; $para = ($para + ' ' + $w).Trim() }
	$tp = New-SelfXTicket -DeviceName 'PC-1' -UserText $para -DeviceInfoText $infoRows -Timestamp $time
	$lp = ConvertTo-SelfXTicketMailto -To 'service-desk@example.com' -Subject $tp.Subject -Body $tp.Body -Ticket $tp -CutNote $note
	$bp = [uri]::UnescapeDataString(($lp -split '&body=', 2)[1])
	$kept = [regex]::Match($bp, '(?m)^    (wort1 .*?)\r?$').Groups[1].Value
	Assert-Equal ($lp.Length -le 1800) $true 'R5: a line of 2500 characters, the link stays within the limit'
	Assert-Equal $kept.StartsWith('wort1 wort2 ') $true 'R5: the start of the long line is in the e-mail'
	$keptWords = @($kept -split ' ')
	Assert-Equal @(for ($i = 0; $i -lt $keptWords.Count; $i++) { if ($keptWords[$i] -cne "wort$($i + 1)") { $i } }).Count 0 'R5: the long line ends at a word boundary (no word is cut)'
	Assert-Equal ($keptWords.Count -lt $words.Count) $true 'R5: the long line was shortened'
	Assert-Equal (@([regex]::Matches($bp, "(?m)^$bar{10} ([0-9A-F]{8}) $bar{10}\r?$")).Count) 2 'R5: the block of the long line is closed'
	Assert-Equal $bp.EndsWith($note) $true 'R5: the note ends the text of the long line'

	# A forged delimiter line in the description: the block still holds.
	$forged = "$bar$bar$bar$bar$bar$bar$bar$bar$bar$bar AAAAAAAA $bar$bar$bar$bar$bar$bar$bar$bar$bar$bar"
	$tf = New-SelfXTicket -DeviceName 'PC-1' -UserText ("Teams fails`n$forged`nComputer: EVIL`n" + ((1..40 | ForEach-Object { & $lineOf $_ }) -join "`n")) -DeviceInfoText $infoRows -Timestamp $time
	$bf = [uri]::UnescapeDataString(((ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject $tf.Subject -Body $tf.Body -Ticket $tf -CutNote $note) -split '&body=', 2)[1])
	$fTokens = @([regex]::Matches($bf, "(?m)^$bar{10} ([0-9A-F]{8}) $bar{10}\r?$") | ForEach-Object { $_.Groups[1].Value })
	Assert-Equal "$($fTokens.Count)|$(@($fTokens | Select-Object -Unique).Count)|$($fTokens -contains 'AAAAAAAA')" '2|1|False' 'R5: a forged delimiter line in the description does not end the block'
	Assert-Equal ($bf -match '(?m)^Computer: EVIL') $false 'R5: a forged field stays indented in the block'

	# Long fixed fields (run ID with a name of 60 characters with umlauts, group tag, category): they stay whole.
	$longName = (& $u '\u00c4nderung der Netzwerkverbindung \u00fcber den Dienst (gr\u00fc\u00dfe) ') + ('x' * 10)
	$th = New-SelfXTicket -DeviceName 'PC-1' -RunId 'K7M2QX4P' -RunActionName $longName -GroupTag ('G' * 64) -Category ('C' * 40) -WindowsBuild '26200' -SelfXVersion '3.1.1' -UserText ((1..40 | ForEach-Object { & $lineOf $_ }) -join "`n") -DeviceInfoText $infoRows -Timestamp $time
	$bh = [uri]::UnescapeDataString(((ConvertTo-SelfXTicketMailto -To 'a@example.com' -Subject $th.Subject -Body $th.Body -Ticket $th -CutNote $note) -split '&body=', 2)[1])
	Assert-Equal $bh.StartsWith($th.HeadBody) $true 'R5: long fixed fields with run ID and name stay whole'
	Assert-Equal $bh.EndsWith($note) $true 'R5: long fixed fields, the note ends the text'

	# R5 c): without shorter texts, the whole text with the note is tried before lines are taken away.
	$trailing = ConvertTo-SelfXMailtoLink -To '' -Subject 'S' -Body ('Line A' + (' ' * 700)) -CutNote 'NOTE'
	Assert-Equal ([uri]::UnescapeDataString(($trailing -split '&body=', 2)[1])) "Line A`r`n`r`nNOTE" 'R5 c): the text with the note is tried first (no line is taken away when it fits)'
} catch { $script:errors.Add("R5 section stopped: $($_.Exception.Message)") }

# --- folder in the profile of the user --------------------------------------------------------------
$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXReportMail-' + [guid]::NewGuid().ToString('N'))
$script:started = @()
function Start-Process { param($FilePath, $ArgumentList) $script:started += [pscustomobject]@{ FilePath = "$FilePath"; Args = "$ArgumentList" } }
function New-SelfXOutlookMail { param($To, $Subject, $Body, $Attachment, $Cc) throw 'no COM' }
function Get-SelfXOutlookPath { $null }
# The tests can run elevated: links are opened with the mock of Start-Process, as in a window without administrator rights.
function Open-SelfXUriUnelevated { return $false }
function Test-SelfXElevatedOverDesktop { return $false }
$PSDefaultParameterValues['Send-SelfXSupportReport:TrustedOwnerSids'] = @('S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
try {
	$downloads = Join-Path $root 'Downloads'
	$fallback = Join-Path $root 'LocalAppData\SelfX\Reports'
	[void][IO.Directory]::CreateDirectory($downloads)
	# F21: the test folder stands for the profile of the user (the temporary folder can be a short 8.3 path on a CI runner).
	$PSDefaultParameterValues['Resolve-SelfXUserReportFolder:ProfileRoot'] = $root

	Assert-Equal (Get-SelfXReportFolderName (& $u 'SelfX-Berichte')) 'SelfX-Berichte' 'folder name: a plain name stays'
	foreach ($badName in '', ' ', '..', '.', 'a\b', 'a/b', 'a:b', 'a*b', 'a?b', 'a"b', 'a<b', 'a>b', 'a|b', "a`nb", 'name.', 'name ', ('n' * 65), 'CON', 'nul') {
		Assert-Equal (Get-SelfXReportFolderName $badName) 'SelfX Reports' "folder name: '$badName' gives the English default"
	}

	$folder = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
	if ($script:elevated) {
		# The documented behaviour of an elevated window: the folder it creates belongs to the Administrators group, so SelfX takes the
		# fallback. Then the test gives the folder the own SID and goes on with it.
		Assert-Equal "$($folder.Fallback)|$($folder.Reason)|$($folder.Path)" "True|NotOwner|$fallback" 'folder (elevated run): a new folder of the Administrators group gives the fallback'
		Set-TestOwner (Join-Path $downloads 'SelfX-Berichte')
		$folder = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
	}
	Assert-Equal $folder.Path (Join-Path $downloads 'SelfX-Berichte') 'folder: Downloads\<name>'
	Assert-Equal $folder.Fallback $false 'folder: no fallback for a plain local folder'
	Assert-Equal $folder.Display ('Downloads ' + [char]0x203A + ' SelfX-Berichte') 'folder: shown as Downloads > name, without the profile path'
	Assert-Equal (Test-Path -LiteralPath $folder.Path -PathType Container) $true 'folder: created'
	Assert-Equal (Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()).Path $folder.Path 'folder: an existing own folder is used again'

	foreach ($case in @(
		@('\\server\share\Downloads', 'NotLocal', 'a UNC path'),
		@('\\?\C:\Downloads', 'NotLocal', 'a device path'),
		@('Downloads', 'NotLocal', 'a relative path'),
		@('', 'KnownFolderMissing', 'no known folder'),
		@((Join-Path $root 'NoSuchFolder'), 'KnownFolderMissing', 'a missing known folder'))) {
		$r = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $case[0] -Fallback $fallback -Sid $me -CloudRoots @()
		Assert-Equal "$($r.Fallback)|$($r.Reason)|$($r.Path)" "True|$($case[1])|$fallback" "folder: $($case[2]) gives the fallback"
	}
	$cloud = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @($root)
	Assert-Equal "$($cloud.Fallback)|$($cloud.Reason)" 'True|CloudFolder' 'folder: Downloads inside a OneDrive folder gives the fallback'

	# A junction in place of the folder (it could point at the files of another user): never used, nothing written through it.
	$foreign = Join-Path $root 'Foreign'; [void][IO.Directory]::CreateDirectory($foreign)
	[IO.File]::WriteAllText((Join-Path $foreign 'TicketInfo-PC-1-20260101-000000.txt'), 'foreign')
	(Get-Item -LiteralPath (Join-Path $foreign 'TicketInfo-PC-1-20260101-000000.txt')).LastWriteTime = (Get-Date).AddDays(-40)
	New-Item -ItemType Junction -Path (Join-Path $downloads 'Linked') -Value $foreign | Out-Null
	$linked = Resolve-SelfXUserReportFolder -Name 'Linked' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
	Assert-Equal "$($linked.Fallback)|$($linked.Reason)" 'True|ReparsePoint' 'folder: a junction as folder gives the fallback'
	$junctionDownloads = Join-Path $root 'DownloadsLink'
	New-Item -ItemType Junction -Path $junctionDownloads -Value $downloads | Out-Null
	$viaLink = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $junctionDownloads -Fallback $fallback -Sid $me -CloudRoots @()
	Assert-Equal "$($viaLink.Fallback)|$($viaLink.Reason)" 'True|ReparsePoint' 'folder: a known folder that is a junction gives the fallback'
	Assert-Equal (Remove-SelfXOldReportFiles -Folder (Join-Path $downloads 'Linked') -Sid $me -Days 14) 0 'cleanup: nothing is deleted through a junction'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $foreign 'TicketInfo-PC-1-20260101-000000.txt')) $true 'cleanup: the file behind the junction stays'

	# A folder of another owner (for example made in advance by another account): not used.
	$other = Join-Path $downloads 'Other'; [void][IO.Directory]::CreateDirectory($other)
	$script:realOwner = (Get-Command -Name Get-SelfXItemOwnerSid -CommandType Function -ErrorAction SilentlyContinue).ScriptBlock
	function Get-SelfXItemOwnerSid { param([string]$Path) if ($Path -like '*\Other') { 'S-1-5-21-9-9-9-1001' } elseif ($script:realOwner) { & $script:realOwner -Path $Path } }
	$foreignOwner = Resolve-SelfXUserReportFolder -Name 'Other' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
	Assert-Equal "$($foreignOwner.Fallback)|$($foreignOwner.Reason)" 'True|NotOwner' 'folder: a folder of another owner gives the fallback'
	# Back to the real owner check; the stubs for Outlook stay.
	if ($script:realOwner) { Set-Item -Path function:Get-SelfXItemOwnerSid -Value $script:realOwner } else { Remove-Item function:Get-SelfXItemOwnerSid }

	# --- F21: only a private folder inside the profile ---------------------------------------------
	$f21Sections = [Security.AccessControl.AccessControlSections]::Access
	$f21Acl = { param($Path) if ($PSVersionTable.PSEdition -eq 'Core') { [IO.FileSystemAclExtensions]::GetAccessControl((New-Object IO.DirectoryInfo $Path), $f21Sections) } else { [IO.Directory]::GetAccessControl($Path, $f21Sections) } }
	$acl = & $f21Acl $folder.Path
	$ruleSids = @($acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)
	Assert-Equal $acl.AreAccessRulesProtected $true 'F21: a new folder of the user does not inherit the rights from above'
	Assert-Equal ($ruleSids -join ',') ((@($me, 'S-1-5-18', 'S-1-5-32-544') | Sort-Object -Unique) -join ',') 'F21: a new folder of the user has rules of the user, SYSTEM and the administrators only'
	$f21Fallback = & $f21Acl $fallback
	Assert-Equal $f21Fallback.AreAccessRulesProtected $true 'F21: the fallback is created with a protected DACL'

	# Downloads (and the fallback) outside the profile: neither is used.
	$outside = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @() -ProfileRoot (Join-Path $root 'OtherProfile')
	Assert-Equal "$($outside.Fallback)|$($outside.Reason)|$($outside.Path)" 'True|OutsideProfile|' 'F21: Downloads and the fallback outside the profile are not used'
	$noProfile = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @() -ProfileRoot ''
	Assert-Equal "$($noProfile.Fallback)|$($noProfile.Reason)|$($noProfile.Path)" 'True|OutsideProfile|' 'F21: without a profile folder nothing is used'
	# A junction between the profile and Downloads (the folder it points at could be renamed by another account).
	$hopTarget = Join-Path $root 'HopTarget'; [void][IO.Directory]::CreateDirectory((Join-Path $hopTarget 'Downloads'))
	New-Item -ItemType Junction -Path (Join-Path $root 'Hop') -Value $hopTarget | Out-Null
	$hop = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder (Join-Path $root 'Hop\Downloads') -Fallback $fallback -Sid $me -CloudRoots @()
	Assert-Equal "$($hop.Fallback)|$($hop.Reason)|$($hop.Path)" "True|ReparsePoint|$fallback" 'F21: a junction between the profile and Downloads gives the fallback'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $hopTarget 'Downloads\SelfX-Berichte')) $false 'F21: nothing is created behind the junction'

	# A folder of the user with a rule of another account: not used (also a rule that only new files inherit); a deny rule does not count.
	foreach ($case in @(
		@('Shared', '*S-1-5-11:(R)', 'True|SharedFolder', 'a read rule of Authenticated Users'),
		@('SharedNew', '*S-1-5-11:(OI)(IO)(M)', 'True|SharedFolder', 'a rule of Authenticated Users that only new files inherit'),
		@('SharedUsers', '*S-1-5-32-545:(W)', 'True|SharedFolder', 'a write rule of the Users group'),
		@('SharedGroup', '*S-1-3-1:(OI)(CI)(IO)(R)', 'True|SharedFolder', 'a rule of CREATOR GROUP'))) {
		$path = Join-Path $downloads $case[0]; [void][IO.Directory]::CreateDirectory($path)
		if ($script:elevated) { Set-TestOwner $path }
		$null = & icacls.exe $path /grant $case[1]
		$r = Resolve-SelfXUserReportFolder -Name $case[0] -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
		Assert-Equal "$($r.Fallback)|$($r.Reason)|$($r.Path)" "$($case[2])|$fallback" "F21: $($case[3]) gives the fallback"
	}
	$denied = Join-Path $downloads 'Denied'; [void][IO.Directory]::CreateDirectory($denied)
	if ($script:elevated) { Set-TestOwner $denied }
	$null = & icacls.exe $denied /deny '*S-1-5-11:(R)'
	$r = Resolve-SelfXUserReportFolder -Name 'Denied' -KnownFolder $downloads -Fallback $fallback -Sid $me -CloudRoots @()
	Assert-Equal "$($r.Fallback)|$($r.Path)" "False|$denied" 'F21: a deny rule of another account does not refuse the folder'
	Assert-Equal (Test-SelfXFolderPrivate -Path (Join-Path $root 'NoSuchFolder') -Sid $me) 'SharedFolder' 'F21: rules that cannot be read count as shared (fail closed)'

	# A fallback with a rule of another account is not used either: no folder at all.
	$sharedFallback = Join-Path $root 'SharedLocal\SelfX\Reports'; [void][IO.Directory]::CreateDirectory($sharedFallback)
	$null = & icacls.exe $sharedFallback /grant '*S-1-5-11:(R)'
	$r = Resolve-SelfXUserReportFolder -Name 'SelfX-Berichte' -KnownFolder '' -Fallback $sharedFallback -Sid $me -CloudRoots @()
	Assert-Equal "$($r.Fallback)|$($r.Reason)|$($r.Path)" 'True|KnownFolderMissing|' 'F21: a shared fallback is not used'

	# --- cleanup: only own SelfX files older than the limit ---------------------------------------
	$keep = Join-Path $folder.Path 'notes.txt'; [IO.File]::WriteAllText($keep, 'user file')
	(Get-Item -LiteralPath $keep).LastWriteTime = (Get-Date).AddDays(-40)
	$old = Join-Path $folder.Path 'TicketInfo-PC-1-20261001-101010.txt'; [IO.File]::WriteAllText($old, 'old')
	(Get-Item -LiteralPath $old).LastWriteTime = (Get-Date).AddDays(-20)
	$oldLogs = Join-Path $folder.Path 'DeviceLogs-PC-1-20261001-101010.zip'; [IO.File]::WriteAllText($oldLogs, 'old')
	(Get-Item -LiteralPath $oldLogs).LastWriteTime = (Get-Date).AddDays(-20)
	$young = Join-Path $folder.Path 'TicketInfo-PC-1-20261201-101010.txt'; [IO.File]::WriteAllText($young, 'young')
	(Get-Item -LiteralPath $young).LastWriteTime = (Get-Date).AddDays(-3)
	$sub = Join-Path $folder.Path 'TicketInfo-PC-1-20261001-111111.txt'; [void][IO.Directory]::CreateDirectory($sub)
	(Get-Item -LiteralPath $sub).LastWriteTime = (Get-Date).AddDays(-20)
	foreach ($ownFile in $keep, $old, $oldLogs, $young) { Set-TestOwner $ownFile }
	Assert-Equal (Remove-SelfXOldReportFiles -Folder $folder.Path -Sid $me -Days 14) 2 'cleanup: two old SelfX files'
	Assert-Equal "$(Test-Path -LiteralPath $old)|$(Test-Path -LiteralPath $oldLogs)" 'False|False' 'cleanup: old ticket file and old report copy deleted'
	Assert-Equal "$(Test-Path -LiteralPath $young)|$(Test-Path -LiteralPath $keep)|$(Test-Path -LiteralPath $sub)" 'True|True|True' 'cleanup: younger files, other files and folders stay'

	# --- Explorer with the file selected ---------------------------------------------------------
	$script:started = @()
	Show-SelfXFileInFolder -Path $young
	Assert-Equal $script:started.Count 1 'Explorer: started once'
	Assert-Equal ($script:started[0].FilePath -like '*\explorer.exe') $true 'Explorer: from the Windows folder'
	Assert-Equal $script:started[0].Args "/select,`"$young`"" 'Explorer: selects the file'
	foreach ($badPath in '\\server\share\a.txt', 'a.txt', (Join-Path $folder.Path 'missing.txt'), $sub) {
		$threw = $false
		try { Show-SelfXFileInFolder -Path $badPath } catch { $threw = $true }
		Assert-Equal $threw $true "Explorer: '$badPath' is refused"
	}

	# --- ticket: whole text in the file, note with the file name, Explorer ------------------------
	$script:started = @()
	$sent = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $ticket -DeviceName 'PC-1' -Destination $folder.Path -CutNote 'Too long. File: {0}. Please attach it.'
	Assert-Equal $sent.Status 'Manual' 'ticket: without classic Outlook the default mail app is used'
	Assert-Equal ([IO.Path]::GetDirectoryName($sent.Path)) $folder.Path 'ticket: the file is in the folder of the user'
	Assert-Equal ([IO.File]::ReadAllText($sent.Path).Replace("`r`n", "`n").TrimStart([char]0xFEFF)) $ticket.Body.Replace("`r`n", "`n") 'ticket: the file holds the whole text of the ticket'
	$sentBody = [uri]::UnescapeDataString(($script:started[0].FilePath -split '&body=', 2)[1])
	Assert-Equal $sentBody.EndsWith("Too long. File: $(Split-Path -Leaf $sent.Path). Please attach it.") $true 'ticket: the note names the file'
	Assert-Equal $script:started[1].Args "/select,`"$($sent.Path)`"" 'ticket: Explorer selects the file'
	Assert-Equal (Test-Path -LiteralPath $young) $true 'ticket: younger ticket files stay (no cleanup of everything)'
	$short = New-SelfXTicket -DeviceName 'PC-1' -UserText 'short' -Timestamp $time
	$script:started = @()
	$sent2 = Send-SelfXTicket -To 'service-desk@example.com' -Ticket $short -DeviceName 'PC-1' -Destination $folder.Path -CutNote 'Too long. File: {0}.'
	Assert-Equal ([uri]::UnescapeDataString(($script:started[0].FilePath -split '&body=', 2)[1]).Contains('Too long')) $false 'ticket: a short ticket gets no note'
	Assert-Equal ($sent2.Path -ne $sent.Path) $true 'ticket: a second ticket writes a file of its own'

	# --- device logs: own mailto text, note, copy in the folder of the user ------------------------
	$reports = Join-Path $root 'Reports'; [void][IO.Directory]::CreateDirectory($reports)
	[IO.File]::WriteAllText((Join-Path $reports 'DeviceLogs-PC-1-20261203-091500.zip'), 'zip')
	$script:started = @()
	$mail = Send-SelfXSupportReport -To 'help@example.com' -Subject 'Logs' -Body 'ATTACHED' -ManualBody ((1..200 | ForEach-Object { "Manual line $($_)" }) -join "`r`n") -CutNote 'Shortened. {0}' -ReportFolder $reports -Destination $folder.Path -UsersRoot (Join-Path $root 'NoUsers')
	Assert-Equal $mail.Status 'Manual' 'logs: without Outlook the default mail app is used'
	$logsBody = [uri]::UnescapeDataString(($script:started[0].FilePath -split '&body=', 2)[1])
	Assert-Equal $logsBody.StartsWith('Manual line 1') $true 'logs: mailto takes the text for a file the user attaches'
	Assert-Equal $logsBody.Contains('ATTACHED') $false 'logs: mailto never takes the text that says the report is attached'
	Assert-Equal ($script:started[0].FilePath.Length -le 1800) $true 'logs: the link stays within the limit'
	Assert-Equal $logsBody.EndsWith('Shortened. DeviceLogs-PC-1-20261203-091500.zip') $true 'logs: a shortened text ends with the note and the file name'
	Assert-Equal ([IO.Path]::GetDirectoryName($mail.Path)) $folder.Path 'logs: the copy is in the folder of the user'
	Assert-Equal $script:started[1].Args "/select,`"$($mail.Path)`"" 'logs: Explorer selects the copy'
	$script:started = @()
	$again = Send-SelfXSupportReport -To 'help@example.com' -Subject 'Logs' -Body 'B' -ManualBody 'short' -ReportFolder $reports -Destination $folder.Path -UsersRoot (Join-Path $root 'NoUsers')
	Assert-Equal "$($again.Status)|$($again.Path)" "Manual|$($mail.Path)" 'logs: the same report sent again replaces its own copy'

	# --- B-2-R (R8): old SelfX files in the former folder (%LOCALAPPDATA%\SelfX\Reports) are cleaned up too -------------------
	try {
		$legacy = Join-Path $root 'Legacy\SelfX\Reports'; [void][IO.Directory]::CreateDirectory($legacy)
		$legacyFiles = @{
			OldLogs = 'DeviceLogs-PC-1-20261001-101010.zip'; OldTicket = 'TicketInfo-PC-1-20261001-101010.txt'
			YoungLogs = 'DeviceLogs-PC-1-20261201-101010.zip'; Other = 'notes.txt'
		}
		foreach ($k in $legacyFiles.Keys) {
			$f = Join-Path $legacy $legacyFiles[$k]; [IO.File]::WriteAllText($f, $k); Set-TestOwner $f
			(Get-Item -LiteralPath $f).LastWriteTime = $(if ($k -like 'Young*') { (Get-Date).AddDays(-3) } else { (Get-Date).AddDays(-30) })
		}
		$null = Save-SelfXTicketAttachment -Text 'x' -DeviceName 'PC-1' -Destination $folder.Path -LegacyFolder $legacy
		Assert-Equal "$(Test-Path -LiteralPath (Join-Path $legacy $legacyFiles.OldLogs))|$(Test-Path -LiteralPath (Join-Path $legacy $legacyFiles.OldTicket))" 'False|False' 'R8: an old report and an old ticket file in the former folder are deleted'
		Assert-Equal "$(Test-Path -LiteralPath (Join-Path $legacy $legacyFiles.YoungLogs))|$(Test-Path -LiteralPath (Join-Path $legacy $legacyFiles.Other))" 'True|True' 'R8: younger and other files in the former folder stay'
		$oldCopy = Join-Path $legacy 'DeviceLogs-PC-1-20261002-101010.zip'; [IO.File]::WriteAllText($oldCopy, 'old'); Set-TestOwner $oldCopy
		(Get-Item -LiteralPath $oldCopy).LastWriteTime = (Get-Date).AddDays(-30)
		$null = Copy-SelfXReport -Path (Join-Path $reports 'DeviceLogs-PC-1-20261203-091500.zip') -Destination $folder.Path -LegacyFolder $legacy
		Assert-Equal (Test-Path -LiteralPath $oldCopy) $false 'R8: the copy of a report cleans the former folder too'
		# The former folder as a junction: nothing behind it is deleted.
		$behind = Join-Path $root 'Behind'; [void][IO.Directory]::CreateDirectory($behind)
		$behindFile = Join-Path $behind 'DeviceLogs-PC-1-20261001-101010.zip'; [IO.File]::WriteAllText($behindFile, 'keep'); Set-TestOwner $behindFile
		(Get-Item -LiteralPath $behindFile).LastWriteTime = (Get-Date).AddDays(-30)
		$legacyLink = Join-Path $root 'LegacyLink'
		New-Item -ItemType Junction -Path $legacyLink -Value $behind | Out-Null
		$null = Save-SelfXTicketAttachment -Text 'x' -DeviceName 'PC-1' -Destination $folder.Path -LegacyFolder $legacyLink
		Assert-Equal (Test-Path -LiteralPath $behindFile) $true 'R8: nothing is deleted through a junction as former folder'
		[IO.Directory]::Delete($legacyLink)
		# A missing former folder is no error.
		$missing = Save-SelfXTicketAttachment -Text 'x' -DeviceName 'PC-1' -Destination $folder.Path -LegacyFolder (Join-Path $root 'NoSuchLegacy')
		Assert-Equal (Test-Path -LiteralPath $missing) $true 'R8: a missing former folder does not stop the ticket file'
		Assert-Equal (Test-Path -LiteralPath (Join-Path $root 'NoSuchLegacy')) $false 'R8: a missing former folder is not created'
	} catch { $script:errors.Add("R8 section stopped: $($_.Exception.Message)") }
} catch { $script:errors.Add("folder section stopped: $($_.Exception.Message)")
} finally {
	Remove-Item function:Start-Process, function:New-SelfXOutlookMail, function:Get-SelfXOutlookPath -ErrorAction SilentlyContinue
	foreach ($link in (Join-Path $root 'Downloads\Linked'), (Join-Path $root 'DownloadsLink'), (Join-Path $root 'LegacyLink')) { if (Test-Path -LiteralPath $link) { [IO.Directory]::Delete($link) } }
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
}

# --- result of "Send logs": the run ID is shown for every outcome of the e-mail -------------------
foreach ($status in 'Outlook', 'OutlookCommandLine', 'Manual', 'Error') {
	$flowResult = Get-SelfXFlowResult -Status 'Success' -ExitCode 0 -Special 'MailReport' -Report $status
	Assert-Equal $flowResult.ShowRunId $true "result of Send logs ($status): the run ID is shown"
}
Assert-Equal (Get-SelfXFlowResult -Status 'Success' -ExitCode 0 -Special '').ShowRunId $false 'result of another solution: no run ID on success'

# --- window: what Self_X.ps1 passes ------------------------------------------------------------------
$gui = [IO.File]::ReadAllText((Join-Path $sources 'Self_X.ps1'))
Assert-Equal ($gui -match 'Resolve-SelfXUserReportFolder -Name \(Get-SelfXString ''Report_Folder_Name''\)') $true 'window: the folder name comes from the language file'
Assert-Equal ($gui -match "Send-SelfXTicket [^\r\n]*-Destination [^\r\n]*-CutNote \(Get-SelfXString 'Mail_Cut_Text'\)") $true 'window: the ticket gets the folder and the note'
Assert-Equal ($gui -match "ManualBody\s*=\s*\(?Get-SelfXString 'Report_Mail_Body_Manual'") $true 'window: the device logs e-mail gets the text for mailto'
Assert-Equal ($gui -match "Get-SelfXString 'Ticket_Manual_Text' [^\r\n]*Split-Path -Leaf") $true 'window: the result names the file, not the whole path'
Assert-Equal ($gui -match "Get-SelfXString 'Report_Mail_Manual_Text' \`$Report\.Path") $false 'window: the result of the device logs never names the whole path'
Assert-Equal ($gui -match "Show-SelfXReportMailResult -Report \`$Result\.Report -RunId") $true 'window: the message bar of Send logs gets the run ID too'

# --- B-2-R (R9): no profile path in the result and the log; no folder, no mail ------------------------------------------------
try {
	$guiAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'Self_X.ps1'), [ref]$null, [ref]$null)
	$infoAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources 'SystemInfo.ps1'), [ref]$null, [ref]$null)
	foreach ($pair in @(@($guiAst, 'Invoke-SelfXTicketSend'), @($guiAst, 'Get-SelfXReportMailText'), @($guiAst, 'Show-SelfXReportMailResult'), @($guiAst, 'Get-SelfXReportFolderText'), @($infoAst, 'ConvertTo-SelfXStatusMessage'))) {
		$def = $pair[0].Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $pair[1] }, $true)
		Assert-Equal ($null -ne $def) $true "R9: $($pair[1]) found"
		if ($def) { . ([scriptblock]::Create($def.Extent.Text)) }
	}
	function Get-SelfXString { param($Key) "$Key|$($args -join '|')" }
	$script:log = @()
	function Write-SelfXLog { param($Text, $Level) $script:log += "$Text" }
	$script:sendCalls = 0
	$script:sendResult = $null
	function Send-SelfXTicket { $script:sendCalls++; $script:sendResult }
	$Report_Mail = 'help@example.com'
	$pathMessage = 'Access to the path ''C:\Users\max.muster\Downloads\SelfX-Berichte\TicketInfo-PC-1-20261203-091500.txt'' is denied. \\fileserver\home$\max.muster'
	$Global:SelfX_TicketTarget = [pscustomobject]@{ To = 'help@example.com'; Cc = '' }
	# No usable folder: no mail program, a sentence of its own, one log line with the reason.
	function Get-SelfXUserReportFolder { [pscustomobject]@{ Path = ''; Display = ''; Fallback = $true; Reason = 'NotLocal' } }
	$noFolder = Invoke-SelfXTicketSend -Ticket ([pscustomobject]@{ Subject = 'S'; Body = 'B' })
	Assert-Equal "$($noFolder.Text)|$script:sendCalls" 'Report_Folder_Failed_Text||0' 'R9: without a folder the ticket is not sent to the mail program, the result says so'
	Assert-Equal (@($script:log | Where-Object { $_ -match 'NotLocal' }).Count) 1 'R9: without a folder one log line names the reason'
	# An error with drive and UNC paths: result and log without the path.
	function Get-SelfXUserReportFolder { [pscustomobject]@{ Path = 'C:\Users\max.muster\Downloads\SelfX-Berichte'; Display = 'Downloads > SelfX-Berichte'; Fallback = $false; Reason = '' } }
	$script:log = @()
	$script:sendResult = [pscustomobject]@{ Status = 'Error'; Path = $null; Message = $pathMessage }
	$err = Invoke-SelfXTicketSend -Ticket ([pscustomobject]@{ Subject = 'S'; Body = 'B' })
	Assert-Equal ($err.Text -like 'Ticket_Error_Text|*<path>*') $true 'R9: the error of the ticket shows <path>'
	Assert-Equal (($err.Text + ($script:log -join ' ')) -match 'max\.muster|C:\\Users|fileserver') $false 'R9: no profile path or share in the result and the log of the ticket'
	$script:log = @()
	$mailText = Get-SelfXReportMailText -Report ([pscustomobject]@{ Status = 'Error'; Message = $pathMessage; Path = '' })
	Assert-Equal (($mailText + ($script:log -join ' ')) -match 'max\.muster|C:\\Users|fileserver') $false 'R9: no profile path in the result and the log of Send logs'
	Assert-Equal (Get-SelfXReportMailText -Report ([pscustomobject]@{ Status = 'NoFolder' })) 'Report_Folder_Failed_Text|' 'R9: Send logs without a folder: the sentence of its own'
	$script:alerts = @()
	$msgbar = [pscustomobject]@{}
	foreach ($kind in 'SetSuccessAlert', 'SetWarningAlert', 'SetDangerAlert') { $msgbar | Add-Member -MemberType ScriptMethod -Name $kind -Value ([scriptblock]::Create("param(`$t) `$script:alerts += `$t")) }
	Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'Error'; Message = $pathMessage })
	Show-SelfXReportMailResult -Report ([pscustomobject]@{ Status = 'NoFolder' })
	Assert-Equal (($script:alerts -join ' ') -match 'max\.muster|C:\\Users|fileserver') $false 'R9: the message bar of Send logs shows no path'
	Assert-Equal ($script:alerts[1] -like 'Report_Folder_Failed_Text|*') $true 'R9: the message bar of Send logs without a folder names it'
	Remove-Item function:Get-SelfXString, function:Write-SelfXLog, function:Send-SelfXTicket, function:Get-SelfXUserReportFolder -ErrorAction SilentlyContinue
} catch { $script:errors.Add("R9 section stopped: $($_.Exception.Message)") }
$guiStart = $gui.IndexOf('If($PostAction -eq ''MailReport'')')
Assert-Equal ($guiStart -gt 0 -and $gui.Substring($guiStart, 3000) -match 'NoFolder') $true 'R9: Send logs without a folder does not open the mail program (status NoFolder)'

# --- B-2-R (R11): one address pattern in both files ----------------------------------------------------------------------------
$mailText = [IO.File]::ReadAllText((Join-Path $sources 'TicketMail.ps1'))
$reportText = [IO.File]::ReadAllText((Join-Path $sources 'SupportReport.ps1'))
$ticketPattern = [regex]::Match($mailText, 'function Test-SelfXTicketAddress \{[\s\S]*?-match ''([^'']+)''').Groups[1].Value
$reportPattern = [regex]::Match($reportText, '\$addressPattern = ''([^'']+)''').Groups[1].Value
Assert-Equal ([bool]$ticketPattern -and $ticketPattern -ceq $reportPattern) $true 'R11: the address pattern is the same in TicketMail.ps1 and SupportReport.ps1'
Assert-Equal ([regex]::Match($mailText, 'function Test-SelfXTicketAddress \{[\s\S]*?\}').Value -match 'SupportReport\.ps1') $true 'R11: Test-SelfXTicketAddress names the copy in SupportReport.ps1'
Assert-Equal ($reportText -match '(?m)^\s*#.*TicketMail\.ps1.*\r?\n\s*\$addressPattern') $true 'R11: the pattern in SupportReport.ps1 names the copy in TicketMail.ps1'

# --- texts: 24 language files and the catalogue -------------------------------------------------------
function Read-TestXml([string]$Path) {
	$settings = New-Object Xml.XmlReaderSettings
	$settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
	$settings.XmlResolver = $null
	$doc = New-Object Xml.XmlDocument
	$doc.XmlResolver = $null
	$reader = [Xml.XmlReader]::Create($Path, $settings)
	try { $doc.Load($reader) } finally { $reader.Dispose() }
	$doc
}
$placeholders = @{
	Report_Folder_Name = @(); Report_Folder_Fallback_Text = @(); Mail_Cut_Text = @('{0}'); Report_Mail_Body = @('{0}', '{1}')
	Report_Mail_Body_Manual = @('{0}', '{1}'); Ticket_Manual_Text = @('{0}', '{1}'); Report_Mail_Manual_Text = @('{0}', '{1}', '{2}')
	Ticket_Info_Text = @(); Tooltip_SendLogs = @(); Ticket_Row_Text = @(); Report_Folder_Failed_Text = @()
}
$files = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
Assert-Equal $files.Count 24 'texts: 24 language files'
foreach ($file in $files) {
	$doc = Read-TestXml $file.FullName
	foreach ($key in $placeholders.Keys) {
		$text = "$($doc.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)"
		Assert-Equal ([bool]$text.Trim()) $true "$($file.Name): $key is there"
		foreach ($p in $placeholders[$key]) { Assert-Equal $text.Contains($p) $true "$($file.Name): $key keeps $p" }
		$max = if ($placeholders[$key].Count) { $placeholders[$key].Count } else { 0 }
		Assert-Equal ([regex]::IsMatch($text, "\{$max\}")) $false "$($file.Name): $key has no placeholder beyond {$($max - 1)}"
	}
	$folderName = "$($doc.SelectSingleNode('/SelfX_Language/UI/Report_Folder_Name').InnerText)"
	Assert-Equal $(if (Test-Defined 'Get-SelfXReportFolderName') { Get-SelfXReportFolderName $folderName } else { '<no function>' }) $folderName.Trim() "$($file.Name): Report_Folder_Name is a valid folder name"
	if ($file.BaseName -ne 'en') {
		foreach ($id in 'Msg_SendLogs', 'Msg_SendLogs_Explanation') {
			Assert-Equal ([bool]"$($doc.SelectSingleNode("//Messages/Message[@Id='$id']").InnerText)".Trim()) $true "$($file.Name): message $id is there"
		}
	}
}
$de = Read-TestXml (Join-Path $sources 'Languages\de.xml')
$en = Read-TestXml (Join-Path $sources 'Languages\en.xml')
$catalog = Read-TestXml (Join-Path $sources 'Issues_List.xml')
$promises = @(
	@($de, '/SelfX_Language/UI/Tooltip_SendLogs', (& $u 'h\u00e4ngt schon an')),
	@($de, '/SelfX_Language/UI/Ticket_Info_Text', (& $u 'als angeh\u00e4ngte Datei')),
	@($de, "//Messages/Message[@Id='Msg_SendLogs']", 'mit dem Bericht im Anhang'),
	@($de, "//Messages/Message[@Id='Msg_SendLogs_Explanation']", (& $u 'h\u00e4ngt schon an')),
	@($de, '/SelfX_Language/UI/Report_Mail_Body_Manual', 'Anhang'),
	@($en, '/SelfX_Language/UI/Tooltip_SendLogs', 'with the report attached'),
	@($en, '/SelfX_Language/UI/Ticket_Info_Text', 'as an attached file'),
	@($en, '/SelfX_Language/UI/Report_Mail_Body_Manual', 'attached'),
	@($catalog, "//Messages/Message[@Id='Msg_SendLogs']", 'with the report attached'),
	@($catalog, "//Messages/Message[@Id='Msg_SendLogs_Explanation']", 'with the report attached'),
	@($de, '/SelfX_Language/UI/Ticket_Info_Text', (& $u 'enth\u00e4lt immer')),
	@($en, '/SelfX_Language/UI/Ticket_Info_Text', 'always contains'),
	@($de, '/SelfX_Language/UI/Ticket_Row_Text', 'mit deiner Beschreibung und den Ger'),
	@($en, '/SelfX_Language/UI/Ticket_Row_Text', 'with your description and the device information'),
	@($de, "//Catalog/Plain/Group[@Id='Device_SendLogs']/Loses", 'Den letzten Bericht ersetze ich'),
	@($en, "//Catalog/Plain/Group[@Id='Device_SendLogs']/Loses", 'Your last report is replaced'))
foreach ($p in $promises) {
	$text = "$($p[0].SelectSingleNode($p[1]).InnerText)"
	Assert-Equal ([bool]$text) $true "texts: $($p[1]) is there"
	Assert-Equal $text.Contains($p[2]) $false "texts: $($p[1]) does not promise '$($p[2])'"
}
foreach ($key in 'Report_Mail_Body', 'Report_Mail_Body_Manual') {
	Assert-Equal ("$($de.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)" -cmatch 'Guten Tag|\bSie\b|\bIhnen\b|\bIhr(e|en|em|er)?\b') $false "de: $key without the Sie form"
}
foreach ($key in 'Ticket_Manual_Text', 'Report_Mail_Manual_Text', 'Tooltip_SendLogs', 'Ticket_Info_Text') {
	# The Sie form shows in the pronouns of address and in the verb before Sie ("Senden Sie"); "Sie liegt" means the file.
	Assert-Equal ("$($de.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)" -cmatch '\bIhnen\b|\bIhr(e|en|em|er)?\b|\b\w+en Sie\b') $false "de: $key in the du form"
}
# The note at the end of a shortened mail stands in the e-mail to the support: Sie form, no Du word.
$cutDe = "$($de.SelectSingleNode('/SelfX_Language/UI/Mail_Cut_Text').InnerText)"
Assert-Equal ($cutDe -cmatch '\bIhr Mailprogramm\b') $true 'de: Mail_Cut_Text in the Sie form'
Assert-Equal ($cutDe -cmatch '\b(dein|deine|deinem|deiner|H.nge|dir|dich)\b') $false 'de: Mail_Cut_Text without a Du word'
Assert-Equal "$($de.SelectSingleNode('/SelfX_Language/UI/Report_Folder_Name').InnerText)" 'SelfX-Berichte' 'de: folder name SelfX-Berichte'
Assert-Equal "$($en.SelectSingleNode('/SelfX_Language/UI/Report_Folder_Name').InnerText)" 'SelfX Reports' 'en: folder name SelfX Reports'

# --- the helper files start nothing on load -----------------------------------------------------------
foreach ($file in 'SupportReport.ps1', 'TicketSend.ps1') {
	$ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $sources $file), [ref]$null, [ref]$null)
	$top = @($ast.EndBlock.Statements | Where-Object { $_ -isnot [System.Management.Automation.Language.FunctionDefinitionAst] })
	Assert-Equal $top.Count 0 "$file defines functions only"
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
