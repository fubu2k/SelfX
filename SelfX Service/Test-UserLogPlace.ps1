<#
.SYNOPSIS
    Test of the place of the user log (R5b, T6): terminal server = %LOCALAPPDATA%\SelfX\Logs first, client = ProgramData\SelfX\Logs\Users first.

.DESCRIPTION
    Checks the order of the places per mode (the product type of Windows is mocked: WinNT, ServerNT, LanmanNT, empty), the writer
    (Initialize-SelfXLog, Write-SelfXLog) per mode and its fallback, the folder checks of Get-SelfXLocalLogFolder (a junction as the folder
    or as its parent is rejected, a folder owned by someone else is rejected, a missing folder is created), the housekeeping of the new place,
    and that no SYSTEM part (Install.ps1, Uninstall.ps1, SelfXService.cs, the machine branch of SelfXLog.ps1) reads or follows a path in the
    profile of a user. Everything is written into a temporary folder; nothing on the device is changed. Context: user (development PC, CI).

.NOTES
    Name    : Test-UserLogPlace.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.0.0

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-04  fubu2k  R5b: first version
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

	# --- Get-SelfXLocalLogFolder ----------------------------------------------------------------
	$root = Join-Path $temp 'P1\SelfX\Logs'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me) $root 'local folder: created below an existing profile and returned'
	Assert-True (Test-Path -LiteralPath $root -PathType Container) 'local folder: exists after the call'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $me) $root 'local folder: a second call returns the same folder'
	# A folder owned by somebody else is not used (the owner of the test folder is the current user or the administrators).
	$ownerSid = (Get-Acl -LiteralPath $root).GetOwner([Security.Principal.SecurityIdentifier]).Value
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid 'S-1-5-21-1-2-3-9999') $(if ($ownerSid -in @('S-1-5-32-544', 'S-1-5-18')) { $root } else { $null }) 'local folder: an owner that is neither the user nor an administrator is rejected'
	Assert-Equal (Get-SelfXLocalLogFolder -Root $root -Sid $ownerSid) $root 'local folder: the owner is accepted'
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
		Assert-Equal $Script:SelfXLogState.Folder (Join-Path $sysData 'Logs') "system ($type): the log goes to ProgramData\SelfX\Logs"
		Assert-Equal (Test-Path -LiteralPath (Split-Path -Parent (Split-Path -Parent $sysLocal))) $false "system ($type): the profile folder is neither read nor created"
	}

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

	# --- Static: no SYSTEM part reads or follows a path in the profile --------------------------
	$commentless = {
		param([string]$Path)
		$text = [IO.File]::ReadAllText($Path)
		$text = [regex]::Replace($text, '(?s)<#.*?#>|/\*.*?\*/', '')
		return @($text -split '\r?\n' | Where-Object { $_.TrimStart() -notmatch '^(#|//)' })
	}
	foreach ($rel in 'Install.ps1', 'Uninstall.ps1', 'Service\SelfXService.cs', 'Sources\SelfXService.ps1') {
		$path = Join-Path $PSScriptRoot $rel
		if (-not (Test-Path -LiteralPath $path)) { continue }
		$code = (& $commentless $path) -join "`n"
		Assert-True ($code -notmatch '(?i)LOCALAPPDATA|LocalApplicationData|SpecialFolder\.Local') "$rel (SYSTEM): does not use the local application data folder"
		Assert-True ($code -notmatch '(?i)ProfileList|ProfileImagePath') "$rel (SYSTEM): does not read profile paths"
	}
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
