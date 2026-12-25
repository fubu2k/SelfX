<#
.SYNOPSIS
    Tests the handle-based delete helper of SelfXService.exe (/removetree:, /cleandata:, /securedata:; class SafeTree).

.DESCRIPTION
    Install.ps1 and Uninstall.ps1 delete folders as SYSTEM that users can write to (Logs\Users\<SID>). The helper opens every
    entry once without following links and deletes through that handle. This test checks in a temporary folder that
    junctions are removed and never followed (also when swapped while the helper runs), that read-only files and long paths are
    deleted, that /cleandata: keeps trusted entries and deletes foreign-owned ones, and that wrong arguments are refused.
    /securedata: (F1, data folder of Install.ps1): a held folder that must be replaced is refused unchanged, a junction is removed and
    its target neither locked nor cleaned, and the source decides through one handle (static); the rest needs administrator rights and
    is in Test-InstallBinaries.ps1.
    /cleanold: (free up space, SelfX_Device_FreeSpace.ps1) is tested through /cleanoldpath: in the temporary folder only; the fixed
    folders (Windows\Temp, Intune content) are never cleaned by this test, only their names are checked.
    The helper is Bin\SelfXService.exe of the package (build it with tools\Build-SelfXBinaries.ps1) or the file named in
    SELFX_TEST_SAFEDELETE_EXE. Without it the test is skipped, unless SELFX_REQUIRE_BIN=1 (CI after the build): then it fails.
    No administrator rights are needed. Files are created only in a temporary folder.
    Windows PowerShell 5.1 or PowerShell 7: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-SafeDelete.ps1

.NOTES
    Name    : Test-SafeDelete.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.11
    Exit code: 0 = all checks passed (or skipped), 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               /cleanold: and /cleanoldpath: (free up space): only old entries, links deleted and never followed,
                                              also while folders are swapped for junctions; fixed folder names only; wrong arguments refused.
    3.1.0    2026-11-28  fubu2k               Race 9: empty folders are turned into junctions in place (FSCTL_SET_REPARSE_POINT on the open
                                              folder, no rename) while /removetree: and /cleanold: run; the outside folder must stay intact.
    3.1.0    2026-11-28  fubu2k               Static checks of the relative open (listing through the folder handle, NtCreateFile with RootDirectory).
    3.1.1    2026-12-03  fubu2k               R1: CleanRunFiles (run files of the debug mode) is the fifth caller of OpenChild.
    3.1.2    2026-12-05  fubu2k               R7: the helper is read from Service\SelfXService\SafeTree.cs, the fixed folders from all files of
                                              the service (partial files)
    3.1.3    2026-12-06  fubu2k               F1: /securedata: wrong arguments, a held folder of another owner (refused, unchanged), a junction as the data
                                              folder (target neither locked nor cleaned), one handle for every decision (static)
    3.1.4    2026-12-06  fubu2k               F17: a file and a folder of a trusted owner held open without share-delete are kept without an error; an
                                              entry to remove that is held in a folder that a user may change is kept and named (INUSE), the other
                                              entries go; the first open of an entry has no DELETE (static)
    3.1.5    2026-12-06  fubu2k               Line endings are LF again; the two F17 patterns use \n and \r?\n instead of line breaks in the text, so the
                                              checks do not depend on the line endings of the checkout
    3.1.6    2026-12-08  fubu2k               F9: /cleanspool (print queue) through /cleanspoolpath: in the temporary folder: only *.SPL and *.SHD, links, sub folders and
                                              other files stay, a file in use, a junction as the folder or in its path, wrong arguments, oplocks
    3.1.7    2026-12-08  fubu2k               /cleanold: with oplocks: a file held with a batch oplock and a held sub folder do not make the helper wait;
                                              a helper that waits (read-handle oplock) can be ended; time limit of the helper
    3.1.8    2026-12-13  fubu2k               F32: /cleandata: without /trusted: (Uninstall.ps1 -RemoveLogs) deletes every entry, also of the account of the
                                              test, removes a link without following it and keeps the folder itself
    3.1.9    2026-12-13  fubu2k               F27: SafeTree.CleanReportFolder (report housekeeping of the service) opens the folder of a user and its
                                              reports with OpenChild (static count 10)
    3.1.10   2026-12-13  fubu2k               F25: a folder of a user held without sharing that the user may only read is kept and named; without a
                                              rule of another account it stays an error; F24: static check of the time limit of the helper
    3.1.11   2026-12-25  fubu2k               /cleanold: does not wait for a read-handle oplock on a file either, also one of a handle that only reads
                                              attributes
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

$exe = $env:SELFX_TEST_SAFEDELETE_EXE
if (-not $exe) { $exe = Join-Path $PSScriptRoot 'Bin\SelfXService.exe' }
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
	if ($env:SELFX_REQUIRE_BIN -eq '1') { Write-Output "FAIL: $exe is missing."; exit 1 }
	Write-Output "Skipped: $exe is missing (build it with tools\Build-SelfXBinaries.ps1)."
	exit 0
}

function Invoke-Helper([string[]]$Arguments) {
	$out = @(& $exe @Arguments 2>&1 | ForEach-Object { "$_" })
	[pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n"); Ok = (($out -contains 'SELFX-SAFEDELETE-OK') -and $LASTEXITCODE -eq 0) }
}
function New-TestJunction($Link, $Target) { $null = & cmd.exe /c mklink /J "`"$Link`"" "`"$Target`"" 2>&1; if ($LASTEXITCODE -ne 0) { throw "mklink failed for '$Link'." } }
function Remove-TestJunction($Link) { try { [IO.Directory]::Delete($Link) } catch {} }

$temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXSafeDeleteTests-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
	$outside = Join-Path $temp 'Outside'
	[void][IO.Directory]::CreateDirectory((Join-Path $outside 'Sub'))
	[IO.File]::WriteAllText((Join-Path $outside 'secret.log'), 'must survive')
	[IO.File]::WriteAllText((Join-Path $outside 'Sub\deep.txt'), 'must survive too')
	function Test-OutsideIntact($Message) {
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $outside 'secret.log'))) 'must survive' "$Message : outside file intact"
		Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'Sub\deep.txt')) $true "$Message : outside subfolder intact"
	}

	# 1. Tree with a junction to the outside folder, a read-only file and a long path.
	$tree = Join-Path $temp 'Tree1'
	$user = Join-Path $tree 'Logs\Users\S-1-5-21-1-2-3-1001'
	[void][IO.Directory]::CreateDirectory($user)
	[IO.File]::WriteAllText((Join-Path $user 'a.log'), 'x')
	(Get-Item -LiteralPath (Join-Path $user 'a.log')).IsReadOnly = $true
	New-TestJunction (Join-Path $user 'Link') $outside
	$long = $user
	1..14 | ForEach-Object { $long = Join-Path $long ('segment_number_' + ('x' * 20) + $_) }
	[void][IO.Directory]::CreateDirectory('\\?\' + $long)
	[IO.File]::WriteAllText('\\?\' + (Join-Path $long 'deep.log'), 'x')
	Assert-Equal ($long.Length -gt 260) $true 'Setup: the path is longer than 260 characters'
	$r = Invoke-Helper @("/removetree:$tree")
	Assert-Equal $r.Ok $true "removetree: result ok ($($r.Output))"
	Assert-Equal (Test-Path -LiteralPath $tree) $false 'removetree: tree is gone (read-only file, long path, link)'
	Test-OutsideIntact 'removetree with a junction inside'

	# 2. The folder itself is a junction: only the link is removed.
	$linkRoot = Join-Path $temp 'Reports'
	New-TestJunction $linkRoot $outside
	$r = Invoke-Helper @("/removetree:$linkRoot")
	Assert-Equal $r.Ok $true "removetree on a junction: result ok ($($r.Output))"
	Assert-Equal (Test-Path -LiteralPath $linkRoot) $false 'removetree on a junction: link is gone'
	Test-OutsideIntact 'removetree on a junction'

	# 3. A missing folder is no error.
	Assert-Equal (Invoke-Helper @("/removetree:$(Join-Path $temp 'DoesNotExist')")).Ok $true 'removetree: a missing folder is no error'

	# 4. A link in a parent folder: refused, nothing deleted in the target.
	$parentLink = Join-Path $temp 'ParentLink'
	New-TestJunction $parentLink $outside
	$r = Invoke-Helper @("/removetree:$(Join-Path $parentLink 'Sub')")
	Assert-Equal $r.Ok $false 'removetree behind a link in the path: refused'
	Remove-TestJunction $parentLink
	Test-OutsideIntact 'removetree behind a link in the path'

	# 5. Wrong arguments.
	Assert-Equal (Invoke-Helper @('/removetree:relative\path')).Code 2 'removetree: a relative path is refused (exit code 2)'
	Assert-Equal (Invoke-Helper @('/removetree:\\server\share\x')).Code 2 'removetree: a UNC path is refused (exit code 2)'
	Assert-Equal (Invoke-Helper @('/removetree:C:\')).Code 2 'removetree: a drive root is refused (exit code 2)'
	Assert-Equal (Invoke-Helper @("/cleandata:$temp", '/trusted:not-a-sid')).Code 2 'cleandata: an invalid SID is refused'
	Assert-Equal (Invoke-Helper @("/cleandata:$temp", '/trusted:S-1-5-18', '/skip:..\x')).Code 2 'cleandata: /skip: with .. is refused'

	# 6. cleandata: trusted owner kept, foreign owner deleted, links deleted, user area not entered, root kept.
	$data = Join-Path $temp 'Data'
	[void][IO.Directory]::CreateDirectory((Join-Path $data 'Logs\Users\S-1-5-21-1-2-3-1001'))
	[void][IO.Directory]::CreateDirectory((Join-Path $data 'Cache'))
	[IO.File]::WriteAllText((Join-Path $data 'Cache\Health.json'), '{}')
	[IO.File]::WriteAllText((Join-Path $data 'Logs\Users\S-1-5-21-1-2-3-1001\u.log'), 'x')
	New-TestJunction (Join-Path $data 'Logs\evil') $outside
	# Owner of the new files: the user, or the group Administrators when an elevated administrator creates them.
	$me = (Get-Acl -LiteralPath (Join-Path $data 'Cache\Health.json')).GetOwner([Security.Principal.SecurityIdentifier]).Value
	$r = Invoke-Helper @("/cleandata:$data", "/trusted:$me", '/skip:Logs\Users')
	Assert-Equal $r.Ok $true "cleandata: result ok ($($r.Output))"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Logs\evil')) $false 'cleandata: link is removed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Cache\Health.json')) $true 'cleandata: entry of a trusted owner is kept'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Logs\Users\S-1-5-21-1-2-3-1001\u.log')) $true 'cleandata: the user area is not entered'
	Test-OutsideIntact 'cleandata with a junction'
	$r = Invoke-Helper @("/cleandata:$data", '/trusted:S-1-5-18', '/skip:Logs\Users')
	Assert-Equal $r.Ok $true 'cleandata: result ok (no trusted match)'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Cache')) $false 'cleandata: foreign-owned folder with content is deleted'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $data 'Logs')) $false 'cleandata: foreign-owned Logs (with the user area) is deleted'
	Assert-Equal (Test-Path -LiteralPath $data -PathType Container) $true 'cleandata: the folder itself is kept'
	$r = Invoke-Helper @("/cleandata:$(Join-Path $temp 'Data')", "/trusted:$me")
	Assert-Equal $r.Ok $true 'cleandata on an empty folder'
	# F32: /cleandata: without /trusted: (Uninstall.ps1 -RemoveLogs, after /securedata:) keeps no owner: every entry below the folder is
	# deleted, also one of the account of this test, a link itself and never its target; the folder itself stays.
	$emptied = Join-Path $temp 'Emptied'
	[void][IO.Directory]::CreateDirectory((Join-Path $emptied 'Logs\Runs'))
	[IO.File]::WriteAllText((Join-Path $emptied 'Logs\Runs\run.log'), 'x')
	[IO.File]::WriteAllText((Join-Path $emptied 'Logs\Uninstall.log'), 'x')
	New-TestJunction (Join-Path $emptied 'Logs\evil') $outside
	$r = Invoke-Helper @("/cleandata:$emptied")
	Assert-Equal $r.Ok $true "F32 cleandata without /trusted: result ok ($($r.Output))"
	Assert-Equal "$(Test-Path -LiteralPath $emptied -PathType Container)|$(@(Get-ChildItem -LiteralPath $emptied -Force).Count)" 'True|0' 'F32 cleandata without /trusted: every entry is deleted, the folder itself stays'
	Test-OutsideIntact 'F32 cleandata without /trusted: with a junction'

	# 6a. F17: a user holds an entry open without share-delete (a report of their own, opened in a program). An entry of a trusted owner
	# is kept without an error; an entry to remove in a folder that a user may change (here: the account of the test is not trusted, and
	# the folder gives it full control) is kept and named, the other entries are removed, and the result stays ok.
	$busy = Join-Path $temp 'Busy'
	[void][IO.Directory]::CreateDirectory((Join-Path $busy 'Reports\S-1-5-21-1-2-3-1001'))
	$report = Join-Path $busy 'Reports\S-1-5-21-1-2-3-1001\DeviceLogs-PC-1-20261206-101010.zip'
	[IO.File]::WriteAllText($report, 'report')
	$stream = [IO.File]::Open($report, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
	try { $r = Invoke-Helper @("/cleandata:$busy", "/trusted:$me") } finally { $stream.Dispose() }
	Assert-Equal "$($r.Ok)/$($r.Output -match 'INUSE')" 'True/False' "F17: a held file of a trusted owner is kept without an error ($($r.Output))"
	Assert-Equal (Test-Path -LiteralPath $report) $true 'F17: the held file of a trusted owner stays'
	Push-Location -LiteralPath (Join-Path $busy 'Reports\S-1-5-21-1-2-3-1001')
	try { $r = Invoke-Helper @("/cleandata:$busy", "/trusted:$me") } finally { Pop-Location }
	Assert-Equal "$($r.Ok)/$($r.Output -match 'INUSE')" 'True/False' "F17: a held folder of a trusted owner is kept and cleaned without an error ($($r.Output))"
	[IO.File]::WriteAllText((Join-Path $busy 'other.txt'), 'x')
	$stream = [IO.File]::Open($report, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
	try { $r = Invoke-Helper @("/cleandata:$busy", '/trusted:S-1-5-99-1') } finally { $stream.Dispose() }
	Assert-Equal $r.Ok $true "F17: an entry in use in a folder that a user may change does not stop the clean-up ($($r.Output))"
	Assert-Equal ($r.Output -match [regex]::Escape("SELFX-SAFEDELETE-INUSE: $report")) $true "F17: the entry in use is named ($($r.Output))"
	Assert-Equal "$(Test-Path -LiteralPath $report)/$(Test-Path -LiteralPath (Join-Path $busy 'other.txt'))" 'True/False' 'F17: the entry in use stays, the other entry is removed'
	$r = Invoke-Helper @("/cleandata:$busy", '/trusted:S-1-5-99-1')
	Assert-Equal "$($r.Ok)/$(Test-Path -LiteralPath (Join-Path $busy 'Reports'))" 'True/False' "F17: once it is closed, the entry is removed ($($r.Output))"

	# 6a2. F25: the user of Reports\<SID> may only read the folder (Guests here, not trusted) and holds it open without any sharing, so it
	# cannot be listed. It is kept and named; the clean-up goes on. The same folder that only trusted accounts may open stays an error.
	if (-not ('SelfXTestHoldFolder' -as [type])) {
		Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestHoldFolder
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    // FILE_LIST_DIRECTORY, no sharing at all, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS (a folder).
    public static SafeFileHandle Hold(string path) { return CreateFileW(path, 0x1, 0, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero); }
}
'@
	}
	$f25 = Join-Path $temp 'Busy25'
	$f25User = Join-Path $f25 'Reports\S-1-5-21-1-2-3-1002'
	[void][IO.Directory]::CreateDirectory($f25User)
	[IO.File]::WriteAllText((Join-Path $f25 'other.txt'), 'x')
	# The folders above give only the account of the test any right (the temporary folder of the runner gives SYSTEM and the
	# administrators more), each set explicitly, so only the rule on the folder of the user decides. Trusted: the owner of the files of
	# this test ($me, the group Administrators when the test runs elevated) and the account of the test (owner of new folders).
	$f25Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$f25Trusted = "/trusted:$me;$f25Sid"
	$icacls = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	foreach ($f25Folder in @($f25, (Join-Path $f25 'Reports'))) { & $icacls $f25Folder /inheritance:r /grant:r "*$($me):(OI)(CI)F" "*$($f25Sid):(OI)(CI)F" | Out-Null }
	& $icacls $f25User /inheritance:r /grant:r "*$($me):(OI)(CI)F" "*$($f25Sid):(OI)(CI)F" '*S-1-5-32-546:(OI)(CI)RX' | Out-Null
	$held = [SelfXTestHoldFolder]::Hold($f25User)
	try {
		Assert-Equal $held.IsInvalid $false 'F25: the test holds the folder of the user without sharing'
		$r = Invoke-Helper @("/cleandata:$f25", $f25Trusted)
	} finally { $held.Dispose() }
	Assert-Equal $r.Ok $true "F25: a held folder that its user may only read does not stop the clean-up ($($r.Output))"
	Assert-Equal ($r.Output -match [regex]::Escape("SELFX-SAFEDELETE-INUSE: $f25User")) $true "F25: the held folder is named ($($r.Output))"
	& $icacls $f25User /remove:g '*S-1-5-32-546' | Out-Null
	$held = [SelfXTestHoldFolder]::Hold($f25User)
	try { $r = Invoke-Helper @("/cleandata:$f25", $f25Trusted) } finally { $held.Dispose() }
	Assert-Equal $r.Ok $false "F25: a held folder that only trusted accounts may open stays an error ($($r.Output))"

	# 6b. F1, /securedata: (the data folder of Install.ps1). A folder can get the owner Administrators only with administrator rights, so
	#     a run without them checks what needs no such right; Test-InstallBinaries.ps1 runs Initialize-SelfXDataFolder with them.
	$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
	$mySid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	Assert-Equal (Invoke-Helper @("/securedata:$(Join-Path $temp 'SecureNone')")).Code 2 'securedata: without /trusted: refused (every data folder would be replaced)'
	Assert-Equal (Invoke-Helper @("/securedata:$(Join-Path $temp 'SecureNone')", '/trusted:not-a-sid')).Code 2 'securedata: an invalid SID is refused'
	Assert-Equal (Invoke-Helper @('/securedata:relative\path', '/trusted:S-1-5-18')).Code 2 'securedata: a relative path is refused'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $temp 'SecureNone')) $false 'securedata: a refused call creates nothing'
	# A folder of an owner that is not trusted, held open without share-delete (the working folder of the helper, as a user process could
	# hold it): it cannot be replaced, so the call fails and nothing is changed; its rights are not set either.
	$held = Join-Path $temp 'SecureHeld'
	[void][IO.Directory]::CreateDirectory((Join-Path $held 'Cache'))
	[IO.File]::WriteAllText((Join-Path $held 'Cache\Health.json'), '{}')
	$heldSddl = (Get-Acl -LiteralPath $held).Sddl
	Push-Location -LiteralPath $held
	try { $r = Invoke-Helper @("/securedata:$held", '/trusted:S-1-5-99-1') } finally { Pop-Location }
	Assert-Equal "$($r.Code)/$($r.Output -match 'in use: it cannot be replaced')" '1/True' "securedata: a held folder of an owner that is not trusted is refused ($($r.Output))"
	Assert-Equal (Test-Path -LiteralPath (Join-Path $held 'Cache\Health.json')) $true 'securedata: the held folder keeps its content'
	Assert-Equal ((Get-Acl -LiteralPath $held).Sddl) $heldSddl 'securedata: the held folder keeps its owner and rights'
	# The data folder is a junction to a folder that the list would keep (owner and every writer trusted): the decision is taken on the
	# link itself, so only the link is removed; the target is neither locked nor cleaned (its own link stays). With administrator rights
	# a new real folder takes the place of the link; without them it cannot get the owner Administrators and the call fails.
	$secureTarget = Join-Path $temp 'SecureTarget'
	[void][IO.Directory]::CreateDirectory($secureTarget)
	New-TestJunction (Join-Path $secureTarget 'inner') $outside
	$secureTargetSddl = (Get-Acl -LiteralPath $secureTarget).Sddl
	$secureLink = Join-Path $temp 'SecureLink'
	New-TestJunction $secureLink $secureTarget
	$r = Invoke-Helper @("/securedata:$secureLink", "/trusted:$me;$mySid;S-1-5-18;S-1-5-32-544")
	Assert-Equal $r.Ok $isAdmin "securedata on a junction: result ok only with administrator rights ($($r.Output))"
	Assert-Equal ((Test-Path -LiteralPath $secureLink) -and -not ([IO.File]::GetAttributes($secureLink) -band [IO.FileAttributes]::ReparsePoint)) $isAdmin 'securedata on a junction: the link is gone (with administrator rights a real folder is there)'
	Assert-Equal ((Get-Acl -LiteralPath $secureTarget).Sddl) $secureTargetSddl 'securedata on a junction: rights of the target are unchanged'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $secureTarget 'inner')) $true 'securedata on a junction: the target is not cleaned'
	Test-OutsideIntact 'securedata on a junction'

	# 7. A user swaps folders for junctions while the helper runs: the outside folder must stay intact in every case.
	$race = Join-Path $temp 'Race'
	$count = 150
	1..$count | ForEach-Object {
		$dir = Join-Path $race "d$_"
		[void][IO.Directory]::CreateDirectory($dir)
		1..5 | ForEach-Object { [IO.File]::WriteAllText((Join-Path $dir "f$_.txt"), 'x') }
	}
	1..30 | ForEach-Object { [IO.File]::WriteAllText((Join-Path $outside "keep$_.txt"), 'keep') }
	$attacker = Start-Job -ArgumentList $race, $outside, $count -ScriptBlock {
		param($race, $outside, $count)
		$end = (Get-Date).AddSeconds(25)
		while ((Get-Date) -lt $end) {
			1..$count | ForEach-Object {
				$dir = Join-Path $race "d$_"; $moved = $dir + '.old'
				try {
					# Folder -> junction to the outside -> folder again, over and over (the swap that a check-then-delete would miss).
					[IO.Directory]::Move($dir, $moved)
					$null = & cmd.exe /c mklink /J "`"$dir`"" "`"$outside`"" 2>&1
					[IO.Directory]::Delete($dir)
					[IO.Directory]::Move($moved, $dir)
				} catch {}
			}
		}
	}
	Start-Sleep -Milliseconds 300
	$r = Invoke-Helper @("/removetree:$race")
	Stop-Job $attacker -ErrorAction SilentlyContinue; Remove-Job $attacker -Force -ErrorAction SilentlyContinue
	$kept = @(1..30 | Where-Object { Test-Path -LiteralPath (Join-Path $outside "keep$_.txt") }).Count
	Assert-Equal $kept 30 "race: all files of the outside folder are intact (helper exit code $($r.Code))"
	Test-OutsideIntact 'race'

	# 8. /cleanold: deletes only entries whose newest time (creation, write, change) is older than /minage:. Links are deleted
	#    themselves when they are old and never followed; a folder is deleted only when it is old and empty afterwards.
	#    The times are set on a handle (FILE_BASIC_INFO), the only way to set the change time; this code exists only in the test.
	if (-not ('SelfXTestFileTimes' -as [type])) {
		Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestFileTimes
{
    [StructLayout(LayoutKind.Sequential)]
    struct FILE_BASIC_INFO { public long CreationTime; public long LastAccessTime; public long LastWriteTime; public long ChangeTime; public uint FileAttributes; }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetFileInformationByHandle(SafeFileHandle handle, int infoClass, ref FILE_BASIC_INFO info, uint size);
    public static void SetAll(string path, DateTime utc)
    {
        // FILE_WRITE_ATTRIBUTES, share read/write/delete, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT (a link itself).
        using (SafeFileHandle handle = CreateFileW(@"\\?\" + path, 0x100, 7, IntPtr.Zero, 3, 0x02000000 | 0x00200000, IntPtr.Zero))
        {
            if (handle.IsInvalid) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
            FILE_BASIC_INFO info = new FILE_BASIC_INFO();
            long time = utc.ToFileTimeUtc();
            info.CreationTime = time; info.LastAccessTime = time; info.LastWriteTime = time; info.ChangeTime = time;
            if (!SetFileInformationByHandle(handle, 0, ref info, (uint)Marshal.SizeOf(typeof(FILE_BASIC_INFO)))) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        }
    }
}
'@
	}
	$oldTime = [datetime]::UtcNow.AddDays(-30)
	function Set-TestOld([string[]]$Paths) { foreach ($path in $Paths) { [SelfXTestFileTimes]::SetAll($path, $oldTime) } }
	function Invoke-CleanOld([string[]]$Arguments) {
		$out = @(& $exe @Arguments 2>&1 | ForEach-Object { "$_" })
		$line = @($out | Where-Object { $_ -match '^SELFX-CLEANOLD-OK removed=\d+ kept=\d+ bytes=\d+$' }) | Select-Object -First 1
		[pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n"); Ok = ([bool]$line -and $LASTEXITCODE -eq 0); Line = "$line" }
	}

	$aged = Join-Path $temp 'Aged'
	foreach ($folder in 'Mixed', 'OldEmpty', 'OldTree\Sub') { [void][IO.Directory]::CreateDirectory((Join-Path $aged $folder)) }
	foreach ($file in 'old.txt', 'new.txt', 'Mixed\old.txt', 'Mixed\new.txt', 'OldTree\Sub\old2.txt') { [IO.File]::WriteAllText((Join-Path $aged $file), 'x' * 100) }
	New-TestJunction (Join-Path $aged 'OldLink') $outside
	New-TestJunction (Join-Path $aged 'NewLink') $outside
	# Old content of the outside folder: it would be deleted if a link were followed.
	Set-TestOld @((Join-Path $outside 'secret.log'), (Join-Path $outside 'Sub\deep.txt'), (Join-Path $outside 'Sub'))
	# Children first: a new entry changes the times of its folder.
	Set-TestOld @((Join-Path $aged 'old.txt'), (Join-Path $aged 'Mixed\old.txt'), (Join-Path $aged 'OldTree\Sub\old2.txt'), (Join-Path $aged 'OldTree\Sub'),
		(Join-Path $aged 'OldTree'), (Join-Path $aged 'OldEmpty'), (Join-Path $aged 'OldLink'), (Join-Path $aged 'Mixed'))
	$r = Invoke-CleanOld @("/cleanoldpath:$aged", '/minage:7')
	Assert-Equal $r.Ok $true "cleanold: result ok ($($r.Output))"
	Assert-Equal $r.Line 'SELFX-CLEANOLD-OK removed=7 kept=1 bytes=300' 'cleanold: counts (3 files of 100 bytes, 3 folders, 1 link removed; the old folder with a new file kept)'
	$left = @(Get-ChildItem -LiteralPath $aged -Recurse -Force | ForEach-Object { $_.FullName.Substring($aged.Length + 1) } | Sort-Object)
	Assert-Equal ($left -join ',') 'Mixed,Mixed\new.txt,new.txt,NewLink' 'cleanold: only old entries are deleted; a folder with a new entry and a new link stay'
	Test-OutsideIntact 'cleanold with old and new junctions'
	$r = Invoke-CleanOld @("/cleanoldpath:$aged", '/minage:7')
	# Deleting Mixed\old.txt changed the times of Mixed: the folder is new now and is not touched any more.
	Assert-Equal $r.Line 'SELFX-CLEANOLD-OK removed=0 kept=0 bytes=0' 'cleanold: a second run deletes nothing more'

	# The folder itself is a junction or lies behind one: refused, nothing deleted in the target.
	$rootLink = Join-Path $temp 'CleanRootLink'
	New-TestJunction $rootLink $outside
	$r = Invoke-CleanOld @("/cleanoldpath:$rootLink", '/minage:1')
	Assert-Equal "$($r.Code)/$($r.Ok)" '1/False' 'cleanold: a folder that is a junction is refused'
	$r = Invoke-CleanOld @("/cleanoldpath:$(Join-Path $rootLink 'Sub')", '/minage:1')
	Assert-Equal "$($r.Code)/$($r.Ok)" '1/False' 'cleanold: a folder behind a junction is refused'
	Remove-TestJunction $rootLink
	Test-OutsideIntact 'cleanold on and behind a junction'
	$r = Invoke-CleanOld @("/cleanoldpath:$(Join-Path $temp 'DoesNotExist')", '/minage:7')
	Assert-Equal $r.Line 'SELFX-CLEANOLD-OK removed=0 kept=0 bytes=0' 'cleanold: a missing folder is no error'

	# Wrong arguments: unknown or differently written folder names, both modes at once, invalid ages, no path for the test mode.
	foreach ($case in @(@('/cleanold:Windows', '/minage:7'), @('/cleanold:windowstemp', '/minage:7'), @('/cleanold:..\WindowsTemp', '/minage:7'),
		@('/cleanold:C:\Windows\Temp', '/minage:7'), @('/cleanold:WindowsTemp', "/cleanoldpath:$aged", '/minage:7'),
		@('/cleanold:WindowsTemp', '/minage:0'), @('/cleanold:WindowsTemp', '/minage:366'), @('/cleanold:WindowsTemp', '/minage:abc'),
		@('/cleanold:WindowsTemp', '/minage:-1'), @('/cleanold:WindowsTemp'), @('/cleanoldpath:relative\path', '/minage:7'),
		@('/cleanoldpath:\\server\share\x', '/minage:7'), @('/cleanoldpath:C:\', '/minage:7'))) {
		Assert-Equal (Invoke-CleanOld $case).Code 2 "cleanold: refused with exit code 2 ($($case -join ' '))"
	}
	# The fixed folder names exist in the helper (checked without running it on them).
	# R7: the service is all .cs files of Service\SelfXService (the fixed folders are in SafeTree.cs; every file is read).
	$serviceSource = (@(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService') -Filter '*.cs' -File | Sort-Object Name | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
	foreach ($key in 'WindowsTemp', 'ImeIncoming', 'ImeStaging', 'ImeCache') {
		Assert-Equal ($serviceSource -match "case `"$key`": return ") $true "cleanold: fixed folder $key is defined in the helper"
	}
	Assert-Equal ($serviceSource -match 'identity\.IsSystem\) \{ Console\.WriteLine\("SELFX-CLEANOLD-ERROR: /cleanoldpath: is refused for SYSTEM') $true 'cleanold: the test mode is refused for SYSTEM'

	# A user swaps folders for junctions while /cleanold: runs: the old files of the outside folder must stay intact.
	$oldRace = Join-Path $temp 'OldRace'
	$oldCount = 80
	$racePaths = New-Object System.Collections.Generic.List[string]
	1..$oldCount | ForEach-Object {
		$dir = Join-Path $oldRace "d$_"
		[void][IO.Directory]::CreateDirectory($dir)
		1..3 | ForEach-Object { $file = Join-Path $dir "f$_.txt"; [IO.File]::WriteAllText($file, 'x'); $racePaths.Add($file) }
		$racePaths.Add($dir)
	}
	Set-TestOld $racePaths.ToArray()
	$keepFiles = @(1..30 | ForEach-Object { Join-Path $outside "keep$_.txt" })
	foreach ($file in $keepFiles) { [IO.File]::WriteAllText($file, 'keep') }
	Set-TestOld $keepFiles
	$attacker = Start-Job -ArgumentList $oldRace, $outside, $oldCount -ScriptBlock {
		param($race, $outside, $count)
		$end = (Get-Date).AddSeconds(20)
		while ((Get-Date) -lt $end) {
			1..$count | ForEach-Object {
				$dir = Join-Path $race "d$_"; $moved = $dir + '.old'
				try {
					[IO.Directory]::Move($dir, $moved)
					$null = & cmd.exe /c mklink /J "`"$dir`"" "`"$outside`"" 2>&1
					[IO.Directory]::Delete($dir)
					[IO.Directory]::Move($moved, $dir)
				} catch {}
			}
		}
	}
	Start-Sleep -Milliseconds 300
	$r = Invoke-CleanOld @("/cleanoldpath:$oldRace", '/minage:7')
	Stop-Job $attacker -ErrorAction SilentlyContinue; Remove-Job $attacker -Force -ErrorAction SilentlyContinue
	$keptOld = @($keepFiles | Where-Object { Test-Path -LiteralPath $_ }).Count
	Assert-Equal $keptOld 30 "cleanold race: all old files of the outside folder are intact (helper exit code $($r.Code))"
	Test-OutsideIntact 'cleanold race'

	# 8b. /cleanspool (F9): only the files *.SPL and *.SHD directly in the folder. The fixed folder is never used here.
	function Invoke-CleanSpool([string[]]$Arguments) {
		$out = @(& $exe @Arguments 2>&1 | ForEach-Object { "$_" })
		[pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n") }
	}
	$spool = Join-Path $temp 'Spool'
	[void][IO.Directory]::CreateDirectory((Join-Path $spool 'Sub'))
	[void][IO.Directory]::CreateDirectory((Join-Path $spool 'Folder.SPL'))
	foreach ($file in '00002.SPL', '00002.SHD', 'fp00003.spl', 'FP00003.shd', 'readonly.SPL', 'keep.txt', 'keep.SPL.txt', 'keep.SPLX', 'SPL', 'Sub\00004.SPL', 'Folder.SPL\00005.SHD') { [IO.File]::WriteAllText((Join-Path $spool $file), 'job') }
	(Get-Item -LiteralPath (Join-Path $spool 'readonly.SPL')).IsReadOnly = $true
	New-TestJunction (Join-Path $spool 'Link.SPL') $outside
	# A hard link: only the name in the spool folder goes, the file itself stays.
	$null = & cmd.exe /c mklink /H "`"$(Join-Path $spool 'Hard.SPL')`"" "`"$(Join-Path $outside 'secret.log')`"" 2>&1
	Assert-Equal (Test-Path -LiteralPath (Join-Path $spool 'Hard.SPL')) $true 'cleanspool: setup of the hard link'
	# A symbolic link to a file needs a right or the developer mode: tested where Windows allows it.
	$null = & cmd.exe /c mklink "`"$(Join-Path $spool 'Sym.SHD')`"" "`"$(Join-Path $outside 'secret.log')`"" 2>&1
	$withSymlink = ($LASTEXITCODE -eq 0)
	if (-not $withSymlink) { Write-Output 'cleanspool: no symbolic link to a file (no right); the junction is tested.' }
	$lock = [IO.File]::Open((Join-Path $spool 'locked.SPL'), [IO.FileMode]::Create, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
	try { $r = Invoke-CleanSpool @("/cleanspoolpath:$spool") } finally { $lock.Dispose() }
	# Left alone: keep.txt, keep.SPL.txt, keep.SPLX, SPL, Sub, Folder.SPL, Link.SPL and the symbolic link.
	Assert-Equal "$($r.Code)|$($r.Output)" "0|SELFX-CLEANSPOOL-OK removed=6 failed=1 skipped=$(if ($withSymlink) { 8 } else { 7 })" 'cleanspool: counts (file in use = failed; folders, links and other files = skipped), only numbers in the output'
	$left = @(Get-ChildItem -LiteralPath $spool -Force | ForEach-Object { $_.Name } | Where-Object { $_ -ne 'Sym.SHD' } | Sort-Object)
	Assert-Equal ($left -join ',') ((@('Folder.SPL', 'keep.SPL.txt', 'keep.SPLX', 'keep.txt', 'Link.SPL', 'locked.SPL', 'SPL', 'Sub') | Sort-Object) -join ',') 'cleanspool: only job files directly in the folder are deleted'
	Assert-Equal ((Test-Path -LiteralPath (Join-Path $spool 'Sub\00004.SPL')) -and (Test-Path -LiteralPath (Join-Path $spool 'Folder.SPL\00005.SHD'))) $true 'cleanspool: sub folders are not entered'
	Test-OutsideIntact 'cleanspool with links and a hard link'
	Assert-Equal (Invoke-CleanSpool @("/cleanspoolpath:$spool")).Output "SELFX-CLEANSPOOL-OK removed=1 failed=0 skipped=$(if ($withSymlink) { 8 } else { 7 })" 'cleanspool: the next run deletes the file that was in use'

	# A program holds a job file with a batch oplock and never answers: the open returns at once.
	if (-not ('SelfXTestOplock' -as [type])) {
		Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestOplock
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle handle, uint code, IntPtr input, uint inputSize, IntPtr output, uint outputSize, IntPtr returned, IntPtr overlapped);
    static IntPtr overlapped;
    // Existing file or folder: the given access and share mode, OPEN_EXISTING, FILE_FLAG_OVERLAPPED and FILE_FLAG_BACKUP_SEMANTICS;
    // FSCTL_REQUEST_OPLOCK with OPLOCK_LEVEL_CACHE_READ and _HANDLE. 997 = the oplock is held.
    public static SafeFileHandle HoldReadHandle(string path, uint access, uint share, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, access, share, IntPtr.Zero, 3, 0x42000000, IntPtr.Zero);
        if (handle.IsInvalid) { error = Marshal.GetLastWin32Error(); return handle; }
        // The buffers stay allocated: Windows writes into them when the oplock breaks.
        IntPtr pending = Marshal.AllocHGlobal(64), input = Marshal.AllocHGlobal(12), output = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) { Marshal.WriteByte(pending, i, 0); Marshal.WriteByte(output, i, 0); }
        Marshal.WriteInt16(input, 0, 1); Marshal.WriteInt16(input, 2, 12); Marshal.WriteInt32(input, 4, 3); Marshal.WriteInt32(input, 8, 1);
        error = DeviceIoControl(handle, 0x00090240, input, 12, output, 24, IntPtr.Zero, pending) ? 0 : Marshal.GetLastWin32Error();
        return handle;
    }
    // GENERIC_READ, share read/write/delete, CREATE_ALWAYS, FILE_FLAG_OVERLAPPED; FSCTL_REQUEST_BATCH_OPLOCK. 997 = the oplock is held.
    public static SafeFileHandle Hold(string path, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, 0x80000000, 7, IntPtr.Zero, 2, 0x40000000, IntPtr.Zero);
        overlapped = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) Marshal.WriteByte(overlapped, i, 0);
        error = DeviceIoControl(handle, 0x00090008, IntPtr.Zero, 0, IntPtr.Zero, 0, IntPtr.Zero, overlapped) ? 0 : Marshal.GetLastWin32Error();
        return handle;
    }
}
"@
	}
	$oplockFolder = Join-Path $temp 'SpoolOplock'
	[void][IO.Directory]::CreateDirectory($oplockFolder)
	foreach ($file in 'a.SPL', 'z.SPL') { [IO.File]::WriteAllText((Join-Path $oplockFolder $file), 'job') }
	$oplockError = 0
	$held = [SelfXTestOplock]::Hold((Join-Path $oplockFolder 'held.SPL'), [ref]$oplockError)
	try {
		Assert-Equal $oplockError 997 'cleanspool oplock: setup, the batch oplock is held'
		$outFile = Join-Path $temp 'oplock.txt'
		$process = Start-Process -FilePath $exe -ArgumentList "/cleanspoolpath:$oplockFolder" -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile
		$null = $process.Handle
		$ended = $process.WaitForExit(20000)
		if (-not $ended) { $process.Kill() }
		Assert-Equal $ended $true 'cleanspool oplock: the helper does not wait for the holder of a batch oplock'
	} finally { $held.Dispose() }
	if ($ended) { Assert-Equal ([IO.File]::ReadAllText($outFile).Trim()) 'SELFX-CLEANSPOOL-OK removed=2 failed=1 skipped=0' 'cleanspool oplock: the held file counts as in use, the others are deleted' }

	# Oplocks for which the helper can wait (the deletion of a file with a read-handle oplock, the open of a folder that is held). The script
	# ends the helper after its limit. Checked here: the waiting helper can be ended at once, and the next run deletes the jobs. Whether it
	# waits is only written out, because a helper that does not wait is fine too. Nothing lists the folder while it is held.
	$number = 0
	foreach ($case in @(
		@{ Name = 'file, read-handle oplock'; File = $true; Access = [uint32]2147483648; Share = [uint32]7 },
		@{ Name = 'file, read-handle oplock on a handle that only reads attributes'; File = $true; Access = [uint32]128; Share = [uint32]7 },
		@{ Name = 'folder, oplock on an exclusive handle'; File = $false; Access = [uint32]2147483648; Share = [uint32]0 })) {
		$number++
		$waitFolder = Join-Path $temp "SpoolWait$number"
		[void][IO.Directory]::CreateDirectory($waitFolder)
		foreach ($file in 'a.SPL', 'held.SPL', 'z.SPL') { [IO.File]::WriteAllText((Join-Path $waitFolder $file), 'job') }
		$waitError = 0
		$held = [SelfXTestOplock]::HoldReadHandle($(if ($case.File) { Join-Path $waitFolder 'held.SPL' } else { $waitFolder }), $case.Access, $case.Share, [ref]$waitError)
		$process = $null
		try {
			Assert-Equal $waitError 997 "cleanspool wait ($($case.Name)): setup, the oplock is held"
			$process = Start-Process -FilePath $exe -ArgumentList "/cleanspoolpath:$waitFolder" -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $temp "wait$number.txt")
			$null = $process.Handle
			$waits = -not $process.WaitForExit(5000)
			Write-Output "cleanspool wait ($($case.Name)): the helper $(if ($waits) { 'waits' } else { 'does not wait' })."
			if ($waits) { $process.Kill() }
			Assert-Equal $process.WaitForExit(10000) $true "cleanspool wait ($($case.Name)): the helper can be ended while the oplock is held"
		} finally { $held.Dispose() }
		Assert-Equal ((Invoke-CleanSpool @("/cleanspoolpath:$waitFolder")).Output -match '\ASELFX-CLEANSPOOL-OK removed=[0-9]+ failed=0 skipped=0\z') $true "cleanspool wait ($($case.Name)): the next run without the oplock has no failure"
		Assert-Equal @(Get-ChildItem -LiteralPath $waitFolder -Force).Count 0 "cleanspool wait ($($case.Name)): the next run leaves no job file"
	}

	# The same for /cleanold: (users can write to Windows\Temp, also in sub folders). A batch oplock on a file and an exclusively held sub
	# folder with an oplock: the entry counts as in use, the others are deleted.
	$number = 0
	foreach ($case in @(
		@{ Name = 'file, batch oplock'; Held = 'Sub\held.txt'; Mode = 'Batch'; MustEnd = $true },
		@{ Name = 'sub folder, oplock on an exclusive handle'; Held = 'Sub'; Mode = 'Read'; Share = [uint32]0; MustEnd = $true },
		@{ Name = 'file, read-handle oplock'; Held = 'Sub\held.txt'; Mode = 'Read'; Share = [uint32]7; MustEnd = $true },
		@{ Name = 'file, read-handle oplock on a handle that only reads attributes'; Held = 'Sub\held.txt'; Mode = 'Read'; Access = [uint32]128; Share = [uint32]7; MustEnd = $true })) {
		$number++
		$oldFolder = Join-Path $temp "OldOplock$number"
		[void][IO.Directory]::CreateDirectory((Join-Path $oldFolder 'Sub'))
		foreach ($file in 'a.txt', 'z.txt', 'Sub\held.txt') { [IO.File]::WriteAllText((Join-Path $oldFolder $file), 'x' * 100) }
		$heldPath = Join-Path $oldFolder $case.Held
		$oldError = 0
		Set-TestOld @((Join-Path $oldFolder 'a.txt'), (Join-Path $oldFolder 'z.txt'), (Join-Path $oldFolder 'Sub\held.txt'), (Join-Path $oldFolder 'Sub'))
		if ($case.Mode -eq 'Batch') { $held = [SelfXTestOplock]::Hold($heldPath, [ref]$oldError) }
		else { $held = [SelfXTestOplock]::HoldReadHandle($heldPath, $(if ($case.Access) { $case.Access } else { [uint32]2147483648 }), $case.Share, [ref]$oldError) }
		$outFile = Join-Path $temp "oldoplock$number.txt"
		try {
			Assert-Equal $oldError 997 "cleanold oplock ($($case.Name)): setup, the oplock is held"
			$process = Start-Process -FilePath $exe -ArgumentList "/cleanoldpath:$oldFolder", '/minage:7' -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile
			$null = $process.Handle
			$ended = $process.WaitForExit($(if ($case.MustEnd) { 20000 } else { 5000 }))
			Write-Output "cleanold oplock ($($case.Name)): the helper $(if ($ended) { 'does not wait' } else { 'waits' })."
			if ($case.MustEnd) { Assert-Equal $ended $true "cleanold oplock ($($case.Name)): the helper does not wait for the holder" }
			if (-not $ended) { $process.Kill() }
			Assert-Equal $process.WaitForExit(10000) $true "cleanold oplock ($($case.Name)): the helper can be ended while the oplock is held"
		} finally { $held.Dispose() }
		if ($case.MustEnd -and $ended) {
			Assert-Equal ([IO.File]::ReadAllText($outFile) -match '\ASELFX-CLEANOLD-OK removed=2 kept=[12] bytes=200\s*\z') $true "cleanold oplock ($($case.Name)): the held entry is kept, the others are deleted ($([IO.File]::ReadAllText($outFile).Trim()))"
			Assert-Equal (Test-Path -LiteralPath (Join-Path $oldFolder 'Sub\held.txt')) $true "cleanold oplock ($($case.Name)): the held entry is still there"
		}
		if (Test-Path -LiteralPath (Join-Path $oldFolder 'Sub\held.txt')) { Set-TestOld @((Join-Path $oldFolder 'Sub\held.txt')) }
		if (Test-Path -LiteralPath (Join-Path $oldFolder 'Sub')) { Set-TestOld @((Join-Path $oldFolder 'Sub')) }
		Assert-Equal (Invoke-CleanOld @("/cleanoldpath:$oldFolder", '/minage:7')).Ok $true "cleanold oplock ($($case.Name)): the next run without the oplock is ok"
		Assert-Equal @(Get-ChildItem -LiteralPath $oldFolder -Recurse -Force).Count 0 "cleanold oplock ($($case.Name)): the next run deletes the rest"
	}
	Assert-Equal ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SafeTree.cs')).Contains('if (result.Watch.Elapsed.TotalSeconds >= CleanOldMaxSeconds) { result.Kept++; continue; }')) $true 'cleanold: the helper looks at its time limit before every entry'

	# The folder is a junction or lies behind one; it is a file; it is missing.
	$spoolTarget = Join-Path $outside 'Spool'
	[void][IO.Directory]::CreateDirectory((Join-Path $spoolTarget 'PRINTERS'))
	foreach ($file in 'a.SPL', 'PRINTERS\b.SPL') { [IO.File]::WriteAllText((Join-Path $spoolTarget $file), 'must survive') }
	$spoolLink = Join-Path $temp 'SpoolLink'
	New-TestJunction $spoolLink $spoolTarget
	Assert-Equal (Invoke-CleanSpool @("/cleanspoolpath:$spoolLink")).Code 1 'cleanspool: a junction instead of the folder is refused'
	Assert-Equal (Invoke-CleanSpool @("/cleanspoolpath:$(Join-Path $spoolLink 'PRINTERS')")).Code 1 'cleanspool: a junction in a folder above is refused'
	Remove-TestJunction $spoolLink
	Assert-Equal ((Test-Path -LiteralPath (Join-Path $spoolTarget 'a.SPL')) -and (Test-Path -LiteralPath (Join-Path $spoolTarget 'PRINTERS\b.SPL'))) $true 'cleanspool: nothing is deleted behind a junction'
	Assert-Equal (Invoke-CleanSpool @("/cleanspoolpath:$(Join-Path $outside 'secret.log')")).Code 1 'cleanspool: a file instead of the folder is refused'
	Assert-Equal (Invoke-CleanSpool @("/cleanspoolpath:$(Join-Path $temp 'DoesNotExist')")).Output 'SELFX-CLEANSPOOL-OK removed=0 failed=0 skipped=0' 'cleanspool: a missing folder is no error'
	foreach ($case in @(@('/cleanspool:C:\Windows\Temp'), @('/cleanspoolx'), @('/cleanspool', "/cleanspoolpath:$spool"), @("/cleanspoolpath:$spool", '/console'), @('/cleanspoolpath:'), @('/cleanspoolpath:relative'),
		@('/cleanspoolpath:\\server\share\x'), @('/cleanspoolpath:C:\'))) {
		Assert-Equal (Invoke-CleanSpool $case).Code 2 "cleanspool: refused with exit code 2 ($($case -join ' '))"
	}
	# Fixed folder and the state of the service (checked in the source, without running it on the real folder).
	Assert-Equal ($serviceSource.Contains('root = Path.Combine(system, "spool", "PRINTERS");') -and $serviceSource.Contains('string system = Environment.SystemDirectory;')) $true 'cleanspool: the folder is fixed and comes from Windows'
	Assert-Equal ($serviceSource -match 'if \(spooler\.Status != ServiceControllerStatus\.Stopped\) \{[^}]*return 3; \}') $true 'cleanspool: nothing is deleted unless the service Spooler is stopped'
	Assert-Equal ($serviceSource -match 'identity\.IsSystem\) \{ Console\.WriteLine\("SELFX-CLEANSPOOL-ERROR: /cleanspoolpath: is refused for SYSTEM') $true 'cleanspool: the test mode is refused for SYSTEM'
	$cleanSpoolBody = [regex]::Match($serviceSource, '(?s)static bool CleanSpool\(.*?\n        }\r?\n').Value
	Assert-Equal ($cleanSpoolBody.Contains('DELETE | FILE_READ_ATTRIBUTES,') -and $cleanSpoolBody.IndexOf('GetAttributes(handle') -gt 0 -and $cleanSpoolBody.IndexOf('GetAttributes(handle') -lt $cleanSpoolBody.IndexOf('DeleteByHandle(handle') -and $cleanSpoolBody -notmatch 'File\.|Directory\.|GENERIC_READ|FILE_READ_DATA') $true 'cleanspool: an entry is judged on the handle that deletes it and never opened for reading'

	# 9. The owner of an EMPTY folder turns it into a junction in place while the helper holds it open (FSCTL_SET_REPARSE_POINT;
	#    the open handle blocks renaming, not this). Entries listed and opened through the folder would then lie in the outside
	#    folder. The helper must check every handle and neither delete nor enter such an entry. Test code only.
	if (-not ('SelfXTestReparse' -as [type])) {
		Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestReparse
{
    const uint FSCTL_SET_REPARSE_POINT = 0x000900A4;
    const uint FSCTL_DELETE_REPARSE_POINT = 0x000900AC;
    const uint IO_REPARSE_TAG_MOUNT_POINT = 0xA0000003;
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle device, uint code, byte[] input, int inputSize, IntPtr output, int outputSize, out int returned, IntPtr overlapped);
    // FILE_WRITE_ATTRIBUTES is enough for FSCTL_SET_REPARSE_POINT; share read/write/delete; BACKUP_SEMANTICS | OPEN_REPARSE_POINT.
    static SafeFileHandle OpenFolder(string path) { return CreateFileW(@"\\?\" + path, 0x100, 7, IntPtr.Zero, 3, 0x02000000 | 0x00200000, IntPtr.Zero); }
    static bool Control(string folder, uint code, byte[] buffer)
    {
        using (SafeFileHandle handle = OpenFolder(folder))
        {
            if (handle.IsInvalid) return false;
            int returned;
            return DeviceIoControl(handle, code, buffer, buffer.Length, IntPtr.Zero, 0, out returned, IntPtr.Zero);
        }
    }
    // REPARSE_DATA_BUFFER (MountPointReparseBuffer): tag, data length, reserved, offsets and lengths, substitute and print name.
    public static bool SetMountPoint(string folder, string target)
    {
        byte[] substitute = Encoding.Unicode.GetBytes(@"\??\" + target.TrimEnd('\\') + @"\");
        byte[] print = Encoding.Unicode.GetBytes(target);
        int dataLength = 8 + substitute.Length + 2 + print.Length + 2;
        byte[] buffer = new byte[8 + dataLength];
        BitConverter.GetBytes(IO_REPARSE_TAG_MOUNT_POINT).CopyTo(buffer, 0);
        BitConverter.GetBytes((ushort)dataLength).CopyTo(buffer, 4);
        BitConverter.GetBytes((ushort)0).CopyTo(buffer, 8);
        BitConverter.GetBytes((ushort)substitute.Length).CopyTo(buffer, 10);
        BitConverter.GetBytes((ushort)(substitute.Length + 2)).CopyTo(buffer, 12);
        BitConverter.GetBytes((ushort)print.Length).CopyTo(buffer, 14);
        substitute.CopyTo(buffer, 16);
        print.CopyTo(buffer, 16 + substitute.Length + 2);
        return Control(folder, FSCTL_SET_REPARSE_POINT, buffer);
    }
    // True when another handle holds the folder without FILE_SHARE_DELETE (the helper opens every entry that way).
    public static bool IsHeld(string folder)
    {
        using (SafeFileHandle handle = CreateFileW(@"\\?\" + folder, 0x00010000, 7, IntPtr.Zero, 3, 0x02000000 | 0x00200000, IntPtr.Zero))
        {
            return handle.IsInvalid && Marshal.GetLastWin32Error() == 32;
        }
    }
    // The attacker in native code (a PowerShell loop is far slower than the helper): wait until the helper has entered the decoy
    // folder and left it again, delete the files of the target folder from the end (the helper works from the start), and turn
    // the folder into a junction as soon as it is empty.
    public static string Attack(string decoy, string folder, string target, int timeoutMs)
    {
        System.Diagnostics.Stopwatch watch = System.Diagnostics.Stopwatch.StartNew();
        // The probe itself opens with DELETE access: a short pause between probes keeps it from blocking the helper's own open.
        while (!IsHeld(decoy)) { if (watch.ElapsedMilliseconds > 5000) return "decoy not seen"; System.Threading.Thread.SpinWait(2000); }
        while (IsHeld(decoy)) { if (watch.ElapsedMilliseconds > timeoutMs) return "decoy not left"; System.Threading.Thread.SpinWait(2000); }
        string[] names = System.IO.Directory.GetFiles(folder);
        for (int i = names.Length - 1; i >= 0; i--) { try { System.IO.File.Delete(names[i]); } catch (Exception) { } }
        while (watch.ElapsedMilliseconds < timeoutMs)
        {
            foreach (string name in System.IO.Directory.GetFiles(folder)) { try { System.IO.File.Delete(name); } catch (Exception) { } }
            if (SetMountPoint(folder, target)) return "flipped";
        }
        return "not flipped";
    }
    public static bool DeleteMountPoint(string folder)
    {
        byte[] buffer = new byte[8];
        BitConverter.GetBytes(IO_REPARSE_TAG_MOUNT_POINT).CopyTo(buffer, 0);
        return Control(folder, FSCTL_DELETE_REPARSE_POINT, buffer);
    }
}
'@
	}
	# The setup works: an empty folder becomes a junction in place and a folder again.
	$probe = Join-Path $temp 'Probe'
	[void][IO.Directory]::CreateDirectory($probe)
	Assert-Equal ([SelfXTestReparse]::SetMountPoint($probe, $outside)) $true 'in-place race: setup turns an empty folder into a junction'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $probe 'secret.log')) $true 'in-place race: setup junction leads to the outside folder'
	Assert-Equal ([SelfXTestReparse]::DeleteMountPoint($probe)) $true 'in-place race: setup turns the junction back into a folder'
	Assert-Equal ([bool]((Get-Item -LiteralPath $probe -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) $false 'in-place race: setup folder is a plain folder again'

	# The attack, made reliable: the root holds a decoy folder A (processed first) and the target folder D with many files (old for
	# /cleanold:, so that the helper deletes them as fast as the attacker does and both meet in the middle).
	# The attacker waits until the helper has opened A and left it again (it is then in D: D is open and listed), deletes the
	# files of D from the end, and turns the empty D into a junction to Outside2 while the helper still walks its list of D. The
	# names the helper has not reached yet then lie in Outside2, which holds old files of the same names.
	function Invoke-InPlaceAttack([string]$Root, [string[]]$HelperArguments, [string]$Target, [switch]$OldFiles) {
		$decoy = Join-Path $Root 'A'
		$folder = Join-Path $Root 'D'
		[void][IO.Directory]::CreateDirectory($decoy)
		[void][IO.Directory]::CreateDirectory($folder)
		1..4000 | ForEach-Object { [IO.File]::WriteAllText((Join-Path $decoy ('a{0:D5}.txt' -f $_)), 'x') }
		1..$inPlaceFiles | ForEach-Object { [IO.File]::WriteAllText((Join-Path $folder ('b{0:D5}.txt' -f $_)), 'x') }
		if ($OldFiles) { Set-TestOld @(Get-ChildItem -LiteralPath $folder -File | ForEach-Object { $_.FullName }) }
		$shell = [powershell]::Create()
		[void]$shell.AddScript({ param($decoy, $folder, $target) [SelfXTestReparse]::Attack($decoy, $folder, $target, 20000) }).AddArgument($decoy).AddArgument($folder).AddArgument($Target)
		$handle = $shell.BeginInvoke()
		Start-Sleep -Milliseconds 200
		$out = @(& $exe @HelperArguments 2>&1 | ForEach-Object { "$_" })
		$state = "$(@($shell.EndInvoke($handle)) -join ' ')"
		$shell.Dispose()
		if (Test-Path -LiteralPath $folder) {
			if ((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { [void][SelfXTestReparse]::DeleteMountPoint($folder) }
		}
		[pscustomobject]@{ State = $state; Output = ($out -join ' | ') }
	}
	$inPlaceFiles = 6000
	$outside2 = Join-Path $temp 'Outside2'
	[void][IO.Directory]::CreateDirectory($outside2)
	$outside2Files = @(1..$inPlaceFiles | ForEach-Object { Join-Path $outside2 ('b{0:D5}.txt' -f $_) })
	foreach ($file in $outside2Files) { [IO.File]::WriteAllText($file, 'keep') }
	Set-TestOld $outside2Files
	$flips = 0
	for ($run = 1; $run -le 3; $run++) {
		$root = Join-Path $temp "InPlaceOld$run"
		$attack = Invoke-InPlaceAttack -Root $root -HelperArguments @("/cleanoldpath:$root", '/minage:7') -Target $outside2 -OldFiles
		if ($attack.State -eq 'flipped') { $flips++ }
		$left = @($outside2Files | Where-Object { Test-Path -LiteralPath $_ }).Count
		Assert-Equal $left $inPlaceFiles "in-place race: /cleanold: run $run deletes no old file of Outside2 (attacker: $($attack.State))"
	}
	for ($run = 1; $run -le 3; $run++) {
		$root = Join-Path $temp "InPlaceTree$run"
		$attack = Invoke-InPlaceAttack -Root $root -HelperArguments @("/removetree:$root") -Target $outside2
		if ($attack.State -eq 'flipped') { $flips++ }
		$left = @($outside2Files | Where-Object { Test-Path -LiteralPath $_ }).Count
		Assert-Equal $left $inPlaceFiles "in-place race: /removetree: run $run deletes no file of Outside2 (attacker: $($attack.State))"
	}
	# Without at least one flip during a run the race was not exercised (machine too fast or too slow): that is reported.
	Assert-Equal ($flips -gt 0) $true "in-place race: the attacker turned the open folder into a junction in at least one of 6 runs ($flips)"
	Test-OutsideIntact 'in-place race'

	# The helper source checks every child handle (static check; the race above is probabilistic).
	# R7: the helper is the file Service\SelfXService\SafeTree.cs (from its class to the end of the file).
	$serviceSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Service\SelfXService\SafeTree.cs') -Raw
	$safeTree = $serviceSource.Substring($serviceSource.IndexOf('public static class SafeTree'))
	Assert-Equal ([regex]::Matches($safeTree, 'OpenChild\(').Count) 11 'in-place race: RemoveEntry, CleanFolder, RemoveJudged (F17), CleanOld (the listed file and its exclusive open before the delete), CleanRunFiles (R1), CleanSpool (F9) and CleanReportFolder (F27, the folder and its reports) open children with OpenChild'
	# F17: the first open of an entry in CleanFolder asks for no DELETE; only RemoveJudged does, and judges the entry again on that handle.
	$cleanBody = [regex]::Match($safeTree, '(?s)static void CleanFolder\(.*?\n        }\r?\n').Value
	Assert-Equal ($cleanBody.Contains('OpenChild(folder, folderPath, entry, READ_CONTROL | FILE_READ_ATTRIBUTES,') -and -not $cleanBody.Contains('DELETE')) $true 'F17: CleanFolder opens an entry without DELETE'
	$judgedBody = [regex]::Match($safeTree, '(?s)static void RemoveJudged\(.*?\n        }\r?\n').Value
	Assert-Equal ($judgedBody.Contains('OpenChild(folder, folderPath, entry, DELETE | READ_CONTROL | FILE_READ_ATTRIBUTES,') -and $judgedBody.IndexOf('MustRemove(handle') -lt $judgedBody.IndexOf('RemoveOpen(handle')) $true 'F17: RemoveJudged judges the entry again on the handle that deletes it'
	Assert-Equal ([regex]::Matches($safeTree, '(?m)^\s+using \(SafeFileHandle handle = Open\((child|path),').Count) 0 'in-place race: no child is opened by its path'
	Assert-Equal ($safeTree -match 'BusyFolderOthersCanOpen\(folder, child, entry, trusted\)' -and $safeTree -match 'DaclProblem\(folder, trusted, -1\)') $true 'F25: a held folder is kept when an account that is not trusted may open it at all (any allow rule)'
	Assert-Equal ($safeTree.Contains('SELFX-SAFEDELETE-TIMEOUT') -and $safeTree.Contains('Environment.Exit(SafeDeleteTimeoutExitCode)')) $true 'F24: the helper ends itself after its time limit'
	Assert-Equal ($safeTree -match 'EnumerateFileSystemEntries|Directory\.Get|new DirectoryInfo') $false 'relative open: no folder is listed by its path'
	Assert-Equal ($safeTree.Contains('RootDirectory = folder.DangerousGetHandle()') -and $safeTree.Contains('FILE_OPEN_REPARSE_POINT_OPTION') -and $safeTree.Contains('FileFullDirectoryRestartInfo')) $true 'relative open: entries are listed through the folder handle and opened relative to it without following a link'
	Assert-Equal ($safeTree.Contains('if (handle.IsInvalid || PathMatches(handle, path)) return handle;')) $true 'relative open: the final path check stays as a second guard'
	# F1: /securedata: judges, locks, cleans and replaces the data folder through the one handle it opened (never by its path again), and
	# creates a missing folder with its final security descriptor in the same call.
	$secureStart = $safeTree.IndexOf('static string SecureData(')
	$secureCode = $safeTree.Substring($secureStart, $safeTree.IndexOf('public static int Run(') - $secureStart)
	Assert-Equal ($secureStart -gt 0 -and $secureCode.Contains('DataFolderProblem(handle, rootTrusted)') -and $secureCode.Contains('SetSecurityInfo(handle, ') -and
		$secureCode.Contains('CleanFolder(handle, full, ') -and $secureCode.Contains('RemoveOpen(handle, ')) $true 'F1 securedata: owner and rules are read, set, cleaned and removed through the same handle'
	Assert-Equal ($secureCode -match 'GetAccessControl|SetAccessControl|NamedSecurityInfo|new DirectoryInfo|File\.GetAttributes|Directory\.Exists|Directory\.CreateDirectory') $false 'F1 securedata: no check or change by the path'
	Assert-Equal ($safeTree.Contains('CreateDirectoryW(Extended(full), ref security)') -and $safeTree.Contains('ControlFlags.DiscretionaryAclProtected')) $true 'F1 securedata: a missing folder is created with its protected security descriptor in one call'

} finally {
	Get-ChildItem -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } | ForEach-Object { Remove-TestJunction $_.FullName }
	Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. Links are removed, never followed."
exit 0
