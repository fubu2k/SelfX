<#
.SYNOPSIS
    Test of the place of the user log (R5b, T6): terminal server = %LOCALAPPDATA%\SelfX\Logs first, client = ProgramData\SelfXService\Logs\Users first.

.DESCRIPTION
    Checks the order of the places per mode (the product type of Windows is mocked: WinNT, ServerNT, LanmanNT, empty), the writer
    (Initialize-SelfXLog, Write-SelfXLog) per mode and its fallback, the folder checks of Get-SelfXLocalLogFolder (a junction as the folder
    or as its parent is rejected, a folder owned by someone else is rejected, a missing folder is created), the housekeeping of the new place,
    and that no SYSTEM part (Install.ps1, Uninstall.ps1, SelfXService.cs, the machine branch of SelfXLog.ps1) reads or follows a path in the
    profile of a user. Everything is written into a temporary folder; nothing on the device is changed. Context: user (development PC, CI).

.NOTES
    Name    : Test-UserLogPlace.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.1.4

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-04  fubu2k  R5b: first version
    1.1.0    2026-12-04  fubu2k  R5b-R: the test account owns the user folders it needs (elevated runner); fail closed for an
                                 unexpected mode text; owner query injected (-OwnerQuery: foreign, own, administrators, SYSTEM,
                                 failing, empty); housekeeping of the other place (terminal server, client, missing, junction,
                                 machine branch); the static SYSTEM list adds HealthStatus.ps1, Collect-DeviceLogs.ps1 and
                                 HealthChecks, a missing file is an error; machine and user branch without LOCALAPPDATA
    1.1.1    2026-12-05  fubu2k  R7: every file of Service\SelfXService (partial files of the service) is checked as a SYSTEM part
    1.1.2    2026-12-06  fubu2k  F1 (data folder): the machine branch logs nothing when Logs may be changed by Users, when the data folder
                                 is a junction (Logs is not created in the target) or when Logs is a junction; Test-SelfXLogMachineFolder
                                 with a file and a missing folder
    1.1.3    2026-12-06  fubu2k  Machine log on the open file: a line is written only while the data folder, Logs and the open file pass
                                 (a file that Users may change, Logs that becomes changeable or a junction after the start); Test-SelfXLogStream;
                                 static order of the check before the write
    1.1.4    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -cne $Expected) { $script:errors.Add("$Message (expected '$Expected', got '$Actual')") }
}
function Assert-True($Condition, $Message) { Assert-Equal ([bool]$Condition) $true $Message }

$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXEnvironment.ps1')
. (Join-Path $sources 'SelfXLog.ps1')
# The mode comes from Windows: the test sets the product type and never reads the real one.
$script:productType = 'WinNT'
function Get-SelfXWindowsProductType { $script:productType }

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-UserLogPlace-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$oldLocal = $env:LOCALAPPDATA
# The test account owns the user folder it needs (an elevated account would otherwise own a new folder as the administrators group, and
# the writer rightly refuses a folder of another owner). Same approach as Test-SessionLogs.ps1.
function Set-TestOwner([string]$Path) {
	$sidObject = New-Object System.Security.Principal.SecurityIdentifier($me)
	$item = Get-Item -LiteralPath $Path -Force
	if ($PSVersionTable.PSEdition -eq 'Core') {
		$acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($item, [System.Security.AccessControl.AccessControlSections]::Owner)
		$acl.SetOwner($sidObject)
		[System.IO.FileSystemAclExtensions]::SetAccessControl($item, $acl)
	} else {
		$acl = $item.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Owner)
		$acl.SetOwner($sidObject)
		$item.SetAccessControl($acl)
	}
}
$junctions = New-Object System.Collections.Generic.List[string]
function New-TestJunction([string]$Path, [string]$Target) {
	New-Item -ItemType Junction -Path $Path -Target $Target | Out-Null
	$junctions.Add($Path)
}
try {
	$env:LOCALAPPDATA = Join-Path $temp 'LocalAppData'
	# --- Order per mode -------------------------------------------------------------------------
	foreach ($case in @(@('WinNT', 'Users|Local'), @('winnt', 'Users|Local'), @('ServerNT', 'Local|Users'), @('LanmanNT', 'Local|Users'), @('', 'Local|Users'), @('Unknown', 'Local|Users'))) {
		$script:productType = $case[0]
		Assert-Equal ((Get-SelfXUserLogOrder) -join '|') $case[1] "order for the product type '$($case[0])'"
	}
	Assert-Equal ((Get-SelfXUserLogOrder -Mode Client) -join '|') 'Users|Local' 'order: explicit Client'
	Assert-Equal ((Get-SelfXUserLogOrder -Mode TerminalServer) -join '|') 'Local|Users' 'order: explicit TerminalServer'
	# R5b-R (R4): a mode text that is set but is not exactly Client is the terminal server (fail closed); an empty one reads Windows.
	Assert-Equal ((Get-SelfXUserLogOrder -Mode 'client') -join '|') 'Local|Users' 'order: a wrong spelling of the mode is the terminal server (fail closed)'
	Assert-Equal ((Get-SelfXUserLogOrder -Mode 'Unknown') -join '|') 'Local|Users' 'order: an unknown mode text is the terminal server (fail closed)'
	$script:productType = 'WinNT'
	Assert-Equal ((Get-SelfXUserLogOrder -Mode '') -join '|') 'Users|Local' 'order: an empty mode reads the mode from Windows (client)'

	# --- Get-SelfXLocalLogFolder ----------------------------------------------------------------
	$root = Join-Path $temp 'P1\SelfX\Logs'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me) $root 'local folder: created below an existing profile and returned'
	Assert-True (Test-Path -LiteralPath $root -PathType Container) 'local folder: exists after the call'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me) $root 'local folder: a second call returns the same folder'
	# A folder owned by somebody else is not used (the owner of the test folder is the current user or the administrators).
	$ownerSid = (Get-Acl -LiteralPath $root).GetOwner([Security.Principal.SecurityIdentifier]).Value
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid 'S-1-5-21-1-2-3-9999') $(if ($ownerSid -in @('S-1-5-32-544', 'S-1-5-18')) { $root } else { $null }) 'local folder: an owner that is neither the user nor an administrator is rejected'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $ownerSid) $root 'local folder: the owner is accepted'
	# R5b-R (R6): the owner query is injected, so the refusal runs on an elevated runner too (there a new folder belongs to the administrators).
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me -OwnerQuery { param($Path) 'S-1-5-21-1-2-3-9999' }) $null 'local folder (owner query): another account as owner is rejected'
	foreach ($allowed in $me, 'S-1-5-32-544', 'S-1-5-18') {
		$ownerValue = $allowed
		$ownerQuery = { param($Path) $ownerValue }.GetNewClosure()
		Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me -OwnerQuery $ownerQuery) $root "local folder (owner query): the owner $allowed is accepted"
	}
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me -OwnerQuery { param($Path) throw 'no owner' }) $null 'local folder (owner query): a failing query rejects the folder (fail closed)'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me -OwnerQuery { param($Path) '' }) $null 'local folder (owner query): an empty owner is rejected'
	# A link in the place of the folder, and a link in the place of its parent.
	$target = Join-Path $temp 'Target'
	[void][IO.Directory]::CreateDirectory((Join-Path $target 'Logs'))
	$parentLink = Join-Path $temp 'P2\SelfX'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $parentLink))
	New-TestJunction $parentLink $target
	Assert-Equal (Get-SelfXLocalLogFolder -Root (Join-Path $parentLink 'Logs') -Sid $me) $null 'local folder: a junction as the parent (SelfX) is rejected'
	$logsLink = Join-Path $temp 'P3\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $logsLink))
	New-TestJunction $logsLink (Join-Path $target 'Logs')
	Assert-Equal (Get-SelfXLocalLogFolder -Root $logsLink -Sid $me) $null 'local folder: a junction as Logs is rejected'
	Assert-Equal @(Get-ChildItem -LiteralPath (Join-Path $target 'Logs') -Force).Count 0 'local folder: nothing is written through a junction'
	# A file in the place of the folder.
	$fileRoot = Join-Path $temp 'P4\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $fileRoot))
	[IO.File]::WriteAllText($fileRoot, 'x')
	Assert-Equal (Get-SelfXLocalLogFolder -Root $fileRoot -Sid $me) $null 'local folder: a file instead of the folder is rejected'

	# --- Writer per mode ------------------------------------------------------------------------
	function Invoke-WriterCase([string]$ProductType, [string]$Name, [switch]$NoUsers, [switch]$PreUser) {
		$script:productType = $ProductType
		$data = Join-Path $temp "Data-$Name"
		[void][IO.Directory]::CreateDirectory((Join-Path $data 'Logs'))
		if (-not $NoUsers) { [void][IO.Directory]::CreateDirectory((Join-Path $data 'Logs\Users')) }
		if ($PreUser) { $own = Join-Path $data "Logs\Users\$me"; [void][IO.Directory]::CreateDirectory($own); Set-TestOwner $own }
		$local = Join-Path $temp "Local-$Name\SelfX\Logs"
		Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $data -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $local
		Write-SelfXLog 'place test'
		return [pscustomobject]@{ Data = $data; Local = $local; Folder = $(if ($Script:SelfXLogState) { $Script:SelfXLogState.Folder } else { '' }) }
	}
	$c = Invoke-WriterCase 'WinNT' 'Client' -PreUser
	Assert-Equal $c.Folder (Join-Path $c.Data "Logs\Users\$me") 'client: the log goes to Logs\Users\<SID>'
	Assert-Equal (Test-Path -LiteralPath $c.Local) $false 'client: the profile folder is not created'
	$c = Invoke-WriterCase 'WinNT' 'ClientNoUsers' -NoUsers
	Assert-Equal $c.Folder $c.Local 'client: Logs\Users missing -> the log goes to the profile folder (as before)'
	foreach ($type in 'ServerNT', 'LanmanNT', '') {
		$c = Invoke-WriterCase $type "TS$type"
		Assert-Equal $c.Folder $c.Local "terminal server ($type): the log goes to the profile folder"
		Assert-Equal (@(Get-ChildItem -LiteralPath (Join-Path $c.Data 'Logs\Users') -Force).Count) 0 "terminal server ($type): nothing is written to Logs\Users"
		Assert-True (@(Get-ChildItem -LiteralPath $c.Local -Filter '*.log').Count -eq 1) "terminal server ($type): one log file in the profile folder"
		Assert-True ([IO.File]::ReadAllText((Get-ChildItem -LiteralPath $c.Local -Filter '*.log')[0].FullName) -match 'place test') "terminal server ($type): the message is in the file"
	}
	# Terminal server, the profile folder is a link: the fallback is Logs\Users, never the link.
	$script:productType = 'ServerNT'
	$data = Join-Path $temp 'Data-TSLink'
	[void][IO.Directory]::CreateDirectory((Join-Path $data "Logs\Users\$me"))
	Set-TestOwner (Join-Path $data "Logs\Users\$me")
	$linkLocal = Join-Path $temp 'TSLink\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $linkLocal))
	New-TestJunction $linkLocal (Join-Path $target 'Logs')
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $data -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $linkLocal
	Write-SelfXLog 'link test'
	Assert-Equal $Script:SelfXLogState.Folder (Join-Path $data "Logs\Users\$me") 'terminal server, link as profile folder: the log goes to Logs\Users'
	Assert-Equal @(Get-ChildItem -LiteralPath (Join-Path $target 'Logs') -Force).Count 0 'terminal server, link as profile folder: nothing written through the link'
	# Terminal server, no place usable: no logging, no exception.
	$noData = Join-Path $temp 'Data-None'
	[void][IO.Directory]::CreateDirectory((Join-Path $noData 'Logs'))
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $noData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $fileRoot
	Assert-Equal ($null -eq $Script:SelfXLogState) $true 'no usable place: no log state'
	Write-SelfXLog 'nowhere'
	Assert-Equal (@(Get-ChildItem -LiteralPath $noData -Recurse -File -Force).Count) 0 'no usable place: no file written'
	# The machine branch never touches the profile folder, in any mode.
	foreach ($type in 'WinNT', 'ServerNT') {
		$script:productType = $type
		$sysData = Join-Path $temp "Data-System-$type"
		$sysLocal = Join-Path $temp "SystemLocal-$type\SelfX\Logs"
		Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $sysData -ConfigPath (Join-Path $temp 'none.xml') -Mode System -LocalRoot $sysLocal
		Write-SelfXLog 'system'
		Assert-Equal $Script:SelfXLogState.Folder (Join-Path $sysData 'Logs') "system ($type): the log goes to ProgramData\SelfXService\Logs"
		Assert-Equal (Test-Path -LiteralPath (Split-Path -Parent (Split-Path -Parent $sysLocal))) $false "system ($type): the profile folder is neither read nor created"
	}

	# R5b-R: without LOCALAPPDATA the machine branch still logs (the profile folder is resolved in the user branch only), and the user
	# branch of a client skips the profile folder.
	$savedLocalAppData = $env:LOCALAPPDATA
	try {
		$env:LOCALAPPDATA = $null
		$nlData = Join-Path $temp 'Data-NoLocalAppData'
		Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $nlData -ConfigPath (Join-Path $temp 'none.xml') -Mode System
		Assert-Equal ([bool]$Script:SelfXLogState -and $Script:SelfXLogState.Folder -eq (Join-Path $nlData 'Logs')) $true 'machine branch without LOCALAPPDATA: the log goes to ProgramData\SelfXService\Logs'
		$script:productType = 'WinNT'
		$nlUser = Join-Path $nlData "Logs\Users\$me"
		[void][IO.Directory]::CreateDirectory($nlUser)
		Set-TestOwner $nlUser
		Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $nlData -ConfigPath (Join-Path $temp 'none.xml') -Mode User
		Assert-Equal ([bool]$Script:SelfXLogState -and $Script:SelfXLogState.Folder -eq $nlUser) $true 'user branch (client) without LOCALAPPDATA: the log goes to Logs\Users\<SID>'
	} finally { $env:LOCALAPPDATA = $savedLocalAppData }

	# --- Housekeeping of the new place ----------------------------------------------------------
	$script:productType = 'ServerNT'
	$hkData = Join-Path $temp 'Data-HK'
	[void][IO.Directory]::CreateDirectory((Join-Path $hkData 'Logs\Users'))
	$hkLocal = Join-Path $temp 'HK\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory($hkLocal)
	$old = Join-Path $hkLocal 'Old.log'; $recent = Join-Path $hkLocal 'Recent.log'; $other = Join-Path $hkLocal 'Keep.txt'
	foreach ($f in $old, $recent, $other) { [IO.File]::WriteAllText($f, 'x') }
	(Get-Item -LiteralPath $old).LastWriteTime = (Get-Date).AddDays(-400)
	(Get-Item -LiteralPath $other).LastWriteTime = (Get-Date).AddDays(-400)
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $hkData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $hkLocal
	Assert-Equal (Test-Path -LiteralPath $old) $false 'housekeeping: an old log in the profile folder is removed'
	Assert-Equal (Test-Path -LiteralPath $recent) $true 'housekeeping: a recent log stays'
	Assert-Equal (Test-Path -LiteralPath $other) $true 'housekeeping: a file that is no log stays'

	# --- R5b-R (R5): housekeeping of the other place of the order ------------------------------
	function New-OldLog([string]$Folder, [string]$Name, [int]$AgeDays) {
		$file = Join-Path $Folder $Name
		[IO.File]::WriteAllText($file, 'x')
		if ($AgeDays) { (Get-Item -LiteralPath $file).LastWriteTime = (Get-Date).AddDays(-$AgeDays) }
		return $file
	}
	# Terminal server: the log goes to the profile; an old log left in Logs\Users\<SID> (before the update) is removed, a recent one stays.
	$script:productType = 'ServerNT'
	$oData = Join-Path $temp 'Data-Other'
	$oUser = Join-Path $oData "Logs\Users\$me"
	[void][IO.Directory]::CreateDirectory($oUser)
	Set-TestOwner $oUser
	$oOld = New-OldLog $oUser 'Old.log' 400
	$oNew = New-OldLog $oUser 'New.log' 0
	$oLocal = Join-Path $temp 'Other\SelfX\Logs'
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $oData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $oLocal
	Assert-Equal $Script:SelfXLogState.Folder $oLocal 'other place (terminal server): the log goes to the profile folder'
	Assert-Equal (Test-Path -LiteralPath $oOld) $false 'other place (terminal server): an old log in Logs\Users\<SID> is removed'
	Assert-Equal (Test-Path -LiteralPath $oNew) $true 'other place (terminal server): a recent log in Logs\Users\<SID> stays'
	# Client: the log goes to Logs\Users\<SID>; an old log left in the profile folder is removed.
	$script:productType = 'WinNT'
	$cData = Join-Path $temp 'Data-OtherClient'
	$cUser = Join-Path $cData "Logs\Users\$me"
	[void][IO.Directory]::CreateDirectory($cUser)
	Set-TestOwner $cUser
	$cLocal = Join-Path $temp 'OtherClient\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory($cLocal)
	$cOld = New-OldLog $cLocal 'Old.log' 400
	$cNew = New-OldLog $cLocal 'New.log' 0
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $cData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $cLocal
	Assert-Equal $Script:SelfXLogState.Folder $cUser 'other place (client): the log goes to Logs\Users\<SID>'
	Assert-Equal (Test-Path -LiteralPath $cOld) $false 'other place (client): an old log in the profile folder is removed'
	Assert-Equal (Test-Path -LiteralPath $cNew) $true 'other place (client): a recent log in the profile folder stays'
	# The other place is missing: it is not created (terminal server: no Logs\Users\<SID>; client: no profile folder).
	$script:productType = 'ServerNT'
	$mData = Join-Path $temp 'Data-OtherMissing'
	[void][IO.Directory]::CreateDirectory((Join-Path $mData 'Logs\Users'))
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $mData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot (Join-Path $temp 'OtherMissing\SelfX\Logs')
	Assert-Equal (Test-Path -LiteralPath (Join-Path $mData "Logs\Users\$me")) $false 'other place (terminal server): a missing Logs\Users\<SID> is not created'
	$script:productType = 'WinNT'
	$mcData = Join-Path $temp 'Data-OtherMissingClient'
	$mcUser = Join-Path $mcData "Logs\Users\$me"
	[void][IO.Directory]::CreateDirectory($mcUser)
	Set-TestOwner $mcUser
	$mcLocal = Join-Path $temp 'OtherMissingClient\SelfX\Logs'
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $mcData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot $mcLocal
	Assert-Equal (Test-Path -LiteralPath (Split-Path -Parent $mcLocal)) $false 'other place (client): a missing profile folder is not created'
	# The other place is a junction: nothing is removed in its target.
	$script:productType = 'ServerNT'
	$jData = Join-Path $temp 'Data-OtherLink'
	[void][IO.Directory]::CreateDirectory((Join-Path $jData 'Logs\Users'))
	$jTarget = Join-Path $temp 'OtherLinkTarget'
	[void][IO.Directory]::CreateDirectory($jTarget)
	$jOld = New-OldLog $jTarget 'Old.log' 400
	New-TestJunction (Join-Path $jData "Logs\Users\$me") $jTarget
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $jData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot (Join-Path $temp 'OtherLink\SelfX\Logs')
	Assert-Equal (Test-Path -LiteralPath $jOld) $true 'other place: a junction as Logs\Users\<SID> is not followed, nothing removed in its target'
	$script:productType = 'WinNT'
	$jcLocalParent = Join-Path $temp 'OtherLinkClient'
	[void][IO.Directory]::CreateDirectory($jcLocalParent)
	$jcTarget = Join-Path $temp 'OtherLinkClientTarget'
	[void][IO.Directory]::CreateDirectory((Join-Path $jcTarget 'Logs'))
	$jcOld = New-OldLog (Join-Path $jcTarget 'Logs') 'Old.log' 400
	New-TestJunction (Join-Path $jcLocalParent 'SelfX') $jcTarget
	$jcData = Join-Path $temp 'Data-OtherLinkClient'
	$jcUser = Join-Path $jcData "Logs\Users\$me"
	[void][IO.Directory]::CreateDirectory($jcUser)
	Set-TestOwner $jcUser
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $jcData -ConfigPath (Join-Path $temp 'none.xml') -Mode User -LocalRoot (Join-Path $jcLocalParent 'SelfX\Logs')
	Assert-Equal (Test-Path -LiteralPath $jcOld) $true 'other place: a junction as SelfX of the profile folder is not followed, nothing removed in its target'
	# The machine branch touches neither user place.
	$sData = Join-Path $temp 'Data-OtherSystem'
	$sUser = Join-Path $sData "Logs\Users\$me"
	[void][IO.Directory]::CreateDirectory($sUser)
	$sUserOld = New-OldLog $sUser 'Old.log' 400
	$sLocal = Join-Path $temp 'OtherSystem\SelfX\Logs'
	[void][IO.Directory]::CreateDirectory($sLocal)
	$sLocalOld = New-OldLog $sLocal 'Old.log' 400
	foreach ($type in 'WinNT', 'ServerNT') {
		$script:productType = $type
		Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $sData -ConfigPath (Join-Path $temp 'none.xml') -Mode System -LocalRoot $sLocal
		Assert-Equal ((Test-Path -LiteralPath $sUserOld) -and (Test-Path -LiteralPath $sLocalOld)) $true "other place (system, $type): neither user place is touched"
	}

	# --- F1: the machine branch writes only into a data folder and Logs that no other account may change ----------------------
	# Folders of the test account with the rules of the temporary folder pass (this account counts as trusted, like SYSTEM in production).
	$fData = Join-Path $temp 'Data-F1'
	$fLogs = Join-Path $fData 'Logs'
	Initialize-SelfXLog -Component 'UserLogPlace' -DataRoot $fData -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ([bool]$Script:SelfXLogState -and $Script:SelfXLogState.Folder -eq $fLogs) $true 'F1: a new data folder of this account is used'
	Assert-Equal (Test-SelfXLogMachineFolder -Path $fData) $true 'F1: a folder of this account without foreign write rights passes'
	$fileInPlace = Join-Path $temp 'F1-File'
	[IO.File]::WriteAllText($fileInPlace, 'x')
	Assert-Equal (Test-SelfXLogMachineFolder -Path $fileInPlace) $false 'F1: a file is not a machine log folder'
	Assert-Equal (Test-SelfXLogMachineFolder -Path (Join-Path $temp 'F1-Missing')) $false 'F1: a missing folder is not a machine log folder'
	# Users (S-1-5-32-545) may change Logs: no log state, nothing written.
	$fAcl = Get-Item -LiteralPath $fLogs -Force
	$usersRule = New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), 'Modify', 'Allow')
	if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($fAcl) } else { $acl = $fAcl.GetAccessControl() }
	$acl.AddAccessRule($usersRule)
	if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($fAcl, $acl) } else { $fAcl.SetAccessControl($acl) }
	Assert-Equal (Test-SelfXLogMachineFolder -Path $fLogs) $false 'F1: Logs that Users may change does not pass'
	Initialize-SelfXLog -Component 'UserLogPlaceF1' -DataRoot $fData -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ($null -eq $Script:SelfXLogState) $true 'F1: Logs that Users may change: no log state'
	Write-SelfXLog 'must not be written'
	Assert-Equal (@(Get-ChildItem -LiteralPath $fLogs -Filter 'UserLogPlaceF1_*' -Force).Count) 0 'F1: Logs that Users may change: no file written'
	# The data folder is a junction: Logs is not created in the target and nothing is written.
	$fTarget = Join-Path $temp 'F1-Target'
	[void][IO.Directory]::CreateDirectory($fTarget)
	$fLink = Join-Path $temp 'Data-F1-Link'
	New-TestJunction $fLink $fTarget
	Initialize-SelfXLog -Component 'UserLogPlaceF1' -DataRoot $fLink -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ($null -eq $Script:SelfXLogState) $true 'F1: a data folder that is a junction: no log state'
	Assert-Equal (@(Get-ChildItem -LiteralPath $fTarget -Force).Count) 0 'F1: a data folder that is a junction: Logs is not created in the target'
	# Logs is a junction in a safe data folder: nothing is written into the target.
	$fData2 = Join-Path $temp 'Data-F1b'
	[void][IO.Directory]::CreateDirectory($fData2)
	$fLogs2 = Join-Path $fData2 'Logs'
	New-TestJunction $fLogs2 $fTarget
	Initialize-SelfXLog -Component 'UserLogPlaceF1' -DataRoot $fData2 -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ($null -eq $Script:SelfXLogState) $true 'F1: Logs that is a junction: no log state'
	Write-SelfXLog 'must not be written'
	Assert-Equal (@(Get-ChildItem -LiteralPath $fTarget -Force).Count) 0 'F1: Logs that is a junction: nothing written into the target'

	# --- Machine log on the open file: every line is checked again (folders before and after the open, the file at its handle) ----
	function Add-TestUsersModify([string]$Path) {
		$item = Get-Item -LiteralPath $Path -Force
		$rule = New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), 'Modify', 'Allow')
		if ($PSVersionTable.PSEdition -eq 'Core') { $acl = [System.IO.FileSystemAclExtensions]::GetAccessControl($item) } else { $acl = $item.GetAccessControl() }
		$acl.AddAccessRule($rule)
		if ($PSVersionTable.PSEdition -eq 'Core') { [System.IO.FileSystemAclExtensions]::SetAccessControl($item, $acl) } else { $item.SetAccessControl($acl) }
	}
	$hData = Join-Path $temp 'Data-Handle'
	$hLogs = Join-Path $hData 'Logs'
	Initialize-SelfXLog -Component 'HandleLog' -DataRoot $hData -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ([bool]$Script:SelfXLogState -and $Script:SelfXLogState.DataRoot -eq $hData) $true 'handle: the machine state keeps the data folder'
	Write-SelfXLog 'first line'
	$hFile = @(Get-ChildItem -LiteralPath $hLogs -Filter 'HandleLog_*' -Force)
	Assert-Equal $hFile.Count 1 'handle: a safe machine folder is written'
	$hPath = $hFile[0].FullName
	Assert-Equal ([IO.File]::ReadAllText($hPath) -match 'first line') $true 'handle: the first line is in the file'
	# Test-SelfXLogStream on an open file: a file of this account passes, a file that Users may change does not.
	$sFile = Join-Path $hLogs 'Stream.txt'
	[IO.File]::WriteAllText($sFile, 'x')
	$s = [IO.FileStream]::new($sFile, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
	try { Assert-Equal (Test-SelfXLogStream -Stream $s) $true 'handle: an open file of this account passes' } finally { $s.Dispose() }
	Add-TestUsersModify $sFile
	$s = [IO.FileStream]::new($sFile, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
	try { Assert-Equal (Test-SelfXLogStream -Stream $s) $false 'handle: an open file that Users may change does not pass' } finally { $s.Dispose() }
	# The log file itself gets a rule for Users: the next line is not appended.
	Add-TestUsersModify $hPath
	$before = (Get-Item -LiteralPath $hPath -Force).Length
	Write-SelfXLog 'must not be written'
	Assert-Equal (Get-Item -LiteralPath $hPath -Force).Length $before 'handle: a log file that Users may change is not appended to'
	[IO.File]::Delete($hPath)
	Write-SelfXLog 'after the file was removed'
	Assert-Equal ((Test-Path -LiteralPath $hPath) -and ([IO.File]::ReadAllText($hPath) -match 'after the file was removed')) $true 'handle: a new file of this account is written again'
	# Logs becomes changeable for Users after the start: nothing more is written.
	$before = (Get-Item -LiteralPath $hPath -Force).Length
	Add-TestUsersModify $hLogs
	Write-SelfXLog 'must not be written'
	Assert-Equal (Get-Item -LiteralPath $hPath -Force).Length $before 'handle: Logs that becomes changeable for Users after the start is not written'
	# Logs is replaced by a junction after the start: nothing is written into the target.
	$h2Data = Join-Path $temp 'Data-Handle2'
	$h2Logs = Join-Path $h2Data 'Logs'
	Initialize-SelfXLog -Component 'HandleLog' -DataRoot $h2Data -ConfigPath (Join-Path $temp 'none.xml') -Mode System
	Assert-Equal ([bool]$Script:SelfXLogState) $true 'handle: second machine folder is used'
	[IO.Directory]::Delete($h2Logs, $true)
	$h2Target = Join-Path $temp 'Handle-Target'
	[void][IO.Directory]::CreateDirectory($h2Target)
	New-TestJunction $h2Logs $h2Target
	Write-SelfXLog 'must not be written'
	Assert-Equal (@(Get-ChildItem -LiteralPath $h2Target -Force).Count) 0 'handle: Logs replaced by a junction after the start: nothing written into the target'
	# Static: in Write-SelfXLog the check of the open file comes before the first write to it.
	$logText = [IO.File]::ReadAllText((Join-Path $sources 'SelfXLog.ps1'))
	$writeBody = $logText.Substring($logText.IndexOf('function Write-SelfXLog'))
	$checkAt = $writeBody.IndexOf('Test-SelfXLogStream -Stream $stream')
	Assert-Equal ($checkAt -gt 0 -and $checkAt -lt $writeBody.IndexOf('$stream.Write(')) $true 'handle: Write-SelfXLog checks the open file before it writes'

	# --- Static: no SYSTEM part reads or follows a path in the profile --------------------------
	$commentless = {
		param([string]$Path)
		$text = [IO.File]::ReadAllText($Path)
		$text = [regex]::Replace($text, '(?s)<#.*?#>|/\*.*?\*/', '')
		return @($text -split '\r?\n' | Where-Object { $_.TrimStart() -notmatch '^(#|//)' })
	}
	# R5b-R (R7): every part that runs as SYSTEM. A file of the list that is missing is an error, never skipped.
	$systemFiles = @('Install.ps1', 'Uninstall.ps1', 'Sources\HealthStatus.ps1', 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1')
	# R7: the service is all .cs files of Service\SelfXService (partial files).
	$serviceParts = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File)
	Assert-True ($serviceParts.Count -gt 1) 'static: the parts of the service are found'
	$systemFiles += @($serviceParts | ForEach-Object { 'Service\SelfXService\' + $_.Name })
	$healthChecks = @(Get-ChildItem -LiteralPath (Join-Path $sources 'HealthChecks') -Filter '*.ps1' -File)
	Assert-True ($healthChecks.Count -gt 0) 'static: the check scripts of HealthChecks are found'
	$systemFiles += @($healthChecks | ForEach-Object { 'Sources\HealthChecks\' + $_.Name })
	foreach ($rel in $systemFiles) {
		$path = Join-Path $PSScriptRoot $rel
		Assert-True (Test-Path -LiteralPath $path -PathType Leaf) "static: $rel exists"
		if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
		$code = (& $commentless $path) -join "`n"
		Assert-True ($code -notmatch '(?i)LOCALAPPDATA|LocalApplicationData|SpecialFolder\.Local') "$rel (SYSTEM): does not use the local application data folder"
		# Collect-DeviceLogs.ps1 (Intune, before R5b) reads ProfileList: the last part of the path for its name filter and the creation time of the
		# profile root for the list of loaded profiles. It reads nothing below the root, which a user cannot replace. Checked line by line below.
		if ($rel -ne 'Sources\Scripts_to_run\Collect-DeviceLogs.ps1') { Assert-True ($code -notmatch '(?i)ProfileList|ProfileImagePath') "$rel (SYSTEM): does not read profile paths" }
	}
	$intuneCode = @(& $commentless (Join-Path $sources 'Scripts_to_run\Collect-DeviceLogs.ps1'))
	# Case sensitive: the variable is $path (lower case); $Path is the parameter of other helpers of the script.
	$pathLines = @($intuneCode | Where-Object { $_ -cmatch '\$path\b' })
	Assert-True ($pathLines.Count -gt 0) 'Collect-DeviceLogs (SYSTEM): the lines with the profile path are found'
	foreach ($line in $pathLines) {
		$allowed = ($line -match '^\s*\$path = \[string\]\(Get-ItemProperty -LiteralPath \$key\.PSPath[^)]*\)\.ProfileImagePath\s*$') -or
			($line -match '^\s*\$leaf = if \(\$path\) \{ Split-Path -Leaf \$path \} else \{ '''' \}\s*$') -or
			($line -match '^\s*if \(\$path -and \(Test-Path -LiteralPath \$path [^)]*\)\) \{ \$created = \(Get-Item -LiteralPath \$path -Force [^)]*\)\.CreationTime\.ToString\(''[^'']+''\) \}\s*$') -or
			($line -match '^\s*''[^'']*'' -f \$key\.PSChildName, \$path, \$created, ')
		Assert-True $allowed "Collect-DeviceLogs (SYSTEM): the profile path is only read from ProfileList, cut to its last part or asked for the creation time of the root ($($line.Trim()))"
	}
	Assert-True (($intuneCode -join "`n") -notmatch '(?i)(Get-ChildItem|Get-Content|Join-Path|ReadAll\w*|Copy-Item|Remove-Item)[^\r\n]*(?-i)\$path\b') 'Collect-DeviceLogs (SYSTEM): never reads, copies or deletes below the profile path'
	$collect = Join-Path $sources 'Scripts_to_run\SelfX_Device_CollectLogs.ps1'
	$collectCode = (& $commentless $collect) -join "`n"
	Assert-True ($collectCode -notmatch '(?i)LOCALAPPDATA|LocalApplicationData') 'CollectLogs (SYSTEM): does not use the local application data folder'
	foreach ($m in [regex]::Matches($collectCode, '(?i)ProfileImagePath[^\r\n]*')) {
		Assert-True ($m.Value -match '(?i)Split-Path -Leaf|\.ProfileImagePath\)?\s*$|Get-ItemProperty') 'CollectLogs (SYSTEM): the profile path is only used for its last name part'
	}
	Assert-True ($collectCode -notmatch '(?i)(Get-ChildItem|Get-Content|Join-Path|ReadAll\w*|Test-Path)[^\r\n]*\$profilePath') 'CollectLogs (SYSTEM): never reads below the profile path'
	# The machine branch of Initialize-SelfXLog does not call the local folder function.
	$logCode = (& $commentless (Join-Path $sources 'SelfXLog.ps1')) -join "`n"
	$machineBranch = [regex]::Match($logCode, '(?s)if \(\$system\) \{.*?\} else \{')
	Assert-True ($machineBranch.Success -and $machineBranch.Value -notmatch 'LocalRoot|Get-SelfXLocalLogFolder') 'SelfXLog.ps1: the SYSTEM branch does not touch the profile folder'
} finally {
	$env:LOCALAPPDATA = $oldLocal
	foreach ($j in $junctions) { try { if (Test-Path -LiteralPath $j) { [IO.Directory]::Delete($j) } } catch { } }
	try { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue } catch { }
}
if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
