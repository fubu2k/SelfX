<#
.SYNOPSIS
    Remove the SelfX service, installed payload, shortcuts, and uninstall registration.

.DESCRIPTION
    Runs elevated, normally as SYSTEM via Intune/SCCM. Stops and deletes SelfXService,
    waits up to thirty seconds for removal, deletes configured shortcuts from the public
    desktop and machine Start Menu, and removes the HKLM Apps & Features entry. Deletes
    the entire InstallFolder (default ProgramFiles\SelfXService), including local customizations. Both layouts are removed: the
    current one (InstallFolder\App, InstallFolder\Config and the private copy InstallFolder\System) and the older one (all files directly in InstallFolder).
    ProgramData\SelfXService logs are retained unless -RemoveLogs deletes that directory too (with the delete helper, before the install
    folder is removed). Folders in ProgramData\SelfXService are deleted without following junctions or symbolic links (a link is removed,
    never the folder it points to), because users can create links in their own Logs\Users folder.
    Device logs reports (ProgramData\SelfXService\Reports), the status cache (ProgramData\SelfXService\Cache) and the inventory file
    (ProgramData\SelfXService\Inventory) are always deleted (with Logs\Users on -RemoveLogs) by the helper of SelfXService.exe, which opens every entry
    without following links and deletes through that handle; without the helper nothing is deleted by path. The HKLM Run entry of the status icon is removed. Open SelfX windows
    and status icons of all signed-in users (powershell.exe or pwsh.exe running Self_X.ps1 or
    SelfX_Tray.ps1 from InstallFolder or InstallFolder\App) are closed first, because they keep the install
    folder in use. Per-user settings and caches (HKCU\Software\SelfX,
    LOCALAPPDATA\SelfX) are not removed. The Windows event log SelfX (with its entries) and the source SelfXService are removed;
    a registration of the source in the Application log (older versions) is removed too, its old entries stay there.
    Install files locked by other programs are retried for up to 90 seconds (App\SelfXService.exe goes last: while another file is in use it
    stays, and the next run can finish the removal);
    an empty install folder that is still in use is left behind and
    does not count as failure. A service that is only marked for deletion (still opened by
    another program such as the Services console) does not count as failure either.
    Writes ProgramData\SelfXService\Logs\Uninstall.log when the Logs folder exists (with -RemoveLogs it ends before that folder is deleted).
    With -RemoveLogs an empty ProgramData\SelfXService stays that only SYSTEM and the administrators can open (F19).
    Service availability is interrupted; Windows is not restarted. Exits 1 for missing
    administrator rights or remaining files/service, and 0 otherwise. Several deletion
    errors are suppressed, so exit 0 does not verify every shortcut or registry removal.

.NOTES
    Name    : Uninstall.ps1
    Package : SelfX Service
    Context : Installer (SYSTEM via Intune/SCCM)
    Version : 3.1.18

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Both layouts: Tool_Config.xml, the delete helper and the open windows are found in App and Config
                                              and, for an installation of an older version, directly in InstallFolder; Tool_Config.xml is read
                                              without DTD
    3.1.0    2026-11-27  fubu2k               Removes the trust anchor HKLM\SOFTWARE\SelfX\Trust (written by Install.ps1); HKLM\SOFTWARE\SelfX\Support
                                              is kept
    3.1.0    2026-11-27  fubu2k               Removes the work folders InstallFolder.ConfigStage, .ConfigOld and .ConfigStage.Failed that an interrupted
                                              Install.ps1 -ConfigOnly can leave next to the install folder (delete helper, no link is followed)
    3.1.0    2026-11-28  fubu2k               Removes the Windows event log SelfX and the source SelfXService (also a registration of an older version in
                                              the Application log; its old entries stay there)
    3.1.0    2026-11-28  fubu2k               Also deletes ProgramData\SelfX\Inventory (inventory file of the service) with the delete helper
    3.1.0    2026-11-28  fubu2k               sc.exe with the full path of System32 (no search through PATH as SYSTEM)
    3.1.0    2026-11-29  fubu2k               Also ends a running request of the AI help (App\Assist\SelfX.Assist.exe, found by its path)
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no request of the AI help to end
    3.1.0    2026-11-29  fubu2k               Removes HKLM\SOFTWARE\SelfX\SearchIndex (LastResetUtc of the repair of the row Windows search)
    3.1.0    2026-11-29  fubu2k               Removes the shortcuts of SelfX under the configured name, SelfX Service and the old default name, but only a plain
                                              file that points to SelfX.exe of the install folder (before: only the configured name, without a check of the target)
    3.1.0    2026-11-30  fubu2k               An empty name in the list of shortcut names does not stop the uninstall (empty string allowed)
    3.1.1    2026-12-03  fubu2k               Also ends SelfX.exe of the install folder: with the status icon it keeps running as the host of the icon (B32)
    3.1.1    2026-12-03  fubu2k               B32 review: the processes are chosen by Select-SelfXUninstallProcess; SelfX.exe also by its program file
                                              (App\SelfX.exe or SelfX.exe of the old layout, whole path, without case)
    3.1.1    2026-12-03  fubu2k               R1-R: removes HKLM\SOFTWARE\SelfX\Diagnostics (key of the debug mode, created by Install.ps1)
    3.1.2    2026-12-03  fubu2k               R3: also removes the work folders of an interrupted update (InstallFolder.UpdateStage, .UpdateOld, .UpdateDone,
                                              .UpdateFailed) with the delete helper (no link is followed)
    3.1.3    2026-12-03  fubu2k               R3-R: the removal of the work folders is the function Remove-SelfXInstallWorkFolder (tested)
    3.1.4    2026-12-04  fubu2k               P7: PowerShell 7 first (same functions as Install.ps1: once, fixed path and command line, exit code of the
                                              child, warning when it stays in Windows PowerShell 5.1); the event log through [System.Diagnostics.EventLog]
    3.1.5    2026-12-04  fubu2k               P7-R: leaves the install folder before the restart (the waiting Windows PowerShell 5.1 does not keep it open);
                                              probe of pwsh.exe, signer Microsoft Corporation, start in System32, -InstallFolder only as a full path, no restart
                                              from a 32-bit PowerShell (same functions as Install.ps1)
    3.1.6    2026-12-04  fubu2k               P7-R14: stops with exit code 1 when -InstallFolder is not a full path (a relative path would be resolved in the
                                              Windows folder after the change of the working folder)
    3.1.7    2026-12-04  fubu2k               P7-N2: Test-SelfXSignerSubject (same functions as Install.ps1): a subject of the signer with a quotation
                                              mark is refused
    3.1.8    2026-12-04  fubu2k               P7-N3: stops with exit code 1 before any change when -InstallFolder is a root, the Windows folder or a folder
                                              below it, Program Files, Program Files (x86), ProgramData, a path that GetFullPath changes, a device path, or a
                                              folder with other content than SelfX (Test-SelfXInstallFolderTarget, same text in Install.ps1)
    3.1.9    2026-12-04  fubu2k               E2 (R6b): exit codes as named constants (same block as Install.ps1): 0 success; 1618 (Intune "Retry") when files or the service
                                              are still in use after the retries; 1 for a relative path and a missing administrator right
    3.1.10   2026-12-04  fubu2k               R6b-R8, R6b-R10: a service that sc.exe cannot delete (other code than 0, 1060, 1072) ends with 1, files in use with
                                              1618; the early exits use SelfXExitFailed; the comment of the exit code block as in Install.ps1
    3.1.11   2026-12-04  fubu2k               R6b-R12: the service stop waits at most 60 s (stop without waiting, then a read of the state each second)
    3.1.12   2026-12-06  fubu2k               -RemoveLogs deletes ProgramData\SelfX with the delete helper (/removetree:) before the install folder is
                                              removed, never by path: a user can create that folder again after a run that ends with 1618 and swap a
                                              folder in it for a junction while it is deleted. Without the helper it is not deleted. Remove-SelfXTree
                                              (delete by path) removed; the transcript ends before the folder is deleted
    3.1.13   2026-12-06  fubu2k               F15/F16/F24: also removes the work folders of the private copy of -ConfigOnly (InstallFolder.SystemConfigStage,
                                              .SystemConfigOld, .SystemConfigStage.Failed); the private copy System is removed with the install folder
    3.1.14   2026-12-06  fubu2k               F9: removes HKLM\SOFTWARE\SelfX\Service (key in which the service publishes its pipe name, created by Install.ps1)
    3.1.15   2026-12-06  fubu2k               F25: Uninstall.log is written only when ProgramData\SelfX and Logs are real folders that SYSTEM, administrators or
                                              this account own and that no other account may change (Test-SelfXUninstallLogFolder)
    3.1.16   2026-12-06  fubu2k               F19: -RemoveLogs leaves an empty ProgramData\SelfX that only SYSTEM and the administrators can open, made by the
                                              helper of SelfXService.exe (/securedata:, Protect-SelfXDataFolder): a standard user cannot create
                                              Inventory\SelfX.Inventory.json there for a data collection rule
    3.1.17   2026-12-08  fubu2k               New folders ProgramFiles\SelfXService and ProgramData\SelfXService; also removes a version in the former
                                              folders, only its own files (Remove-SelfXFormerInstallation); -RemoveLogs also removes the former logs
    3.1.18   2026-12-08  fubu2k               A run that ended with 1618 can be repeated: App\SelfXService.exe is deleted last (Remove-SelfXInstallFolder), so the
                                              next run (and Install.ps1) still finds SelfX in the folder and has the delete helper; before, every further
                                              run ended with 1. Folders without a file count as empty (Test-SelfXInstallFolderTarget)
#>

[CmdletBinding()]
param(
	[string]$InstallFolder = (Join-Path $env:ProgramFiles 'SelfXService'),
	[switch]$RemoveLogs
)

$ServiceName = 'SelfXService'
$UninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SelfX'
$DataFolder = Join-Path $env:ProgramData 'SelfXService'
# The folders until 3.1.2 (an update that was not cleaned, or a device that was never updated): Remove-SelfXFormerInstallation.
$FormerInstallFolder = Join-Path $env:ProgramFiles 'SelfX'
$FormerDataFolder = Join-Path $env:ProgramData 'SelfX'

function Remove-SelfXOwnShortcut {
	# Removes the shortcut "<Name>.lnk" of a folder when, and only when, it is a plain shortcut file that points to a launcher program
	# of SelfX (the install folder). Returns 'Removed', 'Absent' or 'Kept: <reason>'; never throws. SYSTEM runs this in folders that only
	# administrators and SYSTEM can write (public desktop, machine Start Menu). The shortcut is read with WScript.Shell, which does not
	# follow it; a link in the place of the file or of the folder is neither followed nor removed, and so is a file that is no shortcut of SelfX.
	# Same text in Uninstall.ps1 (Test-ProductName.ps1 checks that both copies agree).
	param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	$Clean = "$Name".Trim()
	If($Clean -eq '' -or $Clean.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $Clean -cne [IO.Path]::GetFileName($Clean) -or $Clean.EndsWith('.')) { return 'Kept: the name is not a plain file name' }
	$FolderItem = Get-Item -LiteralPath $Folder -Force -ErrorAction SilentlyContinue
	If($null -eq $FolderItem) { return 'Absent' }
	If(-not $FolderItem.PSIsContainer -or ($FolderItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: the folder is a link' }
	$Item = Get-Item -LiteralPath (Join-Path $FolderItem.FullName "$Clean.lnk") -Force -ErrorAction SilentlyContinue
	If($null -eq $Item) { return 'Absent' }
	If($Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: it is a folder or a link' }
	$Shell = $null
	Try
	{
		$Shell = New-Object -ComObject WScript.Shell
		$Target = "$($Shell.CreateShortcut($Item.FullName).TargetPath)"
		If($Target -eq '') { return 'Kept: it has no target' }
		$TargetFull = [IO.Path]::GetFullPath($Target)
		$Own = $false
		ForEach($Launcher in $LauncherPath) { If($TargetFull -eq [IO.Path]::GetFullPath($Launcher)) { $Own = $true } }
		If(-not $Own) { return 'Kept: it does not point to SelfX.exe of the install folder' }
		[IO.File]::Delete($Item.FullName)
		return 'Removed'
	}
	Catch { return "Kept: it could not be checked or removed ($($_.Exception.GetType().Name))" }
	Finally { If($null -ne $Shell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($Shell) } }
}
function Remove-SelfXAllShortcut {
	# Removes the shortcuts of SelfX with the given names (the configured name, the default name, the old default name) in the given folders.
	# Every shortcut passes the check of Remove-SelfXOwnShortcut (a plain shortcut file that points to SelfX.exe of the install folder).
	# Returns one line for each shortcut that was removed or kept; places without a shortcut give no line.
	param([Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$Name, [Parameter(Mandatory = $true)][string[]]$Folder, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	$Seen = @{}
	ForEach($One in $Name)
	{
		If($null -eq $One -or $Seen.ContainsKey("$One".Trim().ToLowerInvariant())) { continue }
		$Seen["$One".Trim().ToLowerInvariant()] = $true
		ForEach($Place in $Folder)
		{
			$State = Remove-SelfXOwnShortcut -Folder $Place -Name $One -LauncherPath $LauncherPath
			If($State -ne 'Absent') { "Shortcut '$("$One".Trim())' in '$Place': $State." }
		}
	}
}

# Deletes folders as SYSTEM with the helper of SelfXService.exe (/removetree:, class SafeTree): every entry is opened once
# without following links and deleted through that handle, so a user cannot redirect the delete with a junction between check
# and delete. Returns $true only for exit code 0 with the marker line; there is no fallback to a delete by path.
function Remove-SelfXTreeSafe
{
	param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Path)
	If(-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { Write-Output "Not deleted (delete helper missing): $Path"; return $false }
	$output = @(& $Exe "/removetree:$Path" 2>&1 | ForEach-Object { "$_" })
	If(($LASTEXITCODE -eq 0) -and (@($output | Where-Object { $_ -eq 'SELFX-SAFEDELETE-OK' }).Count -eq 1)) { return $true }
	Write-Output "Not deleted completely: $Path ($($output -join ' | '))"
	return $false
}

# F19: after -RemoveLogs an empty ProgramData\SelfXService stays that only SYSTEM and the administrators can open, made by the helper of
# SelfXService.exe (/securedata:, SafeTree.SecureData: created in one call with its final owner and rules; an existing folder of another
# owner or with other rules is replaced, a link is removed and never followed). Without it a standard user could create
# ProgramData\SelfXService\Inventory\SelfX.Inventory.json (default rights of ProgramData) and a data collection rule of the inventory would read it.
# Returns $true only for exit code 0 with the marker line.
function Protect-SelfXDataFolder
{
	param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Path)
	If(-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { Write-Output "Not protected (helper missing): $Path"; return $false }
	$output = @(& $Exe "/securedata:$Path" '/trusted:S-1-5-18;S-1-5-32-544' 2>&1 | ForEach-Object { "$_" })
	If(($LASTEXITCODE -eq 0) -and (@($output | Where-Object { $_ -eq 'SELFX-SAFEDELETE-OK' }).Count -eq 1)) { return $true }
	Write-Output "Not protected: $Path ($($output -join ' | '))"
	return $false
}

# Removes the work folders that Install.ps1 can leave next to the install folder (-ConfigOnly: .ConfigStage, .ConfigOld, .ConfigStage.Failed and
# for the private copy System\Config .SystemConfigStage, .SystemConfigOld, .SystemConfigStage.Failed;
# update with a way back: .UpdateStage, .UpdateOld, .UpdateDone, .UpdateFailed) with the delete helper: a folder, a file, a junction or a
# link at their place is removed, a link is never followed. Returns the paths that were found.
function Remove-SelfXInstallWorkFolder
{
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [Parameter(Mandatory = $true)][string]$SafeDeleteExe)
	ForEach($Suffix in @('.ConfigStage', '.ConfigOld', '.ConfigStage.Failed', '.SystemConfigStage', '.SystemConfigOld', '.SystemConfigStage.Failed', '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed'))
	{
		$WorkFolder = $InstallFolder.TrimEnd('\') + $Suffix
		If(Test-Path -LiteralPath $WorkFolder) { $null = Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $WorkFolder; $WorkFolder }
	}
}

# F25: true for a real folder (no link) that SYSTEM, the administrators or the account of this process own and that gives no other SID a
# right to change it (write, append, delete, change rights or owner; every allow rule counts). By SID; a folder that cannot be checked is
# not used. -RemoveLogs deletes ProgramData\SelfXService even when the run ends with 1618, so before the retry a standard user can create
# ProgramData\SelfXService\Logs (owned by that user) and turn it into a link: the transcript of SYSTEM would follow it. Same rule as
# Test-SelfXDetectionLogFolder in Detection.ps1.
function Remove-SelfXInstallFolder
{
	# Deletes the install folder; what another program holds open is tried again (Attempts, DelaySeconds). App\SelfXService.exe goes last, only
	# when no other file is left: it is the mark by which Test-SelfXInstallFolderTarget accepts the folder (the entry in Apps & Features is gone
	# by then) and the delete helper that the next run needs. Without it a run that ended with 1618 could never be repeated.
	# The folder is below Program Files, where only administrators can create links. Never throws; the caller looks at what is left.
	param([Parameter(Mandatory = $true)][string]$Path, [int]$Attempts = 45, [int]$DelaySeconds = 2)
	$App = Join-Path $Path 'App'
	For($Attempt = 1; ($Attempt -le $Attempts) -and (Test-Path -LiteralPath $Path); $Attempt++)
	{
		$AppItem = Get-Item -LiteralPath $App -Force -ErrorAction SilentlyContinue
		$OthersLeft = $false
		If($AppItem -and -not ($AppItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Test-Path -LiteralPath (Join-Path $App 'SelfXService.exe') -PathType Leaf))
		{
			$Others = @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'App' })
			$Others += @(Get-ChildItem -LiteralPath $App -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'SelfXService.exe' })
			ForEach($Item in $Others) { Remove-Item -LiteralPath $Item.FullName -Recurse -Force -ErrorAction SilentlyContinue }
			# One file is the program itself.
			$OthersLeft = @(Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue).Count -gt 1
		}
		If(-not $OthersLeft) { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue }
		If((Test-Path -LiteralPath $Path) -and ($Attempt -lt $Attempts)) { Start-Sleep -Seconds $DelaySeconds }
	}
}

function Test-SelfXUninstallLogFolder
{
	param([Parameter(Mandatory = $true)][string]$Path)
	Try
	{
		$Item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
		If(-not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
		$Trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
		$Sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
		If($PSVersionTable.PSEdition -eq 'Core') { $Acl = [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]::new($Path), $Sections) }
		Else { $Acl = [IO.Directory]::GetAccessControl($Path, $Sections) }
		$Owner = $Acl.GetOwner([Security.Principal.SecurityIdentifier])
		If($null -eq $Owner -or $Trusted -notcontains $Owner.Value) { return $false }
		ForEach($Rule in $Acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
		{
			If($Rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
			# WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions,
			# TakeOwnership and the generic rights MAXIMUM_ALLOWED, GENERIC_ALL, GENERIC_WRITE.
			If(([int]$Rule.FileSystemRights -band 0x520D0156) -eq 0) { continue }
			If($Trusted -notcontains $Rule.IdentityReference.Value) { return $false }
		}
		return $true
	}
	Catch { return $false }
}

# Name of the log in which an event source is registered, '' when it is not registered (same as in Install.ps1).
function Get-SelfXEventSourceLog
{
	param([Parameter(Mandatory = $true)][string]$Source)
	If(-not [Diagnostics.EventLog]::SourceExists($Source)) { return '' }
	return "$([Diagnostics.EventLog]::LogNameFromSourceName($Source, '.'))"
}

function Test-SelfXEventLogExists
{
	param([Parameter(Mandatory = $true)][string]$LogName)
	return [Diagnostics.EventLog]::Exists($LogName)
}

# P7: [System.Diagnostics.EventLog] in Windows PowerShell 5.1 and PowerShell 7 alike (PowerShell 7 has no Remove-EventLog). Tests replace
# both functions.
function Unregister-SelfXEventSource
{
	# Removes only the registration of the source; the entries of its log stay (same as in Install.ps1).
	param([Parameter(Mandatory = $true)][string]$Source)
	[System.Diagnostics.EventLog]::DeleteEventSource($Source)
}

function Remove-SelfXClassicEventLog
{
	# Removes the classic log with its entries and its sources.
	param([Parameter(Mandatory = $true)][string]$LogName)
	[System.Diagnostics.EventLog]::Delete($LogName)
}

# Removes the Windows event log SelfX with its entries and the source SelfXService; a source that an older version registered in
# another log (Application) is removed there too (only the registration: the old entries of that log stay). Returns a line for the log.
function Remove-SelfXEventLog
{
	param([string]$LogName = 'SelfX', [string]$Source = 'SelfXService')
	$done = New-Object System.Collections.Generic.List[string]
	Try
	{
		$SourceLog = Get-SelfXEventSourceLog -Source $Source
		If($SourceLog -and ($SourceLog -ne $LogName)) { Unregister-SelfXEventSource -Source $Source; $done.Add("source $Source removed from '$SourceLog'") }
		If(Test-SelfXEventLogExists -LogName $LogName) { Remove-SelfXClassicEventLog -LogName $LogName; $done.Add("log $LogName removed") }
	}
	Catch { return "The event log $LogName could not be removed completely: $($_.Exception.Message)" }
	If(-not $done.Count) { return "No event log $LogName to remove." }
	return "Windows event log: $($done -join '; ')."
}

function Test-SelfXPowerShell7 {
	# Checks the PowerShell 7 that the service, the window and the status icon start (fixed machine-wide path, no PATH
	# search). Returns an object with Ready, Version and Reason.
	#  - pwsh.exe missing or older than the minimum (7.6 is based on .NET 10, the LTS release): Ready = $false with a
	#    reason, and the installation goes on. Autopilot installs apps in any order and must never fail because of this;
	#    until PowerShell 7 is there the service starts no script and says so.
	#  - neither the folder nor pwsh.exe may be changeable by normal users (the service runs it as SYSTEM): THROWS, the
	#    installation stops before anything is changed. The service checks this again before every start.
	#    (The Store version lives in a user-specific folder and is not usable for the service.)
	param(
		[string]$Executable = (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'),
		[version]$MinimumVersion = '7.6.0',
		# Tests only: the first folder above the file that is no longer checked, and the SIDs that count as trusted.
		[string]$StopBefore = '',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	)
	If(-not (Test-Path -LiteralPath $Executable -PathType Leaf)) { return [pscustomobject]@{ Ready = $false; Version = $null; Reason = "PowerShell 7 was not found at '$Executable'. Install PowerShell $MinimumVersion or newer (MSI, machine-wide); SelfX works as soon as it is there (docs\Installation.md)." } }
	$Info = [Diagnostics.FileVersionInfo]::GetVersionInfo($Executable)
	$Found = [version]('{0}.{1}.{2}' -f $Info.FileMajorPart, $Info.FileMinorPart, $Info.FileBuildPart)
	If($Found -lt $MinimumVersion) { return [pscustomobject]@{ Ready = $false; Version = $Found; Reason = "PowerShell $Found was found at '$Executable'; version $MinimumVersion or newer is required." } }
	# Same rule as the service before every start (SelfXService.cs, IsPathChainProtected): only SYSTEM, Administrators and
	# TrustedInstaller may change pwsh.exe, its folder or (as far as removing or taking over the folder) the folders above it.
	# Every other identity counts as a normal user (Everyone, Users, Authenticated Users, a domain group, a single account).
	# The rules are read as SIDs, so an unknown or orphaned SID cannot slip through; when the rights cannot be read: refused.
	$Direct = [Security.AccessControl.FileSystemRights]'WriteData, AppendData, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
	$Above = [Security.AccessControl.FileSystemRights]'DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
	$Checks = @(@((Split-Path -Parent $Executable), $Direct), @($Executable, $Direct))
	$Limit = $(If($StopBefore) { [IO.Path]::GetFullPath($StopBefore).TrimEnd('\') } Else { $null })
	$Parent = Split-Path -Parent (Split-Path -Parent $Executable)
	While($Parent)
	{
		If($Limit -and ($Parent.TrimEnd('\') -ieq $Limit)) { break }
		$Checks += ,@($Parent, $Above)
		$Parent = Split-Path -Parent $Parent
	}
	ForEach($Check in $Checks)
	{
		$Item = $Check[0]; $Dangerous = $Check[1]
		Try { $Rules = (Get-Acl -LiteralPath $Item -ErrorAction Stop).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) }
		Catch { throw "The rights of '$Item' could not be read ($($_.Exception.GetType().Name)). PowerShell 7 is not used." }
		ForEach($Rule in $Rules)
		{
			If($Rule.AccessControlType -ne 'Allow') { continue }
			# A rule that only applies to child items (for example CREATOR OWNER in Program Files) says nothing about this item.
			If($Rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) { continue }
			If(-not ($Rule.FileSystemRights -band $Dangerous)) { continue }
			If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
			throw "'$Item' can be changed by normal users ($($Rule.IdentityReference.Value)). PowerShell 7 must be installed machine-wide in a folder that only administrators can change."
		}
	}
	return [pscustomobject]@{ Ready = $true; Version = $Found; Reason = '' }
}

function Test-SelfXInstallFolderTarget {
	# P7-N3 (same text in Install.ps1 and Uninstall.ps1): '' when InstallFolder may be the install folder of SelfX; otherwise the reason.
	# Install.ps1 moves everything in that folder aside during an update, deletes it at the end and sets the rights of the folder;
	# Uninstall.ps1 deletes the folder. A wrong value must stop both before any change. The value must be a full path that GetFullPath
	# leaves as it is (no '.' or '..' segment, no '/', no doubled '\', no device path \\?\ or \\.\); it must not be a drive or share root,
	# the Windows folder or a folder below it, Program Files, Program Files (x86) or ProgramData. A folder that exists and holds a file or a link
	# must hold SelfX (App\SelfXService.exe or Config\Tool_Config.xml, or SelfXService.exe or Tool_Config.xml of a version before 3.1.0),
	# have a work folder of an update next to it, or be the folder that Apps & Features names (RegisteredFolder). Only reads.
	param(
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$InstallFolder,
		[AllowEmptyString()][string]$RegisteredFolder = ''
	)
	If($InstallFolder -match '^\\\\[?.]\\') { return 'it is a device path (\\?\ or \\.\)' }
	If($InstallFolder -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { return 'it is not a full path' }
	Try { $Full = [System.IO.Path]::GetFullPath($InstallFolder).TrimEnd('\') }
	Catch { return "it is not a valid path ($($_.Exception.GetType().Name))" }
	If(-not [string]::Equals($InstallFolder.TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return "it is not a plain full path (it stands for $Full)" }
	If([string]::Equals("$([System.IO.Path]::GetPathRoot($Full))".TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return 'it is a drive or share root' }
	$Windows = [Environment]::GetFolderPath('Windows').TrimEnd('\')
	If($Windows -and ([string]::Equals($Windows, $Full, [StringComparison]::OrdinalIgnoreCase) -or $Full.StartsWith($Windows + '\', [StringComparison]::OrdinalIgnoreCase))) { return 'it is the Windows folder or a folder below it' }
	ForEach($Name in @('ProgramFiles', 'ProgramFilesX86', 'CommonApplicationData'))
	{
		$Protected = [Environment]::GetFolderPath($Name).TrimEnd('\')
		If($Protected -and [string]::Equals($Protected, $Full, [StringComparison]::OrdinalIgnoreCase)) { return "it is a protected folder ($Protected)" }
	}
	If(Test-Path -LiteralPath $Full -PathType Leaf) { return 'it is a file, not a folder' }
	If(-not (Test-Path -LiteralPath $Full -PathType Container)) { return '' }
	If($RegisteredFolder -and [string]::Equals($RegisteredFolder.TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return '' }
	ForEach($Mark in @('App\SelfXService.exe', 'Config\Tool_Config.xml', 'SelfXService.exe', 'Tool_Config.xml'))
	{
		If(Test-Path -LiteralPath (Join-Path $Full $Mark) -PathType Leaf) { return '' }
	}
	ForEach($Suffix in @('.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed', '.ConfigStage', '.ConfigOld'))
	{
		If(Test-Path -LiteralPath ($Full + $Suffix)) { return '' }
	}
	# Empty folders do not count: the uninstallation can leave them behind while another program has them open. A link counts and is not followed.
	Try { $Entries = @(Get-ChildItem -LiteralPath $Full -Recurse -Force -ErrorAction Stop | Where-Object { -not $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | Select-Object -First 1) }
	Catch { return "its content cannot be read ($($_.Exception.GetType().Name))" }
	If($Entries.Count -eq 0) { return '' }
	return 'the folder exists and holds no installation of SelfX (no App\SelfXService.exe, no Config\Tool_Config.xml, not named in Apps & Features)'
}

function Test-SelfXFormerProgram {
	# Same text in Install.ps1 and Uninstall.ps1 (Test-Uninstall.ps1 compares them). Until 3.1.2 the program was in ProgramFiles\SelfX. $true only
	# when Folder and its App are plain folders (no link) and App holds SelfXService.exe and SelfX.Code.json, so a folder of that name
	# that another program uses never counts. Only reads.
	param([Parameter(Mandatory = $true)][string]$Folder)
	ForEach($Path in @($Folder, (Join-Path $Folder 'App')))
	{
		$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
		If(($null -eq $Item) -or -not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
	}
	return (Test-Path -LiteralPath (Join-Path $Folder 'App\SelfXService.exe') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $Folder 'App\SelfX.Code.json') -PathType Leaf)
}

function Test-SelfXPrivateData {
	# Same text in Install.ps1 and Uninstall.ps1. $true only when DataFolder (ProgramData\SelfXService, until 3.1.2 ProgramData\SelfX) is a plain folder
	# with the rights that the installation gives it: owner SYSTEM or Administrators, not inherited, and no allow rule for anybody else. Another
	# account can then neither change nor replace it (users may create entries in ProgramData, but not delete or rename those of others). A
	# folder with other rights is not ours and is left alone; so is one whose rights cannot be read. TrustedSids is a parameter for the tests only.
	param([Parameter(Mandatory = $true)][string]$DataFolder, [string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544'))
	Try
	{
		$Item = Get-Item -LiteralPath $DataFolder -Force -ErrorAction Stop
		If(-not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
		$Acl = Get-Acl -LiteralPath $DataFolder -ErrorAction Stop
		If($TrustedSids -notcontains $Acl.GetOwner([Security.Principal.SecurityIdentifier]).Value) { return $false }
		If(-not $Acl.AreAccessRulesProtected) { return $false }
		ForEach($Rule in @($Acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])))
		{
			If(($Rule.AccessControlType -eq 'Allow') -and ($TrustedSids -notcontains $Rule.IdentityReference.Value)) { return $false }
		}
		return $true
	}
	Catch { return $false }
}

function Remove-SelfXFormerInstallation {
	# Same text in Install.ps1 and Uninstall.ps1. Removes what a version up to 3.1.2 left in its former folders, and nothing else:
	#   DataFolder (only with the rights of SelfX, Test-SelfXPrivateData): the entries of DataNames. The folder itself stays protected.
	#   Next to Folder: the work folders of an interrupted update or configuration update (fixed names).
	#   Folder (only with the program of SelfX, Test-SelfXFormerProgram): Config, System and at last App, each only with its own list. Each one is
	#   first renamed to a work folder in one step and then deleted: while a file in it is open the rename fails and the folder stays complete
	#   with its list, and a rest of a started delete has a name that the next run removes. App proves that the rest is ours, so it goes last.
	#   Folder itself is removed only when it is empty: files of another program stay where they are.
	# DataOnly: only DataFolder (the install folder is the former folder itself). One entry that is in use does not stop the others.
	# Delete is called with one path, does not follow links and throws when the path is still there. A failure is a line, never an error; the
	# caller checks what is left (Test-SelfXFormerLeft in Uninstall.ps1).
	param(
		[Parameter(Mandatory = $true)][string]$Folder,
		[Parameter(Mandatory = $true)][string]$DataFolder,
		[Parameter(Mandatory = $true)][scriptblock]$Delete,
		[string[]]$DataNames = @('Reports', 'Cache', 'Inventory'),
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544'),
		[int]$Attempts = 10,
		[int]$DelaySeconds = 2,
		[switch]$DataOnly
	)
	If(Test-SelfXPrivateData -DataFolder $DataFolder -TrustedSids $TrustedSids)
	{
		ForEach($Name in $DataNames)
		{
			$Path = Join-Path $DataFolder $Name
			If(-not (Test-Path -LiteralPath $Path)) { continue }
			Try { $null = & $Delete $Path; "Former data folder removed: $Path." }
			Catch { "The former data folder could not be removed completely: $($_.Exception.Message)" }
		}
	}
	If($DataOnly) { return }
	ForEach($Suffix in @('.ConfigStage', '.ConfigOld', '.ConfigStage.Failed', '.SystemConfigStage', '.SystemConfigOld', '.SystemConfigStage.Failed', '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed'))
	{
		If(-not (Test-Path -LiteralPath ($Folder + $Suffix))) { continue }
		Try { $null = & $Delete ($Folder + $Suffix); "Former work folder removed: $Folder$Suffix." }
		Catch { "The former work folder could not be removed completely: $($_.Exception.Message)" }
	}
	If(-not (Test-SelfXFormerProgram -Folder $Folder)) { return }
	Try
	{
		ForEach($Part in @(@('Config', 'SelfX.Config.json', '.ConfigOld'), @('System', 'App\SelfX.Code.json', '.SystemConfigOld'), @('App', 'SelfX.Code.json', '.UpdateFailed')))
		{
			$Path = Join-Path $Folder $Part[0]
			$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
			If(($null -eq $Item) -or -not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
			If(-not (Test-Path -LiteralPath (Join-Path $Path $Part[1]) -PathType Leaf)) { continue }
			For($Attempt = 1; $true; $Attempt++)
			{
				Try { [IO.Directory]::Move($Path, ($Folder + $Part[2])); break }
				Catch { If($Attempt -ge $Attempts) { throw }; Start-Sleep -Seconds $DelaySeconds }
			}
			$null = & $Delete ($Folder + $Part[2])
		}
		If(@(Get-ChildItem -LiteralPath $Folder -Force | Select-Object -First 1).Count -eq 0) { [IO.Directory]::Delete($Folder, $false); "Former install folder removed: $Folder." }
		Else { "Former program of SelfX removed from $Folder; other files in that folder were kept." }
	}
	Catch { "The former program of SelfX could not be removed completely: $($_.Exception.Message)" }
}

function Test-SelfXFormerLeft {
	# Is a part of the former program still there after Remove-SelfXFormerInstallation (a file in use)? Then the uninstallation is not complete.
	# Files of another program in that folder do not count. Only reads.
	param([Parameter(Mandatory = $true)][string]$Folder)
	If(Test-SelfXFormerProgram -Folder $Folder) { return $true }
	ForEach($Suffix in @('.ConfigOld', '.SystemConfigOld', '.UpdateFailed')) { If(Test-Path -LiteralPath ($Folder + $Suffix)) { return $true } }
	return $false
}

function Import-SelfXSecurityModule {
	# P7 (same text in Install.ps1, Uninstall.ps1 and Collect-DeviceLogs.ps1; Test-InstallBinaries.ps1 compares them): Get-Acl, Set-Acl,
	# Get-AuthenticodeSignature and Test-FileCatalog come from Microsoft.PowerShell.Security. Windows PowerShell 5.1 that inherited the
	# module path of PowerShell 7 (started through cmd.exe or Start-Process from PowerShell 7) finds the module of PowerShell 7 first and
	# cannot load it. The module is loaded from the folder of the running PowerShell ($PSHOME: System32\WindowsPowerShell\v1.0 or
	# %ProgramFiles%\PowerShell\7, both writable for administrators only), never through a search of PSModulePath.
	Import-Module -Name (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1') -ErrorAction Stop
}

function Test-SelfXSignerSubject {
	# P7-N2 (same text in the three scripts): '' when the subject of a signer certificate, as Decode(UseNewLines) gives it, has exactly one
	# line CN=<SignerName> and exactly one line O=<SignerName> (compared exactly, with case); otherwise the reason. Windows puts a value with a
	# comma, plus sign, equals sign, quotation mark or line break in quotation marks, but a line break stays inside the value, so such a value
	# can hold lines that look like fields. A subject with a quotation mark is therefore refused as a whole; the subject of PowerShell 7 has none.
	param(
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$Subject,
		[Parameter(Mandatory = $true)][string]$SignerName
	)
	If($Subject.Contains([string][char]34)) { return 'its signer name cannot be read safely' }
	$Fields = @(($Subject -split "`r?`n") | Where-Object { $_ })
	$Names = @($Fields | Where-Object { $_.StartsWith('CN=', [StringComparison]::Ordinal) })
	$Organizations = @($Fields | Where-Object { $_.StartsWith('O=', [StringComparison]::Ordinal) })
	If($Names.Count -ne 1 -or $Organizations.Count -ne 1 -or $Names[0] -cne "CN=$SignerName" -or $Organizations[0] -cne "O=$SignerName") { return "its signer is not $SignerName" }
	return ''
}

function Test-SelfXPowerShell7Signature {
	# P7 (same text in the three scripts): '' when the file has a valid Authenticode signature, its chain ends in one of the fixed
	# Microsoft roots (Microsoft Root Certificate Authority 2011 and 2010, by thumbprint) and its signer certificate names Microsoft
	# Corporation as name (CN) and as organization (O); otherwise the reason. Windows checks the signature (Get-AuthenticodeSignature); the
	# chain is built again only to read its root (no lookup of revocation lists). Name and organization come from the parsed fields of the
	# subject, one line per field (Test-SelfXSignerSubject), compared exactly, never by a text search in the whole subject. A subject with a
	# value in quotation marks is refused, because such a value can hold separators and line breaks that look like other fields.
	# To maintain: when Microsoft signs PowerShell 7 with another signer, under another root or with a subject that needs quotation marks,
	# this check fails and the run stays in Windows PowerShell 5.1 with a warning line until RootThumbprint, SignerName or this rule are updated.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[string[]]$RootThumbprint = @('8F43288AD272F3103B6FB1428485EA3014C0BCFE', '3B1EFD3A66EA28B16697394703A72CA340A05BD5'),
		[string]$SignerName = 'Microsoft Corporation'
	)
	Try { $Signature = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop }
	Catch { return "its signature could not be read ($($_.Exception.GetType().Name))" }
	If($null -eq $Signature -or "$($Signature.Status)" -ne 'Valid' -or $null -eq $Signature.SignerCertificate) { return "it has no valid signature ($($Signature.Status))" }
	$Chain = New-Object System.Security.Cryptography.X509Certificates.X509Chain
	Try
	{
		$Chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::NoCheck
		$null = $Chain.Build($Signature.SignerCertificate)
		$Count = $Chain.ChainElements.Count
		If($Count -lt 2) { return 'its signature does not end in a root certificate' }
		$Root = "$($Chain.ChainElements[$Count - 1].Certificate.Thumbprint)".ToUpperInvariant()
		If($RootThumbprint -notcontains $Root) { return "it is not signed under a Microsoft root of the list (root $Root)" }
	}
	Finally { $Chain.Dispose() }
	$Certificate = $Signature.SignerCertificate
	$SubjectReason = Test-SelfXSignerSubject -Subject $Certificate.SubjectName.Decode([System.Security.Cryptography.X509Certificates.X500DistinguishedNameFlags]::UseNewLines) -SignerName $SignerName
	If($SubjectReason -eq "its signer is not $SignerName")
	{
		$Found = "$($Certificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false))" -replace '[\x00-\x1F]', ' '
		return "its signer is '$Found', not $SignerName (root $Root)"
	}
	If($SubjectReason) { return "$SubjectReason (root $Root)" }
	return ''
}

function ConvertTo-SelfXRestartArgument {
	# P7 (same text in the three scripts): the bound parameters as arguments for pwsh.exe -File. Only the names in Allowed are passed, each
	# with its kind (Switch, Text, TextList, Path, Int, Sid). A value must reach the new process unchanged: no quotation mark, no control
	# character, no leading '-' and no trailing '\' (both would change how the command line is read), at most 4096 characters. A Path must be
	# a full path (drive or \\server): the new process starts in System32, where a relative path would name another folder. Returns an
	# object with Arguments (the text after -File <script>) and Reason ('' = all parameters can be passed).
	param(
		[Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.IDictionary]$Bound,
		[Parameter(Mandatory = $true)][hashtable]$Allowed
	)
	$Parts = New-Object System.Collections.Generic.List[string]
	ForEach($Name in @($Bound.Keys | Sort-Object))
	{
		$Kind = "$($Allowed[$Name])"
		$Value = $Bound[$Name]
		If($Kind -eq 'Switch')
		{
			If($Value -isnot [System.Management.Automation.SwitchParameter] -and $Value -isnot [bool]) { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a switch" } }
			If([bool]$Value) { $Parts.Add("-$Name") }
			continue
		}
		If($Kind -eq 'Int')
		{
			If($Value -isnot [int]) { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a whole number" } }
			$Text = ([int]$Value).ToString([Globalization.CultureInfo]::InvariantCulture)
		}
		ElseIf($Kind -eq 'TextList') { $Text = (@($Value) | ForEach-Object { "$_" }) -join ',' }
		ElseIf(($Kind -eq 'Text') -or ($Kind -eq 'Sid') -or ($Kind -eq 'Path')) { $Text = "$Value" }
		Else { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name cannot be passed on" } }
		If($Kind -eq 'Sid' -and $Text -notmatch '^S-1-\d+(-\d+)+\z') { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a SID" } }
		If($Kind -eq 'Path' -and $Text -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { return [pscustomobject]@{ Arguments = ''; Reason = "the value of -$Name is not a full path" } }
		If($Text.Length -lt 1 -or $Text.Length -gt 4096 -or $Text -notmatch '^[^"\x00-\x1F]+\z' -or $Text.StartsWith('-') -or $Text.EndsWith('\')) { return [pscustomobject]@{ Arguments = ''; Reason = "the value of -$Name cannot be passed on unchanged" } }
		$Parts.Add("-$Name")
		$Parts.Add('"' + $Text + '"')
	}
	return [pscustomobject]@{ Arguments = ($Parts -join ' '); Reason = '' }
}

# SELFX-EXITCODES-BEGIN (E2, R6b: the same block in Install.ps1 and Uninstall.ps1 and in tools\SelfXPackage.Common.ps1; a test compares them)
# Exit codes of the package for Intune (Win32 app, return codes): 0 = success; 1618 = transient failure, a new try makes sense (Intune
# default type "Retry": 3 tries, 5 minutes apart); every other failure ends with 1 (Intune type "Failed"). Only the places that call
# Register-SelfXTransientFailure are transient: a folder that cannot be renamed because a file in it is open or the access is refused (not
# a missing folder, not a target that exists), a service that does not stop or does not disappear, files that stay in use at the
# uninstallation. A refused package, a wrong signature or hash, an unsupported Windows, an unsafe folder or rights, a service that sc.exe
# cannot delete, a way back that fails in the same run and everything not named here is permanent: the default is 1, never 1618. When the
# continuation of an interrupted update stops at a folder or a service in use, the run ends with 1618 and the next try continues it. An
# unhandled exception before the Try block ends through PowerShell with 1 (the same value as SelfXExitFailed).
$script:SelfXExitSuccess = 0
$script:SelfXExitFailed = 1
$script:SelfXExitRetry = 1618
$script:SelfXTransientFailure = $false
function Register-SelfXTransientFailure { $script:SelfXTransientFailure = $true }
function Get-SelfXFailureExitCode { If($script:SelfXTransientFailure) { return $script:SelfXExitRetry } Else { return $script:SelfXExitFailed } }
# SELFX-EXITCODES-END

function Get-SelfXPowerShell7Restart {
	# P7 (same text in the three scripts): decides whether this run continues in PowerShell 7. Only Windows PowerShell 5.1 (edition Desktop)
	# starts PowerShell 7; PowerShell 7 itself never does (its edition is Core), so a second start or a loop cannot happen and no caller can
	# ask for one. A 32-bit Windows PowerShell on 64-bit Windows never starts it (its Program Files is the folder of 32-bit programs).
	# PowerShell 7 is used only at its fixed machine-wide path (no search through PATH, no path from the environment) when
	# Test-SelfXPowerShell7 accepts it (minimum version, rights of the file and the folders above), neither the file nor its folder is a link,
	# Microsoft signed it (Test-SelfXPowerShell7Signature) and it starts and answers (Test-SelfXPowerShell7Start, the last step). Returns
	# Restart, Executable, Arguments (fixed: -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<this script>" and the checked
	# parameters, never -Command) and Line (one line for the log: which PowerShell runs and why).
	param(
		[Parameter(Mandatory = $true)][string]$ScriptPath,
		[Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.IDictionary]$Bound,
		[Parameter(Mandatory = $true)][hashtable]$Allowed,
		[string]$Edition = "$($PSVersionTable.PSEdition)",
		[string]$Executable = (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe'),
		# Tests only: the bitness of this process and of Windows.
		[bool]$Is64BitProcess = [Environment]::Is64BitProcess,
		[bool]$Is64BitSystem = [Environment]::Is64BitOperatingSystem
	)
	$Version = "$($PSVersionTable.PSVersion)"
	If($Edition -ne 'Desktop')
	{
		# Only for the log line (nothing is decided with it): a start by Windows PowerShell 5.1 of System32 is the restart of P7.
		$Parent = ''
		Try { $Parent = "$((Get-Process -Id $PID -ErrorAction Stop).Parent.Path)" } Catch { $Parent = '' }
		$Why = $(If($Parent -ieq (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe')) { ' (started by Windows PowerShell 5.1 after the check of PowerShell 7)' } Else { '' })
		return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "This run uses PowerShell $Version$Why." }
	}
	$Stay = 'This run stays in Windows PowerShell 5.1.'
	If($Is64BitSystem -and -not $Is64BitProcess) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: this is a 32-bit PowerShell. $Stay" } }
	Try { $Check = Test-SelfXPowerShell7 -Executable $Executable }
	Catch { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($_.Exception.Message) $Stay" } }
	If(-not $Check.Ready) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($Check.Reason) $Stay" } }
	ForEach($Item in @($Executable, (Split-Path -Parent $Executable)))
	{
		$Found = Get-Item -LiteralPath $Item -Force -ErrorAction SilentlyContinue
		If($null -eq $Found -or ($Found.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: '$Item' is missing or a link. $Stay" } }
	}
	$Problem = Test-SelfXPowerShell7Signature -Path $Executable
	If($Problem) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: '$Executable' $Problem. $Stay" } }
	$Script = [IO.Path]::GetFullPath($ScriptPath)
	If($Script -notmatch '^[^"\x00-\x1F]+\z' -or $Script.StartsWith('-')) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: the path of this script cannot be passed on unchanged. $Stay" } }
	$Passed = ConvertTo-SelfXRestartArgument -Bound $Bound -Allowed $Allowed
	If($Passed.Reason) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($Passed.Reason). $Stay" } }
	$Probe = Test-SelfXPowerShell7Start -Executable $Executable
	If($Probe) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: it could not be started ($Probe). $Stay" } }
	$Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Script + '"'
	If($Passed.Arguments) { $Arguments += ' ' + $Passed.Arguments }
	return [pscustomobject]@{ Restart = $true; Executable = $Executable; Arguments = $Arguments; Line = "PowerShell $($Check.Version) was found and checked: this run continues in PowerShell 7." }
}

function New-SelfXPowerShell7StartInfo {
	# P7 (same text in the three scripts): how pwsh.exe is started, the same for the probe (Test-SelfXPowerShell7Start) and for the restart
	# (Start-SelfXPowerShell7). No shell, the working folder is System32 (the caller may run from the install folder that Uninstall.ps1
	# deletes). The child inherits the environment of this process; PSModulePath is set to the fixed module folders of PowerShell 7 and of
	# Windows, and PowerShell 7 puts the module folder of the running account in front of them at its start (Documents\PowerShell\Modules;
	# as SYSTEM the one of the system profile, which only administrators can change).
	param([Parameter(Mandatory = $true)][string]$Executable, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Arguments)
	$Start = New-Object System.Diagnostics.ProcessStartInfo
	$Start.FileName = $Executable
	$Start.Arguments = $Arguments
	$Start.UseShellExecute = $false
	$Start.WorkingDirectory = [Environment]::SystemDirectory
	$Start.EnvironmentVariables['PSModulePath'] = @((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\Modules'), (Join-Path (Split-Path -Parent $Executable) 'Modules'), (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\Modules')) -join ';'
	return $Start
}

function Test-SelfXPowerShell7Start {
	# P7 (same text in the three scripts): the probe before the restart. '' when the checked pwsh.exe starts and ends with exit code 0
	# within TimeoutSeconds, otherwise the reason (exit code <n>, no answer within <s> s, or the error of the start). pwsh.exe runs only with
	# the fixed text "-NoProfile -NonInteractive -Version" (it prints its version and ignores every other parameter), with the environment
	# and the working folder of the restart, without a window and without input; its output is neither read nor logged. A process that has
	# not ended in time is ended. The probe shows that pwsh.exe starts; an error that comes up only when the script is read still comes
	# back as the exit code of the restart.
	param(
		[Parameter(Mandatory = $true)][string]$Executable,
		[int]$TimeoutSeconds = 30,
		# Tests only: a stand-in program (cmd.exe) needs its own arguments.
		[string]$Arguments = '-NoProfile -NonInteractive -Version'
	)
	$Start = New-SelfXPowerShell7StartInfo -Executable $Executable -Arguments $Arguments
	$Start.CreateNoWindow = $true
	$Start.RedirectStandardInput = $true
	$Start.RedirectStandardOutput = $true
	$Start.RedirectStandardError = $true
	Try { $Process = [System.Diagnostics.Process]::Start($Start) }
	Catch { return "$($_.Exception.GetBaseException().GetType().Name)" }
	Try
	{
		# The output is drained so the process can never wait on a full pipe; it is not read.
		$null = $Process.StandardOutput.ReadToEndAsync()
		$null = $Process.StandardError.ReadToEndAsync()
		If(-not $Process.WaitForExit($TimeoutSeconds * 1000))
		{
			Try { $Process.Kill() } Catch { return "no answer within $TimeoutSeconds s; it could not be ended ($($_.Exception.GetType().Name))" }
			$null = $Process.WaitForExit(5000)
			return "no answer within $TimeoutSeconds s"
		}
		If($Process.ExitCode -ne 0) { return "exit code $($Process.ExitCode)" }
		return ''
	}
	Finally { $Process.Dispose() }
}

function Start-SelfXPowerShell7 {
	# P7 (same text in the three scripts): starts the checked pwsh.exe once with the fixed command line (New-SelfXPowerShell7StartInfo) and
	# waits for it. Returns the exit code of the child unchanged, $null when it could not be started (then nothing ran in PowerShell 7).
	param([Parameter(Mandatory = $true)]$Restart)
	$Start = New-SelfXPowerShell7StartInfo -Executable $Restart.Executable -Arguments $Restart.Arguments
	Try { $Process = [System.Diagnostics.Process]::Start($Start) }
	Catch { return $null }
	Try
	{
		$Process.WaitForExit()
		return $Process.ExitCode
	}
	Finally { $Process.Dispose() }
}

# P7: PowerShell 7 first (same rule as Install.ps1). Windows PowerShell 5.1 starts this script once in the checked PowerShell 7 and ends with
# its exit code; without a usable PowerShell 7 it goes on itself with a warning. Nothing has been changed on the device at this point.
# This script may run from the install folder, which is deleted below. P7-R: it leaves the folder before the restart, so the waiting Windows
# PowerShell 5.1 does not keep it open while PowerShell 7 deletes it (these lines change nothing on the device).
# P7-R14: -InstallFolder must be a full path (drive letter and backslash, or a UNC path), checked before anything else. A relative path
# would be resolved against the working folder, which is the Windows folder from the next lines on: the delete would run there.
If($InstallFolder -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { Write-Output "-InstallFolder must be a full path, for example C:\Program Files\SelfXService ('$InstallFolder' is not one)."; exit $script:SelfXExitFailed }
# P7-N3: the target of -InstallFolder is checked before anything else too (Test-SelfXInstallFolderTarget): the folder is deleted below.
# Only reads (also the folder that Apps & Features names).
$InstallFolderProblem = Test-SelfXInstallFolderTarget -InstallFolder $InstallFolder -RegisteredFolder "$((Get-ItemProperty -LiteralPath $UninstallKey -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation)"
If($InstallFolderProblem) { Write-Output "-InstallFolder '$InstallFolder' cannot be used: $InstallFolderProblem. Nothing was changed."; exit $script:SelfXExitFailed }
$WindowsFolder = [Environment]::GetFolderPath('Windows')
Set-Location -LiteralPath $WindowsFolder
[Environment]::CurrentDirectory = $WindowsFolder
Try { Import-SelfXSecurityModule } Catch { Write-Warning "Microsoft.PowerShell.Security could not be loaded: $($_.Exception.Message)" }
$PowerShellRun = Get-SelfXPowerShell7Restart -ScriptPath $PSCommandPath -Bound $PSBoundParameters -Allowed @{ InstallFolder = 'Path'; RemoveLogs = 'Switch' }
If($PowerShellRun.Restart)
{
	$PowerShellChildExit = Start-SelfXPowerShell7 -Restart $PowerShellRun
	If($null -ne $PowerShellChildExit) { exit $PowerShellChildExit }
	$PowerShellRun.Line = 'PowerShell 7 could not be started. This run stays in Windows PowerShell 5.1.'
}
$PowerShellRunLine = $(If($PSVersionTable.PSEdition -eq 'Desktop') { "Windows PowerShell $($PSVersionTable.PSVersion): $($PowerShellRun.Line)" } Else { $PowerShellRun.Line })
If($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRunLine }

$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
If(-not $IsAdmin) { Write-Output 'Uninstall.ps1 must run with administrator rights.'; exit $script:SelfXExitFailed }

# Log next to Install.log (the folder exists after an installation and is readable only by administrators). F25: only when ProgramData\SelfXService
# and Logs are protected folders (Test-SelfXUninstallLogFolder); otherwise the uninstallation runs without its log.
$Transcript = $false
If((Test-Path -LiteralPath (Join-Path $DataFolder 'Logs')) -and (Test-SelfXUninstallLogFolder -Path $DataFolder) -and (Test-SelfXUninstallLogFolder -Path (Join-Path $DataFolder 'Logs')))
{
	Try { Start-Transcript -Path (Join-Path $DataFolder 'Logs\Uninstall.log') -Append | Out-Null; $Transcript = $true } Catch {}
}
# P7: which PowerShell runs the uninstallation and why.
If($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRunLine } Else { Write-Output $PowerShellRunLine }

# Current layout (Config\Tool_Config.xml, App\SelfXService.exe) first, then the layout of older versions (directly in InstallFolder).
$ShortcutName = 'SelfX Service'
# The old default name (until 3.1.0): a shortcut of an update that was not cleaned is removed too (only with the check of the target).
$LegacyShortcutName = 'SelfX (Self fix)'
$RemoveFormer = -not [string]::Equals($InstallFolder.TrimEnd('\'), $FormerInstallFolder, [StringComparison]::OrdinalIgnoreCase)
$FormerProgram = $RemoveFormer -and (Test-SelfXFormerProgram -Folder $FormerInstallFolder)
$ToolConfigFiles = @((Join-Path $InstallFolder 'Config\Tool_Config.xml'), (Join-Path $InstallFolder 'Tool_Config.xml'))
If($FormerProgram) { $ToolConfigFiles += (Join-Path $FormerInstallFolder 'Config\Tool_Config.xml') }
$ToolConfigFile = $ToolConfigFiles | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
If($ToolConfigFile)
{
	Try
	{
		$ToolConfig = New-Object System.Xml.XmlDocument
		$ToolConfig.XmlResolver = $null
		$XmlSettings = New-Object System.Xml.XmlReaderSettings
		$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
		$XmlSettings.XmlResolver = $null
		$XmlReader = [System.Xml.XmlReader]::Create($ToolConfigFile, $XmlSettings)
		Try { $ToolConfig.Load($XmlReader) } Finally { $XmlReader.Dispose() }
		$Name = $ToolConfig.GUI_Config.Shortcut_Name
		If(-not [string]::IsNullOrWhiteSpace($Name)) { $ShortcutName = $Name.Trim() }
	}
	Catch { Write-Output "Tool_Config.xml could not be read; the default shortcut name is used." }
}

$Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
If($Service)
{
	# R6b-R12: the stop is sent without waiting and the state is read for at most 60 s (Stop-Service alone waits without a limit). A service
	# that has not stopped by then is deleted all the same; its files that stay in use end the run with 1618 below.
	If($Service.Status -ne 'Stopped')
	{
		Stop-Service -Name $ServiceName -Force -NoWait -ErrorAction SilentlyContinue
		For($i = 0; ($i -lt 60) -and ("$((Get-Service -Name $ServiceName -ErrorAction SilentlyContinue).Status)" -notin @('', 'Stopped')); $i++) { Start-Sleep -Seconds 1 }
		$Left = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
		If($Left -and ("$($Left.Status)" -ne 'Stopped')) { Write-Output "The service $ServiceName did not stop within 60 seconds (state $($Left.Status)); it is deleted all the same." }
	}
	& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') delete $ServiceName | Out-Null
	For($i = 0; ($i -lt 30) -and (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
}
# The event log of the service (after the service has stopped, so it writes nothing any more). A failure does not fail the uninstallation.
Write-Output (Remove-SelfXEventLog)

# Check both shared shortcut locations even if installation created only one shortcut.
$LauncherPaths = @((Join-Path $InstallFolder 'App\SelfX.exe'), (Join-Path $InstallFolder 'SelfX.exe'))
If($FormerProgram) { $LauncherPaths += (Join-Path $FormerInstallFolder 'App\SelfX.exe') }
ForEach($Line in (Remove-SelfXAllShortcut -Name @($ShortcutName, 'SelfX Service', $LegacyShortcutName) -LauncherPath $LauncherPaths -Folder @((Join-Path $env:PUBLIC 'Desktop'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')))) { Write-Output $Line }

Remove-Item -Path $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SelfXTray' -ErrorAction SilentlyContinue
# The trust anchor of Install.ps1 (mode and allowed signers, 64-bit view). HKLM\SOFTWARE\SelfX\Support (ticket routing, set by
# Intune) is not touched. After the removal a later installation starts without an anchor (mode Hash needs no -AllowHashMode).
Try
{
	$TrustBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $TrustBase.DeleteSubKeyTree('SOFTWARE\SelfX\Trust', $false) } Finally { $TrustBase.Dispose() }
}
Catch { Write-Output "The trust anchor HKLM\SOFTWARE\SelfX\Trust could not be removed: $($_.Exception.GetType().Name)" }
# Time of the last rebuild of the Windows search (LastResetUtc, written by SelfX_Search_ResetIndex.ps1 as SYSTEM; 64-bit view).
Try
{
	$SearchBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $SearchBase.DeleteSubKeyTree('SOFTWARE\SelfX\SearchIndex', $false) } Finally { $SearchBase.Dispose() }
}
Catch { Write-Output "HKLM\SOFTWARE\SelfX\SearchIndex could not be removed: $($_.Exception.GetType().Name)" }
# The key of the debug mode (DebugUntilUtc, created by Install.ps1; 64-bit view).
Try
{
	$DiagnosticsBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $DiagnosticsBase.DeleteSubKeyTree('SOFTWARE\SelfX\Diagnostics', $false) } Finally { $DiagnosticsBase.Dispose() }
}
Catch { Write-Output "HKLM\SOFTWARE\SelfX\Diagnostics could not be removed: $($_.Exception.GetType().Name)" }
# F9: the service key (PipeName, the pipe name that the service published; created by Install.ps1; 64-bit view).
Try
{
	$ServiceKeyBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $ServiceKeyBase.DeleteSubKeyTree('SOFTWARE\SelfX\Service', $false) } Finally { $ServiceKeyBase.Dispose() }
}
Catch { Write-Output "HKLM\SOFTWARE\SelfX\Service could not be removed: $($_.Exception.GetType().Name)" }

# Close open SelfX windows and status icons of all signed-in users: they use the install folder (working
# directory, scripts) and would otherwise make the uninstallation fail. SelfX.exe /tray runs as long as the status icon runs
# (host of the icon, B32) and keeps App\SelfX.exe open.
# Pure: the processes of a Win32_Process list (Name, ProcessId, CommandLine, ExecutablePath) to end. PowerShell or SelfX.exe whose command
# line names a window, status icon or SelfX.exe of the install folder, and SelfX.exe whose program file is App\SelfX.exe or (old layout)
# SelfX.exe of the install folder, compared as a whole path without case (a relative command line has no folder). Never OwnId.
function Select-SelfXUninstallProcess {
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [int]$OwnId = -1, [object[]]$Processes = @())
	$Folder = $InstallFolder.TrimEnd('\')
	$SelfXPattern = [regex]::Escape($InstallFolder.TrimEnd('\')) + '\\(App\\)?((Self_X|SelfX_Tray)\.ps1|SelfX\.exe)'
	$Launchers = @((Join-Path $Folder 'App\SelfX.exe'), (Join-Path $Folder 'SelfX.exe'))
	ForEach($Process in @($Processes))
	{
		If(($null -eq $Process) -or ($Process.ProcessId -eq $OwnId)) { continue }
		$Name = "$($Process.Name)"
		If(@('powershell.exe', 'pwsh.exe', 'SelfX.exe') -notcontains $Name) { continue }
		If("$($Process.CommandLine)" -match $SelfXPattern) { $Process; continue }
		If($Name -ine 'SelfX.exe') { continue }
		$Program = "$($Process.ExecutablePath)"
		If(-not $Program) { continue }
		ForEach($Launcher in $Launchers) { If([string]::Equals($Program, $Launcher, [StringComparison]::OrdinalIgnoreCase)) { $Process; break } }
	}
}
$SelfXProcesses = @(Select-SelfXUninstallProcess -InstallFolder $InstallFolder -OwnId $PID -Processes @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'SelfX.exe'" -ErrorAction SilentlyContinue))
If($FormerProgram) { $SelfXProcesses += @(Select-SelfXUninstallProcess -InstallFolder (Join-Path $FormerInstallFolder 'App') -OwnId $PID -Processes @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'SelfX.exe'" -ErrorAction SilentlyContinue)) }
ForEach($Process in $SelfXProcesses)
{
	Stop-Process -Id $Process.ProcessId -Force -ErrorAction SilentlyContinue
	Write-Output "Closed SelfX process $($Process.ProcessId)."
}
If($SelfXProcesses.Count -gt 0) { Start-Sleep -Seconds 2 }

# Data of the users: Reports, Cache, Inventory and (with -RemoveLogs) Logs\Users are deleted by the handle-based helper while it still exists in
# the install folder. Users can create links in their own folders there; the helper never follows them (M1).
$SafeDeleteExe = Join-Path $InstallFolder 'App\SelfXService.exe'
If(-not (Test-Path -LiteralPath $SafeDeleteExe -PathType Leaf)) { $SafeDeleteExe = Join-Path $InstallFolder 'SelfXService.exe' }
If($FormerProgram -and -not (Test-Path -LiteralPath $SafeDeleteExe -PathType Leaf)) { $SafeDeleteExe = Join-Path $FormerInstallFolder 'App\SelfXService.exe' }
$DataFoldersSafe = $true
$DataFolders = @((Join-Path $DataFolder 'Reports'), (Join-Path $DataFolder 'Cache'), (Join-Path $DataFolder 'Inventory'))
If($RemoveLogs) { $DataFolders += (Join-Path $DataFolder 'Logs\Users') }
ForEach($Folder in $DataFolders)
{
	If(-not (Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $Folder)) { $DataFoldersSafe = $false }
}
# Work folders of an interrupted configuration update (Install.ps1 -ConfigOnly) and of an interrupted update (R3) lie next to the install folder.
$null = @(Remove-SelfXInstallWorkFolder -InstallFolder $InstallFolder -SafeDeleteExe $SafeDeleteExe)
# -RemoveLogs: the rest of ProgramData\SelfXService is deleted by the same helper, here, while it still exists in the install folder. It is never
# deleted by path: users may create ProgramData\SelfXService (default rights of ProgramData), for example again after a run that ended with 1618,
# and could swap a folder in it for a junction while it is deleted. Without the helper nothing is deleted. The transcript (Logs\Uninstall.log,
# deleted with the folder) ends first, so it does not keep its file open.
If($RemoveLogs)
{
	If($DataFoldersSafe)
	{
		If($Transcript) { Stop-Transcript | Out-Null; $Transcript = $false }
		ForEach($Line in @(Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $DataFolder)) { If($Line -is [string]) { Write-Output $Line } }
		# F19: an empty, protected ProgramData\SelfXService stays, so no standard user can create the inventory file of a collector there.
		ForEach($Line in @(Protect-SelfXDataFolder -Exe $SafeDeleteExe -Path $DataFolder)) { If($Line -is [string]) { Write-Output $Line } }
	}
	Else { Write-Output "ProgramData\SelfXService was not deleted because the user data could not be removed safely." }
}

# The folders until 3.1.2, while a delete helper still exists. Only what is proven to be of SelfX; other files there stay. When the helper is
# the program of the former folder itself, it cannot delete its own folder: that one, already renamed and writable only for administrators
# (Program Files), is deleted like the install folder below.
$FormerDelete = {
	param($Path)
	If(Test-Path -LiteralPath $SafeDeleteExe -PathType Leaf) { $null = @(Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $Path) }
	ElseIf($Path -eq ($FormerInstallFolder + '.UpdateFailed')) { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop }
	If(Test-Path -LiteralPath $Path) { throw "'$Path' is still there." }
}
$FormerNames = @('Reports', 'Cache', 'Inventory')
If($RemoveLogs) { $FormerNames += 'Logs' }
ForEach($Line in @(Remove-SelfXFormerInstallation -Folder $FormerInstallFolder -DataFolder $FormerDataFolder -Delete $FormerDelete -DataNames $FormerNames -DataOnly:(-not $RemoveFormer))) { Write-Output $Line }
$FormerLeft = $RemoveFormer -and (Test-SelfXFormerLeft -Folder $FormerInstallFolder)

# Other programs (e.g. an Explorer window) can still lock the folder or single files, so removal is retried
# for up to 90 seconds.
Remove-SelfXInstallFolder -Path $InstallFolder
$RemainingFiles = @(Get-ChildItem -LiteralPath $InstallFolder -Recurse -Force -File -ErrorAction SilentlyContinue)
If((Test-Path -LiteralPath $InstallFolder) -and ($RemainingFiles.Count -eq 0))
{
	# Only empty folders are left (still in use by another program): nothing of SelfX remains.
	Write-Output "The empty folder '$InstallFolder' is still in use and remains until the next sign-out or restart."
}

# A service that another program still has open (e.g. the Services console) is only marked for deletion. It
# can no longer start (its file is gone) and disappears when that program closes it, so this is no failure.
$ServiceLeft = $false
If(Get-Service -Name $ServiceName -ErrorAction SilentlyContinue)
{
	& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') delete $ServiceName | Out-Null
	If($LASTEXITCODE -eq 1072) { Write-Output "Service '$ServiceName' is marked for deletion and disappears when the last program closes it." }
	ElseIf(@(0, 1060) -notcontains $LASTEXITCODE) { $ServiceLeft = $true; Write-Output "Service '$ServiceName' could not be deleted (sc.exe exit code $LASTEXITCODE)." }
}

$ExitCode = $script:SelfXExitSuccess
If(($RemainingFiles.Count -gt 0) -or $ServiceLeft -or $FormerLeft)
{
	If($FormerLeft) { Write-Output "A part of the former program is still in use: $FormerInstallFolder" }
	If($RemainingFiles.Count -gt 0) { Write-Output "Files in use: $(($RemainingFiles | Select-Object -ExpandProperty FullName) -join ', ')" }
	Write-Output 'SelfX could not be removed completely.'
	# Files that other programs still hold: a new try later can succeed (E2, 1618). R6b-R8: a service that sc.exe could not delete with any
	# other code than 1072 (marked for deletion, no failure) is permanent (1).
	If($ServiceLeft) { $ExitCode = $script:SelfXExitFailed } Else { $ExitCode = $script:SelfXExitRetry }
}
Else { Write-Output 'SelfX removed.' }
If($Transcript) { Stop-Transcript | Out-Null }
exit $ExitCode
