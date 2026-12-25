<#
.SYNOPSIS
    Tests the user view (-UserView) of the device log collector: what a normal user never sees in the report.

.DESCRIPTION
    Takes the functions Protect-UserViewText, Hide-OtherUsers, Test-ForeignUserSid, ConvertTo-EntraObjectId, Test-OwnWin32AppsKey,
    Get-EventSummary and Test-TrustedLogFile, the two patterns and the Win32Apps registry section (run with mocked registry commands)
    out of Sources\Scripts_to_run\Collect-DeviceLogs.ps1 (the collector itself is never run) and checks
    them with made-up data: e-mail addresses (UPN) become <hidden>, SIDs of other users become <other user> (the own
    SID stays), event message texts are replaced in the user view and unchanged for administrators. A static check
    makes sure that every area that must not be part of the user report (enrollment account, Autopilot / ESP
    registry values, process command lines, Intune Management Extension, Teams installer and crash report contents,
    other users' ESP phases and Win32Apps keys) is guarded by the user view switch in the collector. Nothing is read
    from the device; only the owner/link test of the Teams installer logs (N9) creates and removes a temporary folder. Runs in PowerShell 7 and Windows PowerShell 5.1:
    pwsh -NoProfile -File .\Test-UserView.ps1

.NOTES
    Name    : Test-UserView.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 2.8.28
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Collect-DeviceLogs.ps1 1.3.7 (no compiled OOBEComplete call).
    2.8.23   2026-12-04  fubu2k               Collect-DeviceLogs.ps1 1.3.8 (P7: PowerShell 7 first).
    2.8.24   2026-12-04  fubu2k               Collect-DeviceLogs.ps1 1.3.9 (P7-R: review fixes of the restart).
    2.8.25   2026-12-04  fubu2k               Collect-DeviceLogs.ps1 1.3.10 (P7-N2: subject of the signer).
    2.8.26   2026-12-06  fubu2k               Collect-DeviceLogs.ps1 1.3.11 (F13): ConvertTo-EntraObjectId, Test-OwnWin32AppsKey and the
                                              Win32Apps section with made-up keys: keys of other users named by their object ID (GUID),
                                              unknown forms and the old layout are left out, the key count names only own and device keys.
    2.8.27   2026-12-13  fubu2k               Collect-DeviceLogs.ps1 1.3.12 (F35, F36): the section of the Teams installer logs runs through Invoke-
                                              SafeLimited with 120 seconds; version check 1.3.12
    2.8.28   2026-12-25  fubu2k               Collect-DeviceLogs.ps1 1.3.13: Test-OwnSessionLine, time limit of the crash reports
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

$collector = Join-Path $PSScriptRoot 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1'
if ($PSVersionTable.PSEdition -eq 'Core' -and -not $IsWindows) { $collector = Join-Path $PSScriptRoot 'Sources/Scripts_to_run/Collect-DeviceLogs.ps1' }
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($collector, [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Collect-DeviceLogs.ps1 parses'

# Load only the needed functions and the two patterns, never the rest of the collector.
foreach ($name in 'Protect-UserViewText', 'Hide-OtherUsers', 'Test-ForeignUserSid', 'ConvertTo-EntraObjectId', 'Test-OwnWin32AppsKey', 'Get-EventSummary', 'Test-TrustedLogFile', 'Test-OwnSessionLine') {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
	Assert-Equal ($null -ne $definition) $true "Collect-DeviceLogs.ps1 defines $name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	. ([scriptblock]::Create($definition.Extent.Text))
}
foreach ($variable in '$script:UserViewMailPattern', '$script:UserViewSidPattern') {
	$assignment = $ast.Find({ param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] -and $node.Left.Extent.Text -eq $variable }, $true)
	Assert-Equal ($null -ne $assignment) $true "Collect-DeviceLogs.ps1 defines $variable"
	if (-not $assignment) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	. ([scriptblock]::Create($assignment.Extent.Text))
}

$ownSid = 'S-1-5-21-1111111111-2222222222-3333333333-1001'
$otherSid = 'S-1-5-21-1111111111-2222222222-3333333333-1002'
$entraOther = 'S-1-12-1-1234567890-1234567890-1234567890-1234567890'
$script:CallerSid = $ownSid
$script:OtherUserPattern = $null
$UserView = [switch]::new($true)

# 1. Protect-UserViewText: addresses and SIDs
Assert-Equal (Protect-UserViewText 'UPN=alice@contoso.com; x') 'UPN=<hidden>; x' 'e-mail address (UPN) is hidden'
Assert-Equal (Protect-UserViewText "a.b-c_d+tag@sub.contoso.co.uk and o'neil@contoso.de") '<hidden> and <hidden>' 'several addresses, sub domains, apostrophe'
Assert-Equal (Protect-UserViewText "profile $ownSid ok") "profile $ownSid ok" 'the own SID stays'
Assert-Equal (Protect-UserViewText "profile $otherSid ok") 'profile <other user> ok' 'SID of another local or domain user is hidden'
Assert-Equal (Protect-UserViewText "Win32Apps\$entraOther\app") 'Win32Apps\<other user>\app' 'SID of another Entra user is hidden'
Assert-Equal (Protect-UserViewText $ownSid.ToLowerInvariant()) $ownSid.ToLowerInvariant() 'the own SID is recognized without regard to case'
Assert-Equal (Protect-UserViewText 'S-1-5-18 and S-1-5-32-544') 'S-1-5-18 and S-1-5-32-544' 'well-known SIDs stay'
Assert-Equal (Protect-UserViewText 'Computer DEVICE01, 10.0.0.1, 0x80070005') 'Computer DEVICE01, 10.0.0.1, 0x80070005' 'other text stays unchanged'
Assert-Equal (Protect-UserViewText '') '' 'empty text'
Assert-Equal (Protect-UserViewText $null) '' 'null text'

# 2. Hide-OtherUsers: profile names and the new protection layer; administrators are unchanged
$script:OtherUserPattern = [regex]::new('(?<![\w-])(bob)(?![\w-])', 'IgnoreCase')
$UserView = [switch]::new($true)
Assert-Equal (Hide-OtherUsers "C:\Users\bob\x alice@contoso.com $otherSid") 'C:\Users\<other user>\x <hidden> <other user>' 'user view: name, address and SID'
$UserView = [switch]::new($false)
Assert-Equal (Hide-OtherUsers "alice@contoso.com $otherSid") "alice@contoso.com $otherSid" 'administrator: no address or SID filter'
$script:OtherUserPattern = $null
$UserView = [switch]::new($true)

# 3. Test-ForeignUserSid
Assert-Equal (Test-ForeignUserSid "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\$otherSid\app_1") $true 'key of another user'
Assert-Equal (Test-ForeignUserSid "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\$entraOther\app_1") $true 'key of another Entra user'
Assert-Equal (Test-ForeignUserSid "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\$ownSid\app_1") $false 'own key'
Assert-Equal (Test-ForeignUserSid 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\00000000-0000-0000-0000-000000000000\app_1') $false 'device key'
Assert-Equal (Test-ForeignUserSid 'Device') $false 'ESP device phase'
Assert-Equal (Test-ForeignUserSid $otherSid) $true 'ESP phase of another user'
Assert-Equal (Test-ForeignUserSid "$ownSid\x $otherSid") $true 'own and foreign SID in one path'

# 3b. F13: Win32Apps keys are named by the Entra object ID of the user (a GUID), not by a SID. Made-up IDs only.
$entraOwnSid = 'S-1-12-1-1475654384-1227296500-500781995-4255511636'
$entraOwnObjectId = '57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd'
$otherObjectId = '9d3c1a2b-4e5f-4a6b-8c7d-0e1f2a3b4c5d'
$deviceId = '00000000-0000-0000-0000-000000000000'
$appId = '11111111-2222-3333-4444-555555555555'
$imeBase = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps'
Assert-Equal (ConvertTo-EntraObjectId $entraOwnSid) $entraOwnObjectId 'Entra SID -> object ID (fixed vector)'
$roundTrip = [guid]::NewGuid()
$roundTripBytes = $roundTrip.ToByteArray()
$roundTripSid = 'S-1-12-1-' + ((0, 4, 8, 12 | ForEach-Object { [BitConverter]::ToUInt32($roundTripBytes, $_) }) -join '-')
Assert-Equal (ConvertTo-EntraObjectId $roundTripSid) $roundTrip.ToString() 'Entra SID -> object ID (round trip)'
Assert-Equal (ConvertTo-EntraObjectId $ownSid) '' 'local or domain SID: no object ID'
Assert-Equal (ConvertTo-EntraObjectId 'S-1-12-1-1-2-3') '' 'Entra SID with three parts: no object ID'
Assert-Equal (ConvertTo-EntraObjectId 'S-1-12-1-4294967296-1-2-3') '' 'Entra SID with a part above 32 bits: no object ID'
Assert-Equal (ConvertTo-EntraObjectId "$entraOwnSid-5") '' 'Entra SID with five parts: no object ID'
Assert-Equal (ConvertTo-EntraObjectId '') '' 'empty SID: no object ID'

# Local or domain caller: the object ID is not known, so only the device keys and keys named by the own SID belong to the report.
$script:CallerSid = $ownSid
$script:CallerObjectId = ''
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$deviceId") $true 'device key'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$deviceId\$($appId)_1") $true 'app below the device key'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$ownSid\$($appId)_1") $true 'key named by the own SID'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$otherObjectId\$($appId)_1") $false 'key of another user (object ID)'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$($otherObjectId.ToUpperInvariant())") $false 'key of another user (object ID, upper case)'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$entraOwnObjectId\$($appId)_1") $false 'local caller: no object ID key is the own one (fail closed)'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$otherSid\$($appId)_1") $false 'key of another user (SID)'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\Reporting\$deviceId\$appId") $false 'unknown user segment'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\{$deviceId}\$($appId)_1") $false 'device ID in an unusual form'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$($appId)_1") $false 'old layout without a user segment'
Assert-Equal (Test-OwnWin32AppsKey $imeBase) $false 'the Win32Apps key itself'
Assert-Equal (Test-OwnWin32AppsKey "HKEY_LOCAL_MACHINE\SOFTWARE\Other\Win32Apps\$deviceId") $false 'a key outside the IME cache'
Assert-Equal (Test-OwnWin32AppsKey '') $false 'empty name'
# Entra caller: the own object ID comes from the own SID.
$script:CallerSid = $entraOwnSid
$script:CallerObjectId = ConvertTo-EntraObjectId $entraOwnSid
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$entraOwnObjectId\$($appId)_1") $true 'Entra caller: key of the own object ID'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$($entraOwnObjectId.ToUpperInvariant())\$($appId)_1") $true 'Entra caller: own object ID without regard to case'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$entraOwnSid\$($appId)_1") $true 'Entra caller: key named by the own SID'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$deviceId\$($appId)_1") $true 'Entra caller: device key'
Assert-Equal (Test-OwnWin32AppsKey "$imeBase\$otherObjectId\$($appId)_1") $false 'Entra caller: key of another user (object ID)'

# The Win32Apps section of the collector, run with mocked registry commands (nothing is read from the device).
$win32Call = $ast.Find({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-Safe' -and $node.CommandElements.Count -ge 3 -and $node.CommandElements[1] -is [Management.Automation.Language.StringConstantExpressionAst] -and $node.CommandElements[1].Value -eq 'Win32Apps registry' }, $true)
Assert-Equal ($null -ne $win32Call) $true 'Collect-DeviceLogs.ps1 has the Win32Apps registry section'
if (-not $win32Call) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
. ([scriptblock]::Create('$win32Section = ' + $win32Call.CommandElements[2].Extent.Text))
$script:fakeWin32Keys = @(
	"$imeBase\$deviceId", "$imeBase\$deviceId\$($appId)_1",
	"$imeBase\$entraOwnObjectId", "$imeBase\$entraOwnObjectId\$($appId)_1",
	"$imeBase\$otherObjectId", "$imeBase\$otherObjectId\$($appId)_1", "$imeBase\$otherObjectId\GRS\$appId",
	"$imeBase\$otherSid", "$imeBase\$otherSid\$($appId)_1",
	"$imeBase\Reporting", "$imeBase\Reporting\$otherObjectId\$appId",
	"$imeBase\$($appId)_1")
function Invoke-Win32Section([bool]$View, [string]$Sid, [string[]]$AppIds) {
	function Get-ChildItem {
		param([string]$LiteralPath, [switch]$Recurse, $ErrorAction)
		foreach ($name in $script:fakeWin32Keys) {
			if (-not $Recurse -and $name.Substring($imeBase.Length + 1).Contains('\')) { continue }
			[pscustomobject]@{ Name = $name; PSChildName = ($name -split '\\')[-1]; PSPath = "Microsoft.PowerShell.Core\Registry::$name" }
		}
	}
	function Get-RegistryValues {
		param([string]$Path, [int]$MaxValueLength)
		"$Path : EnforcementStateMessage = {""ErrorCode"":-2016345060}"
	}
	$UserView = [switch]::new($View)
	$script:CallerSid = $Sid
	$script:CallerObjectId = ConvertTo-EntraObjectId $Sid
	$languageAppIds = New-Object System.Collections.Generic.HashSet[string]
	foreach ($id in $AppIds) { $null = $languageAppIds.Add($id) }
	return @(& $win32Section)
}
foreach ($case in @(@($ownSid, "$deviceId\$($appId)_1"), @($entraOwnSid, "$deviceId\$($appId)_1|$entraOwnObjectId\$($appId)_1"))) {
	$out = @(Invoke-Win32Section -View $true -Sid $case[0] -AppIds @($appId))
	$shown = @($out | Select-Object -Skip 1 | ForEach-Object { ([regex]::Match($_, '\\Win32Apps\\(.+?) : ')).Groups[1].Value })
	Assert-Equal ($shown -join '|') $case[1] "user view ($($case[0])): only the keys of the device and of the caller are shown"
	Assert-Equal (($out -join "`n") -match "$otherObjectId|$otherSid|Reporting") $false "user view ($($case[0])): no key, object ID or SID of another user"
}
$out = @(Invoke-Win32Section -View $true -Sid $entraOwnSid -AppIds @('99999999-9999-9999-9999-999999999999'))
Assert-Equal $out[-1] '(no Win32Apps key for a language app found; apps in the registry: 2 own/device keys)' 'user view: the key count names only the own and the device keys'
$out = @(Invoke-Win32Section -View $true -Sid $ownSid -AppIds @('99999999-9999-9999-9999-999999999999'))
Assert-Equal $out[-1] '(no Win32Apps key for a language app found; apps in the registry: 1 own/device keys)' 'user view, local caller: the key count names only the device key'
$out = @(Invoke-Win32Section -View $false -Sid '' -AppIds @($appId))
Assert-Equal (@($out | Select-Object -Skip 1).Count) 7 'administrator: every key of the analyzed app is shown (unchanged)'
$out = @(Invoke-Win32Section -View $false -Sid '' -AppIds @('99999999-9999-9999-9999-999999999999'))
Assert-Equal $out[-1] '(no Win32Apps key for a language app found; apps in the registry: 6 user/device keys)' 'administrator: the key count is unchanged'
$script:CallerSid = $ownSid
$script:CallerObjectId = ''

# 3c. Sessions (quser): only a line with the short name of the caller AND a session ID in which the SID of the caller is signed in.
foreach ($case in @(
	@('>alice                 console             1  Active      none   25.12.2026 08:00', $true, 'own active session'),
	@(' alice                                     3  Disc        1:05   25.12.2026 08:00', $true, 'own disconnected session (no session name)'),
	@(' alice                 rdp-tcp#4           7  Active          .  25.12.2026 08:00', $false, 'session of another account with the same short name'),
	@(' bob                   rdp-tcp#5           1  Active          .  25.12.2026 08:00', $false, 'another user'),
	@(' alice2                                    3  Disc        1:05   25.12.2026 08:00', $false, 'longer name'),
	@(' alice', $false, 'a line without an ID'),
	@('', $false, 'empty line'))) {
	Assert-Equal (Test-OwnSessionLine -Line $case[0] -ShortName 'alice' -SessionIds @('1', '3')) $case[1] "sessions: $($case[2])"
}
Assert-Equal (Test-OwnSessionLine -Line '>alice  console  1  Active  none  25.12.2026 08:00' -ShortName 'alice' -SessionIds @()) $false 'sessions: unreadable session IDs list nothing (fail closed)'
Assert-Equal (Test-OwnSessionLine -Line '>alice  console  1  Active  none  25.12.2026 08:00' -ShortName '' -SessionIds @('1')) $false 'sessions: without a name nothing is listed'

# 4. Get-EventSummary: no message text in the user view
function Get-WinEvent {
	param($FilterHashtable, $MaxEvents, $ErrorAction)
	return @([pscustomobject]@{ TimeCreated = [datetime]'2026-11-20 08:00:00'; Id = 762; LevelDisplayName = 'Error'; ProviderName = 'Provider'; Message = 'SECRET-MESSAGE alice@contoso.com C:\Users\alice\f.docx' })
}
$Days = 7
$UserView = [switch]::new($true)
$out = @(Get-EventSummary -LogName 'System' -Level $null -Max 5)
Assert-Equal $out.Count 2 'user view: header and one event'
Assert-Equal ($out[1] -like '*id=762*Provider*') $true 'user view: time, id, level and provider remain'
Assert-Equal (($out -join "`n") -match 'SECRET|alice|contoso|C:\\') $false 'user view: no message text'
$out = @(Get-EventSummary -LogName 'System' -Level $null -Max 5 -MessageLike 'SECRET')
Assert-Equal $out.Count 2 'user view: the message filter still works'
Assert-Equal (($out -join "`n") -match 'SECRET-MESSAGE|alice@') $false 'user view: no message text with a message filter'
$UserView = [switch]::new($false)
$out = @(Get-EventSummary -LogName 'System' -Level $null -Max 5)
Assert-Equal ($out[1] -like '*SECRET-MESSAGE*') $true 'administrator: the message text stays'

# 4b. N9: Teams installer logs are only used when the file is trusted (owner, links). Needs Windows (owner, junction);
# creates and removes a temporary folder in the temp directory of the running account.
if ($PSVersionTable.PSEdition -ne 'Core' -or $IsWindows) {
	$trustRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXTrust_' + [guid]::NewGuid().ToString('N'))
	$null = New-Item -ItemType Directory -Path $trustRoot
	try {
		$plain = Join-Path $trustRoot 'teams.log'
		Set-Content -LiteralPath $plain -Value 'x'
		# The owner of a new file is the account or, for an elevated process, the Administrators group: read it instead of assuming it.
		$me = (Get-Acl -LiteralPath $plain).GetOwner([Security.Principal.SecurityIdentifier]).Value
		Assert-Equal (Test-TrustedLogFile -File (Get-Item -LiteralPath $plain) -Root $trustRoot -TrustedOwnerSids @($me)) $true 'N9: file of a trusted owner is trusted'
		Assert-Equal (Test-TrustedLogFile -File (Get-Item -LiteralPath $plain) -Root $trustRoot -TrustedOwnerSids @('S-1-5-21-1-2-3-9999')) $false 'N9: file of another owner is not trusted'
		$linked = Join-Path $trustRoot 'teams-link.log'
		& cmd.exe /c mklink /H "$linked" "$plain" | Out-Null
		if (Test-Path -LiteralPath $linked) {
			Assert-Equal (Test-TrustedLogFile -File (Get-Item -LiteralPath $linked -Force) -Root $trustRoot -TrustedOwnerSids @($me)) $false 'N9: hard link is not trusted'
		}
		$target = Join-Path $trustRoot 'target'
		$null = New-Item -ItemType Directory -Path $target
		Set-Content -LiteralPath (Join-Path $target 'teams.log') -Value 'x'
		$junction = Join-Path $trustRoot 'junction'
		& cmd.exe /c mklink /J "$junction" "$target" | Out-Null
		if (Test-Path -LiteralPath $junction) {
			Assert-Equal (Test-TrustedLogFile -File (Get-Item -LiteralPath (Join-Path $junction 'teams.log') -Force) -Root $trustRoot -TrustedOwnerSids @($me)) $false 'N9: file below a junction is not trusted'
			(Get-Item -LiteralPath $junction -Force).Delete()
		}
	}
	finally { Remove-Item -LiteralPath $trustRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

# 5. Static check of the collector: every area is guarded by the user view
$text = [IO.File]::ReadAllText($collector)
function Test-Pattern($Pattern, $Message) { Assert-Equal ([regex]::IsMatch($text, $Pattern)) $true $Message }
Test-Pattern "(?s)Invoke-Safe 'Autopilot registry' \{\s*if \(\`$UserView\) \{[^}]*\breturn\s*\}\s*Get-RegistryTree" 'Autopilot registry values are omitted before they are read'
Test-Pattern "(?s)Invoke-Safe 'ESP tracking' \{\s*if \(\`$UserView\) \{[^}]*\breturn\s*\}\s*Get-RegistryTree" 'raw ESP tracking tree is omitted before it is read'
Test-Pattern "(?s)Invoke-Safe 'Enrollments' \{.*?if \(\`$UserView\) \{.*?UPN=\(administrators only\).*?continue\s*\}.*?\`$values\.UPN" 'enrollment: the user view prints no UPN and no ids and continues before the full line'
Assert-Equal ([regex]::Matches($text, '\\FirstSync"').Count) 1 'FirstSync tree is read in one place only (after the user view branch)'
Test-Pattern "ESPTrackingInfo' -and \(-not \`$UserView -or -not \(Test-ForeignUserSid \`$_\.PSChildName\)\)" 'ESP phases of other users are skipped'
Test-Pattern "\`$shownProfileName = if \(\`$UserView\) \{ '\(administrators only\)' \}" 'Autopilot profile name is hidden'
Test-Pattern "if \(\`$UserView\) \{ \`$cmd = '\(administrators only\)' \}" 'process command lines are hidden'
Test-Pattern "(?s)if \(-not \`$app\.Id\) \{ continue \}\s*if \(\`$UserView\) \{[^}]*continue \}" 'IME log lines of failed apps are omitted'
Test-Pattern "(?s)Invoke-Safe 'IME filtered' \{\s*if \(\`$UserView\) \{[^}]*\breturn\s*\}" 'IME log contents are omitted'
Test-Pattern 'if \(\$UserView -and \(\(Test-ForeignUserSid \$key\.Name\) -or -not \(Test-OwnWin32AppsKey \$key\.Name\)\)\) \{ continue \}' 'Win32Apps keys of other users (SID or object ID) are skipped'
Test-Pattern '\$script:CallerObjectId = ConvertTo-EntraObjectId -Sid \$caller' 'the user view takes the own object ID from the own SID'
Test-Pattern "(?s)\`$wer = Join-Path.*?if \(\`$UserView\) \{[^}]*break \}" 'crash report contents are omitted'
Test-Pattern "(?s)if \(\`$UserView -and \`$logs\.Count\).*?foreach \(\`$log in @\(\`$logs \| Select-Object -First 2\)\) \{\s*if \(\`$UserView\) \{ break \}" 'Teams installer log contents are omitted'
Test-Pattern 'Write-Host "  \$\(Hide-OtherUsers \$finding\)"' 'console output of the findings passes through the filter'
Test-Pattern 'function Add-Line \{ param\(\[string\]\$Text\) \$writer\.WriteLine\(\(Hide-OtherUsers \$Text\)\) \}' 'every report line passes through Hide-OtherUsers'
Test-Pattern 'function Add-FileTail \{\s*param[^\r\n]*\s*Add-Line ''''\s*#[^\r\n]*\s*if \(\$UserView\) \{[^}]*return \}' 'file tails (IME, CBS, DISM, setup, Windows Update) are omitted'
Test-Pattern 'function Add-FilteredLines \{\s*param[^\r\n]*\s*if \(\$UserView\) \{[^}]*return \}' 'filtered log lines are omitted'
Test-Pattern "\`$ScriptVersion = '1\.3\.13'" 'script version 1.3.13'
Test-Pattern "Invoke-SafeLimited -Label 'WER' -Seconds 60" 'crash reports: the section has a time limit'
Test-Pattern 'Where-Object \{ Test-OwnSessionLine -Line "\$_" -ShortName \$ownShort -SessionIds \$ownSessions \}' 'sessions: the user view lists only the own sessions'
Test-Pattern "(?s)Invoke-SafeLimited -Label 'Teams bootstrapper logs' -Seconds 120.*?Test-TrustedLogFile -File \`$candidate -Root \`$folder -TrustedOwnerSids \`$trustedOwners" 'Teams installer logs: only trusted files (owner, links) are listed and read'
Test-Pattern "(?s)function Invoke-SafeLimited \{.*?WaitOne\(\`$Seconds \* 1000\).*?left out: not finished within" 'F35: a limited section waits at most its time limit and is then left out with one line'

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $script:checks checks failed."
	exit 1
}
Write-Output "PASS: $script:checks checks. The user view hides accounts, tenant data, command lines, log contents, event texts and other users."
exit 0
